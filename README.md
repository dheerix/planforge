# PlanForge

## Freeze once. Ship across every repo with one plan.

PlanForge is Linear's developer execution layer: it turns a frozen Linear
feature into repository-local implementation context and an evidence-backed
delivery view for developers and tech leads. It is not a parallel planning
tracker or a replacement for Linear.

```mermaid
flowchart LR
    A["1. Linear\nHuman plan"] --> B["2. PlanForge\nMachine plan"]
    B --> C["3. Repositories\nLocal execution"]
    C --> D["4. Tech-lead widget\nProgress, PRs, drift"]
```

## The experience

1. PlanForge reads the Linear project and helps the team freeze the feature, scope, ownership, dependencies, estimates, and acceptance criteria.
2. One `Feature ID` and `planVersion` flow into every affected repository.
3. Each repository gets a local, machine-ready plan that Codex can use without opening the PlanForge repo.
4. The tech lead gets one project view: repository health, task progress, estimates, PRs, blockers, dependencies, and deviations from the frozen plan.

Linear stays canonical for product planning, scope, priority, and issues.
PlanForge translates that plan into developer execution artifacts, evidence,
deviation state, and delivery decisions. Repository artifacts are execution
projections, not competing plans.

## Linear boundary

PlanForge deliberately has a different job from Linear:

| Linear owns | PlanForge adds |
| --- | --- |
| PRD, product intent, scope, priority, and commitments | Repository-local implementation plans and ticket packs |
| Canonical project and issue identity | Cross-repository execution context |
| Human planning and final external decisions | Evidence collection, drift detection, and freshness checks |
| Final approved comments and issue updates | Tech-lead delivery view, approvals, and local audit history |

The operating model is:

```text
Linear plan → PlanForge developer execution layer → repository work and evidence
                         ↓
                 tech-lead delivery view
```

PlanForge may prepare a Linear comment or action proposal, but it does not
silently create a second issue system or write to Linear without explicit
approval.

### Audience pitches

**Developer**

> Linear tells me what the team committed to. PlanForge gives me the exact
> repository-local execution context, acceptance criteria, dependencies, and
> non-goals needed to implement it correctly.

**Tech lead**

> PlanForge is Linear's developer execution layer: it connects the frozen
> Linear plan to repository progress, PRs, evidence, deviations, and approved
> delivery decisions in one project view.

**Engineering manager**

> Linear remains the planning record. PlanForge gives me an evidence-backed
> view of whether that plan is moving across repositories, where delivery is
> blocked, and which decisions need attention.

**Organization**

> PlanForge makes Linear executable across repositories without replacing it:
> one canonical plan, many local implementation projections, and one
> traceable delivery layer for the people responsible for shipping.

## Real output: Parked appraisal signal

Generated from the frozen Linear project:

```text
output/parked-appraisal-signal-v2/
├── frozen-feature.md
├── project-index.md
├── project-widget-input.json
├── parked-appraisal-signal-widget.html
└── generated/
    ├── execution-plan.yaml
    └── repositories/
        ├── leads-service/
        │   ├── execution-plan.yaml
        │   └── tickets.md
        ├── seller-service/
        │   ├── execution-plan.yaml
        │   └── tickets.md
        ├── seller-ui/
        │   ├── execution-plan.yaml
        │   └── tickets.md
        ├── tf-account-vars/
        │   ├── execution-plan.yaml
        │   └── tickets.md
        └── tf-pulsar/
            ├── execution-plan.yaml
            └── tickets.md
```

The same repository projection is copied into the repo that Codex is working in:

```yaml
# seller-service/.planforge/parked-appraisal-signal-clarity/execution-plan.yaml
planId: parked-appraisal-signal-clarity
planVersion: 2
status: frozen
projection:
  repository: seller-service
repositories:
  - id: seller-service
    role: Projection and listing API
    linearIssues: [DOS-455]
    pullRequests:
      - https://github.com/kar-dmp/seller-service/pull/2236
crossRepositoryDependencies:
  - source: leads-service
    target: seller-service
    reason: Seller Service consumes the LeadAppraisalLinkedV1 event contract.
```

The accompanying ticket pack is immediately actionable:

