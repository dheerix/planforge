# Parked appraisal signal clarity — tf-pulsar Tickets

Plan ID: `parked-appraisal-signal-clarity`  
Plan version: `2`

## Ticket 1 — Verify appraisal signal topic configuration

### Why

The producer and consumer require a healthy shared topic and subscription path.

### Implementation slice

Verify the configured LeadAppraisalLinkedV1 topic and consumer flow in the target environment.

### Dependencies

- tf-account-vars tenancy variables

### Acceptance criteria

- AC-7

### Non-goals

- Changing producer or consumer code
