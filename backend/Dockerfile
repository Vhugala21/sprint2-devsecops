# Employee Directory - backend image
#
# Multi-stage build:
#   Stage 1 (build): Maven + full JDK - compilers and build plugins live only here.
#   Stage 2 (runtime): slim JRE on Alpine - no Maven, no JDK, no source code,
#                      so none of the build tooling ends up in the final layers.

# ---------- Stage 1: build ----------
FROM maven:3.9-eclipse-temurin-25-alpine AS build
WORKDIR /app

# Cache dependencies separately from source so code changes don't re-download the world
COPY pom.xml .
RUN mvn -B -q -DskipTests dependency:go-offline || true

COPY src ./src
RUN mvn -B -DskipTests package \
    && cp target/employee-directory-*.jar target/app.jar

# ---------- Stage 2: runtime ----------
FROM eclipse-temurin:25-jre-alpine AS runtime

# Patch OS packages at build time so shipped library versions include
# upstream security fixes (e.g. openssl/brotli CVEs fixed in Alpine repos).
RUN apk upgrade --no-cache \
    && addgroup -S app \
    && adduser -S -G app -h /app app

WORKDIR /app
COPY --from=build /app/target/app.jar app.jar

# Dedicated unprivileged port - container runs as non-root, port 80 would be
# a privileged bind inside the container namespace.
EXPOSE 8080

# Run the JVM as the dedicated system user, never as root
USER app

# Readiness probe against Spring Boot Actuator (see application.properties:
# only the health endpoint is exposed)
HEALTHCHECK --interval=15s --timeout=5s --start-period=45s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1:8080/actuator/health || exit 1

ENTRYPOINT ["java", "-jar", "app.jar"]
