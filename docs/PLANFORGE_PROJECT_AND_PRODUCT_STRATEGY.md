# 🚗 PlanForge Project and Product Strategy

## Project origin brief, product opportunity map, and AI-engineering growth plan

PlanForge started in this repository. This document records the project foundation, what exists today, what the repository does not yet do, where the product can go, and how to use the project as a durable vehicle for advanced AI-engineering growth.

Evidence labels used below:

- **Confirmed** — directly visible in this repository.
- **Inference** — a product or career conclusion derived from the confirmed implementation.
- **Needs confirmation** — an intentional gap that a future contributor should resolve before committing to a materially different direction.

## 🧭 How to Use This Guide

Use the first five sections for a fast project orientation. Use the golden path and jump paths when debugging or adding a slice. Use the product and growth sections when prioritizing roadmap work. Treat the open questions as the next discovery backlog, not as hidden assumptions.

## 🧠 30-Second Mental Model

👤 Human team defines intent in Linear  
⬇️  
🧊 PlanForge freezes a versioned feature contract  
⬇️  
🧩 It projects repository-local execution plans and ticket packs  
⬇️  
🔎 Read-only Linear, repository, and PR evidence is normalized  
⬇️  
⚖️ Deterministic rules compare intent with reality  
⬇️  
🚨 Deviations become evidence-backed findings with lifecycle state  
⬇️  
✅ Humans approve local status changes and review Linear handoffs  
⬇️  
📊 A project/workspace view shows delivery health, blockers, PRs, and drift

The product is currently a planning-to-delivery control plane, not an autonomous coding agent and not a replacement for Linear. Its verification boundary is structured evidence comparison, not autonomous semantic code verification.

## 🗺️ Where to Start

| Symptom or goal | Start here | Why |
|---|---|---|
| Understand the product boundary | `README.md` | Defines Linear as canonical and PlanForge as the execution/evidence layer. |
| Understand a frozen plan | `skills/planforge/references/execution-plan-contract.md` | Defines `planId`, `planVersion`, central plans, and repository projections. |
| Follow evidence into findings | `skills/planforge/scripts/build_comparison_input.rb` → `compare_plan_evidence.rb` | Shows how source evidence becomes deterministic comparison input and deviations. |
| Debug state or approvals | `skills/planforge/scripts/record_control_plane_state.py` | Owns SQLite persistence, valid status transitions, approval lifecycle, and audit records. |
| Debug the local delivery API | `skills/planforge/scripts/serve_planforge.py` | Serves package data, drill-down endpoints, filters, and approval-gated transitions. |
| Understand multiple projects | `skills/planforge/scripts/discover_workspace.py` → `serve_workspace.py` | Implements the workspace registry and launcher boundary. |
| Validate a change | `skills/planforge/scripts/test_all.rb` | Runs foundation, execution-plan, workspace-discovery, and workspace-server checks. |
| Find future work | `TODO.md` | Separates completed foundations from product phases still missing. |

## 🪟 Simple System Diagram

```mermaid
flowchart LR
    L[Linear frozen feature] --> P[PlanForge plan + projections]
    P --> R[Repository work and PR evidence]
    P --> C[Comparison rules]
    R --> C
    C --> D[Deviation findings]
    D --> A[Human approval + delivery view]
```

## 🎬 The Main Story

A team starts with a product commitment in Linear. PlanForge forces the commitment to become explicit: affected repositories, ownership, dependencies, acceptance criteria, non-goals, and a stable `planId`/`planVersion`. That frozen decision is then projected into the repositories where developers work.

The second half of the story is continuous delivery truth. PlanForge accepts read-only snapshots from Linear, local repositories, and linked pull requests. It checks that the evidence belongs to the frozen plan, preserves provenance and retrieval time, applies data-driven comparison rules, and emits findings such as contract drift or lifecycle/recovery gaps. A local control plane persists findings, statuses, approvals, sync state, and audit events. The UI can show a static snapshot or query the local API in live mode.

The ownership shift is deliberate: Linear owns product intent and external planning decisions; affected repositories own implementation; PlanForge owns the traceable execution projection, evidence normalization, deterministic comparison, local delivery state, and reviewable handoff preparation.

## 🧱 Layer Ownership Table

