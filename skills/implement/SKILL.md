---
name: implement
description: "Implement a piece of work based on a spec or set of tickets."
disable-model-invocation: true
---

Implement the work described by the user in the spec or tickets.

Before writing code, ensure a projectwiki prepare session exists — check the spec's "Further Notes" for a `sessionId` (put there by `/to-spec`), or run `projectwiki_prepare_change` now via `/projectwiki-context` if none. Keep the `sessionId`; `/code-review` will use it to verify the diff against the prepared impact. If projectwiki is not registered for this project, skip this and proceed.

Use /tdd where possible, at pre-agreed seams.

Run typechecking regularly, single test files regularly, and the full test suite once at the end.

Once done, use /code-review to review the work.

Commit your work to the current branch.
