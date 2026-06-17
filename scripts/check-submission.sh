#!/usr/bin/env bash
set -euo pipefail
FORBIDDEN='^(\.env$|cache/|out/|broadcast/)'
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "Checking tracked files..."
BAD=$(git ls-files | grep -E "$FORBIDDEN" || true)
if [ -n "$BAD" ]; then
  echo "ERROR: Forbidden paths tracked by git:" >&2
  echo "$BAD" >&2
  exit 1
fi

STAGED=$(git diff --cached --name-only | grep -E "$FORBIDDEN" || true)
if [ -n "$STAGED" ]; then
  echo "ERROR: Forbidden paths staged:" >&2
  echo "$STAGED" >&2
  exit 1
fi

echo "OK: no .env, cache/, out/, or broadcast/ in git index."
echo "Run: forge test && npm run demo"
