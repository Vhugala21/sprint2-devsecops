# Employee Directory

A full-stack employee management application with a Java Spring Boot backend and Angular frontend.

## Tech Stack

**Backend:**
- Java 21
- Spring Boot 4.x
- Spring Data JPA
- PostgreSQL
- Maven

**Frontend:**
- Angular 17+
- TypeScript
- RxJS
- lucide-angular icons + custom CSS

**DevOps:**
- Docker & Docker Compose
- GitHub Actions CI/CD
- GitLab CI (alternative)

## Project Structure

```
├── backend/                 # Spring Boot application
│   ├── src/
│   │   ├── main/java/...    # Controllers, Services, Repositories, Entities
│   │   └── test/            # Unit & integration tests
│   ├── pom.xml
│   ├── Dockerfile           # multi-stage: Maven build -> JRE Alpine runtime
│   └── .dockerignore
├── frontend/                # Angular application
│   ├── src/
│   │   ├── app/             # Components, services
│   │   └── assets/
│   ├── package.json
│   ├── Dockerfile           # multi-stage: Node build -> Nginx Alpine runtime
│   ├── nginx.conf           # serves on 8080 (non-root), proxies /api to backend
│   └── .dockerignore
├── docker-compose.yml       # orchestration, networks, healthchecks, limits
├── scripts/
│   ├── scan-images.sh       # Trivy scans (Task 3)
│   ├── check-image-layers.sh# docker history evidence (Task 5)
│   └── push-images.sh       # local registry + semver push (Task 8)
├── security/
│   ├── scans/               # Trivy logs (raw evidence)
│   ├── image-layers/        # docker history dumps
│   └── registry/            # registry catalog after push
├── docs/sprint2-checklist.md# sprint requirement -> evidence map
├── .github/workflows/ci.yml # GitHub Actions CI pipeline
└── .gitlab-ci.yml           # GitLab CI pipeline (alternative)
```

## Prerequisites

- Java 21+
- Node.js 20+
- Docker & Docker Compose (for containerized setup)
- PostgreSQL 15+ (for local non-Docker setup)

## Quick Start (Docker Compose)

```bash
# Copy environment template
cp .env.example .env

# Edit .env with your values
# POSTGRES_DB=employees
# POSTGRES_USER=postgres
# POSTGRES_PASSWORD=yourpassword

# Start all services
docker-compose up -d

# Access:
# Frontend: http://localhost:4200  (nginx listens on 8080 inside the container)
# Backend API: http://localhost:8080/api
# Database: not published to the host - reachable only on backend-network
#
# Wait for health before using it (db -> backend -> frontend chain):
docker-compose ps
```

## Local Development (Without Docker)

### Backend

```bash
cd backend

# Run with Maven wrapper
./mvnw spring-boot:run

# Or with IDE: Run EmployeeDirectoryApplication.java
# API at http://localhost:8080/api
```

### Frontend

```bash
cd frontend

# Install dependencies
npm install

# Start dev server
npm start
# App at http://localhost:4200 (proxies API to backend)
```

### Database

```bash
# Start PostgreSQL
docker run -d \
  --name postgres \
  -e POSTGRES_DB=employees \
  -e POSTGRES_USER=postgres \
  -e POSTGRES_PASSWORD=postgres \
  -p 5432:5432 \
  postgres:15-alpine
```

## Environment Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `POSTGRES_DB` | Database name | `employees` |
| `POSTGRES_USER` | Database user | `postgres` |
| `POSTGRES_PASSWORD` | Database password | Required |
| `DB_URL` | JDBC URL used by the backend | `jdbc:postgresql://db:5432/${POSTGRES_DB}` |
| `DB_USER` | DB username used by the backend | `${POSTGRES_USER}` |
| `DB_PASSWORD` | DB password used by the backend | `${POSTGRES_PASSWORD}` |

No database credentials are committed to git. The placeholders in
`backend/src/main/resources/application.properties` read `DB_URL`, `DB_USER`,
and `DB_PASSWORD` from the environment; Docker Compose and CI inject them at
deploy time.

## Sprint 2: Containerization & Image Security

Full requirement-by-requirement evidence lives in
[`docs/sprint2-checklist.md`](docs/sprint2-checklist.md). The short version:

### Multi-stage images (Task 1)

Both images are multi-stage, so compilers and package managers never reach the
runtime layers:

- **frontend**: `node:22-alpine` builds the Angular bundle -> only `dist/` is
  copied into `nginx:1.30.8-alpine`.
