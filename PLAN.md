# Fraud Detection & Response Pipeline — Plan

## Overview

Real-time fraud detection pipeline that monitors transaction streams, scores anomalies with ML-style heuristics, investigates flagged transactions, determines fraud vs false positive, resolves cases (refund/block/escalate), generates regulatory Suspicious Activity Reports (SARs), and updates detection rules.

- **Agents:** 5 (transaction-monitor, anomaly-scorer, fraud-investigator, case-resolver, compliance-reporter)
- **Phases:** 11
- **Models:** claude-haiku-4-5 (fast ingestion/scoring), claude-sonnet-4-6 (investigation/resolution), claude-opus-4-6 (final adjudication)
- **Workflows:** 3 (full-investigation, batch-monitoring, sar-filing)
- **MCP Servers:** filesystem, sequential-thinking

---

## Agents

| Agent | Model | Role |
|---|---|---|
| **transaction-monitor** | claude-haiku-4-5 | Ingests transaction streams, applies velocity checks and basic pattern matching, flags anomalies |
| **anomaly-scorer** | claude-sonnet-4-6 | Scores flagged transactions using multi-factor risk model (amount, geography, frequency, merchant category, device fingerprint) |
| **fraud-investigator** | claude-sonnet-4-6 | Deep investigation — correlates flagged transactions with account history, known fraud patterns, peer behavior, device/IP analysis |
| **case-resolver** | claude-opus-4-6 | Final adjudication — reviews investigation report, determines fraud vs false positive, decides action (refund/block/escalate to law enforcement) |
| **compliance-reporter** | claude-sonnet-4-6 | Generates regulatory SARs (FinCEN format), updates rule engine with newly discovered fraud patterns |

---

## Phase Pipeline

### Phase 1: `ingest-transactions` (command)
- **Script:** `scripts/ingest-transactions.sh`
- **Action:** Reads raw transaction batch from `data/transactions/incoming/`, normalizes format, writes to `data/transactions/normalized/batch.json`
- **Timeout:** 60s

### Phase 2: `scan-anomalies` (agent: transaction-monitor)
- **Action:** Scans normalized transactions against detection rules in `config/detection-rules.json`. Applies velocity checks (frequency, amount spikes), geographic anomaly detection (impossible travel), and merchant category risk scoring.
- **Output:** Writes flagged transactions to `data/flagged/anomalies.json` with initial risk tags
- **Capabilities:** mutates_state, writes_files

### Phase 3: `score-risk` (agent: anomaly-scorer)
- **Action:** For each flagged transaction, compute a composite risk score (0-100) using:
  - Transaction amount vs account baseline (weight: 25%)
  - Geographic risk (sanctioned regions, impossible travel) (weight: 20%)
  - Transaction velocity (frequency deviation) (weight: 20%)
  - Merchant category risk (weight: 15%)
  - Device/IP anomaly (new device, VPN, TOR) (weight: 10%)
  - Account age and history (weight: 10%)
- **Output:** Writes scored transactions to `data/scored/risk-scores.json`
- **Decision Contract:**
  - Required fields: `verdict`, `reasoning`, `high_risk_count`, `medium_risk_count`, `low_risk_count`
  - Verdicts:
    - `critical` — 1+ transactions scored 90+, immediate investigation required
    - `elevated` — transactions scored 60-89, standard investigation
    - `clear` — all transactions scored below 60, auto-resolve as false positives
- **Routing:**
  - `critical` / `elevated` → proceed to `freeze-accounts`
  - `clear` → skip to `generate-resolution`

### Phase 4: `freeze-accounts` (command)
- **Script:** `scripts/freeze-accounts.sh`
- **Action:** For critical-risk transactions, writes account freeze directives to `data/actions/freezes.json`. Logs freeze events to `data/audit/freeze-log.json`.
- **Timeout:** 30s

### Phase 5: `investigate-transactions` (agent: fraud-investigator)
- **Action:** Deep investigation of scored transactions:
  1. Pull full account history from `data/accounts/`
  2. Cross-reference with known fraud patterns in `config/known-patterns.json`
  3. Analyze transaction chain (preceding/following transactions)
  4. Check peer group behavior (similar merchants, similar amounts)
  5. Evaluate device/IP evidence from `data/device-intel/`
  6. Document evidence chain with confidence levels
