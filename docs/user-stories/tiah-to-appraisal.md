# User story: TIAH project to appraisal-signal delivery

## Story

As a developer, tech lead, or engineering manager, I want PlanForge to take me
from a frozen TIAH Linear project through implementation evidence and then into
the related appraisal-signal project, so that I can see what each project owns,
where the projects depend on one another, and which delivery decisions still
need attention—without creating a second Linear system.

## End-to-end flow

### 1. Start with TIAH

```mermaid
flowchart LR
    D[Developer<br/>confirms repository context] --> P[PlanForge<br/>reads project and asks staged questions]
    TL[Tech lead<br/>confirms scope, ownership, and design] --> P
    M[Manager<br/>confirms outcome and priorities] --> L[Linear<br/>canonical PRD and issues]
    L --> P
    P --> F[Frozen TIAH plan<br/>planId + planVersion]
    F --> D2[Developer projections]
    F --> T2[Tech-lead project scope]
    F --> M2[Manager-visible delivery baseline]
```

**Role win:** Developers get bounded work, tech leads get a confirmed contract,
and managers get a stable baseline without PlanForge becoming another planning
system.

#### How this stage is used

The developer or tech lead opens a Codex thread with the TIAH Linear project
and the repositories that are actually in scope. PlanForge treats that prompt
as the start of a staged planning conversation, not as permission to infer the
whole implementation. It reads the project context, asks the missing scope and
ownership questions, and waits at each confirmation gate.

The team uses this stage to turn a product-level Linear project into a shared
technical contract:

- The developer confirms which repositories they will change and receives a
  repository-local execution projection with acceptance criteria and
  non-goals.
- The tech lead confirms ownership boundaries, dependencies, and the design
  direction before the plan is frozen.
- The manager confirms the intended outcome and can see the baseline that later
  delivery evidence will be measured against.

#### What the stage produces

The result is a frozen plan with a stable `planId` and `planVersion`, central
control-plane state, repository-local projections, and the first project
delivery view. The SQLite state is project-scoped so the plan can accumulate
evidence and status history without becoming a second issue tracker.

#### Why this feature exists

The planning problem is not only that requirements are incomplete. It is that
different roles otherwise reconstruct different versions of the work from
Linear, repository code, and conversation history. The staged questions and
freeze boundary make the shared decision explicit before PlanForge begins
comparing implementation evidence.

The user starts a new Codex thread and provides the TIAH Linear project and its
confirmed repositories:

```text
Use $planforge.

Linear project:
https://linear.app/openlane/project/leads-only-add-to-parked-when-a-user-chooses-it-b88791990c4e/overview

Affected repositories:
- <confirmed TIAH repository paths>

Guide me through the questions until the TIAH plan is frozen.
```

#### How the product evolved through this flow

This is the same TIAH journey described as the evolution from the original
PlanForge plugin to PlanForge 2.0 and then to the tech-lead control plane. Each
step exists because the previous version solved one part of the delivery
problem and exposed the next one.

##### 1. Read the TIAH PRD and linked context — v1 intake

The first version began with a prompt containing a Linear project URL. PlanForge
read the project description, linked issues, documents, and obvious
dependencies so the conversation started from the team's existing product
context instead of a blank technical brief.

The important design decision was to make Linear the input and canonical plan,
not something PlanForge re-created locally. The outcome was a confirmed
feature inventory: what the project is trying to deliver, which questions are
still open, and which decisions cannot safely be inferred by the agent.

This is the developer entry point, but it also gives the tech lead and manager
a shared vocabulary before repository work begins.

##### 2. Confirm repositories and ownership — v1 scope boundary

The next gap was that a Linear project does not, by itself, tell an execution
agent which checkouts are authoritative or who owns each part. PlanForge asks
the user to confirm the affected repositories and frontend/backend ownership
before inspecting code.

For the TIAH example, this prevents the agent from quietly expanding scope to
unrelated services. The developer gets a bounded workspace, the tech lead can
review ownership and cross-repository dependencies, and the manager can trust
that later progress is measured against the repositories that were actually
committed.

##### 3. Refine and freeze the feature plan — v1 confirmation gate

PlanForge then turns the rough Linear story into a feature-by-feature technical
plan. It asks the staged questions about behavior, contracts, ownership,
failure handling, and non-goals, presents the refined findings, and waits for
explicit confirmation before freezing.

The freeze is the first durable boundary in the product. It creates the
canonical `planId` and `planVersion` that every later artifact must carry. The
outcome is not code; it is an implementation-ready decision record that the
developer can execute and the tech lead can later compare against reality.

