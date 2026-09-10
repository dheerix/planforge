# Execution Plan Contract

Use this contract when a feature reaches the final freeze stage. The central execution plan is a machine-readable projection of the confirmed feature decisions. Linear remains the canonical planning hub; repository plans are scoped projections and must not introduce independent shared decisions.

## Identity and versioning

- `planId` is stable for the feature across all repositories.
- `planVersion` increments whenever a frozen shared decision, scope item, dependency, or acceptance criterion changes.
- Every central and repository-scoped artifact must carry the same `planId` and `planVersion`.
- A repository projection with a different version is stale and must be regenerated.
- `schemaVersion` changes only when the execution-plan contract changes.

## Central plan versus repository projection

The central plan contains the complete cross-repository feature contract. A repository projection contains only the work owned by that repository plus the shared decisions, dependencies, acceptance criteria, workflow phases, skills, and gates needed to execute that work.

Each projection must identify:

- its repository
- owned work
- consumed work or contracts
- acceptance criteria it implements
- required skills and trust gates
- dependencies on other repositories

## Repository-local delivery

When a confirmed workspace is available, PlanForge writes the repository
projection and its ticket pack into the affected repository:

```text
<repository>/.planforge/<planId>/execution-plan.yaml
<repository>/.planforge/<planId>/tickets.md
```

These files are intended to be committed with the repository. They are the
primary execution input for Codex tasks working inside that repository, so
those tasks do not need the PlanForge checkout or central output directory.
The files are generated from the same frozen manifest as the central plan and
must retain the same `planId` and `planVersion`.

## Required semantic rules

- Every acceptance criterion has at least one owning repository and a verification method.
- Every cross-repository dependency has a source repository, target repository, and reason.
- Every ticket maps to a repository-owned plan item.
- Required workflow phases are explicit and ordered.
- Exceptions are explicit; an empty `exceptions` list means no exception was approved.
- A frozen plan records confirmation metadata and sets `decisionsImmutable: true`.

## Workflow defaults

The default standard workflow is:

```text
requirements → planning → implementation → review → QA
```

If QA or review causes implementation changes, review must run again before QA is considered complete.

## Regeneration rule

When the canonical Linear plan changes after freeze:

1. Increment `planVersion`.
2. Update the central execution plan.
3. Regenerate every repository projection and ticket pack.
4. Re-run validation before execution resumes.
