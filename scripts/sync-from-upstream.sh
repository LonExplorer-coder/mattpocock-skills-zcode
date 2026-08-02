#!/usr/bin/env bash
#
# sync-from-upstream.sh — pull Matt Pocock's promoted skills into this ZCode-compatible repo.
#
# The upstream repo (mattpocock/skills) stores skills in bucketed subdirectories
# (skills/engineering/<name>, skills/productivity/<name>) and declares the promoted
# subset via an array in .claude-plugin/plugin.json. ZCode only scans a single flat
# skills/ layer, so this script flattens the promoted set into skills/<name>/.
#
# It copies REAL files (not symlinks — ZCode drops symlinks on install, same as
# Codex). Run it whenever you want to pull upstream changes, then review the diff
# and commit.
#
# Usage:
#   ./scripts/sync-from-upstream.sh              # track latest main
#   ./scripts/sync-from-upstream.sh v1.3.0       # track a specific tag/branch/commit
#   ./scripts/sync-from-upstream.sh --local DIR  # sync from a local clone instead of GitHub
#   ./scripts/sync-from-upstream.sh --keep       # don't wipe skills/ first (merge mode)
#
# Safe to re-run. Exits non-zero on any failure. Requires git, jq, and either
# network access to github.com or a --local source.

set -euo pipefail

UPSTREAM_URL="https://github.com/mattpocock/skills.git"
UPSTREAM_REF="main"
LOCAL_SOURCE=""
KEEP=0

usage() {
  cat <<EOF
Usage: $0 [REF|--local DIR] [--keep]

  REF        upstream git ref (tag, branch, or commit). Default: main
  --local DIR   sync from a local checkout instead of cloning GitHub
  --keep     don't clear skills/ first (keep local-only additions)

Examples:
  $0                        # latest main, replace skills/
  $0 v1.3.0-projectwiki     # pin to a tag
  $0 --local ../skills      # sync from a local clone
  $0 --keep v1.3.0          # merge into existing skills/
EOF
}

# --- parse args ---
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --local)   LOCAL_SOURCE="${2:?--local requires a directory path}"; shift 2 ;;
    --keep)    KEEP=1; shift ;;
    -*)        echo "unknown flag: $1" >&2; usage >&2; exit 2 ;;
    *)         UPSTREAM_REF="$1"; shift ;;
  esac
done

# --- resolve repo root (this script lives in <root>/scripts/) ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
SKILLS_DIR="$REPO_ROOT/skills"

command -v git >/dev/null 2>&1 || { echo "error: git not found" >&2; exit 1; }
command -v jq   >/dev/null 2>&1 || { echo "error: jq not found (brew install jq)" >&2; exit 1; }

# --- obtain the upstream source tree ---
TMP_CLONE=""
cleanup() {
  if [[ -n "$TMP_CLONE" && -d "$TMP_CLONE" ]]; then
    rm -rf "$TMP_CLONE"
  fi
}
trap cleanup EXIT

if [[ -n "$LOCAL_SOURCE" ]]; then
  SRC="$LOCAL_SOURCE"
  echo "→ using local source: $SRC"
  [[ -f "$SRC/.claude-plugin/plugin.json" ]] || { echo "error: $SRC/.claude-plugin/plugin.json not found (not a mattpocock/skills checkout?)" >&2; exit 1; }
else
  TMP_CLONE="$(mktemp -d -t mattpocock-sync-XXXX)"
  echo "→ cloning $UPSTREAM_URL @ $UPSTREAM_REF …"
  git clone --depth 1 --branch "$UPSTREAM_REF" "$UPSTREAM_URL" "$TMP_CLONE" 2>/dev/null \
    || git clone "$UPSTREAM_URL" "$TMP_CLONE" 2>/dev/null \
    || { echo "error: clone failed (network/proxy? set ZCODE_HTTP_PROXY)" >&2; exit 1; }
  SRC="$TMP_CLONE"
fi

MANIFEST="$SRC/.claude-plugin/plugin.json"
[[ -f "$MANIFEST" ]] || { echo "error: upstream manifest not found at $MANIFEST" >&2; exit 1; }

# --- read the promoted skill list (authoritative) ---
MAP_RAW="$(jq -r '.skills[]' "$MANIFEST")"
SKILL_COUNT="$(echo "$MAP_RAW" | wc -l | tr -d ' ')"
echo "→ upstream declares $SKILL_COUNT promoted skills"
echo "$MAP_RAW" | sed 's/^/    · /'

# --- validate every declared path exists in the source ---
MISSING=0
while IFS= read -r rel; do
  [[ -d "$SRC/$rel" ]] || { echo "  ⚠ missing in source: $rel" >&2; MISSING=$((MISSING+1)); }
done <<< "$MAP_RAW"
[[ "$MISSING" -eq 0 ]] || { echo "error: $MISSING declared skills not found in source (ref mismatch?)" >&2; exit 1; }

# --- prepare destination ---
if [[ "$KEEP" -eq 0 ]]; then
  echo "→ clearing $SKILLS_DIR/"
  rm -rf "$SKILLS_DIR"
fi
mkdir -p "$SKILLS_DIR"

# --- flatten: copy each skill dir to skills/<basename>/ as real files ---
COPIED=0
while IFS= read -r rel; do
  name="$(basename "$rel")"
  dest="$SKILLS_DIR/$name"
  if [[ -e "$dest" && "$KEEP" -eq 1 ]]; then
    echo "  ⚠ skip (exists, --keep): $name"
    continue
  fi
  cp -R "$SRC/$rel" "$dest"
  COPIED=$((COPIED+1))
done <<< "$MAP_RAW"
echo "→ copied $COPIED skills (flattened to skills/<name>/)"

# --- sanity: every skill has a SKILL.md ---
EMPTY=0
for d in "$SKILLS_DIR"/*/; do
  [[ -f "$d/SKILL.md" ]] || { echo "  ⚠ no SKILL.md: $d" >&2; EMPTY=$((EMPTY+1)); }
done
[[ "$EMPTY" -eq 0 ]] || { echo "error: $EMPTY skill dirs missing SKILL.md" >&2; exit 1; }

# --- bump version from upstream, if changed ---
UP_VERSION="$(jq -r '.version // empty' "$MANIFEST")"
if [[ -n "$UP_VERSION" ]]; then
  LOCAL_MANIFEST="$REPO_ROOT/.zcode-plugin/plugin.json"
  CUR_VERSION="$(jq -r '.version // empty' "$LOCAL_MANIFEST")"
  if [[ "$UP_VERSION" != "$CUR_VERSION" ]]; then
    jq --arg v "$UP_VERSION" '.version = $v' "$LOCAL_MANIFEST" > "$LOCAL_MANIFEST.tmp" && mv "$LOCAL_MANIFEST.tmp" "$LOCAL_MANIFEST"
    echo "→ bumped version: $CUR_VERSION → $UP_VERSION"
  else
    echo "→ version unchanged ($CUR_VERSION)"
  fi
fi

# --- show what changed for review ---
echo ""
echo "→ review the changes:"
( cd "$REPO_ROOT" && git status --short && echo "---" && git diff --stat )
echo ""
echo "done. commit when satisfied:  git add -A && git commit -m \"sync upstream $UPSTREAM_REF\""
