# PlanForge MVP current state

Status: archaeological description of the imported MVP at Phase 0. This
document records the implementation as it exists; it is not a target
architecture.

## System shape

The MVP is primarily a Codex skill backed by deterministic Ruby and Python
scripts. The Codex interaction gathers Linear context, stages human
confirmation, and assembles a normalized JSON freeze manifest. Scripts then
generate and validate frozen YAML execution plans, repository projections,
ticket packs, evidence comparisons, and local HTML views.

```text
Linear project/docs/issues
          |
          | read and interpreted by Codex through the PlanForge skill
          v
confirmed conversational decisions
          |
          | assembled by Codex
          v
freeze-manifest.json
          |
          | Ruby generation + validation
          v
central execution-plan.yaml + per-repository projections + tickets.md
          |
          +--> copied into affected repositories under .planforge/<planId>/
          |
          +--> compared with Linear, local Git, and PR evidence snapshots
          |       |
          |       v
          |    deterministic deviation JSON + Linear-ready Markdown
          |
          +--> static HTML and local read-only dashboard/API
```

There is no application package manager, web framework, or long-running
orchestration runtime in the repository. Ruby and Python standard-library
programs communicate through files and command-line arguments.

## Codex and plugin relationship

`skills/planforge/` is the maintained skill source. Its `SKILL.md` is both the
user interaction contract and the orchestration layer: it tells Codex how to
read Linear, ask staged confirmation questions, inspect confirmed repositories,
construct planning artifacts, freeze a feature, invoke scripts, and offer a
browser handoff. The probabilistic parts of the MVP—requirements
interpretation, ambiguity discovery, architecture proposals, ticket slicing,
estimation, and manifest assembly—therefore live in Codex behavior directed by
this prompt document rather than in an application service.

`plugins/planforge/` is the installable Codex plugin. Its
`.codex-plugin/plugin.json` advertises PlanForge 2.0.0 and points at the packaged
skill copy. `skills/planforge/agents/openai.yaml` declares a Linear MCP tool
dependency. `.agents/` contains another distributable skill copy and a local
marketplace descriptor. The foundation suite requires the maintained,
packaged, and `.agents` copies to be byte-identical.

This means Codex is currently more than a replaceable caller: it supplies the
interactive workflow, reasoning, tool access, normalized manifest creation,
and command orchestration. The deterministic scripts can run independently
once their structured inputs exist, but the repository has no engine-neutral
service that performs the pre-freeze workflow.

## Linear relationship

The MVP explicitly treats Linear as canonical for the product plan, scope,
priority, commitments, project identity, documents, and issues. PlanForge is
described as “Linear's developer execution layer.” This boundary appears in
the README, skill instructions, execution-plan contract, generated plans, and
handoff payloads.

The Codex skill expects to read Linear through the declared Linear MCP
dependency. The scripts themselves do not call the Linear API:

- `collect_linear_evidence.rb` validates and normalizes a supplied Linear JSON
  snapshot against `canonicalPlan` in the frozen YAML.
- `prepare_linear_handoff.rb` requires `canonicalPlan.system: linear` and a
  Linear project URL, then creates a reviewable `linear-handoff.json`.
- `analyze_deviations.rb` generates `linear-comment.md` but never posts it.
- External writes remain explicit, human-controlled actions; no script in the
  baseline creates or updates a Linear issue.

The Linear assumption is structural, not merely naming. Several validators and
handoff scripts reject plans whose canonical system is not `linear`, and the
generator defaults a missing `canonicalPlan` to Linear.

## Plan generation

The normalized JSON input accepted by `generate_execution_plans.rb` contains a
stable `planId`, positive `planVersion`, feature and scope data, repositories,
shared decisions, dependencies, workflow phases, acceptance criteria,
artifacts, estimates, exceptions, and repository ticket slices.

Generation writes:

```text
<output-dir>/
├── execution-plan.yaml
└── repositories/
    └── <repository-slug>/
        ├── execution-plan.yaml
        └── tickets.md
```

The central YAML retains the complete plan. Each repository YAML contains the
same plan identity and shared context, exactly one projected repository, only
that repository's acceptance criteria, and dependencies in which it
participates. Ticket Markdown is selected by repository ID.

When `--repository-root` is supplied, the generator also writes the projection
and ticket pack into each configured checkout at
`<repo>/.planforge/<planId>/`. Repository paths must be relative to the
workspace root and cannot escape it. A missing checkout fails generation unless
`--skip-missing-repositories` is explicitly supplied.

