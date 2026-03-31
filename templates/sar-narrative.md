# SAR Narrative Template — FinCEN Plain Language Guidance

## Instructions for compliance-reporter agent

The SAR narrative is the most critical component of the filing. FinCEN reviewers and law
enforcement rely on it to understand what happened. Follow these guidelines:

### Required Structure (WHO/WHAT/WHEN/WHERE/WHY/HOW)

**WHO** (Subject identification)
- Name, date of birth (if known), address of the subject(s)
- If ATO (account takeover): describe both the account holder (victim) and the unknown fraudster
- Relationship between subject and the institution

**WHAT** (Nature of suspicious activity)
- Specific transactions involved (amounts, dates, account numbers)
- Type of fraud scheme identified (reference from config/known-patterns.json)
- Total dollar amount involved

**WHEN** (Timeframe)
- Date(s) of suspicious activity
- Date institution first detected the activity
- Duration of suspicious behavior if ongoing

**WHERE** (Location)
- Geographic locations involved (city, state, country)
- Transaction channels used (online, in-branch, ATM, mobile)
- IP addresses or device locations if relevant

**WHY** (Why it is suspicious)
- Specific red flags that triggered detection
- Deviation from customer's normal behavior
- Connection to known fraud patterns or prior incidents

**HOW** (Method used)
- Technical mechanism (credential stuffing, card skimming, check kiting, etc.)
- Financial instruments used (credit card, wire transfer, ACH, cryptocurrency)
- Any accomplices or coordinated activity

---

## Sample Narrative Structure

```
On [DATE], [INSTITUTION NAME] detected suspicious activity in account [ACCOUNT NUMBER]
held by [ACCOUNT HOLDER NAME]. The institution's automated fraud detection system
identified [X] transactions totaling $[AMOUNT] that deviated significantly from the
account holder's established behavioral profile.

The suspicious activity consisted of [DESCRIBE TRANSACTIONS]. This activity was
concentrated between [DATE/TIME RANGE] and involved transactions at [MERCHANT TYPES/LOCATIONS].

This activity is suspicious because [KEY RED FLAGS — e.g., impossible geographic travel,
new device fingerprint, velocity anomaly]. The account holder's [30/90]-day baseline
shows [NORMAL BEHAVIOR], making the flagged transactions [X]% outside the normal range.

The activity matches the profile of [FRAUD SCHEME TYPE] as documented in the institution's
fraud pattern library. Specifically, [SPECIFIC MATCHING INDICATORS].

[IF ATO]: The institution believes the account was accessed without authorization. The
legitimate account holder was notified on [DATE] and confirmed they did not conduct
the flagged transactions.

[IF CONFIRMED FRAUD]: The account has been suspended and the transactions have been
flagged for reversal pending investigation. [ANY LAW ENFORCEMENT CONTACT].

The institution is filing this SAR pursuant to 31 U.S.C. § 5318(g) and 31 C.F.R. § 1020.320.
```

---

## Common Mistakes to Avoid

- **Do not speculate** — state only what evidence supports
- **Do not use jargon** — write for a non-expert law enforcement reader
- **Do not omit dollar amounts** — be specific
- **Do not reference internal system names** (e.g., "our AML system flagged") — describe the behavior, not the tool
- **Length**: 300-1000 words. Too short = incomplete. Too long = buried key facts.
