# ShopFlow order fulfillment (synthetic)

> Demonstration data only. This package does not describe a real employer, repository, customer, system, or production requirement.

- Plan ID: `shopflow-order-fulfillment`
- Plan version: `2`
- Status: frozen synthetic example
- Canonical planning system: Linear-shaped fixture data at `https://linear.example.invalid/`

## Feature

Coordinate fictional order placement, inventory reservation, deferred recovery, and customer-visible fulfillment status across three synthetic repositories.

## Artifacts

- [Frozen feature](frozen-feature.md)
- [Central execution plan](generated/execution-plan.yaml)
- Repository projections and ticket packs under `generated/repositories/`
- Synthetic deviation reports under `deviations/`
- Read-only project delivery widget: `shopflow-order-fulfillment-widget.html`

## Repositories

| Repository | Synthetic responsibility |
| --- | --- |
| `order-service` | Persist orders, publish the order event, apply inventory outcomes, expose `orderStatus` |
| `inventory-service` | Reserve stock, persist deferred requests, resume after restock |
| `storefront-ui` | Send `orderStatus` and render accessible fulfillment states |

## Known demonstration findings

- `DEV-001`: a fictional `legacyStatus`/`orderStatus` contract mismatch, resolved before integration.
- `DEV-002`: a fictional deferred reservation recovery gap, still marked for changes to exercise blocker workflows.
