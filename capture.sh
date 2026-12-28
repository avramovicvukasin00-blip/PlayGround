#!/usr/bin/env bash
set -euo pipefail

: "${CAPTURE_URL:?Set CAPTURE_URL}" "${CAPTURE_DIR:?Set CAPTURE_DIR}"
mkdir -p "$CAPTURE_DIR"

RUNTIME_DIR="${RUNTIME_DIR:-/home/runner/work/_temp/omgithub-runtime}"

/usr/bin/time -p node "$RUNTIME_DIR/scripts/default-capture.mjs"
