# mattpocock-skills (ZCode)

ZCode-compatible distribution of **[Matt Pocock's agent skills](https://github.com/mattpocock/skills)** for real engineering — grilling, spec/ticket flows, TDD, code review, domain modelling, and more.

This repo is a **mirror + layout adapter**. It does not modify skill content. It only reorganizes the directory structure so ZCode can discover and load the skills, which the upstream repo's layout currently prevents.

---

## Why this repo exists

The upstream [`mattpocock/skills`](https://github.com/mattpocock/skills) repo cannot be loaded by ZCode as-is. Three factors combine to break discovery:

| Factor | Upstream | ZCode expects |
|---|---|---|
| **Manifest location** | `.claude-plugin/plugin.json` | `.zcode-plugin/plugin.json` (preferred) |
| **`skills` field** | `["./skills/engineering/ask-matt", …]` (array) | `"skills"` (string = directory root) |
| **Directory depth** | `skills/<bucket>/<name>/SKILL.md` (nested) | `skills/<name>/SKILL.md` (flat) |

Every plugin that works in ZCode today (superpowers, gsd-core, figma, codex) uses the string form + flat layout. The upstream's own [ADR 0002](https://github.com/mattpocock/skills/blob/main/.agents/adr/0002-ship-as-a-claude-code-plugin.md) documents the same problem for Codex — both Codex and ZCode drop symlinks on install and only scan a single flat directory.

This repo fixes it by shipping a `.zcode-plugin/plugin.json` with `"skills": "skills"` and a flattened copy of the 23 promoted skills.

---

## Install

1. Open **ZCode → Settings → Plugin Management → Discover**
2. Click the **`+`** button
3. Enter this repo's GitHub URL
4. Find the **mattpocock-skills** card and click **Get**
5. Restart ZCode (or start a new session)
6. Type `/` in the input box — the skills appear under the **Skills** group

> The `projectwiki` MCP server is **not** bundled here. It carries machine-specific paths and isn't part of the portable skill set. Configure it separately via **Settings → MCP** if you need it.

---

## What's included

23 promoted skills from upstream. Skills marked **user** are invoked by typing `/name`; **model** skills can also be auto-invoked by the agent.

### Engineering (18)

| Skill | Type | What it does |
|---|---|---|
| `/ask-matt` | user | Router — picks the right skill or flow for your situation |
| `/grill-with-docs` | user | Sharpen an idea by interview, persisting to CONTEXT.md & ADRs |
| `/to-spec` | user | Turn a discussion thread into a buildable spec |
| `/to-tickets` | user | Split a spec into tracer-bullet tickets with blocking edges |
| `/implement` | user | Build one issue, driving `/tdd` then `/code-review` |
| `/wayfinder` | user | Chart a shared decision map for a huge, foggy effort |
| `/triage` | user | Move incoming issues through triage roles |
| `/setup-matt-pocock-skills` | user | One-time config of issue tracker, labels, doc layout |
| `/handoff` | — *(productivity)* | Compact a session into a markdown handoff file |
| `/tdd` | model | Red-green-refine, one slice at a time |
| `/code-review` | model | Two-axis review (Standards + Spec) of a diff |
| `/diagnosing-bugs` | model | Tight feedback loop first; fix with a regression test |
| `/domain-modeling` | model | Sharpen domain language; resolve overloaded terms; ADRs |
| `/codebase-design` | model | Deep-module vocabulary for designing a module's shape |
| `/prototype` | model | Throwaway code that answers one design question |
| `/research` | model | Background agent reads primary sources, leaves a cited file |
| `/projectwiki-context` | model | Read projectwiki context for the current project |
| `/resolving-merge-conflicts` | model | Work through merge conflicts methodically |
| `/improve-codebase-architecture` | model | Surface deepening opportunities; keep the codebase agent-friendly |

### Productivity (5)

| Skill | Type | What it does |
|---|---|---|
| `/grill-me` | user | Stateless interview (no codebase needed) |
| `/grilling` | model | The shared interview primitive both grill skills use |
| `/handoff` | user | Compact a conversation into a markdown file for a fresh session |
| `/teach` | user | Learn a concept over multiple sessions |
| `/writing-great-skills` | user | Reference for writing and editing skills well |

**Not included**: upstream's `misc/`, `personal/`, `in-progress/`, and `deprecated/` buckets are deliberately excluded — they are not part of the promoted set.

---

## Relationship to upstream

- **Upstream**: [`mattpocock/skills`](https://github.com/mattpocock/skills) by [Matt Pocock](https://www.aihero.dev)
- **This repo**: an adapter layer. It reorganizes layout and adds a ZCode manifest. **Skill content is copied verbatim** — no edits to SKILL.md or supporting files.
- **License**: MIT (same as upstream)
- All credit for the skills themselves belongs to Matt Pocock.

---

## Syncing from upstream

When upstream releases updates, pull them in:

```bash
# Latest main
./scripts/sync-from-upstream.sh

# Specific tag/commit
./scripts/sync-from-upstream.sh v1.3.0

# From a local checkout (no network needed)
./scripts/sync-from-upstream.sh --local ../skills

# Merge without wiping local additions
./scripts/sync-from-upstream.sh --keep v1.3.0
```

The script reads the upstream `.claude-plugin/plugin.json` `skills` array (the authoritative promoted list), copies each skill directory flat into `skills/<name>/`, bumps the version to match, and prints a `git diff --stat` for review. Then:

```bash
git add -A
git commit -m "sync upstream v1.3.0"
```

**Requirements**: `git`, `jq` (`brew install jq`).

---

## How it works

```
mattpocock-skills-zcode/
├── .zcode-plugin/plugin.json   ← ZCode manifest: { "skills": "skills" }
├── marketplace.json            ← ZCode marketplace declaration
├── skills/                     ← 23 flat skill dirs (real files, no symlinks)
│   ├── ask-matt/SKILL.md + agents/openai.yaml
│   ├── tdd/SKILL.md + mocking.md + tests.md + agents/openai.yaml
│   └── …
└── scripts/
    └── sync-from-upstream.sh   ← clone upstream → flatten → copy
```

ZCode scans `skills/<name>/SKILL.md` (single level). The flat layout + string manifest matches every known-working ZCode plugin. Symlinks are deliberately avoided — ZCode's install pipeline rewrites symlink targets against an ephemeral staging dir that gets deleted, breaking them (same behavior as Codex, documented in upstream ADR 0002).
