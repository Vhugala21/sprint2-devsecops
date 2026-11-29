#!/usr/bin/env bash
# Sprint 2 - Task 3: container image vulnerability scanning with Trivy.
# Run from the repo root after building the images:
#   ./scripts/scan-images.sh
#
# The script first tries to refresh the Trivy vulnerability DB. If the DB
# mirror is unreachable (offline lab, proxy issues) it falls back to the
# cached DB and flags it in the log so the report stays reproducible.
set -euo pipefail

SCAN_DIR="security/scans"
mkdir -p "$SCAN_DIR/frontend" "$SCAN_DIR/backend"

DB_FLAGS=()
# timeout 90: the DB mirrors occasionally hang behind lab proxies, don't
# let the script block forever on the refresh
if timeout 90 trivy image --download-db-only >/dev/null 2>&1; then
  echo "==> Trivy vulnerability DB refreshed"
else
  echo "WARNING: could not refresh Trivy DB, scanning with cached DB" >&2
  DB_FLAGS=(--skip-db-update --skip-java-db-update)
fi

trivy version | tee "$SCAN_DIR/trivy-version.txt"

scan() {
  local image="$1" outdir="$2" name
  name=$(basename "$image" | tr '/:' '__')

  echo "==> Scanning $image"

  # Full report (every finding) - kept as raw evidence
  trivy image --scanners vuln --format table "${DB_FLAGS[@]}" \
    "$image" | tee "$outdir/${name}-full.txt"
  trivy image --scanners vuln --format json "${DB_FLAGS[@]}" \
    -o "$outdir/${name}-full.json" "$image"

  # Gate: fixable HIGH/CRITICAL only - unfixed distro CVEs can't be patched
  # by us, so they are documented separately in the README
  trivy image --scanners vuln --ignore-unfixed --severity HIGH,CRITICAL \
    --format table "${DB_FLAGS[@]}" "$image" \
    | tee "$outdir/${name}-fixable-high-critical.txt"
}

scan employee-directory/frontend:v1.0.0 "$SCAN_DIR/frontend"
scan employee-directory/backend:v1.0.0 "$SCAN_DIR/backend"

echo
echo "Scan logs written to $SCAN_DIR/"
