# Parked appraisal signal clarity — tf-account-vars Tickets

Plan ID: `parked-appraisal-signal-clarity`  
Plan version: `2`

## Ticket 1 — Verify appraisal event topic tenancy variables

### Why

The event topic must resolve in the target account before rollout.

### Implementation slice

Verify the existing account/topic tenancy variables used by the appraisal event flow and attach the verification evidence.

### Dependencies

- tf-pulsar topic configuration

### Acceptance criteria

- AC-7

### Non-goals

- Changing application behavior
- Adding historical backfill
