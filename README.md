# fraud-detector

Real-time fraud detection pipeline — monitors transaction streams, scores anomalies, freezes suspicious accounts, investigates flagged transactions, determines fraud vs false positive, resolves cases, generates regulatory SARs, and updates detection rules.

---

## Workflow Diagram

```
                     ┌─────────────────────────────────────────┐
                     │         FRAUD DETECTION PIPELINE         │
                     └─────────────────────────────────────────┘

  [ingest-transactions] ──► [scan-anomalies] ──► [score-risk]
       (command)               (haiku)              (sonnet)
                                                       │
                              ┌────────────────────────┤
                              │ clear (all <60)        │ critical/elevated
                              ▼                        ▼
                     [generate-resolution]    [freeze-accounts]
                              ▲                (command, 30s)
                              │                        │
               false-positive │               [investigate-transactions]◄─┐
                              │                    (sonnet)               │
                              │                        │                  │ needs-escalation
                              │           ┌────────────┤          (max 2 rework attempts)
                              │           │ false-pos  │ confirmed-fraud/likely-fraud
                              └───────────┤            ▼
                                          │     [adjudicate-case]
                                          │        (opus-4-6)
                                          │            │
                                          │     rework │◄──── back to investigate
                                          │            │      (max 3 attempts)
                                          │  confirmed │ false-positive
                                          │            ▼
                                          │   [execute-resolution]
                                          │       (command)
                                          └──────────► │
                                                       ▼
                                             [generate-resolution]
                                                  (sonnet)
                                                       │
                                               [file-sar] ──► rework ──► back to generate-resolution
                                                  (sonnet)               (max 2 attempts)
                                                       │
                                               [update-rules]
                                                (sonnet/investigator)
                                                       │
                                         [generate-compliance-report]
                                                  (sonnet)
```

---

## Quick Start

```bash
cd examples/fraud-detector
ao daemon start

# Run a full investigation on a transaction batch
ao queue enqueue \
  --title "fraud-batch-2026-03-30" \
  --description "Morning transaction batch — high velocity alerts from overnight" \
  --workflow-ref full-investigation

# Watch live
ao daemon stream --pretty

# Lightweight monitoring only (runs on schedule every 15 min)
ao workflow run batch-monitoring

# File a SAR for an externally investigated case
ao workflow run sar-filing
```

---

## Agents

| Agent | Model | Role |
|---|---|---|
| **transaction-monitor** | claude-haiku-4-5 | High-throughput anomaly detection — velocity checks, geo-anomaly, pattern matching |
| **anomaly-scorer** | claude-sonnet-4-6 | Multi-factor risk scoring model (0-100) across 6 weighted dimensions |
| **fraud-investigator** | claude-sonnet-4-6 | Deep evidence gathering — account history, device intel, transaction chain analysis |
| **case-resolver** | claude-opus-4-6 | Final adjudication — binding fraud/false-positive determination with regulatory review |
| **compliance-reporter** | claude-sonnet-4-6 | SAR generation (FinCEN format), resolution summaries, compliance reports, rule updates |

---

## Workflows

| Workflow | Description | Trigger |
|---|---|---|
| `full-investigation` | Complete end-to-end pipeline (default) | Manual or daily at 6 AM |
| `batch-monitoring` | Lightweight scan + score only | Every 15 minutes (scheduled) |
| `sar-filing` | Standalone SAR for externally investigated cases | Manual |

---

## AO Features Demonstrated

| Feature | Where |
|---|---|
| **Scheduled workflows** | 15-min batch monitoring, daily 6 AM full investigation |
| **Decision contracts** | `score-risk` (critical/elevated/clear), `investigate-transactions` (confirmed-fraud/likely-fraud/false-positive/needs-escalation), `adjudicate-case` (confirmed-fraud/false-positive/rework), `file-sar` (filed/not-required/rework) |
| **Phase routing / skip-ahead** | `score-risk` clear → skip freeze+investigate; `investigate-transactions` false-positive → skip adjudication |
| **Rework loops** | Investigation ↔ adjudication loop (max 3), SAR ↔ resolution loop (max 2), escalation self-loop (max 2) |
| **Multi-agent pipeline** | 5 agents across 3 model tiers (Haiku/Sonnet/Opus) with clear role separation |
| **Command phases** | Transaction ingestion, account freezing, resolution execution |
| **Output contracts** | Structured risk scores, investigation reports, SAR filings, compliance reports |
| **Model variety** | Haiku (fast scanning), Sonnet (investigation/reporting), Opus (final adjudication) |
| **Retry policies** | `investigate-transactions` with max_attempts: 3 |
| **Post-success merge** | Auto-squash merge and cleanup after full investigation completes |

---

## Requirements

### API Keys / Environment
No external API keys required — this example uses local file-based simulation.

For production integration, set:
```bash
# Core Banking System (optional — for live transaction feeds)
CORE_BANKING_API_KEY=your-key

# FinCEN BSA E-Filing (optional — for live SAR submission)
FINCEN_API_KEY=your-key
```

### MCP Servers
- `@modelcontextprotocol/server-filesystem` — file I/O for all data, configs, reports
- `@modelcontextprotocol/server-sequential-thinking` — structured reasoning for risk scoring and investigation

### Tools
- Node.js 18+ (for MCP servers via npx)
- `ao` CLI installed and configured

---

## Directory Structure

```
fraud-detector/
├── .ao/workflows/
│   ├── agents.yaml          # 5 agent profiles (haiku/sonnet/opus)
│   ├── phases.yaml          # 11 phases with routing logic
│   ├── workflows.yaml       # 3 workflows (full/monitoring/sar)
│   ├── mcp-servers.yaml     # filesystem + sequential-thinking
│   └── schedules.yaml       # 15-min monitoring, 6 AM investigation
├── config/
│   ├── detection-rules.json # Velocity, geo, and merchant risk rules
│   ├── known-patterns.json  # Documented fraud scheme signatures
│   ├── risk-weights.json    # Scoring model weights (6 factors)
│   └── sar-template.json    # FinCEN SAR field structure
├── data/
│   ├── transactions/
│   │   ├── incoming/        # Raw transaction batches (drop here)
│   │   └── normalized/      # Post-ingestion normalized data
│   ├── accounts/            # Account profiles and history
│   ├── device-intel/        # Device fingerprint and IP data
│   ├── flagged/             # Anomaly-flagged transactions
│   ├── scored/              # Risk-scored transactions
│   ├── investigations/      # Investigation reports
│   ├── adjudications/       # Adjudication decisions
│   ├── resolutions/         # Resolution summaries
│   ├── actions/             # Freeze/unfreeze directives
│   └── audit/               # Audit trail (freezes, rule changes)
├── output/
│   ├── sars/                # Generated SAR filings
│   └── reports/             # Compliance reports
├── scripts/
│   ├── ingest-transactions.sh
│   ├── freeze-accounts.sh
│   └── execute-resolution.sh
├── templates/
│   ├── sar-narrative.md
│   ├── investigation-report.md
│   └── compliance-report.md
├── CLAUDE.md
└── README.md
```
