# Diagram Guidelines

Generate a three-part Mermaid pack for each feature.

## 1. Architecture/context diagram
- Show the user-facing entry point, major frontend surfaces, backend services, data stores, and external systems.
- Keep this diagram structural. Do not overload it with field-level detail.
- Prefer `flowchart LR`.

Example skeleton:

```mermaid
flowchart LR
  User["User"]
  UI["Frontend surface"]
  API["Backend API"]
  DB["Primary datastore"]

  User --> UI
  UI --> API
  API --> DB
```

## 2. Sequence diagram
- Show the happy path first.
- Add alternate branches only when they materially affect design decisions.
- Prefer `sequenceDiagram`.

Example skeleton:

```mermaid
sequenceDiagram
  actor User
  participant UI as Frontend
  participant API as Backend API
  participant DB as Datastore

  User->>UI: Start action
  UI->>API: Submit request
  API->>DB: Persist change
  DB-->>API: Success
  API-->>UI: Updated response
  UI-->>User: Updated state
```

## 3. Contract/class detail
- Capture the main request/response or domain objects only after the high-level flow is confirmed.
- Keep this view conceptual until the user confirms concrete fields and wire shapes.
- Prefer `classDiagram`.

Example skeleton:

```mermaid
classDiagram
  class UploadRequest {
    +source
    +payload
  }

  class UploadResult {
    +status
    +summary
  }

  UploadRequest --> UploadResult
```

## Drafting rules
- Keep the first draft intentionally coarse.
- Separate current-state facts from proposed changes in the surrounding Markdown.
- Do not invent new columns, flags, enums, or storage fields before the user signs off on them.
- Revise all three diagrams together after confirmed solutioning decisions so they stay consistent.