- **Output:** Writes investigation reports to `data/investigations/report.json`
- **Decision Contract:**
  - Required fields: `verdict`, `reasoning`, `evidence_summary`, `confidence_score`
  - Verdicts:
    - `confirmed-fraud` — strong evidence of fraudulent activity
    - `likely-fraud` — probable fraud but insufficient for definitive confirmation
    - `false-positive` — legitimate transaction, explain why it triggered
    - `needs-escalation` — complex case requiring senior review or external data
- **Routing:**
  - `confirmed-fraud` / `likely-fraud` → proceed to `adjudicate-case`
  - `false-positive` → skip to `generate-resolution`
  - `needs-escalation` → rework to `investigate-transactions` (gather more evidence, max 2 attempts)

### Phase 6: `adjudicate-case` (agent: case-resolver)
- **Action:** Senior review of investigation findings. Considers:
  - Strength of evidence chain
  - Financial impact (amount at risk)
  - Account holder history (first-time vs repeat offender)
  - Regulatory obligations (mandatory SAR thresholds)
  - False positive cost (customer relationship impact)
  - Legal exposure
- **Output:** Writes adjudication to `data/adjudications/decision.json`
- **Decision Contract:**
  - Required fields: `verdict`, `reasoning`, `action_plan`, `sar_required`, `amount_at_risk`
  - Verdicts:
    - `confirmed-fraud` — proceed with enforcement actions
    - `false-positive` — unfreeze, restore account, document
    - `rework` — investigation insufficient, need more evidence
- **Routing:**
  - `confirmed-fraud` → proceed to `execute-resolution`
  - `false-positive` → proceed to `execute-resolution` (different resolution path)
  - `rework` → back to `investigate-transactions` (max 3 attempts)

### Phase 7: `execute-resolution` (command)
- **Script:** `scripts/execute-resolution.sh`
- **Action:** Based on adjudication:
  - For confirmed fraud: block account, reverse transactions, flag for SAR, notify risk team
  - For false positive: unfreeze account, send apology notification, log false-positive pattern
- **Output:** Writes resolution actions to `data/resolutions/actions.json`
- **Timeout:** 60s

### Phase 8: `generate-resolution` (agent: compliance-reporter)
- **Action:** Generates case resolution summary. For all cases (fraud and false-positive):
  - Timeline of events
  - Evidence reviewed
  - Decision rationale
  - Actions taken
  - Lessons learned / pattern updates
- **Output:** Writes to `data/resolutions/summary.json`
- **Capabilities:** mutates_state, writes_files

### Phase 9: `file-sar` (agent: compliance-reporter)
- **Action:** For confirmed fraud cases where SAR is required:
  - Generate FinCEN SAR in prescribed format
  - Include: subject information, suspicious activity details, amount, dates, narrative
  - Validate completeness against FinCEN requirements
  - Write to `output/sars/`
- **Output:** SAR document in `output/sars/SAR-<case-id>.json`
- **Decision Contract:**
  - Required fields: `verdict`, `reasoning`, `sar_reference`
  - Verdicts:
    - `filed` — SAR generated and validated
    - `not-required` — case does not meet SAR threshold
    - `rework` — SAR incomplete, needs additional information
- **Routing:**
  - `filed` / `not-required` → proceed to `update-rules`
  - `rework` → back to `generate-resolution` (max 2 attempts)

### Phase 10: `update-rules` (agent: fraud-investigator)
- **Action:** Based on investigation findings, update detection rules:
  - Add newly discovered fraud patterns to `config/known-patterns.json`
  - Tune risk scoring weights if false-positive rate is high
  - Add new velocity thresholds or geographic rules
  - Document rule changes with justification
- **Output:** Updated `config/detection-rules.json` and change log in `data/audit/rule-updates.json`
- **Capabilities:** mutates_state, writes_files, requires_commit

### Phase 11: `generate-compliance-report` (agent: compliance-reporter)
- **Action:** Final compliance report summarizing:
  - Batch statistics (total transactions, flagged, investigated, confirmed fraud, false positives)
  - Financial impact summary
  - SARs filed
  - Rule updates made
  - Recommendations for process improvement
- **Output:** Report in `output/reports/compliance-report.md`
- **Capabilities:** writes_files

---

## Workflows

### 1. `full-investigation` (default)
Complete fraud detection and response pipeline — from transaction ingestion through investigation, resolution, SAR filing, and rule updates.

