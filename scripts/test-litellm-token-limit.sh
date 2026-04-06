#!/bin/bash
# Test script for TokenRateLimitPolicy on LiteLLM gateway.
# Sends chat completion requests and monitors token usage and rate limit responses.
# Reference: https://developers.redhat.com/articles/2026/02/18/manage-ai-resource-use-tokenratelimitpolicy

LITELLM_URL="https://litellm.apps.cluster-6tx4w.6tx4w.sandbox5380.opentlc.com"
API_KEY="sk-openshift-mcp-1234"
MODEL="llama-scout-17b"

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

TOTAL_TOKENS=0
REQUEST_COUNT=0
RATE_LIMITED=0

echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN}  LiteLLM TokenRateLimitPolicy Test${NC}"
echo -e "${CYAN}========================================${NC}"
echo -e "Endpoint: ${LITELLM_URL}"
echo -e "Model:    ${MODEL}"
echo -e "Limit:    100,000 tokens / 1h"
echo ""

send_request() {
  local prompt="$1"
  local max_tokens="${2:-100}"

  REQUEST_COUNT=$((REQUEST_COUNT + 1))
  echo -e "${YELLOW}[Request #${REQUEST_COUNT}]${NC} Prompt: \"${prompt}\" (max_tokens: ${max_tokens})"

  RESPONSE=$(curl -sk -w "\n%{http_code}" -X POST "${LITELLM_URL}/v1/chat/completions" \
    -H "Authorization: Bearer ${API_KEY}" \
    -H "Content-Type: application/json" \
    -d "{
      \"model\": \"${MODEL}\",
      \"messages\": [{\"role\": \"user\", \"content\": \"${prompt}\"}],
      \"max_tokens\": ${max_tokens}
    }" 2>&1)

  HTTP_CODE=$(echo "$RESPONSE" | tail -1)
  BODY=$(echo "$RESPONSE" | sed '$d')

  if [ "$HTTP_CODE" = "429" ]; then
    RATE_LIMITED=$((RATE_LIMITED + 1))
    echo -e "  ${RED}HTTP 429 - Token rate limit exceeded!${NC}"
    echo -e "  ${RED}Response: ${BODY}${NC}"
    return 1
  elif [ "$HTTP_CODE" = "200" ]; then
    PROMPT_TOKENS=$(echo "$BODY" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('usage',{}).get('prompt_tokens',0))" 2>/dev/null || echo "0")
    COMPLETION_TOKENS=$(echo "$BODY" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('usage',{}).get('completion_tokens',0))" 2>/dev/null || echo "0")
    REQ_TOTAL=$(echo "$BODY" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('usage',{}).get('total_tokens',0))" 2>/dev/null || echo "0")
    CONTENT=$(echo "$BODY" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['choices'][0]['message']['content'][:80])" 2>/dev/null || echo "")

    TOTAL_TOKENS=$((TOTAL_TOKENS + REQ_TOTAL))

    echo -e "  ${GREEN}HTTP 200 OK${NC}"
    echo -e "  Tokens: prompt=${PROMPT_TOKENS} completion=${COMPLETION_TOKENS} total=${REQ_TOTAL}"
    echo -e "  ${CYAN}Accumulated: ${TOTAL_TOKENS} / 100,000 tokens${NC}"
    echo -e "  Response: \"${CONTENT}...\""
    return 0
  else
    echo -e "  ${RED}HTTP ${HTTP_CODE} - Unexpected response${NC}"
    echo -e "  ${RED}${BODY}${NC}"
    return 2
  fi
}

echo -e "${CYAN}--- Test 1: Single request ---${NC}"
send_request "What is OpenShift?" 50
echo ""

echo -e "${CYAN}--- Test 2: Larger response ---${NC}"
send_request "Explain Kubernetes networking in detail" 200
echo ""

echo -e "${CYAN}--- Test 3: Burst of 5 requests ---${NC}"
for i in $(seq 1 5); do
  send_request "Give me fact number ${i} about cloud computing" 30
  sleep 1
done
echo ""

echo -e "${CYAN}--- Test 4: Large token request ---${NC}"
send_request "Write a comprehensive guide about container security best practices, covering image scanning, runtime protection, network policies, RBAC, and supply chain security" 500
echo ""

echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN}  Test Summary${NC}"
echo -e "${CYAN}========================================${NC}"
echo -e "Total requests:      ${REQUEST_COUNT}"
echo -e "Successful:          $((REQUEST_COUNT - RATE_LIMITED))"
echo -e "Rate limited (429):  ${RATE_LIMITED}"
echo -e "Total tokens used:   ${TOTAL_TOKENS} / 100,000"
echo -e "Remaining budget:    $((100000 - TOTAL_TOKENS)) tokens"
echo -e "${CYAN}========================================${NC}"
