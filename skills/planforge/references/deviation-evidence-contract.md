# Deviation evidence contract

Deviation analysis consumes a frozen central `execution-plan.yaml` plus a JSON
evidence document. The evidence document is an input artifact, not a second
plan and not a Linear replacement.

## Root shape

The root may be one finding object or an array of finding objects. Each finding
must contain:

- `id`, `category`, `severity`, `status`, `summary`, and `owner`
- `expected`, `actual`, and `recommendation`
- a non-empty `evidenceLinks` array with `{label, url}` objects

Optional fields are preserved for auditability:

- `planId` identifies the frozen plan the finding claims to describe.
- `impact` is an array of user-visible consequences.
- `evidenceSources` lists local or repository-relative source paths.
- `evidenceRecords` provides typed provenance records.

## Typed evidence records

`evidenceRecords` is an optional array. Each record requires `kind` and
`locator`. Supported kinds are:

| Kind | Locator | Optional fields |
| --- | --- | --- |
| `linear` | Linear URL or identifier | `url`, `title` |
| `pull_request` | PR URL or number | `url`, `repository`, `title` |
| `repository` | repository-relative path or identifier | `repository`, `path`, `ref` |
| `local` | absolute or workspace-relative path | `path`, `line` |

Unknown fields are retained. Unknown kinds are rejected so evidence cannot be
silently misclassified.

If a finding's `planId` differs from the analyzed frozen plan, PlanForge keeps
the finding but emits a provenance warning requiring confirmation before the
comment is posted to Linear.
