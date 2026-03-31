#!/usr/bin/env bash
# ingest-transactions.sh
# Reads raw transaction batches from data/transactions/incoming/,
# normalizes format, writes to data/transactions/normalized/batch.json.

set -euo pipefail

INCOMING_DIR="data/transactions/incoming"
NORMALIZED_DIR="data/transactions/normalized"
OUTPUT_FILE="$NORMALIZED_DIR/batch.json"

echo "[ingest] Starting transaction ingestion at $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# Ensure output directory exists
mkdir -p "$NORMALIZED_DIR"
mkdir -p "data/flagged" "data/scored" "data/investigations" \
         "data/adjudications" "data/resolutions" "data/actions" \
         "data/audit" "output/sars" "output/reports"

# Check for incoming files
if [ -z "$(ls -A "$INCOMING_DIR" 2>/dev/null)" ]; then
  echo "[ingest] No incoming transaction files found. Writing empty batch."
  echo '{"batch_id":"'$(date +%Y%m%d-%H%M%S)'","ingested_at":"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'","transaction_count":0,"transactions":[]}' > "$OUTPUT_FILE"
  echo "[ingest] Done — empty batch written."
  exit 0
fi

# Count incoming files
file_count=$(ls "$INCOMING_DIR"/*.json 2>/dev/null | wc -l)
echo "[ingest] Found $file_count transaction file(s) to process"

# Merge and normalize all incoming JSON files into a single batch
batch_id="BATCH-$(date +%Y%m%d-%H%M%S)"
ingested_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)

# Build normalized batch using jq (merge all files)
echo "[ingest] Normalizing transactions..."

# If jq is available, use it for proper JSON merging
if command -v jq &>/dev/null; then
  merged_transactions=$(cat "$INCOMING_DIR"/*.json | jq -s '
    [.[].transactions[]? | {
      transaction_id: (.transaction_id // .id // ("TXN-" + (now | tostring))),
      account_id: (.account_id // .acct_id // "UNKNOWN"),
      amount_usd: (.amount_usd // .amount // 0),
      timestamp: (.timestamp // .created_at // now),
      merchant_name: (.merchant_name // .merchant // "Unknown Merchant"),
      merchant_category: (.merchant_category // .mcc_description // "unknown"),
      merchant_category_code: (.merchant_category_code // .mcc // "0000"),
      currency: (.currency // "USD"),
      country: (.country // "US"),
      city: (.city // null),
      lat: (.lat // null),
      lon: (.lon // null),
      device_id: (.device_id // null),
      ip_address: (.ip_address // null),
      channel: (.channel // "online"),
      raw_source: input_filename
    }]
  ' 2>/dev/null || echo '[]')

  transaction_count=$(echo "$merged_transactions" | jq 'length' 2>/dev/null || echo 0)

  cat > "$OUTPUT_FILE" <<ENDJSON
{
  "batch_id": "$batch_id",
  "ingested_at": "$ingested_at",
  "transaction_count": $transaction_count,
  "source_files": $file_count,
  "transactions": $merged_transactions
}
ENDJSON
else
  # Fallback: simple concatenation without jq
  echo "[ingest] WARNING: jq not found, using fallback concatenation"
  echo '{"batch_id":"'$batch_id'","ingested_at":"'$ingested_at'","transaction_count":0,"source_files":'$file_count',"transactions":[]}' > "$OUTPUT_FILE"
fi

echo "[ingest] Normalized $transaction_count transactions to $OUTPUT_FILE"
echo "[ingest] Archiving processed files..."

# Move processed files to archive
mkdir -p "$INCOMING_DIR/processed/$(date +%Y%m%d)"
mv "$INCOMING_DIR"/*.json "$INCOMING_DIR/processed/$(date +%Y%m%d)/" 2>/dev/null || true

echo "[ingest] Ingestion complete. Batch ID: $batch_id"
