# Investigation Report Template

## Case Identification
- **Case ID**: CASE-YYYY-NNNN
- **Investigation Date**: YYYY-MM-DD
- **Investigator**: fraud-investigator agent
- **Source Batch**: BATCH-YYYYMMDD-HHMMSS

## Transaction Summary
| Field | Value |
|---|---|
| Transaction ID | TXN-XXXXXXXX |
| Account ID | ACC-XXXXXXXX |
| Amount | $X,XXX.XX |
| Date/Time | YYYY-MM-DD HH:MM:SS UTC |
| Merchant | Merchant Name (Category) |
| Channel | online / in-person / mobile |
| Location | City, State, Country |

## Risk Score Summary
- **Composite Score**: XX/100
- **Risk Tier**: critical / high / medium / low
- **Top Scoring Factors**: [list factor, score contribution]

## Evidence Chain

### 1. Account History Analysis
**Confidence**: XX%

[Describe account's normal transaction patterns, any prior fraud/chargebacks,
account age, recent account changes (password reset, email change, address change)]

### 2. Transaction Chain Analysis
**Confidence**: XX%

[Describe the 10 transactions before and after the flagged transaction.
Note any patterns: structuring, round-trip transfers, mule indicators]

### 3. Device & IP Analysis
**Confidence**: XX%

[Describe device fingerprint findings, IP address intelligence,
VPN/TOR indicators, multi-account device reuse]

### 4. Geographic Analysis
**Confidence**: XX%

[Describe location data, impossible travel calculation if applicable,
comparison to account's normal geographic footprint]

### 5. Pattern Matching
**Confidence**: XX%

[Which patterns from config/known-patterns.json match this case, and how closely]

### 6. Peer Group Comparison
**Confidence**: XX%

[How does this transaction compare to similar accounts (same zip, income tier, merchant category)]

## Evidence Summary (Top 3)

| # | Evidence Item | Confidence | Supports |
|---|---|---|---|
| 1 | [Key finding] | XX% | fraud / legitimate |
| 2 | [Key finding] | XX% | fraud / legitimate |
| 3 | [Key finding] | XX% | fraud / legitimate |

## Verdict Assessment
- **Overall Confidence Score**: XX/100
- **Recommended Verdict**: confirmed-fraud / likely-fraud / false-positive / needs-escalation
- **Fraud Type** (if fraud): ato / friendly-fraud / third-party-fraud / synthetic-identity

## Reasoning
[Detailed explanation of how evidence was weighed and why the verdict was reached.
Acknowledge any conflicting evidence.]

## If Needs-Escalation: Additional Information Required
- [Specific data needed and why it would resolve the case]