```markdown
# Parked appraisal signal clarity — seller-service Tickets

## Ticket 1 — Persist and expose appraisal classification
Why: Parked must classify listings without runtime Leads lookups.
Slice: Consume LeadAppraisalLinkedV1, maintain Listing.AppraisalId,
       filter by inventoryFilter before pagination.
Acceptance: AC-2, AC-3, AC-4, AC-7, AC-8
Non-goals: Inspection-api changes, historical backfill, unlink events
```

Tech-lead result: `Plan v2 | 5 repos | 64% complete | 4/5 PRs merged | 1 blocker`.

Example: [Parked appraisal signal widget](output/parked-appraisal-signal-v2/parked-appraisal-signal-widget.html)

## Three stages

### 1. Human plan

```text
Use $planforge to analyze and freeze this Linear feature:
<Linear project URL>
```

The result is a confirmed plan in Linear plus a saved `freeze-manifest.json` for repeatable execution.

### 2. Machine plan

Run this from the PlanForge workspace, or ask Codex to run it:

```bash
ruby skills/planforge/scripts/regenerate_machine_plan.rb \
  --plan-dir output/<feature> \
  --workspace-root /path/to/affected-repos
```

This generates the central archive, repository projections, ticket packs, and local `.planforge/<feature-id>/` outputs.

### 3. Tech-lead HTML

```bash
python3 skills/planforge/scripts/render_project_widget.py \
  --plan-dir output/<feature>
```

This renders the local project widget from `project-widget-input.json`.

## Ways to use PlanForge

PlanForge is project-scoped: one output directory and one tech-lead view per
frozen Linear project. Parked appraisal and TIAH are only example fixtures.
Users interact with PlanForge through Codex prompts; the skill runs the
underlying renderers, validators, and adapters internally.

| Ask Codex | Result |
| --- | --- |
| `Use $planforge to analyze this Linear project and confirm the repos.` | A staged project intake with explicit confirmation gates. |
| `Use $planforge to freeze the next confirmed feature.` | A versioned feature plan, repository projections, ticket packs, and Linear-ready artifacts. |
| `Use $planforge fast path to regenerate machine plans for this frozen project. Workspace root: <path>.` | Regenerated repository-local execution plans without repeating planning gates. |
| `Use $planforge fast path to regenerate the project delivery view for this frozen project.` | One project-scoped tech-lead dashboard with progress, PRs, reviews, blockers, and deviations. |
| `Use $planforge to analyze the latest evidence for this frozen project and prepare a Linear handoff.` | Deterministic deviation findings and a reviewable comment; no Linear write occurs without approval. |
| `Use $planforge to inspect DEV-002 and explain what is blocking resolution.` | A focused finding explanation with evidence, status, owner, impact, and recommended action. |
| `Use $planforge to validate the generated PlanForge package.` | Foundation, packaging, renderer, API, and execution-plan verification. |

The dashboard is the canonical human-facing view. Static HTML is useful for
audit and sharing; live mode refreshes the same project-scoped view from the
local read-only API. Standalone deviation HTML files are optional generated
artifacts, not separate project views.

See the complete end-to-end [TIAH to appraisal-signal user story](docs/user-stories/tiah-to-appraisal.md)
for the developer, tech-lead, and manager workflow across two related but
separate Linear projects.

For maintainers developing the skill itself, the internal scripts and direct
commands are documented below. They are not required for normal Codex use.

## Run the MVP locally

The MVP has no package-install step. It uses the Ruby and Python standard
libraries plus `git`. Match the CI baseline when possible:

- Ruby 3.2
- Python 3.11
- Git

From the repository root, run the complete suite:

```bash
ruby skills/planforge/scripts/test_all.rb
```

The suite starts temporary HTTP servers on `127.0.0.1`, so the local
environment must allow loopback socket binding. All Linear, pull-request, and
repository scenarios used by the suite are checked-in fixtures; the test run
does not require external credentials or network access.

Validate the checked-in Parked Appraisal plan and all repository projections:

```bash
ruby skills/planforge/scripts/validate_execution_plan.rb \
  output/parked-appraisal-signal-v2/generated/execution-plan.yaml

ruby skills/planforge/scripts/validate_execution_plan_set.rb \
  --central output/parked-appraisal-signal-v2/generated/execution-plan.yaml \
  --projections output/parked-appraisal-signal-v2/generated/repositories
```

Exercise deterministic freeze generation without touching the checked-in
fixture:

```bash
ruby skills/planforge/scripts/freeze_execution_plan.rb \
  --input skills/planforge/scripts/fixtures/execution-plan-input.json \
  --output-dir /tmp/planforge-generated
```

Render a standalone dashboard from a fixture:

```bash
python3 skills/planforge/scripts/render_project_widget.py \
  --input skills/planforge/scripts/fixtures/project-widget-input.json \
  --output /tmp/planforge-project-widget.html
```

For a read-only local API/dashboard over the checked-in example, run:

```bash
python3 skills/planforge/scripts/serve_planforge.py \
  --plan-dir output/parked-appraisal-signal-v2 \
  --host 127.0.0.1 \
  --port 8080
```

Then open `http://127.0.0.1:8080/parked-appraisal-signal-widget.html`.
Pass `--auth-token <token>` when testing authenticated API access. This server
is a local development surface, not a production deployment configuration.

## Foundation and deviation checks

The maintained skill under `skills/planforge` is the source of truth for the
packaged copy under `plugins/planforge/skills/planforge`. Run the foundation
smoke test after changing either copy:

```bash
ruby skills/planforge/scripts/test_foundation.rb
ruby skills/planforge/scripts/test_execution_plan_set.rb
# Or run both suites:
ruby skills/planforge/scripts/test_all.rb
```

The foundation test checks byte-for-byte source/package consistency, validates
the checked-in central/projection output layout, and exercises the deviation
slice. Deviation analysis is deterministic and does not post to Linear:

```bash
ruby skills/planforge/scripts/analyze_deviations.rb \
  --plan output/<feature>/generated/execution-plan.yaml \
  --evidence skills/planforge/scripts/fixtures/deviation-tiah-add-to-parked.json \
  --output-dir output/<feature>/deviations/<finding-set>
```

The command writes `deviation-analysis.json` and `linear-comment.md`. The
JSON keeps the frozen `planId`/`planVersion`, canonical Linear reference,
structured findings, and linked evidence. The Markdown file is the canonical
comment body to review and post in Linear; Linear remains the system of record.
The accepted evidence shape is documented in
[deviation-evidence-contract.md](skills/planforge/references/deviation-evidence-contract.md).
Comparison categories are data-driven in
[deviation-rules.json](skills/planforge/references/deviation-rules.json).

Prepare a read-only Linear handoff after analysis:

```bash
ruby skills/planforge/scripts/prepare_linear_handoff.rb \
  --analysis output/<feature>/deviations/<finding-set>/deviation-analysis.json \
  --output-dir output/<feature>/deviations/<finding-set>
```

This writes `linear-handoff.json` with the target Linear project, canonical
comment body, warnings, and an explicit `automaticPosting: false` policy.

Deviation statuses are defined in
[deviation-status-model.json](skills/planforge/references/deviation-status-model.json).
Validate a status change between two analyses with:

```bash
ruby skills/planforge/scripts/validate_deviation_transitions.rb \
  --previous previous-analysis.json \
  --current current-analysis.json
```

Regenerate an analysis into a new audit directory without overwriting prior
results:

```bash
ruby skills/planforge/scripts/regenerate_deviation_analysis.rb \
  --plan output/<feature>/generated/execution-plan.yaml \
  --evidence skills/planforge/scripts/fixtures/comparison-evidence.json \
  --output-dir output/<feature>/deviations/<new-run>
```

The run records SHA-256 hashes for the frozen plan, evidence, and rule set in
`regeneration-manifest.json`.

Collect read-only local repository evidence with:

```bash
ruby skills/planforge/scripts/collect_repository_evidence.rb \
  --plan output/<feature>/generated/execution-plan.yaml \
  --workspace-root /path/to/workspace \
  --output /tmp/repository-evidence.json
```

This records checkout availability, branch, commit, latest commit time,
working-tree changes, and repository provenance without modifying the checkout.

Normalize a read-only Linear snapshot with:

```bash
ruby skills/planforge/scripts/collect_linear_evidence.rb \
  --plan output/<feature>/generated/execution-plan.yaml \
  --input /path/to/linear-snapshot.json \
  --output /tmp/linear-evidence.json
```

The adapter verifies the snapshot belongs to the frozen Linear project before
preserving project, document, issue, comment, and provenance records.