| Layer | Repo/system | Owns | Does not own | First debug check | What not to debug here |
|---|---|---|---|---|---|
| Product plan | Linear | PRD, priority, canonical project/issues, final external decisions | Repository implementation truth | Frozen project identity and version | Local dashboard rendering |
| Planning skill | `skills/planforge/SKILL.md` | User-in-the-loop intake, confirmation gates, freeze behavior, fast path | Product code changes | Prompt contract and staged gates | Runtime API bugs |
| Machine plan | `generate_execution_plans.rb`, `freeze_execution_plan.rb` | Central plan, repository projections, ticket packs | Replanning a project silently | `planId`/`planVersion` consistency | PR review state |
| Evidence | `collect_*_evidence.rb`, `build_comparison_input.rb` | Read-only adapters, provenance, source identity | Mutating Linear or repositories | Source IDs, declared PRs/repos, freshness | UI-only symptoms |
| Comparison | `analyze_deviations.rb`, `compare_plan_evidence.rb` | Data-driven rules and deterministic findings | Autonomous remediation | Fixture and rule category | Auth or server binding |
| Control plane | `initialize_project_workspace.py`, `record_control_plane_state.py` | Project SQLite state, statuses, approvals, audit history | Canonical Linear state | Schema, plan identity, transition model | CSS/layout issues |
| Project API | `serve_planforge.py` | Read-only package API, filters, approval endpoints, auth/scoping | Production identity or cloud deployment | `--check`, `/api/health`, auth/scoping | Plan-intake semantics |
| Workspace launcher | `discover_workspace.py`, `serve_workspace.py`, `workspace-launcher.html` | Project registry, discovery health, launcher navigation | Merged cross-project truth | Missing/invalid project fixtures | Deviation rule correctness |
| Presentation | `render_project_widget.py`, HTML assets | Static/live delivery view and drill-down | Evidence collection | Rendered payload and live fallback | Repository code behavior |

## 🏁 Golden Path Walkthrough

1. **Freeze intent.** A confirmed Linear project becomes a frozen machine plan. Every central and repository-scoped artifact carries the same identity and version.
2. **Project execution.** The machine-plan generator writes repository-local `execution-plan.yaml` and `tickets.md` projections. These are implementation context, not a competing planning system.
3. **Collect evidence.** Repository, Linear, and PR adapters create normalized snapshots. The adapters reject mismatched plan identity and unlinked pull requests.
4. **Compare reality with intent.** Comparison checks reference explicit source IDs. The engine expands those references into typed evidence records and emits deterministic deviations.
5. **Persist delivery state.** The project SQLite store records evidence snapshots, deviations, status events, approval requests, sync runs, and audit events.
6. **Review and act.** The local API exposes status, project, repository, and deviation views. A tech lead proposes a valid status transition; a human approval executes it locally. Linear handoffs are prepared for review, with automatic posting disabled.

This is the project’s central design rule: every later AI capability must preserve the frozen identity, provenance, reproducibility, and approval boundary.

## 🛰️ Full System Diagram

```mermaid
flowchart TB
    subgraph Intent[Canonical intent]
      L[Linear project / issues / docs]
      F[Freeze gates in PlanForge skill]
      L --> F
    end
    subgraph Plan[Execution projection]
      E[Central execution-plan.yaml]
      RP[Repository projections + tickets.md]
      F --> E --> RP
    end
    subgraph Evidence[Read-only evidence path]
      LE[Linear snapshot adapter]
      RE[Repository adapter]
      PE[PR adapter]
      CI[Unified comparison input]
      LE --> CI
      RE --> CI
      PE --> CI
    end
    RP -. expected behavior .-> CI
    CI --> X[Data-driven comparison rules]
    X --> D[Deviation analysis + Linear-ready comment]
    D --> DB[(Project SQLite control plane)]
    DB --> API[Project API / workspace API]
    API --> UI[Static or live delivery views]
    DB --> APP[Approval and audit lifecycle]
    APP -. explicit human decision .-> H[Linear handoff proposal]
```

Solid arrows are confirmed repository flows. The dashed arrows represent the semantic relationship between expected behavior and comparison evidence. The future “AI update loop” should add model-assisted collection and explanation around the deterministic center, not replace it.

