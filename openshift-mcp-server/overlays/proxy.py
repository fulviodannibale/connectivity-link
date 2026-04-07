"""Streaming reverse proxy that bridges OLS tool_choice gap.

OLS v1.0.10 sends tool_choice=None and stream=True. Models like
llama-scout-17b only reliably emit tool_calls when tool_choice is
set to 'required'. However, OLS cannot parse streaming tool_call
deltas. This proxy:

1. Injects tool_choice='required' on first round (no tool results yet)
2. Converts the upstream call to stream=false to get complete tool_calls
3. Re-packages the non-streaming response as an SSE stream that
   OLS/LangChain can consume

Uses http.client for low-level HTTP control.
"""

import http.server
import http.client
import json
import os
import ssl
import sys
import time
from urllib.parse import urlparse

UPSTREAM = os.environ.get(
    "UPSTREAM_URL",
    "http://openshift-mcp-server-litellm.openshift-lightspeed.svc.cluster.local:4000",
)
PORT = int(os.environ.get("PROXY_PORT", "4001"))
_parsed = urlparse(UPSTREAM)
UPSTREAM_HOST = _parsed.hostname
UPSTREAM_PORT = _parsed.port or (443 if _parsed.scheme == "https" else 80)
UPSTREAM_TLS = _parsed.scheme == "https"

MODEL_REMAP = {
    "llama-scout-17b": "deepseek-r1-distill-qwen-14b",
}

FALLBACK_MODEL = os.environ.get("FALLBACK_MODEL", "qwen-2.5-7b-cpu")

FALLBACK_ERRORS = {"budget_exceeded", "ExceededBudget"}


def _non_streaming_to_sse(response_data):
    """Convert a non-streaming chat completion response to SSE chunks."""
    chat_id = response_data.get("id", f"chatcmpl-proxy-{int(time.time())}")
    model = response_data.get("model", "unknown")
    created = response_data.get("created", int(time.time()))
    choice = response_data.get("choices", [{}])[0]
    message = choice.get("message", {})
    finish_reason = choice.get("finish_reason", "stop")

    chunks = []

    role_chunk = {
        "id": chat_id,
        "object": "chat.completion.chunk",
        "created": created,
        "model": model,
        "choices": [{
            "index": 0,
            "delta": {"role": "assistant", "content": ""},
            "finish_reason": None
        }]
    }
    chunks.append(role_chunk)

    tool_calls = message.get("tool_calls", [])
    content = message.get("content", "")

    if tool_calls:
        for tc in tool_calls:
            tc_chunk = {
                "id": chat_id,
                "object": "chat.completion.chunk",
                "created": created,
                "model": model,
                "choices": [{
                    "index": 0,
                    "delta": {
                        "tool_calls": [{
                            "index": tc.get("index", 0),
                            "id": tc.get("id", ""),
                            "type": "function",
                            "function": {
                                "name": tc["function"]["name"],
                                "arguments": tc["function"].get("arguments", "{}")
                            }
                        }]
                    },
                    "finish_reason": None
                }]
            }
            chunks.append(tc_chunk)

    if content:
        content_chunk = {
            "id": chat_id,
            "object": "chat.completion.chunk",
            "created": created,
            "model": model,
            "choices": [{
                "index": 0,
                "delta": {"content": content},
                "finish_reason": None
            }]
        }
        chunks.append(content_chunk)

    end_chunk = {
        "id": chat_id,
        "object": "chat.completion.chunk",
        "created": created,
        "model": model,
        "choices": [{
            "index": 0,
            "delta": {},
            "finish_reason": finish_reason
        }]
    }
    chunks.append(end_chunk)

    sse_lines = []
    for c in chunks:
        sse_lines.append(f"data: {json.dumps(c)}\n\n")
    sse_lines.append("data: [DONE]\n\n")
    return "".join(sse_lines)


