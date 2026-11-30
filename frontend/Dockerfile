# Employee Directory - frontend image
#
# Multi-stage build:
#   Stage 1 (build): Node builds the Angular app to static files (npm, webpack,
#                    the TypeScript compiler - none of that ships).
#   Stage 2 (runtime): Nginx on Alpine serves the static bundle only.

# ---------- Stage 1: build ----------
FROM node:22-alpine AS build
WORKDIR /app

# npm ci (not install) -> reproducible installs from package-lock.json
COPY package.json package-lock.json ./
RUN npm ci

COPY . .
RUN npx ng build --configuration production

# ---------- Stage 2: runtime ----------
# Pinned nginx stable on Alpine 3.24 (the old 1.27-alpine sat on EOL
# Alpine 3.21 and Trivy flagged fixable libxml2 CVEs in it).
FROM nginx:1.30.8-alpine AS runtime

# Patch base image packages, then set up a dedicated non-root user.
# Nginx is tweaked to run unprivileged:
#   - drop the "user" directive (master process owns the workers)
#   - pid file moved to /tmp (root-owned /var/run is not writable)
RUN apk upgrade --no-cache \
    && addgroup -S app \
    && adduser -S -G app -h /usr/share/nginx/html app \
    && sed -i '/^user /d' /etc/nginx/nginx.conf \
    && sed -i 's|/run/nginx.pid|/tmp/nginx.pid|g' /etc/nginx/nginx.conf \
    && chown -R app:app /var/cache/nginx /var/log/nginx /etc/nginx/conf.d

COPY --from=build /app/dist/frontend/browser /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Unprivileged port - port 80 would require root
EXPOSE 8080

USER app

HEALTHCHECK --interval=15s --timeout=5s --start-period=5s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1
