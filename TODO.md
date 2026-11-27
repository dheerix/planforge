# PlanForge implementation roadmap

PlanForge remains generic. The checked-in ShopFlow order-fulfillment scenario is
explicitly synthetic validation data, not a product-specific workflow branch.

## Completed

- [x] Stabilize the frozen-plan foundation and central/repository output validation.
- [x] Keep the maintained skill and packaged plugin copies synchronized.
- [x] Add foundation and execution-plan smoke coverage.
- [x] Add generic structured deviation analysis from frozen YAML plus evidence JSON.
- [x] Emit a canonical Linear-ready Markdown comment without posting externally.
- [x] Add provenance warnings when evidence references a related plan.
- [x] Validate both matching-plan and related-plan evidence cases.

## Completed implementation phases

1. **Generic evidence contract** — complete
   - Define and validate the evidence schema independently from example fixtures.
   - Support repository evidence, pull-request evidence, Linear references, and local source references.
   - Preserve unknown evidence metadata for auditability.

2. **Deviation presentation integration** — complete
   - Feed `deviation-analysis.json` into the existing frozen-output renderer.
   - Keep deviations read-only and keyed by `planId`/`planVersion`.
   - Verify the rendered HTML and project widget preserve severity, owner, status, impact, action, and links.

3. **Plan/evidence comparison coverage** — complete
   - Add generic comparison rules for contract drift, missing acceptance coverage, scope drift, and lifecycle/recovery gaps.
   - Keep rules data-driven; do not encode repository or feature names in the analyzer.
   - Add deterministic fixtures and negative cases for each deviation class.

4. **Canonical Linear handoff boundary** — complete
   - Define the read-only handoff contract for copying the generated comment into the correct Linear project/issue.
   - Keep posting as an explicit user-controlled action; do not introduce autonomous agents or a parallel issue system.

5. **Regeneration and audit behavior** — complete
   - Ensure deviation outputs can be regenerated from frozen artifacts and evidence without changing prior plan versions.
   - Record source artifact identities and analysis version for repeatability.
   - Add stale-plan and missing-evidence failure coverage.

6. **Documentation and release packaging** — in progress
   - Document the generic workflow and fixture matrix.
   - Run the final source/plugin synchronization after repository implementation is complete.
   - Update examples and the final validation checklist.

## Full product vision roadmap

The completed deterministic slices are the foundation. The remaining roadmap
turns that foundation into a live, approval-gated PlanForge system while
keeping Linear as the system of record.

### Next phase: Workspace PlanForge launcher

Goal: start PlanForge from a workspace root and open any project-scoped
control-plane view without merging projects or creating a parallel Linear.

Product shape:

```text
workspace/.planforge/
├── workspace.sqlite3                 # registry, discovery, summaries
└── projects/
    ├── <plan-id>/state/planforge.sqlite3
    └── <plan-id>/state/planforge.sqlite3
```

The workspace layer is a launcher and index. Project state remains authoritative
inside each project scope, and Linear remains authoritative for product plans,
scope, priority, and issues.

- [ ] Discover the workspace root and `.planforge` directory from a Codex prompt.
- [ ] Define a generic workspace registry schema for project identity, plan
      version, display name, state path, last sync, health, blockers, and
      available dashboard artifacts.
- [ ] Discover existing project packages and register them idempotently without
      copying or rewriting project state.
- [ ] Add a workspace-level read-only API for project listing and summaries.
- [ ] Add a central PlanForge launcher page with project cards, plan version,
      health, blockers, deviations, and last synchronization time.
- [ ] Link each card into the existing project-scoped tech-lead dashboard.
- [ ] Preserve project-scoped filtering, status history, approval boundaries,
      and evidence provenance after navigation.
- [ ] Keep cross-project relationships as provenance links; do not calculate a
      merged progress number or silently reparent findings.
- [ ] Add prompt-first skill instructions for `workspace root`, `project`, and
      `open any project` requests; keep implementation scripts internal to the
      skill.
- [ ] Add workspace fixtures covering zero projects, one project, multiple
      projects, stale project state, and an invalid/missing project package.
- [ ] Add a generated workspace launcher demo and document the navigation flow.
- [ ] Run source/plugin synchronization and the complete validation suite before
      the phase commit.

Acceptance criteria:

- A user can ask PlanForge to open a workspace and receive a project index.
- A user can select any discovered synthetic project and land in its existing view.
- Each project retains its own `planId`, `planVersion`, SQLite state, findings,
  status history, and approval audit.
