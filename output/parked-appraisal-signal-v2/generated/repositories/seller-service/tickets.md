# Parked appraisal signal clarity — seller-service Tickets

Plan ID: `parked-appraisal-signal-clarity`  
Plan version: `2`

## Ticket 1 — Persist and expose appraisal classification

### Why

Parked must classify listings without runtime Leads lookups.

### Implementation slice

Consume LeadAppraisalLinkedV1, merge inspection/listing associations, maintain Listing.AppraisalId, apply inventoryFilter before pagination, and preserve legacy inStock behavior.

### Dependencies

- leads-service event contract
- Healthy Pulsar topic

### Acceptance criteria

- AC-2
- AC-3
- AC-4
- AC-7
- AC-8

### Non-goals

- Inspection-api changes
- Historical backfill
- Unlink lifecycle events