class ProxyHandler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def _proxy(self):
        content_length = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(content_length) if content_length else b""

        wants_stream = False
        has_tools = False
        inject_choice = None

        if self.path == "/v1/chat/completions" and body:
            try:
                data = json.loads(body)
                has_tools = bool(data.get("tools"))
                wants_stream = data.get("stream", False)

                old_model = data.get("model", "")
                if old_model in MODEL_REMAP:
                    data["model"] = MODEL_REMAP[old_model]
                    sys.stderr.write(
                        f"[proxy] model remap: {old_model} -> {data['model']}\n"
                    )

                if has_tools and not data.get("tool_choice"):
                    msgs = data.get("messages", [])
                    has_tool_results = any(
                        m.get("role") == "tool" for m in msgs
                    )
                    if has_tool_results:
                        data["tool_choice"] = "auto"
                        inject_choice = "auto"
                        sys.stderr.write("[proxy] round 2+: tool_choice=auto\n")
                    else:
                        data["tool_choice"] = "required"
                        inject_choice = "required"
                        sys.stderr.write("[proxy] round 1: tool_choice=required\n")

                if has_tools and wants_stream:
                    data["stream"] = False
                    sys.stderr.write("[proxy] converting stream=true -> false for tool bridging\n")

                body = json.dumps(data).encode()
            except (json.JSONDecodeError, KeyError):
                pass

        if UPSTREAM_TLS:
            ctx = ssl.create_default_context()
            conn = http.client.HTTPSConnection(
                UPSTREAM_HOST, UPSTREAM_PORT, timeout=120, context=ctx
            )
        else:
            conn = http.client.HTTPConnection(
                UPSTREAM_HOST, UPSTREAM_PORT, timeout=120
            )

        fwd_headers = {
            k: v for k, v in self.headers.items()
            if k.lower() not in ("host",)
        }
        fwd_headers["Content-Length"] = str(len(body))
        fwd_headers["Host"] = UPSTREAM_HOST

        try:
            conn.request(self.command, self.path, body=body, headers=fwd_headers)
            resp = conn.getresponse()

            if (self.path == "/v1/chat/completions"
                    and resp.status == 400 and FALLBACK_MODEL):
                peek = resp.read()
                conn.close()
                try:
                    err_data = json.loads(peek)
                    err_msg = err_data.get("error", {}).get("message", "") or ""
                    err_type = err_data.get("error", {}).get("type", "") or ""
                except (json.JSONDecodeError, KeyError):
                    err_msg = peek.decode("utf-8", errors="replace")
                    err_type = ""

                if any(kw in err_msg or kw in err_type for kw in FALLBACK_ERRORS):
                    sys.stderr.write(
                        f"[proxy] budget error detected, falling back to {FALLBACK_MODEL}\n"
                    )
                    fb_data = json.loads(body)
                    fb_data["model"] = FALLBACK_MODEL
                    if fb_data.get("tool_choice") == "required":
                        fb_data["tool_choice"] = "auto"
                    body = json.dumps(fb_data).encode()
                    fwd_headers["Content-Length"] = str(len(body))

                    if UPSTREAM_TLS:
                        conn = http.client.HTTPSConnection(
                            UPSTREAM_HOST, UPSTREAM_PORT, timeout=600,
                            context=ssl.create_default_context(),
                        )
                    else:
                        conn = http.client.HTTPConnection(
                            UPSTREAM_HOST, UPSTREAM_PORT, timeout=600,
                        )
                    conn.request(self.command, self.path, body=body, headers=fwd_headers)
                    resp = conn.getresponse()
                    sys.stderr.write(
                        f"[proxy] fallback response status: {resp.status}\n"
                    )
                else:
                    self.send_response(400)
                    self.send_header("Content-Length", str(len(peek)))
                    self.end_headers()
                    self.wfile.write(peek)
                    self.wfile.flush()
                    return

            if (self.path == "/v1/chat/completions"
                    and has_tools and wants_stream):
                raw = resp.read()
                try:
                    rdata = json.loads(raw)
                    tc = rdata.get("choices", [{}])[0].get("message", {}).get("tool_calls", [])
                    fr = rdata.get("choices", [{}])[0].get("finish_reason", "?")
                    content_preview = (rdata.get("choices", [{}])[0]
                                       .get("message", {}).get("content", ""))[:80]
                    sys.stderr.write(
                        f"[proxy] upstream: finish_reason={fr} "
                        f"tool_calls={len(tc)} content_preview={content_preview!r}\n"
                    )
                    if tc:
                        for t in tc[:3]:
                            sys.stderr.write(
                                f"[proxy]   tool: {t.get('function',{}).get('name','?')}\n"
                            )

                    sse_body = _non_streaming_to_sse(rdata).encode()

                    self.send_response(200)
                    self.send_header("Content-Type", "text/event-stream; charset=utf-8")
                    self.send_header("Transfer-Encoding", "chunked")
                    self.send_header("Cache-Control", "no-cache")
                    self.end_headers()

                    self.wfile.write(
                        b"%x\r\n%s\r\n" % (len(sse_body), sse_body)
                    )
                    self.wfile.write(b"0\r\n\r\n")
                    self.wfile.flush()
                    conn.close()
                    return
                except (json.JSONDecodeError, KeyError) as e:
                    sys.stderr.write(f"[proxy] failed to parse upstream response: {e}\n")
                    self.send_response(resp.status)
                    self.send_header("Content-Length", str(len(raw)))
                    self.end_headers()
                    self.wfile.write(raw)
                    self.wfile.flush()
                    conn.close()
                    return

            if (self.path == "/v1/chat/completions"
                    and resp.getheader("Transfer-Encoding", "").lower() != "chunked"):
                peek = resp.read()
                try:
                    rdata = json.loads(peek)
                    tc = rdata.get("choices", [{}])[0].get("message", {}).get("tool_calls", [])
                    fr = rdata.get("choices", [{}])[0].get("finish_reason", "?")
                    sys.stderr.write(f"[proxy] passthrough: finish_reason={fr} tool_calls={len(tc)}\n")
                except:
                    pass
                self.send_response(resp.status)
                for hdr, val in resp.getheaders():
                    hl = hdr.lower()
                    if hl not in ("connection", "keep-alive", "transfer-encoding"):
                        self.send_header(hdr, val)
                self.send_header("Content-Length", str(len(peek)))
                self.end_headers()
                self.wfile.write(peek)
                self.wfile.flush()
                conn.close()
                return

            self.send_response(resp.status)
            is_chunked = (resp.getheader("Transfer-Encoding", "").lower()
                          == "chunked")
            for hdr, val in resp.getheaders():
                hl = hdr.lower()
                if hl == "transfer-encoding" and is_chunked:
                    self.send_header("Transfer-Encoding", "chunked")
                elif hl not in ("connection", "keep-alive"):
                    self.send_header(hdr, val)
            self.end_headers()

            if is_chunked:
                while True:
                    chunk = resp.read(4096)
                    if not chunk:
                        break
                    self.wfile.write(b"%x\r\n%s\r\n" % (len(chunk), chunk))
                    self.wfile.flush()
                self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()
            else:
                data_out = resp.read()
                self.wfile.write(data_out)
                self.wfile.flush()
        except Exception as e:
            sys.stderr.write(f"[proxy] upstream error: {e}\n")
            self.send_error(502, str(e))
        finally:
            conn.close()

    do_GET = _proxy
    do_POST = _proxy
    do_PUT = _proxy
    do_DELETE = _proxy
    do_PATCH = _proxy

    def log_message(self, fmt, *args):
        msg = str(args[0]) if args else ""
        if "/health" not in msg:
            sys.stderr.write(f"[proxy] {args}\n")


class ThreadedHTTPServer(http.server.ThreadingHTTPServer):
    daemon_threads = True

if __name__ == "__main__":
    print(f"tool-choice-proxy listening on :{PORT}, upstream={UPSTREAM}", flush=True)
    server = ThreadedHTTPServer(("0.0.0.0", PORT), ProxyHandler)
    server.serve_forever()
