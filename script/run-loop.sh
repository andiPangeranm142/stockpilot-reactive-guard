#!/usr/bin/env bash
# Full-loop runner for StockPilot Reactive Guard.
# Usage: run-loop.sh <loopN> <holding> <nav8> <asOfEpoch> <expectedPaused true|false> "<label>"
#   holding: e.g. NVDAc ; nav8: NAV in USD with 8 decimals (e.g. 18542000000 = $185.42)
#   asOfEpoch: unix timestamp of the NAV ; expectedPaused: the executor state the loop must end in
# Publishes the NAV, waits for the reactive evaluation on Lasna, waits for the
# callback on Base Sepolia, verifies the end state, and records loops/loop<N>.json.
# SAFETY: refuses to run if loops/loop<N>.json already exists. Never prints the key.
set -euo pipefail
cd ~/workspace/stockpilot-reactive-guard
export PATH="$HOME/.foundry/bin:$PATH"

LOOP="$1"; HOLDING="$2"; NAV="$3"; ASOF="$4"; EXPECTED_PAUSED="$5"; LABEL="$6"

mkdir -p loops
OUT="loops/loop-${LOOP}.json"
if [ -f "$OUT" ]; then
  echo "GUARD: $OUT already exists — refusing to run again."
  exit 1
fi

set -a; source ~/workspace/reactive/.env >/dev/null 2>&1; set +a
REGISTRY=0x2ec8C5a4D79563De0cf91CfB49aA75b0C190Fb0D
GUARD=0x946eFF6cf1d95C5114A61De599D973f2D352e97c
EXECUTOR=0x6C36056F381D9f6Cc4F5bD28B30C9d8b715e6eE0
BASE_RPC="$BASE_SEPOLIA_RPC"
LASNA_RPC="$LASNA_RPC"
NAV_TOPIC0=0x2db89678822f8868acac8fb2cbc12d658020108e6c1a3d0d7862bb582cca09a5
EVAL_TOPIC0=$(cast keccak "NavEvaluated(bytes32,bool,uint256,uint256,uint256)")
ELIG_TOPIC0=$(cast keccak "EligibilityUpdated(bytes32,bool,uint256,uint256)")

HOLDING_B32=$(cast format-bytes32-string "$HOLDING")

