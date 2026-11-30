#!/usr/bin/env bash
# Sprint 2 - Task 5: layer inspection evidence.
# Dumps docker history for both images so the build context exclusions
# (.dockerignore) can be verified - no .env, .git, node_modules or target/
# should appear in any layer.
set -euo pipefail

OUT_DIR="security/image-layers"
mkdir -p "$OUT_DIR"

for image in employee-directory/frontend:v1.0.0 employee-directory/backend:v1.0.0; do
  name=$(basename "$image" | tr '/:' '__')
  echo "==> docker history $image"
  docker history --no-trunc --format 'table {{.Size}}\t{{.CreatedBy}}' "$image" \
    | tee "$OUT_DIR/${name}-history.txt"
done

echo
echo "Layer history written to $OUT_DIR/"
