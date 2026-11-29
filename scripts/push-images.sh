#!/usr/bin/env bash
# Sprint 2 - Task 8: push hardened images to a local private registry
# using immutable semantic version tags (no mutable "latest").
#
# Usage:
#   ./scripts/push-images.sh          # pushes v1.0.0
#   ./scripts/push-images.sh v1.1.0   # pushes another version
set -euo pipefail

REGISTRY="localhost:5000"
VERSION="${1:-v1.0.0}"

# 1. Local private registry (docker registry:2), started once
if ! docker ps --format '{{.Names}}' | grep -qx 'local-registry'; then
  if docker ps -a --format '{{.Names}}' | grep -qx 'local-registry'; then
    docker start local-registry >/dev/null
    echo "Restarted existing local-registry container"
  else
    echo "Starting local private registry on ${REGISTRY}..."
    docker run -d --restart=always -p 5000:5000 --name local-registry registry:2 >/dev/null
    sleep 3
  fi
fi

# 2. Re-tag the built images with the immutable version + registry prefix
docker tag "employee-directory/backend:${VERSION}"  "${REGISTRY}/employee-directory/backend:${VERSION}"
docker tag "employee-directory/frontend:${VERSION}" "${REGISTRY}/employee-directory/frontend:${VERSION}"

# 3. Push
echo "Pushing ${REGISTRY}/employee-directory/backend:${VERSION}"
docker push "${REGISTRY}/employee-directory/backend:${VERSION}"
echo "Pushing ${REGISTRY}/employee-directory/frontend:${VERSION}"
docker push "${REGISTRY}/employee-directory/frontend:${VERSION}"

echo
echo "Pushed tags:"
docker images --format '{{.Repository}}:{{.Tag}}' | grep "${REGISTRY}" || true