- **backend**: `maven:3.9-eclipse-temurin-25-alpine` packages the jar -> only
  `app.jar` is copied into `eclipse-temurin:25-jre-alpine`.

Verify yourself: `docker history employee-directory/backend:v1.0.0`

### Hardened runtime (Task 4)

- Dedicated system user/group `app` in both Dockerfiles, final `USER app`
  (never root).
- Nginx unprivileged: `user` directive removed, pid moved to
  `/tmp/nginx.pid`, listening on **8080** instead of privileged port 80.
- Backend listens on 8080 as before.

### Network segmentation (Task 6)

```
browser ── :4200 ── frontend ── frontend-network ── backend ── backend-network ── db
                                                    (only bridge between the two)
```

`frontend` never joins `backend-network`; `db` never joins `frontend-network`.

### Health checks & resource limits (Task 7)

- Dockerfile `HEALTHCHECK` + compose `healthcheck` for every service
  (backend: Spring Boot Actuator `/actuator/health`, db: `pg_isready`).
- `depends_on: condition: service_healthy` gates startup in order db -> backend
  -> frontend.
- CPU/memory caps: db 1 CPU/512M, backend 1 CPU/768M, frontend 0.5 CPU/128M.

### Trivy scanning (Task 3)

```bash
./scripts/scan-images.sh          # writes security/scans/**
```

Two CVEs were found and fixed during the sprint:

- jackson-core/databind 3.1.5 -> **3.1.7** (bumped `jackson-bom.version` in
  `pom.xml`); fixable CVEs included DoS and path traversal issues.
- frontend base moved off EOL Alpine 3.21 (fixable libxml2 CVEs) to pinned
  `nginx:1.30.8-alpine` on Alpine 3.24.4.

Current result: **0 vulnerabilities** on both images (OS + `app.jar`),
raw logs in `security/scans/`.

### Local private registry (Task 8)

```bash
./scripts/push-images.sh v1.0.0   # starts registry:2 on :5000, tags, pushes
```

Only immutable semantic tags are pushed (`v1.0.0`), never `latest`.
Catalog evidence: `security/registry/registry-catalog.txt`.

## API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/employees` | List all employees |
| GET | `/api/employees/{id}` | Get employee by ID |
| POST | `/api/employees` | Create employee |
| PUT | `/api/employees/{id}` | Update employee |
| DELETE | `/api/employees/{id}` | Delete employee |
| GET | `/api/employees/search?name=` | Search employees by name (parameterized query) |

## Testing

```bash
# Backend tests
cd backend && ./mvnw test

# Frontend tests
cd frontend && npm test -- --watch=false --browsers=ChromeHeadless

# All tests via Docker
docker-compose -f docker-compose.yml -f docker-compose.test.yml up --abort-on-container-exit
```

## CI/CD Pipeline

The GitHub Actions workflow (`.github/workflows/ci.yml`) runs on every push/PR:

1. **Build Backend** - Compile with Maven
2. **Test Backend** - Unit + integration tests with PostgreSQL
3. **Test Frontend** - Unit tests with Karma/Jasmine
4. **Build Docker Images** - On main branch only
5. **Trivy Image Scan** - Scans built images for CVEs (fails on CRITICAL)

View runs: [Actions tab](https://github.com/Vhugala21/vhugala-Employee-directory/actions)

The GitLab CI pipeline (`.gitlab-ci.yml`) adds a security scan stage:

1. **SonarQube SAST** - Static analysis with blocking quality gate
2. **Trivy Dependency Scan (SCA)** - Vulnerable open-source dependencies
3. **Trivy Image Scan** - CVEs in built Docker images (docker-in-docker)

All Trivy scans fail the pipeline on **CRITICAL** severity vulnerabilities.
Trivy versions are pinned (`trivy-action@v0.36.0`, `aquasec/trivy:0.76.1`)
because of the April 2026 Trivy supply-chain attack - never track `latest`
for security tooling.

## Deployment

### Docker Production Build

```bash
# Build images (semantic tag, not a mutable latest)
docker build -t employee-directory/backend:v1.0.0 ./backend
docker build -t employee-directory/frontend:v1.0.0 ./frontend

# Push to the local private registry
./scripts/push-images.sh v1.0.0
```

### Cloud Platforms

- **Render/Railway/Fly.io**: Connect repo, auto-deploys on push
- **AWS ECS/Fargate**: Use GitHub Actions to push to ECR, deploy to ECS
- **Google Cloud Run**: Build and deploy via Cloud Build
- **Azure Container Apps**: Deploy from GitHub Actions

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

MIT License - see LICENSE file for details.