**Phases:**
1. `ingest-transactions`
2. `scan-anomalies`
3. `score-risk` → on `clear`: skip to `generate-resolution`
4. `freeze-accounts`
5. `investigate-transactions` → on `false-positive`: skip to `generate-resolution` / on `needs-escalation`: rework to self (max 2)
6. `adjudicate-case` → on `rework`: back to `investigate-transactions` (max 3)
7. `execute-resolution`
8. `generate-resolution`
9. `file-sar` → on `rework`: back to `generate-resolution` (max 2)
10. `update-rules`
11. `generate-compliance-report`

### 2. `batch-monitoring`
Lightweight monitoring workflow — scan and score only, no deep investigation.

**Phases:**
1. `ingest-transactions`
2. `scan-anomalies`
3. `score-risk`

### 3. `sar-filing`
Standalone SAR generation for cases where investigation was completed externally.

**Phases:**
1. `generate-resolution`
2. `file-sar`
3. `generate-compliance-report`

---

## Schedules

| Schedule | Cron | Workflow | Purpose |
|---|---|---|---|
| `continuous-monitoring` | `*/15 * * * *` | batch-monitoring | Scan incoming transactions every 15 minutes |
| `daily-investigation` | `0 6 * * *` | full-investigation | Full investigation run each morning at 6 AM |

---

## MCP Servers

| Server | Purpose |
|---|---|
| `filesystem` | Read/write transaction data, investigation reports, SARs, rule configs |
| `sequential-thinking` | Structured reasoning for risk scoring, investigation analysis, adjudication |

---

## Directory Structure

```
fraud-detector/
├── .ao/workflows/
│   ├── agents.yaml
│   ├── phases.yaml
│   ├── workflows.yaml
│   ├── mcp-servers.yaml
│   └── schedules.yaml
├── config/
│   ├── detection-rules.json       # Velocity rules, geographic rules, merchant risk tiers
│   ├── known-patterns.json        # Documented fraud patterns for matching
│   ├── risk-weights.json          # Scoring model weights
│   └── sar-template.json          # FinCEN SAR format template
├── data/
│   ├── transactions/
│   │   ├── incoming/              # Raw transaction batches
│   │   └── normalized/            # Processed transaction data
│   ├── accounts/                  # Account profiles and history
│   ├── device-intel/              # Device fingerprint and IP data
│   ├── flagged/                   # Anomaly-flagged transactions
│   ├── scored/                    # Risk-scored transactions
│   ├── investigations/            # Investigation reports
│   ├── adjudications/             # Case adjudication decisions
│   ├── resolutions/               # Resolution actions and summaries
│   ├── actions/                   # Account freeze/unfreeze directives
│   └── audit/                     # Audit logs (freezes, rule changes)
├── output/
│   ├── sars/                      # Generated SAR filings
│   └── reports/                   # Compliance reports
├── scripts/
│   ├── ingest-transactions.sh     # Transaction ingestion and normalization
│   ├── freeze-accounts.sh         # Account freeze execution
│   └── execute-resolution.sh      # Resolution action execution
├── templates/
│   ├── sar-narrative.md           # SAR narrative section template
│   ├── investigation-report.md    # Investigation report template
│   └── compliance-report.md       # Final compliance report template
├── PLAN.md
├── CLAUDE.md
└── README.md
```

---

## Key Features Demonstrated

| AO Feature | Where Used |
|---|---|
| **Scheduled workflows** | 15-min batch monitoring, daily full investigation |
| **Decision contracts** | `score-risk` (critical/elevated/clear), `investigate-transactions` (confirmed-fraud/likely-fraud/false-positive/needs-escalation), `adjudicate-case` (confirmed-fraud/false-positive/rework), `file-sar` (filed/not-required/rework) |
| **Multi-agent pipeline** | 5 agents across 3 models with clear role separation |
| **Command phases** | Transaction ingestion, account freezing, resolution execution |
| **Phase routing** | Skip-ahead on clear/false-positive, rework loops for insufficient evidence |
| **Rework loops** | Investigation ↔ adjudication loop (max 3), SAR ↔ resolution loop (max 2) |
| **Output contracts** | Structured investigation reports, SAR filings, compliance reports |
| **Model variety** | Haiku (fast scanning), Sonnet (investigation), Opus (adjudication) |
| **Regulatory compliance** | FinCEN SAR generation, audit logging, evidence chain documentation |
