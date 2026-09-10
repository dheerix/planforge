# Parked appraisal signal clarity

## Problem / User Story

Parked currently needs a durable seller-side signal so appraisal vehicles are distinguishable from ordinary out-of-stock vehicles.

As a seller using Parked, I can select `All`, `Not in stock`, or `Appraisal`. The selected status is filtered server-side before pagination, and appraisal vehicles use the existing Ignite badge presentation.

## Current-State Repo Findings

- `leads-service` publishes `LeadAppraisalLinkedV1` after successful self-inspect appraisal creation and linking through the outbox path.
- `tf-pulsar` is confirmed healthy by the user and the event is flowing.
- `seller-service` contains `InspectionAppraisalCache`, `Listing.AppraisalId`, a shared association service, a consumer, pre-pagination inventory filtering, and focused ordering/replay/replacement tests.
- `seller-service` accepts `inventoryFilter` and exposes `AppraisalId` in listing responses.
- `seller-ui` contains the Parked status filter and existing Ignite badge presentation, but the active UI request model currently serializes `parkedStatus`. This must be aligned to `inventoryFilter`.
- The screenshot was used as visual evidence only. It shows the existing Parked tabs, network selector, vehicle list, and appraisal image badge area. The Figma file was inaccessible.

## Confirmed Scope

- Event-driven appraisal association keyed by `InspectionId`.
- Nullable `Listing.AppraisalId` and `InspectionAppraisalCache` projection.
- `inventoryFilter` values `All`, `NotInStock`, and `Appraisal`.
- `AppraisalId` and `InStock` response behavior.
- Existing Parked filter placement and local filter state.
- Existing Ignite badge and responsive vehicle-card behavior.
- English and French translations.
- Topic verification, release sequencing, and end-to-end evidence.

## Exclusions

- Historical appraisal backfill. The current PRD does not require it; it is a follow-up risk if legacy records need coverage.
- Runtime Leads lookups from Parked reads.
- Inspection-api changes.
- New appraisal publication from other flows.
- Unlink/lifecycle event work.
- New Ignite work.
- URL persistence and status-filtered tab counts.

## Architecture / Context

```mermaid
flowchart LR
    Leads[leads-service] --> Outbox[Outbox]
    Outbox --> Topic[Pulsar topic]
    Topic --> Seller[seller-service]
    Seller --> Cache[(InspectionAppraisalCache)]
    Cache --> Listing[(Listing.AppraisalId)]
    UI[seller-ui ParkedV2] -->|inventoryFilter| Seller
    Seller -->|AppraisalId + InStock| UI
    UI --> Badge[Existing Ignite badge]
```

## Sequence

```mermaid
sequenceDiagram
    actor Seller
    participant Leads as leads-service
    participant Outbox as Leads outbox
    participant Pulsar
    participant SS as seller-service
    participant DB as Listings DB
    participant UI as seller-ui ParkedV2

    Leads->>Outbox: Queue LeadAppraisalLinkedV1
    Outbox->>Pulsar: Publish InspectionId + AppraisalId
    Pulsar->>SS: Consume event
    SS->>DB: Upsert InspectionAppraisalCache
    SS->>DB: Set Listing.AppraisalId when correlated
    Seller->>UI: Select Appraisal
    UI->>SS: GET listings?inventoryFilter=Appraisal
    SS->>DB: Filter AppraisalId != null before pagination
    DB-->>SS: Matching listings
    SS-->>UI: Listings with AppraisalId
    UI-->>Seller: Render existing Appraisal badge
```

## Contract / Class Detail

```mermaid
classDiagram
    class LeadAppraisalLinkedV1 {
        +InspectionId
        +AppraisalId
    }
    class InspectionAppraisalCache {
        +InspectionId
        +ListingId
        +AppraisalId
    }
    class Listing {
        +InspectionId
        +AppraisalId
        +InStock
    }
    class ListingQuery {
        +inventoryFilter
        +inStock
    }
    class InventoryFilter {
        All
        NotInStock
        Appraisal
    }
    class ListingResponse {
        +AppraisalId
        +InStock
    }
    LeadAppraisalLinkedV1 --> InspectionAppraisalCache
    InspectionAppraisalCache --> Listing
    ListingQuery --> InventoryFilter
    Listing --> ListingResponse
```

## Implementation Decisions

- Linear is the canonical plan; repository outputs are projections with the same `planId` and `planVersion`.
- `InspectionId` correlates the Leads event and Seller listing association.
- `inventoryFilter` is the canonical request field. `All` omits the parameter.
- `AppraisalId` is the canonical response signal; no separate `parkedStatus` contract is introduced.
- Existing `All stock status` visible label is preserved.
- Existing Ignite badge implementation is reused; the Figma yellow treatment was a design highlight, not a new component requirement.
- Event processing retries and remains idempotent. Parked reads never perform synchronous Leads lookups.
- Existing tab counts remain unchanged.
- No historical backfill is included in Plan v2 because it is not required by the current PRD.

## Resolved Questions

- Frontend surfaces and screenshot-derived assumptions confirmed by user.
- Ignite work confirmed complete.
- Filter remains local state and is not added to the URL.
- `tf-pulsar` topic and event flow confirmed healthy.
- Historical backfill selected out of scope for this plan version.
- Unlink/lifecycle events remain out of scope.

## Ticket Mapping

| Repository | Linear issue | Estimate | PR / evidence |
| --- | --- | ---: | --- |
| tf-account-vars | DOS-470 | 0 | tf-account-vars PR #1321 |
| tf-pulsar | DOS-470 | 1 | Event flow confirmed |
| leads-service | DOS-454 | 1 | PRs #415, #416, #417 |
| seller-service | DOS-455 | 5 | PR #2236 |
| seller-ui | DOS-439 | 3 | Attach implementation PR |
| End-to-end/release | DOS-438, DOS-470 | 2 | UAT and rollout evidence |
