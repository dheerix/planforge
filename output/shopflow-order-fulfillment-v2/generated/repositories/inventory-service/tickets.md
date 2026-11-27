# ShopFlow order fulfillment (synthetic) — Repository Tickets

Plan ID: `shopflow-order-fulfillment`
Plan version: `2`

## Ticket 1 — Reserve stock and recover deferred requests

### Why

ShopFlow must not lose a reservation request when synthetic inventory is temporarily unavailable.

### Implementation slice

Consume OrderPlacedV1 idempotently, persist reservations, publish outcomes, and resume deferred requests after restock.

### Dependencies

- OrderPlacedV1 contract

### Acceptance criteria

- AC-002
- AC-003
- AC-006

### Non-goals

- Warehouse allocation
- Supplier replenishment
