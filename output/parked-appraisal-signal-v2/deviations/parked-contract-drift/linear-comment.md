## PlanForge deviation analysis

Plan: parked-appraisal-signal-clarity v2
Canonical plan: https://linear.app/openlane/project/leads-parked-appraisal-signal-clarity-01b0ecc97afa/overview

PlanForge compared the frozen execution plan with the linked implementation evidence below. Linear remains the system of record; this comment is the canonical review output for these findings.

### DEV-001 — Parked filtering used parkedStatus while the frozen plan defines inventoryFilter as the canonical request contract.

- Category: contract-drift
- Severity: blocker
- Status: resolved
- Owner: seller-ui

**Expected**

The Parked UI serializes inventoryFilter with All, NotInStock, and Appraisal values, matching the Seller Service contract frozen in Linear.

**Actual evidence**

Repository evidence showed the active UI request model serializing parkedStatus, while the frozen plan and Seller Service contract use inventoryFilter.

**Impact**

- The UI and Seller Service could interpret the same Parked selection differently.
- Filtering behavior could diverge across repositories at integration time.
- The mismatch was identified before release and requires one canonical request field.

**Recommended action**

Align the seller-ui request serializer and tests to inventoryFilter, preserve the existing tab behavior, and verify the end-to-end request contract before release.

**Evidence**

- [Parked appraisal signal Linear project](https://linear.app/openlane/project/leads-parked-appraisal-signal-clarity-01b0ecc97afa/overview)
