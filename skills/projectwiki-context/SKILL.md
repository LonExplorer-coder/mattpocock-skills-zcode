---
name: projectwiki-context
description: Change intelligence layer. Use before specing/ticketing/implementing a change to get trusted project-wide impact scope, related tests, and risk summary from the indexed codebase graph, and after implementing to verify the diff against the prepared session. Use when another skill needs to assess blast radius, find prior art, or validate that a change matches its expected impact.
---

# ProjectWiki Context

Provide trusted, indexed project-wide evidence for a specific change — before the code is written and again after it is done. This is the *third capability layer* alongside `/domain-modeling` (which guards "are the terms right?") and `/codebase-design` (which guards "is the interface deep enough?"). This skill guards "what does this change actually touch, and did the finished diff match that?"

The underlying service is **projectwiki** — a local-first change intelligence service that holds an indexed codebase graph and runs deterministic impact, design, and verification checks. It does **not** replace `/research`, `Explore` sub-agents, or `grep`; it gives *this specific change* an evidence-backed view of impact scope, related tests, risk, and design constraints that ad-hoc exploration cannot produce quickly or reliably.

If the project is not registered with projectwiki, or readiness reports `blocked`, fall back to `grep`/`Explore` and say so — see _When NOT to use_ below.

## The session handoff — the single thread that ties a change together

projectwiki centres on a **prepare session**: one call before coding, one call after. The `sessionId` returned by prepare is the evidence thread that `/to-spec`, `/implement`, and `/code-review` all carry forward. Treat it as load-bearing context, not an implementation detail.

```
/to-spec          → prepare_change → sessionId recorded in spec's "Further Notes"
       ↓
/implement        → reuses that sessionId, or re-prepares if none
       ↓
/code-review      → verify_change(sessionId, diff) → canAccept
```

Lose the sessionId and you lose the ability to verify "did the diff match the expected impact?" — that comparison only exists inside the session.

## Recommended sequence

Run these in order around the change. Not every change needs every step, but the prepare → verify bookend is the point of this layer.

### 1. Before a large change — check readiness

Call `projectwiki_get_project_readiness` (and, if impact or index quality looks uncertain, `projectwiki_get_index_coverage`). Treat the status as:

- `ready` — full codebase + Wiki evidence available.
- `partial_ready` — usable codebase evidence, incomplete Wiki semantics. Proceed; just know the Wiki layer is thin.
- `degraded` or `blocked` — see _When NOT to use_.

### 2. Before writing code — prepare the change

Call `projectwiki_prepare_change` with a concrete intent:

- `goal` — what the change is for, one line.
- `plannedAdd` / `plannedModify` / `plannedRemove` — the files you expect to touch, each with a one-line `reason`. Best-effort is fine; the impact analysis fills gaps.
- `expectedImpact` — the observable outcomes (e.g. "new API path is available").
- `riskConcern` — what you want to avoid (e.g. "do not leak tokens in traces").
- `constraints` — hard limits (e.g. "do not send full source to external providers").
- `successCriteria` — how you'll know it's done (e.g. "npm test passes").

**Keep the returned `sessionId`.** The handoff also gives you `canStartCoding`, blocking actions, related tests, related test groups, a risk summary, and lookup pointers — use these to sharpen the spec's seams and Implementation Decisions, not as a rubber stamp. `decision=needs_review` with `canStartCoding=true` means you may start coding while carrying the review items into the plan; it is **not** a hard pre-coding blocker.

### 3. During implementation — look up bounded evidence

Call `projectwiki_lookup_evidence` when you need a small, specific piece of evidence from the prepared session — by `path`, `symbol`, `risk`, `ref`, or `wikiRef`. Prefer this over re-grepping when the question is "what did the impact analysis say about this file / risk / symbol?" Exact path matches rank before broad peer evidence.

### 4. After implementing — verify the diff against the session

Call `projectwiki_verify_change` with the `sessionId` plus either explicit `changedFiles` (objects: `{ path, status }`) or `autoChangedFiles: true` to infer from the Git worktree. It checks the actual diff against the prepared expected impact, related tests, and risk evidence, and returns a `canAccept` decision, deterministic verification findings, Wiki sync status, and bounded source-shape summaries (exports, top-level function names, response keys — **not** function bodies).

Surface `canAccept` and any `requiredBeforeAccept` items in the review alongside the Standards and Spec axes — it is a third, evidence-backed line, not a reranking of the other two.

### 5. Human-readable report

When someone wants a shareable artifact, call `projectwiki_get_change_report` with the `sessionId` and `type: "prepare"` or `"verify"` for a Markdown report.

## When NOT to use

- **Project not registered** — if `projectwiki_get_project_readiness` errors or returns `blocked`, projectwiki is not usable for this project right now. Say so explicitly and fall back to `grep` / `Explore` / reading `CONTEXT.md` and `docs/adr/` directly. Do not silently skip the evidence step — say *why* you skipped it.
- **No codebase graph** — if readiness reports the codebase-memory index unavailable, the impact analysis has nothing to work on. Same fallback.
- **Trivial change** — a one-line typo fix does not need a prepare/verify bookend. Use judgement; the cost of a prepare call is low but not zero.
- **Not a change-scoped question** — projectwiki is not a general-purpose code search engine. For "how does auth work end-to-end?" use `/research` or `Explore`. Reserve projectwiki for "what does *this change* touch, and did the diff match?"

## Privacy contract

projectwiki is local-first and no-full-source by default. Tools pass project ids, file paths, evidence references, bounded excerpts, test metadata, and session ids — **not** full source, and **never** token values. Runtime tokens load from environment variables or `.env` and are redacted from reports, traces, and sessions. Do not work around this by pasting full source into an intent; the impact analysis works from paths and the indexed graph.

## How other skills call this layer

- **`/to-spec`** — in the "explore the repo" step, call `prepare_change` with the draft intent; feed its impact scope, related tests, and risk summary into the seams and Implementation Decisions. Record the `sessionId` in the spec's "Further Notes."
- **`/to-tickets`** — for wide refactors, use `prepare_change`'s impact scope to estimate blast radius and decide expand–contract batching; use `lookup_evidence` to enumerate call sites behind a seam.
- **`/implement`** — before writing code, ensure a prepare session exists (from `/to-spec`, or prepare one now). Keep the `sessionId`. Hand it to `/code-review` when done.
- **`/code-review`** — if a `sessionId` exists for the branch, run `verify_change` as a third evidence line and surface `canAccept` alongside the Standards and Spec reports.
- **`/tdd`** and **`/diagnosing-bugs`** — use `lookup_evidence` to pull indexed prior decisions, risks, and known-fragile areas; respect ADRs surfaced through the session.
- **`/improve-codebase-architecture`** — check `get_index_coverage`; missing graph nodes and symbol-only files are architecture-debt signals. Use `lookup_evidence` for design-check evidence from prior prepare sessions.
- **`/domain-modeling`** — when cross-referencing a user's claim against the code, `lookup_evidence` can surface what the indexed graph actually says about a path or symbol.