##### 4. Write repository-local execution projections — v1 machine plan

Once the plan is frozen, v1 translates the shared plan into projections for
each confirmed repository. Each projection contains the repository's role,
implementation slice, dependencies, acceptance-criteria mapping, ticket pack,
and non-goals.

This was the first answer to the cross-repository execution problem: a
developer working in `seller-service` does not need to reopen the entire
PlanForge workspace to know what that repository owns. The projections are
copies of the central decision, not competing plans, and retain the same
`planId` and `planVersion` for traceability.

##### 5. Create a project-scoped control plane and SQLite state — v2 foundation

Static generated plans were useful, but they could not remember delivery state.
PlanForge 2.0 introduced a project-scoped `.planforge` workspace and SQLite
store. The TIAH run receives its own state; the later appraisal run receives a
different state. The database records the project identity, plan version,
evidence runs, deviations, status history, and local approval state.

This is where PlanForge became a control plane rather than only a plan
generator. The state is deliberately local and project-scoped: teams can share
the `.planforge` folder if they choose, while Linear remains the canonical
planning system and no parallel issue tracker is created.

##### 6. Collect read-only repository, Linear, and PR evidence — v2 evidence layer

The frozen plan says what should happen; the control plane needs to know what
is happening. v2 added separate read-only evidence adapters for repository
state, Linear snapshots, and linked pull requests. PlanForge validates that
the sources belong to the frozen project and only accepts declared repository
and PR relationships.

The developer gets concrete implementation evidence, the tech lead gets a
traceable comparison set, and the manager gets progress and review signals
with provenance. No adapter changes source repositories or posts to Linear.

##### 7. Detect the TIAH recovery gap — v2 deterministic deviation analysis

With the plan and evidence in one normalized shape, PlanForge can compare
intent with implementation. The TIAH example produces `DEV-002`, the recovery
gap identified from the evidence set. The finding includes the expected
behavior, actual evidence, impact, recommended action, owner, severity, and
links back to the source records.

This is the key shift from a dashboard that reports activity to a delivery
surface that explains risk. The comparison is deterministic and rule-driven,
so the same frozen plan and evidence produce the same finding and can be
regenerated into a new audit run.

##### 8. Show the deviation as a lifecycle state — v2 delivery status

An identified deviation is not automatically resolved just because someone
looked at it. v2 added explicit statuses such as `open`, `acknowledged`,
`resolving`, `resolved`, and `stale`, together with valid transition rules,
freshness checks, and status history.

For TIAH, the recovery gap is shown as `resolving` with its evidence and
recommended action. The developer can understand what remains, the tech lead
can see whether the finding is moving, and the manager can distinguish active
risk from completed or stale information.

##### 9. Add tech-lead proposal and approval — control-plane governance

The next product question was who is allowed to change delivery state. The
control plane therefore separates proposing a transition from approving it.
The tech lead selects a valid next status, records a reason, and submits the
proposal. A separate approval action commits the local status update and audit
event; invalid transitions are rejected.

This turns the dashboard from read-only reporting into a governed delivery
workflow while keeping the boundary local. It does not pretend that a local
approval is a Linear product decision, and it does not let an agent silently
rewrite project state.

##### 10. Prepare a Linear handoff without automatic posting — v2 trust boundary

Finally, PlanForge prepares a reviewable Linear handoff containing the finding,
canonical project reference, evidence links, warnings, and recommended action.
The handoff is an explicit proposal; automatic posting remains disabled unless
the human chooses to take that action.

This completes the v1-to-v2 evolution. v1 made a Linear plan executable across
repositories. v2 added evidence, deviation analysis, persistence, dynamic
project views, and controlled local decisions. The tech-lead control plane now
connects those capabilities without becoming a parallel Linear: Linear owns
the plan and external record, while PlanForge owns the developer execution
projection and evidence-backed delivery coordination.

### 2. Continue with appraisal signal

```mermaid
flowchart LR
    L[Linear appraisal project] --> P[PlanForge<br/>fast path validates frozen identity]
    P --> E[Evidence adapters<br/>repo + PR + Linear snapshots]
    E --> C[Deterministic comparison]
    C --> D[DEV-001<br/>contract drift]
    D --> TL[Tech lead<br/>reviews evidence and proposes action]
    D --> M[Manager<br/>sees risk, blocker, and forecast impact]
    D --> Dev[Developer<br/>gets exact repository correction]
```

**Role win:** The same project view turns a cross-repository mismatch into a
developer action, a tech-lead decision, and a manager-readable delivery risk.

#### How this stage is used