## Freeze semantics and manifests

The human freeze gate lives in the Codex skill instructions. Codex must obtain
explicit confirmation of scope, repositories, decisions, dependencies,
acceptance criteria, workflow, estimates, and exceptions before assembling the
manifest or invoking the freeze command.

`freeze_execution_plan.rb` is the deterministic freeze boundary. It invokes
generation, saves the normalized input as `freeze-manifest.json`, validates
every YAML file, and validates the central/projection set. A frozen plan must
have `status: frozen` and `freeze.decisionsImmutable: true`. With `--force`, it
builds in a sibling temporary directory and replaces the old output only after
successful validation, retaining the prior output on failure where possible.

The manifest is both the generator input and the regeneration record. It is
not authored by the user in the intended workflow. `regenerate_machine_plan.rb`
prefers a saved manifest and reruns the freeze path; for legacy packages with
only generated YAML, it validates the archive and synchronizes existing
projections into repositories. A material post-freeze plan change is described
as requiring a new `planVersion` and regeneration. The baseline does not yet
persist immutable plan versions in a dedicated PlanForge plan store.

## Validation

Validation is schema-like Ruby code rather than JSON Schema or a typed domain
library.

`validate_execution_plan.rb` checks required root keys, frozen status, positive
version, non-empty unique repositories, workflow phases, exceptions,
`decisionsImmutable`, and unique acceptance criteria with verification methods.

`validate_execution_plan_set.rb` checks the central plan and all projections as
one unit. It verifies plan identity/version equality, one projection per
repository, repository ownership of acceptance criteria, coverage of all
criteria, and fidelity of dependency IDs, endpoints, and reasons. Tests include
negative cases for stale versions, missing and duplicate projections,
incorrect criterion ownership, and unknown dependencies.

Separate validators cover deviation transitions, deviation status history, and
evidence freshness. `test_all.rb` runs the foundation, execution-plan-set,
workspace-discovery, and workspace-server suites.

## Evidence collection and deviation detection

Evidence is snapshot-oriented:

- `collect_linear_evidence.rb` normalizes supplied Linear project, document,
  issue, and comment JSON.
- `collect_pull_request_evidence.rb` normalizes supplied PR JSON and verifies
  repositories against the plan. GitHub URLs are data; the script has no
  GitHub client.
- `collect_repository_evidence.rb` runs local `git` commands in repository
  paths to capture branch, head commit, dirty state, and changed files.
- `build_comparison_input.rb` combines normalized sources with proposed checks
  while enforcing matching plan identity and version.

`analyze_deviations.rb` and `compare_plan_evidence.rb` apply deterministic,
data-driven categories from `references/deviation-rules.json`. Findings retain
expected/actual values, severity, lifecycle status, owner, impact,
recommendation, links, and typed evidence provenance. Related-plan evidence is
retained with a warning rather than silently attributed to the frozen plan.
`regenerate_deviation_analysis.rb` records source hashes and recreates the
analysis and Linear handoff without changing the plan.

Deviation lifecycle values and allowed transitions are defined in JSON
references and repeated in the state recorder. The flow detects and presents
drift; it does not modify the frozen plan automatically.

## State and databases

Generated plans, manifests, snapshots, analysis JSON, Markdown, and HTML remain
file-backed. Operational control-plane state is stored in SQLite under a user
workspace, not in this source repository:

```text
<workspace>/.planforge/
├── workspace.sqlite3
└── projects/<planId>/
    ├── project.json
    └── state/planforge.sqlite3
```

`initialize_project_workspace.py` creates the project database and tables for
project identity, evidence snapshots, deviations, deviation events, approval
requests, synchronization runs, and audit events. Reinitialization is
idempotent only for the same `planId` and `planVersion`; a version conflict is
rejected. It also writes a local `.gitignore` for SQLite database, WAL, and SHM
files.

`record_control_plane_state.py` accepts explicit operations for evidence,
deviations, deviation status changes, approval requests/transitions, sync runs,
and audit events. It validates plan version, status transitions, and the rule
that approval must come from a human/user actor. It records external-action
results but does not perform those actions.

`discover_workspace.py` scans project directories, validates their metadata
against project SQLite state, reads dashboard snapshots, and updates the
workspace registry. The workspace database is an index; project databases and
file artifacts remain separate.

