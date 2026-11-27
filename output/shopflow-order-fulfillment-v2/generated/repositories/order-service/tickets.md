# ShopFlow order fulfillment (synthetic) — Repository Tickets

Plan ID: `shopflow-order-fulfillment`
Plan version: `2`

## Ticket 1 — Publish the synthetic order lifecycle contract

### Why

ShopFlow needs a durable order record before asynchronous inventory work begins.

### Implementation slice

Persist pending orders, publish OrderPlacedV1 through the outbox, consume inventory outcomes, and expose orderStatus.

### Dependencies

- Inventory outcome event contract

### Acceptance criteria

- AC-001
- AC-004
- AC-006

### Non-goals

- Payment processing
- Carrier integration
