#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/docs/slither-report.txt"
if ! command -v slither &>/dev/null; then
  echo "slither not found. Install: pip install slither-analyzer" >&2
  echo "See docs/slither-report.txt for committed baseline." >&2
  exit 1
fi
slither "$ROOT/src/" --config-file "$ROOT/slither.config.json" | tee "$OUT"