## 🧵 Code-to-Code Jump Paths

### 🎬 Story: Turn a frozen feature into developer-ready work

The feature enters through the PlanForge skill and ends as one central plan plus repository-scoped projections. This is the product’s trust anchor because it prevents different repositories from implementing different interpretations of the same commitment.

#### 🧭 Runtime path

`skills/planforge/SKILL.md` → freeze contract → `freeze_execution_plan.rb` / `generate_execution_plans.rb` → central `execution-plan.yaml` → repository projections and `tickets.md`

#### 🗂️ Code path

1. `skills/planforge/SKILL.md` — read the staged intake, ownership confirmation, freeze gate, and fast-path rules; next inspect the contract.
2. `skills/planforge/references/execution-plan-contract.md` — verify identity/version and projection invariants; next inspect the generator.
3. `skills/planforge/scripts/generate_execution_plans.rb` — follow validation, repository slicing, dependency copying, and ticket-pack generation; next inspect the fixtures.
4. `skills/planforge/scripts/validate_execution_plan_set.rb` — see the failure modes that protect cross-repository consistency.
5. `output/shopflow-order-fulfillment-v2/generated/` — use the checked-in synthetic output as a concrete example, not as product-specific logic.

#### 🧠 Theory

This is a versioned projection pattern: one canonical decision is compiled into views optimized for different consumers. It reduces coordination cost without creating a second source of truth.

#### ⚠️ Failure boundaries

Plan-version mismatch, missing repository projection, wrong acceptance-criteria ownership, duplicate repository IDs, unknown dependencies, and accidental product-specific branching.

### 🎬 Story: Convert implementation evidence into a trustworthy deviation

Evidence is collected separately, normalized, tied back to the frozen plan, and compared by explicit categories. A future AI can help gather and explain evidence, but the finding contract should remain reproducible and rule-validated.

#### 🧭 Runtime path

`collect_linear_evidence.rb` / `collect_repository_evidence.rb` / `collect_pull_request_evidence.rb` → `build_comparison_input.rb` → `compare_plan_evidence.rb` or `analyze_deviations.rb` → `deviation-analysis.json` + `linear-comment.md`

#### 🗂️ Code path

1. `skills/planforge/references/deviation-evidence-contract.md` — learn accepted evidence kinds and provenance rules.
2. `skills/planforge/scripts/collect_linear_evidence.rb` — inspect project identity and canonical-plan validation.
3. `skills/planforge/scripts/collect_pull_request_evidence.rb` — inspect declared repository/PR checks and review metadata.
4. `skills/planforge/scripts/build_comparison_input.rb` — inspect source ID expansion and unified input construction.
5. `skills/planforge/references/deviation-rules.json` — inspect data-driven categories instead of hard-coded feature names.
6. `skills/planforge/scripts/compare_plan_evidence.rb` — inspect deterministic matching and finding emission.
7. `skills/planforge/scripts/prepare_linear_handoff.rb` — inspect the explicit, non-automatic external-write boundary.

#### 🧠 Theory

This is an evidence pipeline: source adapters create typed records, a comparison engine evaluates claims, and the output retains enough provenance to support review and regeneration.

#### ⚠️ Failure boundaries

Stale evidence, mismatched plan identity, undeclared PRs, unsupported evidence kinds, unsupported categories, and a finding that cannot point to a concrete expected-versus-actual comparison.

### 🎬 Story: Move a delivery finding through governed local state

The control plane turns a finding into an operational object with status history and approval records. It intentionally separates “a person proposed a change” from “the change was approved and executed.”

#### 🧭 Runtime path

`initialize_project_workspace.py` → SQLite schema → `serve_planforge.py` proposal endpoint → `approval_requests` → approval transition → `deviation_events` + `audit_events` → live widget

#### 🗂️ Code path

1. `skills/planforge/scripts/initialize_project_workspace.py` — inspect project identity and schema creation.
2. `skills/planforge/references/deviation-status-model.json` — inspect allowed statuses and transitions.
3. `skills/planforge/scripts/record_control_plane_state.py` — inspect validated persistence and actor restrictions.
4. `skills/planforge/scripts/serve_planforge.py` — inspect proposal and approval endpoints, auth, project scoping, and API payloads.
5. `skills/planforge/assets/project-delivery-widget.html` — inspect how live status actions and snapshot fallback are presented.

