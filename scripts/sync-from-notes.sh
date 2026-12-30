#!/bin/bash
# Sync Markdown notes from the private notes repo into src/content/docs/ (Starlight).
# Source: $HOME/projects/agent-architecture-notes/docs (override: NOTES_SRC).
# - adds Starlight front matter (title from first H1, H1 line removed)
# - maps top-level docs to notes/, research dirs to ai-agent-research/
# - renames README.md / ROUNDS.md to index.md and rewrites .md links to directory URLs
# - strips absolute home paths; blocks secret-looking strings
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${NOTES_SRC:-$HOME/projects/agent-architecture-notes/docs}"
DEST="$REPO/src/content/docs"

[ -d "$SRC" ] || { echo "skip: source missing: $SRC"; exit 0; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP"
: >"$TMP/.titles"

title_of() {
  local t
  t="$(sed -n 's/^#  *//p' "$1" | head -1)"
  [ -n "$t" ] && printf '%s' "$t" || basename "$1" .md
}

emit() {
  local src="$1" dst="$2" title title_esc
  title="$(title_of "$src")"
  printf '%s\t%s\n' "$dst" "$title" >>"$TMP/.titles"
  title_esc="$(printf '%s' "$title" | sed 's/\\/\\\\/g; s/"/\\"/g')"
  mkdir -p "$TMP/$(dirname "$dst")"
  {
    printf -- '---\ntitle: "%s"\n---\n\n' "$title_esc"
    awk 'BEGIN{done=0} /^# /{if(!done){done=1; next}} {print}' "$src" \
      | sed -E -e "s#${HOME}#~#g" -e 's#\]\(([^)]*)/(README|ROUNDS)\.md\)#](\1/)#g'
  } >"$TMP/$dst"
}

count=0
while IFS= read -r -d '' f; do
  rel="${f#./}"
  case "$rel" in *.md) ;; *) continue ;; esac
  dirn="$(dirname "$rel")"
  [ "$dirn" = "." ] && dirn=""
  base="$(basename "$rel")"
  out_rel="$rel"
  if [ "$base" = "README.md" ]; then
    out_rel="${dirn:+$dirn/}index.md"
  elif [ "$base" = "ROUNDS.md" ] && [ ! -f "$SRC/${dirn:+$dirn/}README.md" ]; then
    out_rel="${dirn:+$dirn/}index.md"
  fi
  case "$rel" in
    ai-agent-research/*) dst="$out_rel" ;;
    ai-radar/*) dst="$out_rel" ;;
    *) dst="notes/$out_rel" ;;
  esac
  emit "$SRC/$rel" "$dst"
  count=$((count + 1))
done < <(cd "$SRC" && find . -type f -name '*.md' -print0)

if [ "$count" -eq 0 ]; then
  echo "skip: no markdown in source"
  exit 0
fi

# Block absolute home paths and secret-looking strings.
if grep -rInE '(^|[[:space:]`"(])/(Users|home)/[A-Za-z0-9._-]+|(sk|ghp|gho|github_pat)_[A-Za-z0-9]{20,}|Bearer [A-Za-z0-9._-]{20,}|BEGIN [A-Z ]*PRIVATE KEY' "$TMP" >"$TMP/.scan" 2>&1; then
  echo "sync blocked: sensitive or absolute-path content found:" >&2
  cat "$TMP/.scan" >&2
  exit 1
fi
rm -f "$TMP/.scan"

# Generate src/content/docs/index.md: every page linked, grouped.
title_for() { awk -F'\t' -v d="$1" '$1==d{print $2; exit}' "$TMP/.titles"; }
route_of() {
  local rel="$1"
  case "$rel" in
    */index.md) printf '%s' "${rel%index.md}" ;;
    *.md) printf '%s/' "${rel%.md}" ;;
  esac
}

{
  printf -- '---\ntitle: "AI Agent 学习笔记"\n---\n\n'
  echo "AI Agent 架构、CLI、Token 与工具优化、Skill 优化调研的长期笔记。"
  echo
  echo "## 学习笔记"
  echo
  while IFS= read -r f; do
    rel="${f#$TMP/}"
    echo "- [$(title_for "$rel")]($(route_of "$rel"))"
  done < <(find "$TMP/notes" -type f -name '*.md' | sort)

  echo
  echo "## AI Agent 优化调研"
  echo
  for dir in "$TMP/ai-agent-research"/*/; do
    [ -d "$dir" ] || continue
    slug="$(basename "$dir")"
    echo "### $slug"
    echo
    while IFS= read -r f; do
      rel="${f#$TMP/}"
      echo "- [$(title_for "$rel")]($(route_of "$rel"))"
    done < <(find "$dir" -type f -name '*.md' | sort)
    echo
  done

  echo "## 每日独立产品雷达"
  echo
  if [ -f "$TMP/ai-radar/index.md" ]; then
    echo "- [每日全网独立产品雷达（总览）]($(route_of "ai-radar/index.md"))"
  fi
  for f in "$TMP"/ai-radar/[0-9][0-9][0-9][0-9]-[0-9][0-9].md; do
    [ -f "$f" ] || continue
    rel="${f#$TMP/}"
    echo "- [$(title_for "$rel")]($(route_of "$rel"))"
  done
  echo
} >"$TMP/index.md"

rm -rf "$DEST"
mkdir -p "$DEST"
cp -R "$TMP/." "$DEST/"
rm -f "$DEST/.titles"

echo "synced $count notes + index.md from $SRC"
