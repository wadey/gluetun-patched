# syntax=docker/dockerfile:1

ARG BASE_IMAGE=ghcr.io/qdm12/gluetun:latest
ARG GO_IMAGE=golang:alpine

# Stage 1: compile Gluetun from source with the PR patch applied
FROM --platform=${BUILDPLATFORM} ${GO_IMAGE} AS builder

RUN apk add --no-cache \
  curl \
  git

# Set to a release tag (e.g. v3.41.3) or branch (e.g. master) that the PR applies cleanly to
ARG GLUETUN_REF=master
# .diff is a single squashed unified diff, avoiding multi-commit git-apply conflicts
ARG PATCH_URL=https://github.com/passteque/gluetun/pull/3579.diff

ARG TARGETOS
ARG TARGETARCH
ARG TARGETVARIANT

RUN git clone --depth=1 --branch "${GLUETUN_REF}" \
    https://github.com/passteque/gluetun.git /src && \
  cd /src && \
  curl -fsSL "${PATCH_URL}" -o /tmp/pr.diff && \
  git apply --stat /tmp/pr.diff && \
  git apply /tmp/pr.diff && \
  COMMIT="$(git rev-parse --short HEAD)" && \
  CREATED="$(date -u +%Y-%m-%dT%H:%M:%SZ)" && \
  GOARM="" && \
  if [ "${TARGETARCH}" = "arm" ]; then GOARM="${TARGETVARIANT#v}"; fi && \
  CGO_ENABLED=0 GOOS="${TARGETOS}" GOARCH="${TARGETARCH}" GOARM="${GOARM}" \
    go build -trimpath \
    -ldflags="-s -w \
      -X 'main.version=${GLUETUN_REF}' \
      -X 'main.created=${CREATED}' \
      -X 'main.commit=${COMMIT}'" \
    -o /entrypoint cmd/gluetun/main.go

# Stage 2: drop patched binary into the official Gluetun image
FROM ${BASE_IMAGE}

COPY --from=builder /entrypoint /gluetun-entrypoint

# Verify the binary runs on the target architecture
RUN /gluetun-entrypoint genkey >/dev/null
