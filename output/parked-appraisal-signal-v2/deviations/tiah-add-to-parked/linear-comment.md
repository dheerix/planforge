## PlanForge deviation analysis

Plan: parked-appraisal-signal-clarity v2
Canonical plan: https://linear.app/openlane/project/leads-parked-appraisal-signal-clarity-01b0ecc97afa/overview

PlanForge compared the frozen execution plan with the linked implementation evidence below. Linear remains the system of record; this comment is the canonical review output for these findings.

**Provenance warning**

- Evidence item(s) reference related plan leads-only-add-to-parked-when-a-user-chooses-it, not the frozen plan parked-appraisal-signal-clarity; confirm the Linear relationship before posting.

### DEV-002 — TIAH inspection creation was deferred without persisting the request needed for later Add to Parked recovery.

- Category: deferred-recovery-gap
- Severity: blocker
- Status: resolving
- Owner: leads-service

**Expected**

TIAH does not automatically create or link an active Inspection when the Lead is created, but the inspection request and required data are persisted as inactive or unlinked so Add to Parked can recover and activate it later.

**Actual evidence**

The PR removes Inspection creation from the Leads creation flow, but no durable request or inactive inspection data is saved. If the user later chooses Add to Parked, there is nothing to recover.

**Impact**

- The product requirement is met for immediate behavior, but the deferred workflow loses the data needed for later recovery.
- A later Add to Parked action cannot reconstruct the original inspection request safely.
- The PR needs a persistence/recovery path before merge.

**Recommended action**

Persist the TIAH inspection request and associated data without linking it as active to the Lead; mark the record inactive/deleted until Add to Parked is explicit, then restore or activate it through the approved recovery path.

**Evidence**

- [PR #412](https://github.com/kar-dmp/leads-service/pull/412)
- [Leads-only Add to Parked project](https://linear.app/openlane/project/leads-only-add-to-parked-when-a-user-chooses-it-b88791990c4e/overview)
