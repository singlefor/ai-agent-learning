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

title_of() {
  local t
  t="$(sed -n 's/^#  *//p' "$1" | head -1)"
  [ -n "$t" ] && printf '%s' "$t" || basename "$1" .md
}

emit() {
  local src="$1" dst="$2" title title_esc
  title="$(title_of "$src")"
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
  case "$rel" in
    ai-agent-research/*)
      sub="${rel#ai-agent-research/}"
      dst="$sub"
      case "$sub" in
        */README.md) dst="${sub%README.md}index.md" ;;
        */ROUNDS.md)
          if [ ! -f "$SRC/ai-agent-research/$(dirname "$sub")/README.md" ]; then
            dst="${sub%ROUNDS.md}index.md"
          fi
          ;;
      esac
      emit "$SRC/$rel" "ai-agent-research/$dst"
      ;;
    *.md)
      emit "$SRC/$rel" "notes/$rel"
      ;;
    *)
      continue
      ;;
  esac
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
{
  printf -- '---\ntitle: "AI Agent 学习笔记"\n---\n\n'
  echo "AI Agent 架构、CLI、Token 与工具优化、Skill 优化调研的长期笔记。"
  echo
  echo "## 学习笔记"
  echo
  cd "$SRC"
  while IFS= read -r f; do
    rel="${f#./}"
    case "$rel" in ai-agent-research/*) continue ;; esac
    slug="${rel%.md}"
    echo "- [$(title_of "$SRC/$rel")]($slug/)"
  done < <(find . -maxdepth 1 -type f -name '*.md' | sort)

  echo
  echo "## AI Agent 优化调研"
  echo
  for dir in "$TMP/ai-agent-research"/*/; do
    [ -d "$dir" ] || continue
    slug="$(basename "$dir")"
    echo "### $slug"
    echo
    while IFS= read -r f; do
      rel="${f#$TMP/ai-agent-research/$slug/}"
      case "$rel" in index.md) page="" ;; *) page="${rel%.md}/" ;; esac
      echo "- [$(title_of "$f")]($rel/)" | sed "s#]($rel/)#]($slug/$page)#"
    done < <(find "$dir" -maxdepth 1 -type f -name '*.md' | sort)
    while IFS= read -r f; do
      rel="${f#$TMP/ai-agent-research/$slug/}"
      echo "- [$(title_of "$f")]($slug/${rel%.md}/)"
    done < <(find "$dir" -mindepth 2 -type f -name '*.md' | sort)
    echo
  done
  cd "$REPO"
} >"$TMP/index.md"

rm -rf "$DEST"
mkdir -p "$DEST"
cp -R "$TMP/." "$DEST/"

echo "synced $count notes + index.md from $SRC"
