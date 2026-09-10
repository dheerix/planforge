# Parked appraisal signal clarity — leads-service Tickets

Plan ID: `parked-appraisal-signal-clarity`  
Plan version: `2`

## Ticket 1 — Publish the appraisal linkage event

### Why

Seller Service needs a durable appraisal association signal.

### Implementation slice

Publish LeadAppraisalLinkedV1 after successful self-inspect appraisal creation and linking through the existing outbox/Pulsar path, ordered by InspectionId.

### Dependencies

- Topic configuration must be verified first.

### Acceptance criteria

- AC-1
- AC-7

### Non-goals

- TIAH, CBB, QuickCapture, or AddToParked publication changes
- Historical backfill