After the appraisal project is frozen, the user runs the fast path with its
Linear project URL, plan version, affected repositories, and workspace root.
This is intentionally a second project-scoped run: it validates the existing
frozen identity and regenerates the delivery surfaces without reopening the
planning conversation.

PlanForge then assembles a read-only evidence set from the confirmed sources:

- Repository evidence shows what the code currently serializes and where the
  request model is implemented.
- Pull-request evidence shows implementation and review state.
- Linear evidence provides the frozen contract and project context.
- The comparison engine normalizes these sources and emits a deterministic
  finding instead of relying on a subjective dashboard summary.

The developer uses the finding to locate the exact correction—in this case,
aligning `seller-ui` with the canonical `inventoryFilter` contract. The tech
lead inspects the evidence, recommended action, and valid status transitions
before proposing a local update. The manager sees the same finding as a
delivery risk with project, blocker, review, and forecast context rather than
as an unexplained red indicator.

#### What the stage produces

The output is a live, project-scoped delivery view containing repository
progress, PR and review evidence, phases, blockers, ETA, deviations, evidence
links, and the status history for each finding. `DEV-001` is not merely a
static report: it can move through the controlled lifecycle, with approval
required for the transition and the audit trail retained in the local control
plane.

#### Why this feature exists

Frozen plans describe intended behavior, but they do not prove that multiple
repositories implemented the same contract. The evidence adapters and
deterministic comparison layer make drift visible early while preserving a
clear boundary: PlanForge diagnoses and coordinates; developers change code;
Linear remains the canonical planning system.

The user then starts a second project-scoped PlanForge run:

```text
Use $planforge fast path for this frozen Linear project.

Linear project:
https://linear.app/openlane/project/leads-parked-appraisal-signal-clarity-01b0ecc97afa/overview

Frozen plan version:
v2

Affected repositories:
- leads-service
- seller-service
- seller-ui

Workspace root:
<workspace root containing the repositories>

Regenerate the project delivery view and initialize the control plane.
Do not change the frozen plan or write to Linear.
```

PlanForge creates a separate appraisal project workspace and then:

#### How the appraisal story demonstrates the v2/control-plane evolution

##### 1. Verify the frozen appraisal identity — repeatability

The fast path starts by checking the Linear project, `planId`, and requested
`planVersion`. This is the operational form of the v1 freeze boundary: the
delivery view must be generated from the exact plan the team approved, not from
an accidentally newer local file or an unversioned project description.

The outcome is a reproducible run. A developer can regenerate the same project
view, a tech lead can compare runs, and a manager can trust that the progress
summary refers to the approved appraisal scope.

##### 2. Reuse or create the appraisal SQLite state — project persistence

PlanForge resolves the appraisal project directory and opens its project-scoped
SQLite store. If this is the first run, it initializes the state; if it is a
later run, it preserves the existing findings, status history, evidence
freshness, and approvals.

This is the practical difference between a generated HTML page and a control
plane. The page can be regenerated, but the delivery decision history belongs
to the project state and is not lost when the view is refreshed.

##### 3. Regenerate projections and the tech-lead view — dynamic delivery

The fast path regenerates the repository projections for `leads-service`,
`seller-service`, and `seller-ui`, then builds the shared project view from the
same plan identity. The dashboard is no longer a hand-authored feature page:
it is a generic renderer over project data.

The developer sees the repository-specific execution slice; the tech lead sees
one connected project view; the manager sees the same delivery facts at a
higher level. This is the feature that turns the earlier machine plan into an
operational surface.

##### 4. Read and normalize appraisal evidence — evidence-backed status

The run collects repository, pull-request, and Linear evidence through the
read-only adapters. Each source is normalized with provenance and checked
against the frozen plan before comparison.

That separation matters: repository code can show implementation reality, PRs
can show review state, and Linear can show intended behavior. PlanForge joins
those signals for analysis without claiming ownership of any source system.

##### 5. Detect `DEV-001` contract drift — cross-repository comparison

The comparison identifies that the active `seller-ui` request model uses
`parkedStatus` while the frozen Seller Service contract defines
`inventoryFilter`. PlanForge records this as `DEV-001`, with expected behavior,
actual evidence, impact, recommendation, and source links.

The developer receives a precise correction instead of a generic “integration
failed” warning. The tech lead can verify that the finding is a contract
boundary issue, while the manager can understand the release risk before the
repositories drift further.

##### 6. Show progress, reviews, blockers, phases, and ETA — one project view

