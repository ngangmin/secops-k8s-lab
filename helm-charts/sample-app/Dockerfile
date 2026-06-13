# Iron Bank-pattern Dockerfile
# NIST SI-3, CM-7: Hardened container image
# Follows DoD Platform One container hardening standards

# ─── BUILD STAGE ──────────────────────────────────────────────────────────────
FROM golang:1.22-alpine AS builder

WORKDIR /build

# Copy and download dependencies first (layer caching)
COPY go.mod go.sum ./
RUN go mod download && go mod verify

# Copy source and build
COPY . .
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
    go build -ldflags="-w -s -extldflags '-static'" \
    -o /app/server ./cmd/server

# ─── FINAL STAGE (distroless — no shell, no package manager) ──────────────────
# Use Google distroless as base: minimal attack surface, no shell to exec into
FROM gcr.io/distroless/static-debian12:nonroot

# OCI labels for Iron Bank-style metadata (CM-7)
LABEL org.opencontainers.image.title="sample-app" \
      org.opencontainers.image.description="Hardened sample app for SecOps K8s Lab" \
      org.opencontainers.image.version="1.0.0" \
      org.opencontainers.image.vendor="Anthony Ngu Ngangmi" \
      compliance.classification="CUI" \
      compliance.nist-controls="SI-3,CM-7,AC-6" \
      compliance.stig-hardened="true"

# Copy only the compiled binary from build stage
# No source code, no build tools, no package manager in final image
COPY --from=builder /app/server /app/server

# Use non-root UID (AC-6: Least Privilege)
# distroless:nonroot runs as UID 65532 by default
USER nonroot:nonroot

# Expose only required port — document intent
EXPOSE 8080

# No HEALTHCHECK using shell (distroless has no shell)
# Health checks are handled at K8s level via liveness/readiness probes

ENTRYPOINT ["/app/server"]
