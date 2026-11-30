# Sprint 2 - Containerization & Image Security: Requirement Checklist

Branch: `feature/sprint-2-containerization`
All tasks verified locally on 2026-11-29 before submission.

## Part 1 - Core Containerization & Vulnerability Scanning

### Task 1 - Dockerfiles & multi-stage builds (due Nov 12)
- [x] `frontend/Dockerfile` - stage 1 `node:22-alpine` builds the Angular production bundle, stage 2 `nginx:1.30.8-alpine` copies only `dist/frontend/browser` across. Node, npm, webpack and TypeScript never reach the final layer.
- [x] `backend/Dockerfile` - stage 1 `maven:3.9-eclipse-temurin-25-alpine` compiles and packages, stage 2 `eclipse-temurin:25-jre-alpine` copies only `app.jar`. No Maven, no JDK, no `src/`.
- [x] Build tools/compilers/caches stripped - proven by `docker history` output in
      `security/image-layers/` (final layers contain only the jar / static files).

### Task 2 - Docker Compose orchestration (due Nov 14)
- [x] `docker-compose.yml` runs db + backend + frontend together.
- [x] `backend/src/main/resources/application.properties` has no hardcoded DB credentials - `DB_URL`, `DB_USER`, `DB_PASSWORD` are `${...}` placeholders injected by compose at runtime (values come from `.env`, which is git-ignored).

### Task 3 - Trivy image scan (due Nov 16)
- [x] Trivy 0.76.2 installed and used via `scripts/scan-images.sh`.
- [x] CVEs identified and fixed:
  - backend: jackson-core / jackson-databind 3.1.5 -> 3.1.7 (CVE-2026-68497, -89425, -91776, -91777 ...) by overriding `jackson-bom.version` in `pom.xml`.
  - frontend: base image moved off EOL Alpine 3.21 (fixable libxml2 CVEs, e.g. CVE-2026-11979 / -86138...) to pinned `nginx:1.30.8-alpine` on Alpine 3.24.4.
- [x] Clean scan output documented:
  - `security/scans/frontend/*` - **0 vulnerabilities** (full scan and HIGH/CRITICAL gate)
  - `security/scans/backend/*` - **0 vulnerabilities** (OS layer and `app.jar`)
  - `security/scans/SUMMARY.txt` - one-page result + DB version used

## Part 2 - Advanced Container Hardening & Hygiene

### Task 4 - Non-root container users (due Nov 23)
- [x] Both Dockerfiles create dedicated users/groups: `addgroup -S app && adduser -S -G app` and end with `USER app`.
- [x] Ports moved off privileged ports: nginx listens on **8080** (`frontend/nginx.conf`, `EXPOSE 8080`), Spring Boot already on **8080**. Host mapping `4200:8080` for the UI.
- [x] Nginx made unprivileged-safe: `user` directive removed, pid file moved to `/tmp/nginx.pid`, cache/log dirs owned by `app`.
- [x] Verified in a running container: `docker exec employeeapplication-frontend-1 whoami` -> `app`.

### Task 5 - .dockerignore & secret leaks (due Nov 24)
- [x] `frontend/.dockerignore` and `backend/.dockerignore` exclude `.env*`, `.git/`, keys (`*.pem`, `*.key`, `id_rsa*`), `node_modules/`, `target/`, `dist/`, `.angular/`.
- [x] Layer inspection with `scripts/check-image-layers.sh` -> `security/image-layers/*-history.txt`.
- [x] Grep over the history for `node_modules|.env|.git/|target/|id_rsa|password`: **no matches** in either image.

### Task 6 - Network segmentation (due Nov 25)
- [x] `docker-compose.yml` defines `frontend-network` and `backend-network` (both bridge).
- [x] `frontend` attached **only** to `frontend-network`.
- [x] `db` attached **only** to `backend-network`.
- [x] `backend` is the only bridge - attached to both.
- [x] Verified: from a container on `frontend-network`, `curl http://db:5432` fails with
      "could not resolve host" (curl exit code 6).

### Task 7 - Health checks & resource limits (due Nov 26)
- [x] `HEALTHCHECK` in both Dockerfiles (backend -> `/actuator/health`, frontend -> `/` on 8080).
- [x] `healthcheck` blocks in `docker-compose.yml`: backend actuator probe, frontend HTTP probe,
      `pg_isready -U $POSTGRES_USER -d $POSTGRES_DB` for the database.
- [x] `depends_on: condition: service_healthy` chain: db -> backend -> frontend.
- [x] Actuator dependency added to `pom.xml`; only the `health` endpoint is exposed.
- [x] CPU/memory limits set (db 1.0 CPU/512M, backend 1.0 CPU/768M, frontend 0.5 CPU/128M) and
      confirmed applied on the running containers via `docker inspect .HostConfig.Memory/NanoCpus`.
- [x] All three containers report `(healthy)` after `docker compose up -d`.

### Task 8 - Push hardened images to a registry (due Nov 27)
- [x] Local private registry started by `scripts/push-images.sh` (`registry:2` on `localhost:5000`).
- [x] Images tagged with immutable semantic version **v1.0.0** (no `latest`) and pushed:
      `localhost:5000/employee-directory/backend:v1.0.0`
      `localhost:5000/employee-directory/frontend:v1.0.0`
- [x] Registry catalog evidence: `security/registry/registry-catalog.txt`.

## Submission artifacts

| Artifact | Location |
|----------|----------|
| Frontend Dockerfile / .dockerignore | `frontend/Dockerfile`, `frontend/.dockerignore` |
| Backend Dockerfile / .dockerignore | `backend/Dockerfile`, `backend/.dockerignore` |
| Orchestration + segmentation + limits | `docker-compose.yml` |
| Trivy scan logs | `security/scans/` |
| docker history evidence | `security/image-layers/` |
| Registry push evidence | `security/registry/` |
| Helper scripts | `scripts/scan-images.sh`, `scripts/check-image-layers.sh`, `scripts/push-images.sh` |
