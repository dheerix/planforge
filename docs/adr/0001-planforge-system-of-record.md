# ADR 0001: PlanForge is the system of record for approved execution plans

- Status: Accepted
- Date: 2026-09-10

## Context

The original PlanForge MVP was built as “Linear's developer execution layer.”
Linear held the canonical product plan, scope, priority, commitments, project
identity, documents, and issues. Codex interpreted that context, guided a human
through technical solutioning and freeze gates, then generated a central
execution plan, repository projections, ticket packs, evidence comparisons,
and a delivery view. PlanForge artifacts were explicitly described as
projections of the Linear plan rather than an independent planning record.

That boundary was appropriate for the MVP. The team already planned in Linear;
using its projects and issues avoided introducing another planning system,
reduced adoption cost, preserved familiar human workflows, and made it possible
to validate the core value quickly: turning an agreed feature into consistent,
cross-repository execution context and reconciling implementation evidence
against it. Codex supplied a practical reasoning and orchestration surface
without requiring a new application runtime.

The working MVP also exposes the limit of that model. An approved engineering
execution plan has concepts that are not naturally owned by a project-management
tool: stable PlanForge identity and versions, normalized technical decisions,
repository ownership, cross-repository dependencies, acceptance criteria,
freeze state, an executable dependency graph, evidence, deviations, and
reconciliation history. Treating Linear as canonical makes these concepts
dependent on Linear-specific fields, URLs, lifecycle semantics, and availability.
It also prevents PlanForge from supporting other project-management systems or
reasoning and execution engines without changing its core model.

The product boundary is therefore changing. Linear remains an important source
of product intent and a project-management integration, but it cannot remain
the authority for PlanForge's approved engineering execution state.

## Decision

PlanForge is the system of record for approved engineering execution plans.
External project-management systems, reasoning models, coding agents, and
source-control systems integrate through adapters.

In particular:

- PlanForge owns plan identity, versions, normalized Plan IR, technical
  decisions, repository participation, dependencies, acceptance criteria,
  approval and freeze state, execution graph and state, evidence, deviations,
  and reconciliation.
- Product intent may originate in Linear or another external system. PlanForge
  retains source references and provenance, but an external record does not own
  the approved PlanForge execution plan.
- A reasoning engine may interpret requirements, identify ambiguity, propose
  architecture and decomposition, and propose revisions. Its output becomes
  authoritative only when converted to valid structured PlanForge state and
  accepted through the required human approval gate.
- A frozen plan version is immutable. Deterministic execution reads its
  structured execution graph rather than repeatedly asking a reasoning model
  what should happen next.
- When implementation reality invalidates a frozen plan, PlanForge records a
  deviation and uses an explicit revision or reconciliation workflow. It does
  not silently mutate the frozen version.
- Project-management, reasoning, execution, repository, source-control, and
  evidence integrations cross the PlanForge boundary through replaceable
  adapters. Adapter-specific identities and payloads are provenance, not the
  PlanForge domain model.
- PlanForge may project status and decisions outward, including to Linear, but
  those projections are synchronized representations. Conflicts are surfaced
  and reconciled explicitly rather than resolved by silently treating the
  external copy as canonical.

This decision changes authority; it does not authorize an immediate rewrite.
The existing MVP remains the behavioral baseline and will be separated from
Linear and Codex assumptions incrementally.

## Alternatives considered

### Keep Linear as the canonical planning and execution authority

This preserves the MVP's simplest operational model and avoids synchronization
questions. It remains attractive for teams already standardized on Linear.
However, it makes PlanForge's core identity, versioning, freeze, graph,
evidence, and reconciliation semantics subordinate to one project-management
vendor. Other project-management integrations would be second-class, and
PlanForge could not provide a stable independent execution contract.

### Make source control or GitHub the authority

Versioned files and commits provide strong auditability and fit engineering
workflows. They do not by themselves provide a coherent authority for human
approval, execution state, evidence freshness, deviations, reconciliation, or
plans spanning multiple repositories. Choosing GitHub would also replace one
vendor coupling with another and make cross-repository identity awkward.

### Make Codex or another reasoning/execution engine the authority

This would align ownership with the component currently driving the workflow.
Reasoning sessions and agent state are probabilistic, engine-specific, and not
a durable deterministic contract. It would blur the approval boundary and make
support for other reasoning models or executors require a redesign.

### Use a federated or dual-authority model