The dashboard combines the finding with repository health, PR state, review
signals, blockers, phases, and forecast data. This is why the view belongs at
the project level: the mismatch may be implemented in one repository but its
impact is cross-repository.

The result is a tech-lead view of delivery, not another Linear board. Linear
continues to represent product scope and issues; PlanForge explains how that
scope is behaving across implementation boundaries.

##### 7. Expose valid transitions and approval-gated updates — governed action

The finding exposes only the lifecycle transitions allowed by the current
state. The tech lead can propose a transition with a reason, but the control
plane requires the approval action before changing the durable status.

This makes “resolving” meaningful. It is a recorded delivery decision tied to
evidence and an actor, not a mutable label in a static JSON file. Rejected or
invalid changes remain visible as part of the local audit history.

##### 8. Preserve evidence links and prepare the handoff — traceability

Every finding keeps its links back to the relevant Linear project, issue or
document, repository evidence, and pull request. PlanForge can prepare a
Linear-ready handoff, but it does not silently post it.

The final outcome is a closed loop: the frozen plan defines intent, repository
and PR evidence describe reality, the dashboard makes the difference legible,
the tech lead governs the local delivery state, and a human decides whether
the resulting handoff should become an external Linear update.

### 3. Connect the projects without merging them

```mermaid
flowchart TB
    subgraph TIAH[TIAH project scope]
        TPlan[Frozen TIAH plan]
        TDev[DEV-002 recovery finding]
        TPlan --> TDev
    end
    subgraph APP[Appraisal project scope]
        APlan[Frozen appraisal plan]
        ADev[DEV-001 contract finding]
        APlan --> ADev
    end
    TDev -. related evidence / provenance .-> ADev
    TL[Tech lead] --> TDev
    TL --> ADev
    M[Manager] --> TIAH
    M --> APP
    D[Developer] --> TDev
    D --> ADev
```

**Role win:** Teams can reason across related work while each project keeps its
own plan identity, audit history, status, and approval boundary.

#### How this stage is used

The team opens either project view and follows a related finding or evidence
link into the other project. PlanForge records the relationship as provenance:
the reviewer can see that an appraisal observation is informed by TIAH context,
while the finding itself remains owned by the appraisal plan.

This gives each role a different but consistent use:

- The developer follows only the repository projection for the active project,
  then uses related-project context to understand a dependency.
- The tech lead compares the two findings, checks whether the relationship is
  evidence or an actual dependency, and keeps status changes within the right
  project scope.
- The manager gets a portfolio-level explanation of how the projects relate
  without being given a misleading merged progress number.

#### What the stage produces

The result is traceable cross-project context with two independent control
planes: separate frozen plans, SQLite state, evidence sets, status histories,
approval boundaries, and Linear handoff targets. A related-plan warning is
visible when provenance exists, and no finding is silently reparented.

#### Why this feature exists

The projects are related in the real delivery story, but they are not the same
planning unit. Merging them would blur ownership, make status ambiguous, and
turn PlanForge into a parallel Linear. Keeping scopes separate while exposing
provenance gives teams the useful part of cross-project reasoning without
creating a competing source of truth.

TIAH and appraisal signal remain separate Linear projects and separate
PlanForge control-plane scopes:

```text
TIAH Linear project
  └── TIAH frozen plan + TIAH evidence + DEV-002

Appraisal Linear project
  └── Appraisal frozen plan + appraisal evidence + DEV-001
```

If appraisal evidence references TIAH, PlanForge records that as related-plan
provenance and warns the reviewer. It does not silently copy TIAH findings into
the appraisal plan or create a combined project.

## Outcome by role

### Developer

Receives repository-local plans, acceptance criteria, dependencies, and
non-goals for both projects without needing to reconstruct the cross-repository
context manually.

### Tech lead

Can move from the TIAH recovery finding to the appraisal contract-drift finding,
inspect evidence, propose valid status changes, and approve local control-plane
updates with an audit trail.

### Engineering manager

Gets two project-scoped delivery views with clear project identity, progress,
review state, blockers, deviations, and evidence-backed risks—without treating
PlanForge as another issue tracker.

## Acceptance criteria

- TIAH and appraisal use separate `planId`/`planVersion` scopes.
- Each project receives its own central `.planforge/projects/<planId>/` workspace.
- Repository-local projections carry only the relevant project plan.
- Related-project evidence produces a provenance warning.
- `DEV-002` and `DEV-001` remain attached to their originating projects.
- Status changes require valid transitions and approval.
- No Linear write occurs without explicit human approval.
- The same generic PlanForge skill supports both projects without feature-specific
  branches or hardcoded TIAH/appraisal logic.
