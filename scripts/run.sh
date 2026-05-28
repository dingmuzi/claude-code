#!/usr/bin/env bash
set -euo pipefail

mkdir -p "$HOME/.claude"

docker run -it --rm \
  -v "$PWD":/workspace \
  -v "$HOME/.claude":/home/claude/.claude \
  -e CLAUDE_CONFIG_DIR=/home/claude/.claude \
  -e DISABLE_AUTOUPDATER=1 \
  -e HTTP_PROXY="${HTTP_PROXY:-}" \
  -e HTTPS_PROXY="${HTTPS_PROXY:-}" \
  -e NO_PROXY="${NO_PROXY:-}" \
  claude-code:enterprise "$@"