jget() { python3 -c "
import json,sys
d=json.load(open(sys.argv[1]))
d=d.get('data',d) if isinstance(d,dict) else d
v=d.get(sys.argv[2],'')
if sys.argv[2] in ('blockNumber','blockTimestamp','status') and isinstance(v,str) and v.startswith('0x'):
    print(int(v,16))
else:
    print(v)
" "$1" "$2"; }

ev_before=$(cast call "$GUARD" "eventsHandled()" --rpc-url "$LASNA_RPC" | xargs cast --to-dec)
cb_before=$(cast call "$GUARD" "callbacksRequested()" --rpc-url "$LASNA_RPC" | xargs cast --to-dec)
lasna_start=$(cast block-number --rpc-url "$LASNA_RPC")
base_start=$(cast block-number --rpc-url "$BASE_RPC")
echo "loop $LOOP ($LABEL): $HOLDING nav=$NAV asOf=$ASOF expectPaused=$EXPECTED_PAUSED"
echo "  baselines: eventsHandled=$ev_before callbacksRequested=$cb_before lasna_start=$lasna_start base_start=$base_start"

echo "publishing NAV..."
cast send "$REGISTRY" "publishNav(bytes32,uint256,uint256)" "$HOLDING_B32" "$NAV" "$ASOF" \
  --private-key "$PRIVATE_KEY" --rpc-url "$BASE_RPC" --json > /tmp/pub.json 2>/tmp/pub.err || { echo "PUBLISH FAILED"; cat /tmp/pub.err; exit 3; }
pub_tx=$(jget /tmp/pub.json transactionHash)
if [ -z "$pub_tx" ]; then echo "PUBLISH FAILED: no tx hash"; cat /tmp/pub.json; exit 3; fi
echo "  publish tx: $pub_tx"
sleep 5
cast receipt "$pub_tx" --rpc-url "$BASE_RPC" --json > /tmp/pub_rcpt.json
pub_block=$(jget /tmp/pub_rcpt.json blockNumber)
pub_ts=$(jget /tmp/pub_rcpt.json blockTimestamp)
pub_status=$(jget /tmp/pub_rcpt.json status)
echo "  publish block: $pub_block ts: $pub_ts status: $pub_status"
if [ "$pub_status" != "1" ]; then echo "PUBLISH TX FAILED (status $pub_status)"; exit 3; fi

echo "waiting for react on Lasna (eventsHandled > $ev_before)..."
react_done=0
for i in $(seq 1 360); do
  n=$(cast call "$GUARD" "eventsHandled()" --rpc-url "$LASNA_RPC" 2>/dev/null | xargs cast --to-dec 2>/dev/null || echo 0)
  if [ "$n" != "0" ] && [ "$n" -gt "$ev_before" ]; then echo "  react done (eventsHandled=$n) after ~$((i * 15))s"; react_done=1; break; fi
  sleep 15
done
if [ "$react_done" = "0" ]; then echo "TIMEOUT waiting for react (60+ min?) — publish tx $pub_tx recorded, rerun the wait manually"; exit 4; fi

echo "finding reactive tx on Lasna..."
react_tx=""; react_block=""; react_ts=""
for i in $(seq 1 40); do
  cast logs --from-block "$lasna_start" --to-block latest --address "$GUARD" --rpc-url "$LASNA_RPC" --json > /tmp/lasna_logs.json 2>/dev/null || true
  read -r react_tx react_block react_ts <<< $(python3 -c "
import json
try:
    logs = json.load(open('/tmp/lasna_logs.json'))
except Exception:
    logs = []
target = '$EVAL_TOPIC0'.lower()
holding_topic = '$HOLDING_B32'.lower()
found = None
for l in logs:
    topics = [t.lower() for t in l.get('topics', [])]
    if topics and topics[0] == target and len(topics) > 1 and topics[1] == holding_topic:
        found = l
if found:
    print(found.get('transactionHash',''), int(found.get('blockNumber','0x0'),16), '')
else:
    print('', '', '')
") || true
  if [ -n "$react_tx" ]; then break; fi
  sleep 15
done
if [ -z "$react_tx" ]; then echo "TIMEOUT finding reactive tx logs"; exit 5; fi
cast receipt "$react_tx" --rpc-url "$LASNA_RPC" --json > /tmp/react_rcpt.json
react_ts=$(jget /tmp/react_rcpt.json blockTimestamp)
react_status=$(jget /tmp/react_rcpt.json status)
echo "  reactive tx: $react_tx block: $react_block ts: $react_ts status: $react_status"

echo "waiting for callback on Base Sepolia (EligibilityUpdated for $HOLDING)..."
cb_tx=""; cb_block=""; cb_ts=""; cb_from=""
for i in $(seq 1 360); do
  latest=$(cast block-number --rpc-url "$BASE_RPC" 2>/dev/null || echo 0)
  from=$(( latest > 190 ? latest - 190 : base_start ))
  cast logs --from-block "$from" --to-block latest --address "$EXECUTOR" --rpc-url "$BASE_RPC" --json > /tmp/base_logs.json 2>/dev/null || true
  read -r cb_tx cb_block <<< $(python3 -c "
import json
try:
    logs = json.load(open('/tmp/base_logs.json'))
except Exception:
    logs = []
target = '$ELIG_TOPIC0'.lower()
holding_topic = '$HOLDING_B32'.lower()
found = None
for l in logs:
    topics = [t.lower() for t in l.get('topics', [])]
    if topics and topics[0] == target and len(topics) > 1 and topics[1] == holding_topic:
        found = l
if found:
    print(found.get('transactionHash',''), int(found.get('blockNumber','0x0'),16))
else:
    print('', '')
") || true
  if [ -n "$cb_tx" ]; then break; fi
  sleep 15
done
if [ -z "$cb_tx" ]; then echo "TIMEOUT waiting for callback (60+ min?) — react tx $react_tx recorded, rerun the wait manually"; exit 6; fi
cast receipt "$cb_tx" --rpc-url "$BASE_RPC" --json > /tmp/cb_rcpt.json
cb_ts=$(jget /tmp/cb_rcpt.json blockTimestamp)
cb_status=$(jget /tmp/cb_rcpt.json status)
cb_from=$(jget /tmp/cb_rcpt.json from)
echo "  callback tx: $cb_tx block: $cb_block ts: $cb_ts status: $cb_status from: $cb_from"

echo "verifying end state..."
paused_now=$(cast call "$EXECUTOR" "paused(bytes32)" "$HOLDING_B32" --rpc-url "$BASE_RPC")
can_inc=$(cast call "$EXECUTOR" "canIncrease(bytes32)" "$HOLDING_B32" --rpc-url "$BASE_RPC")
last_nav_at=$(cast call "$EXECUTOR" "lastNavAt(bytes32)" "$HOLDING_B32" --rpc-url "$BASE_RPC" | xargs cast --to-dec)
ev_after=$(cast call "$GUARD" "eventsHandled()" --rpc-url "$LASNA_RPC" | xargs cast --to-dec)
cb_after=$(cast call "$GUARD" "callbacksRequested()" --rpc-url "$LASNA_RPC" | xargs cast --to-dec)
stale_after=$(cast call "$GUARD" "staleEvents()" --rpc-url "$LASNA_RPC" | xargs cast --to-dec)
guard_lreact=$(cast balance "$GUARD" --rpc-url "$LASNA_RPC")
echo "  paused=$paused_now canIncrease=$can_inc lastNavAt=$last_nav_at events=$ev_after callbacks=$cb_after staleEvents=$stale_after"
if [ "$EXPECTED_PAUSED" = "true" ] && [ "$paused_now" != "true" ]; then echo "STATE MISMATCH: expected paused=true, got $paused_now"; exit 7; fi
if [ "$EXPECTED_PAUSED" = "false" ] && [ "$paused_now" != "false" ]; then echo "STATE MISMATCH: expected paused=false, got $paused_now"; exit 7; fi

latency=$(( cb_ts - pub_ts ))
react_latency=$(( react_ts - pub_ts ))
python3 - "$OUT" <<EOF
import json, sys
rec = {
  "project": "StockPilot Reactive Guard",
  "loop": $LOOP,
  "label": "$LABEL",
  "holding": "$HOLDING",
  "nav8": $NAV,
  "navUsd": $NAV / 100000000,
  "asOf": $ASOF,
  "expectedPaused": "$EXPECTED_PAUSED" == "true",
  "publishTx": "$pub_tx",
  "publishBlock": $pub_block,
  "publishTimestamp": $pub_ts,
  "reactiveTx": "$react_tx",
  "reactiveBlock": $react_block,
  "reactiveTimestamp": $react_ts,
  "reactiveLatencySeconds": $react_latency,
  "callbackTx": "$cb_tx",
  "callbackBlock": $cb_block,
  "callbackTimestamp": $cb_ts,
  "callbackFrom": "$cb_from",
  "callbackStatus": $cb_status,
  "endToEndSeconds": $latency,
  "endState": {
    "paused": "$paused_now" == "true",
    "canIncrease": "$can_inc" == "true",
    "executorLastNavAt": $last_nav_at
  },
  "guardCounters": {
    "eventsHandledBefore": $ev_before,
    "eventsHandledAfter": $ev_after,
    "callbacksRequestedBefore": $cb_before,
    "callbacksRequestedAfter": $cb_after,
    "staleEventsAfter": $stale_after
  },
  "guardLreactWeiAfter": "$guard_lreact",
  "contracts": {
    "registry": "$REGISTRY",
    "guard": "$GUARD",
    "executor": "$EXECUTOR"
  }
}
json.dump(rec, open(sys.argv[1], "w"), indent=2)
print("recorded:", sys.argv[1])
EOF
echo "LOOP $LOOP DONE: end-to-end ${latency}s (react ${react_latency}s), paused=$paused_now"