PlanForge and an external project-management tool could each own overlapping
parts of the execution plan. This reduces the apparent migration step but
creates ambiguous conflict resolution, partial freezes, and dual-write failure
modes. An approved plan needs one unambiguous authority even when it has many
projections.

### Treat generated YAML in repositories as the sole authority

Repository-local plans are valuable execution inputs and durable projections.
No single projection contains the complete cross-repository plan, and allowing
repositories to edit shared decisions independently would make freeze and
reconciliation semantics inconsistent. They remain derived projections of the
PlanForge-owned plan version.

## Consequences

Positive consequences:

- Plan identity and version semantics become stable across integrations.
- Linear, other project-management systems, Codex, future reasoning engines,
  executors, GitHub, and other source-control systems can be replaced or
  combined without changing PlanForge Core.
- Human approval and immutable freeze state become explicit domain concepts.
- Execution after freeze can be deterministic and auditable from structured
  state.
- Deviations and reconciliation can refer to one authoritative plan version
  even when evidence comes from many systems.
- Repository-local artifacts remain useful without becoming competing plans.

Costs and tradeoffs:

- PlanForge must durably store, validate, migrate, and expose its own plan
  state rather than relying on Linear's record.
- External projections require adapter contracts, idempotency, provenance,
  synchronization status, and explicit conflict handling.
- The product must clearly distinguish product intent from the approved
  engineering execution plan so users understand which changes require a
  PlanForge revision.
- Existing Linear-shaped fields and workflows cannot all be reclassified at
  once; compatibility behavior will be needed during migration.
- Operational concerns such as schema evolution, backup, access control,
  audit retention, and recovery become PlanForge responsibilities.
- A frozen plan cannot be conveniently “fixed in place.” Changes require a
  visible new version or deviation/reconciliation record.

## Migration implications

Migration will preserve the working MVP and move the authority boundary in
small, testable steps.

- The current generated plan contract and synthetic ShopFlow order-fulfillment
  fixtures remain the compatibility baseline. Their fictional scenario details
  stay in fixtures, not in PlanForge Core.
- Existing Linear project, document, and issue identifiers become source
  references associated with a PlanForge plan rather than the plan's canonical
  identity.
- The current normalized freeze manifest and central execution plan provide the
  initial seam for defining a PlanForge-owned IR. Migration must preserve plan
  IDs, versions, repository projections, acceptance-criterion mappings, and
  validation behavior.
- Current `canonicalPlan.system: linear` assumptions, Linear-only validation,
  and Linear-named handoff outputs must move behind a project-management adapter
  boundary without breaking legacy packages during the transition.
- The Codex skill becomes an adapter/client of PlanForge's reasoning and
  approval interfaces over time. Existing staged prompts remain the behavioral
  reference until equivalent engine-neutral transitions are available.
- Local Git and GitHub-shaped evidence collection become repository and
  source-control adapters. Evidence keeps immutable source identity, retrieval
  time, and content hashes.
- Repository-local `.planforge/<planId>/` files remain projections. Generation
  and validation continue to reject stale or inconsistent versions.
- Existing SQLite operational state must either evolve into, or be migrated to,
  a durable PlanForge store that can represent immutable plan versions and
  reconciliation history. The workspace registry remains an index rather than
  an alternate authority.
- During transition, external updates must be treated as imported intent or
  proposed changes. They must not overwrite an approved frozen plan implicitly.

## Open questions

- What is the minimum stable Plan IR and schema-versioning policy that preserves
  all current fixture behavior?
- Which state belongs in immutable plan versions versus mutable execution,
  evidence, approval, and reconciliation records?
- What constitutes approval, who is authorized to grant it, and how are
  multi-party approvals represented?
- What exact changes require a new plan version, and which can be recorded only
  as execution-state updates?
- How are imported changes to product intent matched to an existing plan and
  presented as a revision proposal?
- What adapter contract is shared across project-management systems, and which
  capabilities are explicitly optional?
- How are retries, idempotency keys, outbound projection failures, and external
  conflicts represented and reconciled?
- What execution graph semantics are required before a frozen plan can drive
  multiple executors deterministically?
- How are repository snapshots, PR evidence, and local workspace evidence made
  portable without losing provenance?
- What storage, tenancy, authentication, authorization, backup, and retention
  model is required for an independently deployable PlanForge service?
- How long must legacy Linear-canonical packages remain readable, and how is
  their authority model shown accurately after import?
