# Parked appraisal signal clarity — seller-ui Tickets

Plan ID: `parked-appraisal-signal-clarity`  
Plan version: `2`

## Ticket 1 — Wire Parked inventory classification to the canonical contract

### Why

Sellers need to distinguish appraisal vehicles from ordinary out-of-stock vehicles.

### Implementation slice

Keep the existing status filter and Ignite badge behavior, serialize inventoryFilter, derive presentation from AppraisalId, preserve local filter state, and maintain English/French coverage.

### Dependencies

- Seller Service inventoryFilter contract
- Seller Service AppraisalId response

### Acceptance criteria

- AC-5
- AC-6
- AC-8

### Non-goals

- New Ignite component
- URL persistence
- Changing tab counts
