#!/usr/bin/env bash
#
# deploy-gh-pages.sh — Publish the committed contents of site/ to the
# local `gh-pages` branch (and push to origin if --push is passed).
#
# Usage:
#   ./scripts/deploy-gh-pages.sh [--push]

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

PUSH=false
if [[ "${1:-}" == "--push" ]]; then
  PUSH=true
elif [[ -n "${1:-}" ]]; then
  echo "Usage: $0 [--push]" >&2
  exit 1
fi

if [[ -n "$(git status --porcelain -- site)" ]]; then
  echo "Error: uncommitted changes in site/. Commit them on main first." >&2
  exit 1
fi

SITE_TREE="$(git rev-parse HEAD:site)"
SRC_SHA="$(git rev-parse --short HEAD)"

# Prefer origin/gh-pages if it has moved ahead (e.g. GitHub UI CNAME commits)
PARENT=""
if git show-ref --verify --quiet refs/heads/gh-pages; then
  PARENT="$(git rev-parse refs/heads/gh-pages)"
fi
if git show-ref --verify --quiet refs/remotes/origin/gh-pages; then
  REMOTE_TIP="$(git rev-parse refs/remotes/origin/gh-pages)"
  if [[ -z "$PARENT" ]] || git merge-base --is-ancestor "$PARENT" "$REMOTE_TIP"; then
    PARENT="$REMOTE_TIP"
  fi
fi

if [[ -n "$PARENT" ]]; then
  CURRENT_TREE="$(git rev-parse "${PARENT}^{tree}")"
  if [[ "$CURRENT_TREE" == "$SITE_TREE" ]]; then
    git update-ref refs/heads/gh-pages "$PARENT"
    echo "gh-pages already matches HEAD:site ($SRC_SHA)."
  else
    COMMIT="$(git commit-tree "$SITE_TREE" -p "$PARENT" -m "Deploy site from $SRC_SHA")"
    git update-ref refs/heads/gh-pages "$COMMIT"
    echo "Updated gh-pages -> $(git rev-parse --short "$COMMIT") (from $SRC_SHA)"
  fi
else
  COMMIT="$(git commit-tree "$SITE_TREE" -m "Deploy site from $SRC_SHA")"
  git update-ref refs/heads/gh-pages "$COMMIT"
  echo "Created gh-pages -> $(git rev-parse --short "$COMMIT") (from $SRC_SHA)"
fi

if [[ "$PUSH" == true ]]; then
  git push origin gh-pages
fi
