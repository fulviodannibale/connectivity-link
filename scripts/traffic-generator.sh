#!/bin/bash
# Stadium Wallet - Traffic Generator for Service Mesh visualization
# Generates continuous traffic across dev/test/prod environments
# View in Kiali: https://kiali-openshift-cluster-observability-operator.apps.<cluster-domain>

CLUSTER_DOMAIN="${CLUSTER_DOMAIN:-cluster-6tx4w.6tx4w.sandbox5380.opentlc.com}"

DEV="https://nfl-wallet-dev.apps.${CLUSTER_DOMAIN}"
TEST="https://nfl-wallet-test.apps.${CLUSTER_DOMAIN}"
PROD="https://nfl-wallet-prod.apps.${CLUSTER_DOMAIN}"
ESPN="https://nfl-wallet-test-espn.apps.${CLUSTER_DOMAIN}"

TEST_KEY="nfl-wallet-test-key"
PROD_KEY="nfl-wallet-prod-key"

DURATION="${1:-300}"
INTERVAL="${2:-0.5}"
CUSTOMER_IDS=(1 2 3 4 5 6 7)

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

hit() {
  local label="$1" url="$2" key="$3"
  local opts="-sk -o /dev/null -w %{http_code} --max-time 5"
  if [[ -n "$key" ]]; then
    opts="$opts -H X-API-Key:${key}"
  fi
  local code
  code=$(curl $opts "$url" 2>/dev/null)
  local color=$GREEN
  [[ "$code" != "200" ]] && color=$RED
  printf "${color}%-12s %-55s %s${NC}\n" "[$label]" "$url" "$code"
}

post_hit() {
  local label="$1" url="$2" key="$3" body="$4"
  local opts="-sk -o /dev/null -w %{http_code} --max-time 5 -X POST -H Content-Type:application/json"
  if [[ -n "$key" ]]; then
    opts="$opts -H X-API-Key:${key}"
  fi
  local code
  code=$(curl $opts -d "$body" "$url" 2>/dev/null)
  local color=$GREEN
  [[ "$code" != "200" ]] && color=$RED
  printf "${color}%-12s %-55s %s${NC}\n" "[$label]" "$url" "$code"
}

echo -e "${CYAN}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║       Stadium Wallet - Service Mesh Traffic Generator       ║${NC}"
echo -e "${CYAN}╠══════════════════════════════════════════════════════════════╣${NC}"
echo -e "${CYAN}║${NC} Duration: ${YELLOW}${DURATION}s${NC}  Interval: ${YELLOW}${INTERVAL}s${NC}                              ${CYAN}║${NC}"
echo -e "${CYAN}║${NC} DEV:  ${DEV}  ${CYAN}║${NC}"
echo -e "${CYAN}║${NC} TEST: ${TEST} ${CYAN}║${NC}"
echo -e "${CYAN}║${NC} PROD: ${PROD} ${CYAN}║${NC}"
echo -e "${CYAN}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""

START=$(date +%s)
COUNT=0

while true; do
  NOW=$(date +%s)
  ELAPSED=$((NOW - START))
  [[ $ELAPSED -ge $DURATION ]] && break

  CID=${CUSTOMER_IDS[$((RANDOM % ${#CUSTOMER_IDS[@]}))]}
  AMOUNT=$(( (RANDOM % 500) + 10 ))

  echo -e "\n${YELLOW}── Round $((COUNT+1)) (${ELAPSED}s / ${DURATION}s) ── Customer: $CID ──${NC}"

  # --- DEV (no API key required) ---
  hit "DEV" "${DEV}/api-customers/Customers"
  hit "DEV" "${DEV}/api-customers/Customers/${CID}"
  hit "DEV" "${DEV}/api-bills/Wallet/balance/${CID}"
  hit "DEV" "${DEV}/api-bills/Wallet/transactions/${CID}"
  hit "DEV" "${DEV}/api-raiders/Wallet/balance/${CID}"
  hit "DEV" "${DEV}/api-raiders/Wallet/transactions/${CID}"
  post_hit "DEV" "${DEV}/api-bills/Wallet/load/${CID}" "" "{\"amount\":${AMOUNT}.00}"

  # --- TEST (API key required via gateway) ---
  hit "TEST" "${TEST}/api-customers/Customers" "$TEST_KEY"
  hit "TEST" "${TEST}/api-customers/Customers/${CID}" "$TEST_KEY"
  hit "TEST" "${TEST}/api-bills/Wallet/balance/${CID}" "$TEST_KEY"
  hit "TEST" "${TEST}/api-raiders/Wallet/balance/${CID}" "$TEST_KEY"
  post_hit "TEST" "${TEST}/api-raiders/Wallet/load/${CID}" "$TEST_KEY" "{\"amount\":${AMOUNT}.00}"

  # --- TEST ESPN (scoreboard) ---
  hit "ESPN" "${ESPN}/public/nfl"

  # --- PROD (API key required) ---
  hit "PROD" "${PROD}/api-customers/Customers" "$PROD_KEY"
  hit "PROD" "${PROD}/api-customers/Customers/${CID}" "$PROD_KEY"
  hit "PROD" "${PROD}/api-bills/Wallet/balance/${CID}" "$PROD_KEY"
  hit "PROD" "${PROD}/api-bills/Wallet/transactions/${CID}" "$PROD_KEY"
  hit "PROD" "${PROD}/api-raiders/Wallet/balance/${CID}" "$PROD_KEY"
  post_hit "PROD" "${PROD}/api-bills/Wallet/pay/${CID}" "$PROD_KEY" "{\"amount\":$((AMOUNT / 2)).00}"

  # --- Webapp frontend (generates gateway → webapp traffic) ---
  hit "DEV-WEB" "${DEV}/" ""
  hit "TEST-WEB" "${TEST}/" "$TEST_KEY"
  hit "PROD-WEB" "${PROD}/" "$PROD_KEY"

  COUNT=$((COUNT + 1))
  sleep "$INTERVAL"
done

echo -e "\n${CYAN}══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}Done! ${COUNT} rounds completed in ${DURATION}s${NC}"
echo -e "${CYAN}Open Kiali to see the traffic graph:${NC}"
echo -e "${YELLOW}  https://kiali-openshift-cluster-observability-operator.apps.${CLUSTER_DOMAIN}${NC}"
echo -e "${CYAN}══════════════════════════════════════════════════════════════${NC}"
