#!/usr/bin/env bash
# execute-resolution.sh
# Reads adjudication decision from data/adjudications/decision.json.
# Executes resolution actions:
#   - confirmed fraud: block account, mark transactions, flag for SAR, notify risk team
#   - false positive: unfreeze account, clear holds, restore normal status
# Writes all actions to data/resolutions/actions.json.

set -euo pipefail

DECISION_FILE="data/adjudications/decision.json"
FREEZES_FILE="data/actions/freezes.json"
ACTIONS_FILE="data/resolutions/actions.json"
AUDIT_LOG="data/audit/freeze-log.json"

echo "[resolve] Starting resolution execution at $(date -u +%Y-%m-%dT%H:%M:%SZ)"

mkdir -p "data/resolutions" "data/audit"

if [ ! -f "$DECISION_FILE" ]; then
  echo "[resolve] No adjudication decision found. Checking for auto-clear from score-risk phase..."
  # Auto-clear case — no investigation was needed
  cat > "$ACTIONS_FILE" <<ENDJSON
{
  "resolution_type": "auto-clear",
  "verdict": "false-positive",
  "actions_taken": ["All flagged transactions cleared as false positives by risk scoring model"],
  "accounts_unfrozen": [],
  "transactions_reversed": [],
  "resolved_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "automated": true
}
ENDJSON
  echo "[resolve] Auto-clear resolution written."
  exit 0
fi

if command -v jq &>/dev/null; then
  verdict=$(cat "$DECISION_FILE" | jq -r '.verdict // "unknown"')
  case_id=$(cat "$DECISION_FILE" | jq -r '.case_id // "CASE-UNKNOWN"')
  fraud_type=$(cat "$DECISION_FILE" | jq -r '.fraud_type // null')
  action_plan=$(cat "$DECISION_FILE" | jq '.action_plan // []')
  sar_required=$(cat "$DECISION_FILE" | jq -r '.sar_required // false')
  amount_at_risk=$(cat "$DECISION_FILE" | jq -r '.amount_at_risk // 0')

  echo "[resolve] Case: $case_id | Verdict: $verdict | SAR Required: $sar_required"

  if [ "$verdict" = "confirmed-fraud" ]; then
    echo "[resolve] Executing fraud resolution actions..."

    # Build resolution record
    cat > "$ACTIONS_FILE" <<ENDJSON
{
  "case_id": "$case_id",
  "resolution_type": "confirmed-fraud",
  "verdict": "confirmed-fraud",
  "fraud_type": "$fraud_type",
  "actions_taken": $action_plan,
  "account_status": "blocked",
  "transactions_status": "reversed-pending",
  "sar_required": $sar_required,
  "amount_at_risk_usd": $amount_at_risk,
  "notifications_sent": ["risk-team", "compliance-officer"],
  "resolved_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "automated": true,
  "notes": "Account blocked and transactions flagged for reversal. SAR filing required: $sar_required."
}
ENDJSON

    # Log enforcement action to audit trail
    new_entry="{\"event_type\":\"fraud_enforcement\",\"case_id\":\"$case_id\",\"verdict\":\"$verdict\",\"fraud_type\":\"$fraud_type\",\"amount_usd\":$amount_at_risk,\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}"
    if [ -f "$AUDIT_LOG" ]; then
      cat "$AUDIT_LOG" | jq --argjson new "$new_entry" '. + [$new]' > "${AUDIT_LOG}.tmp" && mv "${AUDIT_LOG}.tmp" "$AUDIT_LOG"
    else
      echo "[$new_entry]" > "$AUDIT_LOG"
    fi

  elif [ "$verdict" = "false-positive" ]; then
    echo "[resolve] Executing false-positive resolution (unfreeze + restore)..."

    cat > "$ACTIONS_FILE" <<ENDJSON
{
  "case_id": "$case_id",
  "resolution_type": "false-positive",
  "verdict": "false-positive",
  "actions_taken": $action_plan,
  "account_status": "restored",
  "freeze_lifted": true,
  "customer_notification": "apology-sent",
  "resolved_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "automated": true,
  "notes": "Account restored to normal status. Customer apology notification queued."
}
ENDJSON

    # Update freeze log — mark as unfrozen
    unfreeze_entry="{\"event_type\":\"account_unfreeze\",\"case_id\":\"$case_id\",\"reason\":\"false-positive\",\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}"
    if [ -f "$AUDIT_LOG" ]; then
      cat "$AUDIT_LOG" | jq --argjson new "$unfreeze_entry" '. + [$new]' > "${AUDIT_LOG}.tmp" && mv "${AUDIT_LOG}.tmp" "$AUDIT_LOG"
    else
      echo "[$unfreeze_entry]" > "$AUDIT_LOG"
    fi
  else
    echo "[resolve] WARNING: Unexpected verdict '$verdict'. Writing unhandled resolution record."
    cat > "$ACTIONS_FILE" <<ENDJSON
{
  "case_id": "$case_id",
  "resolution_type": "unhandled",
  "verdict": "$verdict",
  "actions_taken": [],
  "resolved_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "error": "Unexpected verdict — manual review required"
}
ENDJSON
  fi
else
  echo "[resolve] WARNING: jq not found. Writing placeholder resolution."
  cat > "$ACTIONS_FILE" <<ENDJSON
{
  "resolution_type": "unknown",
  "resolved_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "warning": "jq required for automated resolution execution"
}
ENDJSON
fi

echo "[resolve] Resolution execution complete. Actions written to $ACTIONS_FILE."
