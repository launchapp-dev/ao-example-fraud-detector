#!/usr/bin/env bash
# freeze-accounts.sh
# Reads risk scores from data/scored/risk-scores.json.
# For critical-risk transactions (score >= 90), writes account freeze directives
# to data/actions/freezes.json and logs to data/audit/freeze-log.json.

set -euo pipefail

SCORES_FILE="data/scored/risk-scores.json"
FREEZES_FILE="data/actions/freezes.json"
AUDIT_LOG="data/audit/freeze-log.json"

echo "[freeze] Starting account freeze evaluation at $(date -u +%Y-%m-%dT%H:%M:%SZ)"

mkdir -p "data/actions" "data/audit"

if [ ! -f "$SCORES_FILE" ]; then
  echo "[freeze] No risk scores file found at $SCORES_FILE — nothing to freeze."
  echo '{"freeze_directives":[],"frozen_count":0,"evaluated_at":"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"}' > "$FREEZES_FILE"
  exit 0
fi

# Identify accounts to freeze (score >= 70 = high/critical risk)
if command -v jq &>/dev/null; then
  freeze_accounts=$(cat "$SCORES_FILE" | jq '[
    .transactions[]?
    | select(.composite_score >= 70)
    | {
        account_id: .account_id,
        transaction_id: .transaction_id,
        composite_score: .composite_score,
        risk_tier: .risk_tier,
        freeze_type: (if .composite_score >= 90 then "hard-freeze" else "soft-hold" end),
        freeze_reason: ("Risk score \(.composite_score)/100 — \(.risk_tier) risk tier"),
        frozen_at: now | todate,
        frozen_by: "fraud-detector-automated",
        review_required_by: (now + 86400 | todate)
      }
  ]' 2>/dev/null || echo '[]')

  frozen_count=$(echo "$freeze_accounts" | jq 'length' 2>/dev/null || echo 0)

  cat > "$FREEZES_FILE" <<ENDJSON
{
  "freeze_directives": $freeze_accounts,
  "frozen_count": $frozen_count,
  "evaluated_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
ENDJSON

  # Append to audit log (create or append)
  new_entry=$(cat <<ENTRY
{"event_type":"account_freeze","count":$frozen_count,"timestamp":"$(date -u +%Y-%m-%dT%H:%M:%SZ)","accounts":$freeze_accounts}
ENTRY
)

  if [ -f "$AUDIT_LOG" ]; then
    # Append new entry to existing log array
    cat "$AUDIT_LOG" | jq --argjson new "$new_entry" '. + [$new]' > "${AUDIT_LOG}.tmp" && mv "${AUDIT_LOG}.tmp" "$AUDIT_LOG"
  else
    echo "[$new_entry]" > "$AUDIT_LOG"
  fi

  echo "[freeze] Froze $frozen_count account(s). Directives written to $FREEZES_FILE."
else
  echo "[freeze] WARNING: jq not found. Writing placeholder freeze file."
  echo '{"freeze_directives":[],"frozen_count":0,"evaluated_at":"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'","warning":"jq required for automated freeze evaluation"}' > "$FREEZES_FILE"
fi

echo "[freeze] Account freeze phase complete."
