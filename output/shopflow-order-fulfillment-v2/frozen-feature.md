# Frozen feature: ShopFlow order fulfillment (synthetic)

> All names, URLs, repositories, tickets, pull requests, dates, estimates, requirements, and evidence in this document are fictional demonstration data.

## Problem and user story

As a fictional ShopFlow customer, I want an order to retain an accurate fulfillment status when inventory is immediately available or temporarily unavailable, so that the storefront can explain what happens next without losing the reservation request.

## Confirmed scope

- Persist a pending order before asynchronous inventory work begins.
- Publish `OrderPlacedV1` through a transactional outbox.
- Reserve stock idempotently and publish reserved or deferred outcomes.
- Persist deferred reservation requests and resume them after a synthetic restock event.
- Use `orderStatus` as the canonical API and storefront contract.
- Render pending, reserved, deferred, and cancelled states accessibly.

## Exclusions

- Payment authorization or settlement.
- Warehouse routing or carrier integration.
- Production data, real external endpoints, or deployment automation.

## Architecture

```mermaid
flowchart LR
  UI[storefront-ui] -->|create/query order| ORD[order-service]
  ORD -->|OrderPlacedV1| INV[inventory-service]
  INV -->|InventoryReservedV1 or InventoryDeferredV1| ORD
  INV --> DEFER[(deferred reservation store)]
  RESTOCK[synthetic restock event] --> INV
```

## Sequence

```mermaid
sequenceDiagram
  participant UI as storefront-ui
  participant ORD as order-service
  participant INV as inventory-service
  UI->>ORD: Create fictional order
  ORD-->>UI: pending + orderId
  ORD->>INV: OrderPlacedV1
  alt stock available
    INV->>ORD: InventoryReservedV1
    ORD-->>UI: orderStatus=reserved
  else stock unavailable
    INV->>INV: Persist deferred reservation
    INV->>ORD: InventoryDeferredV1
    ORD-->>UI: orderStatus=deferred
  end
```

## Contract detail

- `orderId` is the cross-service correlation and idempotency key.
- `orderStatus` is the canonical request and response field.
- Deferred requests remain durable until restock recovery or cancellation.
- Consumers tolerate duplicate and out-of-order synthetic events.

## Estimates

| Repository | Synthetic points |
| --- | ---: |
| `order-service` | 5 |
| `inventory-service` | 5 |
| `storefront-ui` | 3 |

## Risks and deviations

- `DEV-001` exercises resolved contract-drift presentation.
- `DEV-002` intentionally remains a blocker to exercise lifecycle, recovery, approval, and dashboard behavior.

These demonstration findings are not claims about any real implementation or organization.