## Dashboard and API

The presentation layer consists of HTML templates plus Python renderers:

- `render_frozen_output_html.py` embeds a frozen-output JSON payload into a
  standalone plan view.
- `render_project_widget.py` embeds `project-widget-input.json` into the project
  delivery dashboard.
- `render_deviation_detail.py` renders one finding from a named finding set.
- `serve_frozen_output.py` serves one generated HTML file locally.

`serve_planforge.py` is a standard-library, project-scoped local HTTP server.
It loads the checked-in/file-backed package, optionally overlays current
deviation state from SQLite, serves the static dashboard, and exposes read APIs
for status, project data, repositories, deviations, and deviation details.
It supports an optional bearer token and project/workspace scoping, but is
documented and implemented as a local server rather than a production identity
or authorization boundary.

`serve_workspace.py` serves the workspace launcher and discovery output. It
restricts which files below a project can be served and supports an optional
bearer token. Both servers bind to `127.0.0.1` by default.

## Checked-in scenarios and repository projections

`output/shopflow-order-fulfillment-v2/` is a complete three-repository synthetic
example with central and repository plans, ticket packs, deviation analyses,
Linear handoff artifacts, and HTML views. Fixtures such as
`deviation-inventory-reservation-recovery.json` preserve the fictional ShopFlow
scenario. All identities, URLs, repositories, tickets, and requirements in the
package are demonstration data; the deviation rules and generation code do not
branch on the example domain.

Repository projections are deliberately consumable without the PlanForge
checkout. In the MVP narrative they are execution inputs for Codex agents,
while the central output is the complete archive and regeneration source.

## Important implementation locations

| Location | Current responsibility |
| --- | --- |
| `skills/planforge/SKILL.md` | Codex-led interaction and orchestration workflow |
| `skills/planforge/references/` | Plan, freeze, evidence, status, and workflow contracts |
| `skills/planforge/assets/` | Markdown, YAML, dashboard, launcher, and detail templates |
| `generate_execution_plans.rb` | Central plan, projection, and ticket generation |
| `freeze_execution_plan.rb` | Generation, manifest persistence, and validation boundary |
| `regenerate_machine_plan.rb` | Manifest-based or legacy-package regeneration |
| `validate_execution_plan*.rb` | Individual and cross-projection invariants |
| `collect_*_evidence.rb` | Linear/PR snapshot normalization and local Git collection |
| `analyze_deviations.rb` / `compare_plan_evidence.rb` | Deterministic finding production |
| `initialize_project_workspace.py` / `record_control_plane_state.py` | Project SQLite schema and mutations |
| `discover_workspace.py` | Workspace registry discovery and summaries |
| `render_*.py` / `serve_*.py` | Static views and local HTTP/API surfaces |
| `scripts/fixtures/` and `output/` | Regression inputs and real-world baseline outputs |
| `plugins/planforge/` and `.agents/` | Byte-identical distribution copies |

All script paths in the table are relative to `skills/planforge/scripts/`.

## Current coupling points

| Coupling | Where it appears | Practical effect |
| --- | --- | --- |
| Linear | Skill workflow, plugin dependency, `canonicalPlan`, generator default, collectors, handoff validators, docs | A non-Linear canonical source cannot be represented end-to-end without changing core scripts and prompts. |
| Codex | `SKILL.md`, plugin manifest/default prompts, manifest assembly, staged reasoning and command invocation | Pre-freeze planning and orchestration do not have an engine-neutral API or persisted workflow. |
| GitHub | PR fixture URLs and PR-shaped evidence fields | PR collection expects supplied snapshots and GitHub-style URLs; there is no source-control adapter interface or live GitHub client. |
| Local Git/filesystem | Repository evidence shells out to `git`; repository paths are resolved below one workspace root; state, plans, and HTML are local files; APIs bind locally | Remote repositories, alternate VCS systems, object storage, multi-host execution, and hosted service operation are outside the baseline. |
| Packaging copies | Source skill is duplicated under plugin and `.agents` directories | Any change must be synchronized byte-for-byte or the foundation suite fails. |
| Schema duplication | Plan/status rules are enforced across scripts, JSON references, templates, and prompt text | Invariants can drift because there is no single typed Plan IR implementation. |

The baseline therefore already has a useful deterministic boundary after a
manifest exists, but ownership before that boundary and canonical authority are
still explicitly Linear-and-Codex-shaped.
