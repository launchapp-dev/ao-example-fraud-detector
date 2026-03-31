# Fraud Detector — Agent Context

## What This Project Does

This is a real-time fraud detection and response pipeline. It monitors transaction streams,
scores anomalies using a multi-factor risk model, investigates flagged transactions,
makes binding fraud/false-positive determinations, resolves cases (freeze/refund/block),
files FinCEN Suspicious Activity Reports (SARs), and updates detection rules based on findings.

## Data Flow

```
data/transactions/incoming/     → raw transaction batches (drop files here)
data/transactions/normalized/   → post-ingest, standardized format
data/flagged/anomalies.json     → transactions flagged by monitor agent
data/scored/risk-scores.json    → risk scores (0-100) with breakdowns
data/investigations/report.json → deep investigation findings
data/adjudications/decision.json → final fraud/false-positive adjudication
data/resolutions/summary.json   → case resolution summaries
data/actions/freezes.json       → account freeze directives
output/sars/                    → FinCEN SAR filings
output/reports/                 → compliance reports
data/audit/                     → immutable audit trail
```

## Configuration Files

- `config/detection-rules.json` — velocity thresholds, geo rules, merchant risk tiers
- `config/known-patterns.json` — documented fraud scheme signatures (updated by update-rules phase)
- `config/risk-weights.json` — scoring model weights for 6 risk factors
- `config/sar-template.json` — FinCEN SAR required fields and format

## Agent Responsibilities

- **transaction-monitor** (haiku): First-pass detection. Flag anomalies, do NOT make fraud judgments.
- **anomaly-scorer** (sonnet): Score 0-100 with full breakdown. Decide: critical/elevated/clear.
- **fraud-investigator** (sonnet): Build evidence chain. Assign confidence. Recommend verdict.
- **case-resolver** (opus): Binding adjudication. Regulatory and legal accountability.
- **compliance-reporter** (sonnet): Regulatory filings, audit trail, continuous improvement.

## Key Rules for Agents

1. **Never delete or overwrite audit logs** — `data/audit/` is append-only.
2. **False positive rate matters** — a blocked legitimate customer is a serious business harm.
3. **SAR threshold is $5,000** — any confirmed fraud involving >= $5,000 requires a SAR.
4. **Evidence standards**: confirmed-fraud requires confidence >= 75. Below that, issue rework or likely-fraud.
5. **ATO vs friendly fraud distinction** is critical — customer is victim in ATO, customer is perpetrator in friendly fraud.
6. **FinCEN SAR narratives** must be factual, 300-1000 words, no speculation.

## Running the Pipeline

```bash
# Full investigation
ao workflow run full-investigation

# Monitoring only (also runs every 15 min via schedule)
ao workflow run batch-monitoring

# File SAR for externally investigated case
ao workflow run sar-filing

# Queue for async execution
ao queue enqueue \
  --title "fraud-batch-2026-03-30" \
  --description "High-risk overnight batch" \
  --workflow-ref full-investigation
```

## Fraud Pattern Library

Detection rules are in `config/known-patterns.json`. Each pattern has:
- `pattern_id` — unique identifier
- `description` — human-readable description
- `indicators` — array of signals that suggest this pattern
- `confidence_threshold` — minimum confidence to flag
- `fraud_type` — ato | friendly-fraud | third-party-fraud | synthetic-identity

When the `update-rules` phase runs, it may add new patterns based on confirmed fraud cases.
Changes are logged to `data/audit/rule-updates.json` with case references.
