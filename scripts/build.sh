#!/usr/bin/env bash
set -euo pipefail

CLAUDE_CODE_VERSION="${CLAUDE_CODE_VERSION:-latest}"
NODE_BASE_IMAGE="${NODE_BASE_IMAGE:-registry-1.docker.io/library/node:20-bookworm-slim}"
NPM_REGISTRY="${NPM_REGISTRY:-https://registry.npmmirror.com}"

docker build \
  --build-arg NODE_BASE_IMAGE="${NODE_BASE_IMAGE}" \
  --build-arg USER_ID="$(id -u)" \
  --build-arg GROUP_ID="$(id -g)" \
  --build-arg CLAUDE_CODE_VERSION="${CLAUDE_CODE_VERSION}" \
  --build-arg NPM_REGISTRY="${NPM_REGISTRY}" \
  --build-arg HTTP_PROXY="${HTTP_PROXY:-}" \
  --build-arg HTTPS_PROXY="${HTTPS_PROXY:-}" \
  --build-arg NO_PROXY="${NO_PROXY:-}" \
  -t claude-code:enterprise \
  .
