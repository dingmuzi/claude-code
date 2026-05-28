ARG NODE_BASE_IMAGE=registry-1.docker.io/library/node:20-bookworm-slim
FROM ${NODE_BASE_IMAGE}

ARG USER_ID=1001
ARG GROUP_ID=1001
ARG CLAUDE_CODE_VERSION=latest
ARG NPM_REGISTRY=https://registry.npmmirror.com
ARG HTTP_PROXY
ARG HTTPS_PROXY
ARG NO_PROXY

RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    curl \
    ripgrep \
    bash \
    ca-certificates \
    vim \
    less \
    procps \
    && rm -rf /var/lib/apt/lists/*

RUN npm config set registry ${NPM_REGISTRY} \
    && npm install -g @anthropic-ai/claude-code@${CLAUDE_CODE_VERSION} \
    && claude --version

RUN if getent group "${GROUP_ID}" >/dev/null; then \
        useradd -m -u "${USER_ID}" -g "${GROUP_ID}" -s /bin/bash claude; \
    else \
        groupadd -g "${GROUP_ID}" claude \
        && useradd -m -u "${USER_ID}" -g "${GROUP_ID}" -s /bin/bash claude; \
    fi

RUN mkdir -p /workspace /home/claude/.claude \
    && chown -R ${USER_ID}:${GROUP_ID} /workspace /home/claude/.claude

WORKDIR /workspace
USER claude

ENV SHELL=/bin/bash \
    CLAUDE_CONFIG_DIR=/home/claude/.claude \
    DISABLE_AUTOUPDATER=1

ENTRYPOINT ["claude"]