#### 🧠 Theory

This is approval-gated state orchestration. It is a useful boundary for AI because agents may recommend, summarize, and monitor, while humans retain authority over consequential decisions.

#### ⚠️ Failure boundaries

Invalid transition, stale target state, unauthorized API request, wrong project scope, non-human approval, database identity conflict, or a UI that silently presents stale snapshot data as live.

## 🧬 Repo-Level Detailed Diagrams

### PlanForge skill and script surface

```mermaid
flowchart LR
    Prompt[Codex prompt] --> Skill[SKILL.md]
    Skill --> Intake[Intake / freeze]
    Intake --> Generator[Plan generators]
    Generator --> Contracts[Contracts + validators]
    Contracts --> Adapters[Evidence adapters]
    Adapters --> Compare[Comparison engine]
    Compare --> State[SQLite state recorder]
    State --> API[serve_planforge.py]
    API --> Widget[HTML widget / detail pages]
```

**Why this repo matters:** it is the product’s policy, compilation, evidence, and control-plane boundary.  
**When to start here:** any feature that changes PlanForge’s semantics, safety boundary, or developer workflow.  
**What not to debug here:** an affected product repository’s business logic or real Linear data not represented by an input snapshot.

### Workspace launcher surface

```mermaid
flowchart LR
    Root[workspace root] --> Discover[discover_workspace.py]
    Discover --> Registry[(workspace.sqlite3)]
    Discover --> Project[.planforge/projects/<planId>]
    Project --> Snapshot[project-widget-input.json]
    Registry --> Launcher[workspace-launcher.html]
    Launcher --> Serve[serve_workspace.py]
    Serve --> Dashboard[project-scoped dashboard]
```

**Why this repo matters:** it is the scaling boundary from one project package to a workspace of independent project control planes.  
**When to start here:** multi-project navigation, project health indexing, missing/invalid package behavior, or workspace auth.  
**What not to debug here:** comparison-rule correctness or the canonical Linear plan.

## 🔁 Flow Cards

| Part | Details |
|---|---|
| User/system action | Freeze a Linear feature, regenerate a project, inspect delivery health, or review a deviation. |
| Entrypoint | Codex prompt through `SKILL.md`, or a direct internal script for maintainer work. |
| Runtime path | Plan → projections → evidence → comparison → control plane → view/handoff. |
| Key files | `README.md`, `SKILL.md`, `execution-plan-contract.md`, adapters, comparison scripts, server, HTML assets. |
| Owner | PlanForge owns the execution projection and delivery evidence layer; Linear remains canonical. |
| Async continuation | **Needs confirmation:** no durable scheduler/monitor is implemented yet; current flows are command-driven. |
| How to verify | `ruby skills/planforge/scripts/test_all.rb`, individual `--check` commands, fixture inspection, live API checks. |
| Common failures | Identity drift, stale inputs, invalid transitions, auth/scoping issues, missing projections, socket restrictions. |
| First exercise | Add one generic comparison fixture and prove it survives normalization, analysis, rendering, and validation. |

## 🧠 Theory Blocks

### Frozen contracts

A frozen plan is an immutable shared decision boundary. It changes debugging from “what did people mean?” to “which versioned claim is violated?”

### Provenance and reproducibility

Every useful AI or automation output should point to source records, retrieval time, plan identity, and hashes where appropriate. This makes findings reviewable and lets a future contributor regenerate them.

### Deterministic core, probabilistic edge

Models are well-suited to extraction, summarization, ranking, and proposing checks. They are less suitable as the final authority for state transitions or external writes. PlanForge already points toward a strong architecture: model-assisted inputs around a deterministic validator/comparator.

### Control plane versus system of record

PlanForge can coordinate delivery state without becoming a parallel Linear. That boundary is a product differentiator and a safety constraint.

## 🧪 Debug by Symptom

