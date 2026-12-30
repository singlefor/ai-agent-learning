#!/bin/bash
# Sync docs from the notes repo, then commit & push this blog repo via git-delivery.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
GD="${CODEX_HOME:-$HOME/.codex}/skill-share/scripts/git-delivery.mjs"
LOCK="$REPO/.autopush.lock"

pick_proxy() {
  local p
  for p in "${NOTES_PUSH_PROXY:-}" http://127.0.0.1:11080 http://127.0.0.1:21080 http://127.0.0.1:11081; do
    [ -n "$p" ] || continue
    if curl -s -m 5 -x "$p" -o /dev/null https://api.github.com/rate_limit; then
      echo "$p"
      return 0
    fi
  done
  return 1
}

if ! mkdir "$LOCK" 2>/dev/null; then
  echo "skip: lock present"
  exit 0
fi
trap 'rmdir "$LOCK" 2>/dev/null || true' EXIT

cd "$REPO"
[ -f "$GD" ] || { echo "missing git-delivery: $GD"; exit 1; }

bash "$REPO/scripts/sync-from-notes.sh"

PATHS=()
while IFS= read -r -d '' entry; do
  PATHS+=("${entry:3}")
done < <(git status --porcelain=v1 -uall -z)

if [ "${#PATHS[@]}" -eq 0 ]; then
  echo "clean"
  exit 0
fi

PROXY="$(pick_proxy || true)"
if [ -n "$PROXY" ]; then
  export HTTPS_PROXY="$PROXY" HTTP_PROXY="$PROXY"
fi

ARGS=()
for p in "${PATHS[@]}"; do ARGS+=(--path "$p"); done

MSG="docs: sync AI Agent notes $(date -u +%F)"
OUT="$(node "$GD" commit --repo "$REPO" --message "$MSG" "${ARGS[@]}" --json 2>&1)" || {
  rc=$?
  if echo "$OUT" | grep -q 'no_changes\|no changes\|nothing to commit'; then echo "no changes"; exit 0; fi
  echo "commit failed rc=$rc: $OUT"; exit "$rc"
}
HEAD="$(echo "$OUT" | jq -r '.head // empty')"

OUT2="$(node "$GD" push --repo "$REPO" --branch main --remote origin --json 2>&1)" || {
  rc=$?
  echo "push failed rc=$rc: $OUT2"; exit "$rc"
}
if [ "$(echo "$OUT2" | jq -r '.verified // false')" != "true" ]; then
  echo "push unverified: $OUT2"; exit 1
fi
echo "pushed ${HEAD:0:12} paths=${#PATHS[@]} remoteSha=$(echo "$OUT2" | jq -r '.remoteSha // empty')"
