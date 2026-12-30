#!/bin/bash
# Sync Markdown notes from the private notes repo into docs/ and rebuild index.md.
# Source: $HOME/projects/agent-architecture-notes/docs (override: NOTES_SRC).
# Markdown only; strips absolute home paths; blocks secret-looking strings. bash 3.2 compatible.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${NOTES_SRC:-$HOME/projects/agent-architecture-notes/docs}"
DEST="$REPO/docs"

[ -d "$SRC" ] || { echo "skip: source missing: $SRC"; exit 0; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP"

count=0
while IFS= read -r -d '' f; do
  rel="${f#./}"
  mkdir -p "$TMP/$(dirname "$rel")"
  sed -e "s#${HOME}#~#g" "$SRC/$rel" > "$TMP/$rel"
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

# Generate docs/index.md: every Markdown page linked, grouped by directory.
title_of() {
  # first H1 heading, fallback filename
  local t
  t="$(sed -n 's/^#  *//p' "$1" | head -1)"
  [ -n "$t" ] && printf '%s' "$t" || basename "$1" .md
}

{
  echo "# AI Agent 学习笔记"
  echo
  echo "AI Agent 架构、CLI、Token 与工具优化、Skill 优化调研的长期笔记。每个文档一页，按目录分组。"
  echo
  echo "来源：私有笔记仓库 \`agent-architecture-notes\` 自动同步；站点由 MkDocs Material 构建，GitHub Pages 托管。"
  echo
  echo "## 学习笔记"
  echo
  cd "$TMP"
  while IFS= read -r f; do
    rel="${f#./}"
    case "$rel" in ai-agent-research/*|ai-radar/*|index.md) continue ;; esac
    echo "- [$(title_of "$rel")]($rel)"
  done < <(find . -maxdepth 1 -type f -name '*.md' | sort)

  echo
  echo "## AI Agent 优化调研"
  echo
  for dir in ai-agent-research/*/; do
    [ -d "$dir" ] || continue
    slug="$(basename "$dir")"
    echo "### $slug"
    echo
    if [ -f "$dir/README.md" ]; then
      echo "- [$(title_of "$dir/README.md")](${dir}README.md)"
    fi
    while IFS= read -r f; do
      rel="${f#./}"
      [ "$rel" = "${dir}README.md" ] && continue
      echo "- [$(title_of "$rel")]($rel)"
    done < <(find "$dir" -type f -name '*.md' | sort)
    echo
  done

  echo "## 每日独立产品雷达"
  echo
  if [ -f ai-radar/README.md ]; then
    echo "- [每日全网独立产品雷达（总览）](ai-radar/README.md)"
  fi
  for f in ai-radar/[0-9][0-9][0-9][0-9]-[0-9][0-9].md; do
    [ -f "$f" ] || continue
    n="$(grep -c '^## [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] 日报' "$f" || true)"
    echo "- [$(basename "$f" .md) · $n 天]($f)"
  done
  echo
  cd "$REPO"
} >"$TMP/index.md"

rm -rf "$DEST"
mkdir -p "$DEST"
cp -R "$TMP/." "$DEST/"

echo "synced $count notes + index.md from $SRC"