| Symptom | Start here | Likely layer | Files/tools to check | Why |
|---|---|---|---|---|
| Generated plans disagree | `validate_execution_plan_set.rb` | Plan projection | execution-plan contract, generator, fixtures | Identity/version and ownership invariants are enforced here. |
| Finding is missing | comparison fixture and source IDs | Evidence/comparison | adapters, `build_comparison_input.rb`, rules JSON | A check may not have valid or fresh source evidence. |
| Finding has wrong status | status model and state recorder | Control plane | `deviation-status-model.json`, `record_control_plane_state.py` | Transitions are intentionally constrained. |
| Dashboard shows old data | live query and sync metadata | Presentation/API | `serve_planforge.py`, widget `live=1`, snapshot timestamp | Static fallback is a feature, but must be visible. |
| API request is rejected | `/api/health`, auth header, project ID | API/security | `serve_planforge.py` | Bearer auth and project scoping are explicit. |
| Workspace project disappears | discovery output and SQLite registry | Workspace | `discover_workspace.py`, invalid/missing fixtures | Discovery retains invalid/missing states instead of silently omitting them. |
| Test suite fails at server startup | run with local socket permission | Environment/test harness | `test_foundation.rb`, `serve_planforge.py` | In restricted sandboxes socket binding can fail before application assertions. |
| Linear should be updated automatically | stop and inspect handoff boundary | Product safety | `prepare_linear_handoff.rb`, README, TODO | Automatic posting is intentionally disabled. |

## 🔎 Observability Walkthrough

Current observability is evidence and audit oriented rather than production-telemetry oriented. A run can carry retrieval timestamps, source references, hashes, sync state, status history, approval history, and audit events. The local API exposes health/status and drill-down views.

The next observability layer should make every AI update answer: what changed, since when, from which sources, under which plan version, with which rule/model/prompt version, and what action is awaiting approval. **Needs confirmation:** there is no production logging/metrics/tracing backend in this repository.

## 🧰 Local Setup and Verification

The repository is primarily Ruby and Python scripts plus static HTML assets; there is no conventional application package manifest. The maintained source is `skills/planforge`; the packaged plugin and `.agents` copy are expected to remain byte-identical.

Run the complete validation suite:

```bash
ruby skills/planforge/scripts/test_all.rb
```

For a project package, inspect the dynamic payload without serving:

```bash
python3 skills/planforge/scripts/serve_planforge.py \
  --plan-dir output/shopflow-order-fulfillment-v2 --check
```

Serve a project package for live-mode UI testing:

```bash
python3 skills/planforge/scripts/serve_planforge.py \
  --plan-dir output/shopflow-order-fulfillment-v2
```

The complete suite passed during repository validation when local socket binding was allowed. In the default restricted sandbox, the live-server test can fail at socket bind before application assertions; treat that as an environment limitation unless it reproduces outside the sandbox.

## ✅ First Tasks and Exercises

1. **Add a freshness-aware update report.** Preserve the existing deterministic contracts while showing which evidence became stale and why.
2. **Build a model-assisted evidence proposal prototype.** Have a model suggest comparison checks, then reject unsupported categories/source IDs through existing validators.
3. **Add evaluation fixtures.** Create golden examples for contract drift, missing acceptance coverage, lifecycle gaps, false positives, and stale evidence.
4. **Complete the workspace launcher phase.** Finish the TODO items around project listing, stale state, navigation, and multi-project fixtures.
5. **Add a follow-up monitor.** Start with a command-driven “what changed since last run?” report before adding a scheduler.
6. **Harden the security story.** Introduce production identity/membership concepts only after the local bearer-token and project-scoping contract is documented and tested.
7. **Write one architecture decision record.** Explain why PlanForge uses a deterministic core with approval-gated AI edges.

These tasks are intentionally shaped like SDE3 work: they require ownership across contracts, architecture, reliability, security, developer experience, and product judgment—not just isolated implementation.

## 🗣️ Live Walkthrough Script

“PlanForge starts where Linear stops. Linear tells the team what it committed to; PlanForge compiles that commitment into repository-local execution context. The key word is frozen: every output shares a plan identity and version.

Now imagine the work is underway. PlanForge reads evidence from the repositories, pull requests, and Linear snapshots. It does not merely display activity; it compares expected behavior with observed evidence and emits a finding with provenance. A tech lead can see the risk, a developer can jump to the affected repository, and a manager can understand delivery impact.