- Missing or stale projects are clearly marked rather than silently omitted.
- The launcher is dynamic from workspace state, while static project HTML remains
  available for audit and sharing.
- No Linear data is duplicated as a competing project database and no external
  Linear write occurs implicitly.

### 1. Deviation lifecycle and status — complete

- [x] Define the canonical deviation status enum: `detected`, `acknowledged`,
      `resolving`, `resolved`, `accepted_risk`, `dismissed`, `blocked`, and
      `stale`.
- [x] Define allowed transitions and who/what may perform each transition.
- [x] Keep severity separate from lifecycle status.
- [x] Record status history, timestamps, actor, reason, and linked evidence.
- [x] Validate status-history records against the frozen plan and transition model.
- [ ] Map deviation status to Linear issue/comment state without creating a
      competing source of truth.
- [x] Add status transition validation and fixture coverage.

### 2. Evidence and status integrations

- [x] Read frozen plan identity and version from the PlanForge output package.
- [x] Add a read-only Linear snapshot adapter for project, document, issue, and
      comment context.
- [x] Add a repository adapter for local branches, commits, and changed
      files.
- [x] Add a read-only pull-request adapter for linked PR metadata, review state, checks,
      and diff evidence.
- [x] Convert all adapters into one unified comparison-input contract with
      explicit source references.
- [ ] Preserve source URLs, commit SHAs, PR numbers, and retrieval timestamps.
- [x] Preserve source retrieval timestamps and reject plan-version mismatches.
- [x] Detect stale evidence against an explicit freshness policy.

### 3. Dynamic PlanForge site — started

- [x] Define a read-only local service/API over frozen plans, evidence, deviations,
      status history, repositories, PRs, blockers, and estimates.
- [x] Add refresh and synchronization state with last-successful-sync and
      failure details.
- [x] Replace static-only snapshots with a dynamic dashboard while retaining
      static export for audit and sharing.
- [x] Add optional live-mode fetching from the local PlanForge API while
      preserving static file-open behavior.
- [x] Add repository and deviation drill-down API views.
- [x] Add filtering by status, severity, owner, and finding set.
- [ ] Add plan-version, PR-specific, and evidence-freshness filtering in the dashboard UI.
- [x] Add bearer-token authorization and project scoping to the local API.
- [ ] Add production identity-provider authentication, workspace authorization,
      and project membership checks.

### 4. Agentic workflows

- [ ] Add an agent that gathers configured evidence and proposes comparison
      checks; require deterministic validation before producing findings.
- [ ] Add an agent that summarizes deviations and recommends next actions.
- [ ] Add an approval gate before changing deviation status or writing to
      Linear.
- [x] Persist approval request lifecycle and audit every approval transition.
- [ ] Add explicit user-controlled Linear comment/issue actions with previews.
- [ ] Add follow-up monitoring for requested changes, stale PRs, and unresolved
      blockers.
- [ ] Keep autonomous code changes, migrations, and unapproved Linear writes
      disabled by default.

### 5. Tech-lead control plane

- [ ] Add a project-level view of plan health, repository progress, PR state,
      deviations, blockers, dependencies, and ETA.
- [ ] Add intervention queues for deviations requiring an owner decision.
- [ ] Add resolution and risk-acceptance workflows with audit trails.
- [ ] Add cross-repository dependency and release-readiness views.
- [ ] Add exportable evidence packages for reviews and announcements.

### 6. Audit, reliability, and rollout

- [ ] Version schemas, rules, adapters, prompts, and analysis runs.
- [ ] Make every run reproducible from immutable input references and hashes.
- [ ] Add structured logs, metrics, failure reporting, and retry behavior.
- [ ] Define retention, privacy, access-control, and secret-handling rules.
- [ ] Add end-to-end fixtures spanning Linear, repository, PR, deviation, status,
      and handoff behavior.
- [ ] Define a staged rollout, kill switch, and rollback procedure.

## Current release gate

- [x] Run `ruby skills/planforge/scripts/test_all.rb` before each phase commit.
- [x] Confirm the packaged plugin is byte-identical to the maintained skill.
- [x] Complete the canonical deviation lifecycle/status model before starting
      live integrations.

## Deferred

- Autonomous agents.
- Full tech-lead control panel.
- Automatic Linear comment posting.
- Repository-specific product logic inside PlanForge.