Normalize linked pull-request snapshots with:

```bash
ruby skills/planforge/scripts/collect_pull_request_evidence.rb \
  --plan output/<feature>/generated/execution-plan.yaml \
  --input /path/to/pull-request-snapshot.json \
  --output /tmp/pull-request-evidence.json
```

Only PR URLs declared by the frozen repository projections are accepted.

Merge normalized sources into one comparison input with:

```bash
ruby skills/planforge/scripts/build_comparison_input.rb \
  --plan output/<feature>/generated/execution-plan.yaml \
  --checks /path/to/comparison-checks.json \
  --linear /tmp/linear-evidence.json \
  --repository /tmp/repository-evidence.json \
  --pull-request /tmp/pull-request-evidence.json \
  --output /tmp/comparison-input.json
```

Checks reference source IDs explicitly, so provenance is expanded only where
the evidence check declares it.

Serve the output package through the read-only local API:

```bash
python3 skills/planforge/scripts/serve_planforge.py \
  --plan-dir output/<feature>
```

The service exposes `/api/health`, `/api/status`, `/api/project`, and
`/api/deviations`, plus repository and individual finding drill-down endpoints,
filtering by status/severity/owner/finding set, and synchronization state. It
also serves the package’s static HTML files. Use `--check` to validate the
dynamic payload without starting a server.

Open the widget in live mode when served by PlanForge:

```text
http://127.0.0.1:8080/parked-appraisal-signal-widget.html?live=1
```

Render or open a generic deviation detail page for any finding set and ID:

```bash
python3 skills/planforge/scripts/render_deviation_detail.py \
  --plan-dir output/<feature> \
  --finding-set <finding-set> \
  --deviation-id <deviation-id>
```

For the included TIAH fixture, open:

```text
http://127.0.0.1:8080/deviation-tiah-add-to-parked-dev-002.html?live=1
```

Opening the file directly, or omitting `live=1`, keeps the embedded static
snapshot behavior.

For local API protection and scoping, start the server with a bearer token and
project ID:

```bash
python3 skills/planforge/scripts/serve_planforge.py \
  --plan-dir output/<feature> \
  --auth-token "$PLANFORGE_TOKEN" \
  --project-id <linear-project-id>
```

API requests must send `Authorization: Bearer <token>`. Static file serving is
unchanged; workspace scoping is enforced when the snapshot contains a
`workspaceId`.

Pass the generated analysis to either read-only presentation renderer with
`--deviation-analysis` to populate its deviations panel. The renderer checks
that the analysis `planId` and `planVersion` match the frozen payload before
embedding it.

Checked-in example output:

- [Deviation analysis](output/parked-appraisal-signal-v2/deviations/tiah-add-to-parked/deviation-analysis.json)
- [Linear comment](output/parked-appraisal-signal-v2/deviations/tiah-add-to-parked/linear-comment.md)
- [Parked contract-drift analysis](output/parked-appraisal-signal-v2/deviations/parked-contract-drift/deviation-analysis.json)
- [Parked contract-drift Linear comment](output/parked-appraisal-signal-v2/deviations/parked-contract-drift/linear-comment.md)

## Fast path from chat

For an already-frozen Linear project, Codex should execute the commands directly and skip the planning conversation:

```text
Use $planforge fast path to regenerate machine plans for this frozen Linear project:
<Linear project URL>
Workspace root: <path containing the affected repositories>
```

```text
Use $planforge fast path to regenerate the local delivery widget for this frozen Linear project:
<Linear project URL>
PlanForge output: <path to output/<feature>>
```

Codex verifies the frozen `planId` and `planVersion`, runs the command, reports the generated paths, and surfaces missing repositories or drift. It does not repeat intake, solutioning, estimates, or freeze questions.

## Why it works

- One stable plan for humans, machines, and Linear.
- One feature identity across repos, tickets, PRs, and the widget.
- Local projections keep repo tasks self-contained.
- A frozen contract makes implementation bounded and repeatable.
- The widget turns cross-repo execution into a single tech-lead workflow.

## Install

1. Add this repository to the Codex marketplace.
2. Install the `planforge` plugin.
3. Start a thread and invoke `$planforge`.

The maintained skill is in [`skills/planforge`](skills/planforge); the packaged plugin is in [`plugins/planforge`](plugins/planforge).