The important architectural choice is that AI is not the final authority. AI can gather, explain, and recommend. Deterministic contracts validate the result, and humans approve consequential changes. That is the foundation for making the system continuously useful without making it untrustworthy.”

## 📌 Manager / Team Summary

### What PlanForge is today

**Confirmed:** a mature prototype/foundation for a Linear developer-execution layer with frozen plans, repository projections, evidence adapters, deterministic deviation analysis, a project-scoped SQLite control plane, approval-gated local status changes, static/live delivery views, and a workspace launcher foundation.

### What it is not yet

**Confirmed from `TODO.md`:** it does not yet have production identity-provider auth, durable follow-up monitoring, full tech-lead intervention queues, automatic Linear actions, schema/prompt/model versioning as a complete product surface, production telemetry, or autonomous code changes.

### Product positioning opportunity

**Inference:** position it as an **AI engineering delivery control plane** or **continuous engineering truth layer**, not as “another project manager” and not as “an agent that writes code.” The wedge is the gap between product intent and repository reality: PlanForge makes that gap explicit, evidence-backed, and actionable.

The strongest buyer/user loop is:

```text
Frozen intent → continuously refreshed evidence → explainable drift → approved action → verified resolution
```

### Never-ending AI updates strategy

Build a perpetual update loop with five bounded surfaces:

1. **Connectors:** Linear, Git, GitHub/PRs, CI, deployment metadata, incident systems, and eventually runtime telemetry. Start read-only.
2. **Evidence freshness:** scheduled or user-triggered snapshots with hashes, timestamps, source identity, and plan-version checks.
3. **Model-assisted interpretation:** extract claims, suggest checks, summarize changes, cluster related findings, and forecast risk.
4. **Deterministic guardrails:** validate schemas, source references, allowed rule categories, plan identity, freshness, and status transitions.
5. **Human action and verification:** approval-gated status changes, reviewable Linear handoffs, follow-up monitoring, and closure evidence.

Each new AI capability should ship with a golden dataset, failure taxonomy, latency/cost budget, security review, and rollback/kill switch. That is how “AI updates” becomes an engineering discipline rather than a stream of demos.

### How this positions you for SDE3

Use PlanForge as a portfolio of progressively harder ownership stories:

| SDE3 capability | PlanForge proof point |
|---|---|
| System design | Keep Linear canonical while designing a multi-project control plane. |
| Distributed-systems thinking | Reconcile snapshots, freshness, version identity, and cross-repository dependencies. |
| AI engineering | Put models at extraction/recommendation edges with deterministic evaluation and validation. |
| Reliability | Make runs reproducible, observable, retryable, and safe under stale/missing evidence. |
| Security | Move from local bearer tokens to workspace/project authorization and least privilege. |
| Technical leadership | Define contracts, ADRs, rollout gates, non-goals, and cross-team ownership boundaries. |
| Product judgment | Tie every feature to developer, tech-lead, and manager decisions rather than vanity metrics. |
| Mentorship/communication | Turn the system into a clear onboarding and debugging story for other engineers. |

The career narrative is: **“I build trustworthy AI systems that connect human intent to software delivery, with measurable evidence, safe automation, and operational ownership.”**

## ❓ Open Questions / Needs Confirmation

1. Which real teams and repositories will be the first production users, and what data-access constraints apply?
2. Is the first product wedge cross-repository delivery drift, AI-generated implementation plans, or engineering-manager forecasting?
3. Should PlanForge remain local-first, or is a hosted control plane part of the product thesis?
4. Which external integrations are highest priority: GitHub, CI, deployments, incidents, Slack, or Linear write-back?
5. What is the acceptable autonomy boundary: recommendations only, approved actions, or bounded remediation?
6. What evaluation set will define “trustworthy” findings, and who labels false positives/negatives?
7. What privacy, retention, and tenant-isolation requirements apply to source code and PR evidence?
8. What scheduler/runtime should power never-ending updates, and how will retries/backoff/idempotency work?
9. What SDE3 target role is being optimized for: platform, developer productivity, applied AI, or backend infrastructure?
10. **Needs confirmation:** the repository currently proves local fixtures and adapters; real external API behavior, scale, latency, and adoption data still need to be validated.

