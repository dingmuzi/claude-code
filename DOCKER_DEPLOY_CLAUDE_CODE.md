# Claude Code Docker 部署操作手册（参考指定格式）

## 一、先创建项目目录

在你的 Mac 终端或 Linux 服务器终端执行：

```bash
mkdir -p claude-code-docker/scripts
```

作用：创建一个 `claude-code-docker` 目录，并在里面创建 `scripts` 子目录。

```bash
cd claude-code-docker
```

作用：进入这个目录，后续所有文件都放这里。

## 二、创建 Dockerfile

执行：

```bash
cat > Dockerfile <<'EOF_DOCKERFILE'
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
EOF_DOCKERFILE
```

作用：生成 `Dockerfile`。

里面每段含义：

```dockerfile
ARG NODE_BASE_IMAGE=registry-1.docker.io/library/node:20-bookworm-slim
FROM ${NODE_BASE_IMAGE}
```

表示用 Node.js 20 的 Debian 精简镜像作为基础镜像。Claude Code npm 安装要求 Node.js 18+，所以 Node 20 合适。

```dockerfile
ARG USER_ID=1001
ARG GROUP_ID=1001
ARG CLAUDE_CODE_VERSION=latest
```

作用：定义构建参数。

`USER_ID` 和 `GROUP_ID` 用来让容器里的用户 ID 和宿主机尽量一致，避免挂载项目目录后出现权限问题。

`CLAUDE_CODE_VERSION` 用来控制 Claude Code 版本。企业里建议后续改成固定版本，不长期用 `latest`。

```dockerfile
ARG NPM_REGISTRY=https://registry.npmmirror.com
ARG HTTP_PROXY
ARG HTTPS_PROXY
ARG NO_PROXY
```

作用：支持企业网络环境下的源和代理配置。

```dockerfile
RUN apt-get update && apt-get install -y --no-install-recommends ...
```

作用：安装 Claude Code 日常需要的基础工具。

- `git`：让 Claude Code 可以查看 Git 仓库状态。
- `curl`：用于网络请求或安装脚本。
- `ripgrep`：也就是 `rg`，用于快速搜索代码。
- `bash`：提供 shell。
- `ca-certificates`：保证 HTTPS 证书正常。
- `vim/less/procps`：方便容器内查看文件、进程、日志。

```dockerfile
RUN npm config set registry ${NPM_REGISTRY} \
    && npm install -g @anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}
```

作用：先设置 npm 源，再全局安装 Claude Code。

```dockerfile
RUN if getent group ...
```

作用：创建非 root 用户 `claude`，并兼容目标 `GID` 已存在的情况，避免构建时报组冲突。

```dockerfile
RUN mkdir -p /workspace /home/claude/.claude
```

作用：创建两个核心目录。

- `/workspace`：项目代码挂载目录。
- `/home/claude/.claude`：Claude Code 登录状态和配置目录。

```dockerfile
WORKDIR /workspace
```

作用：容器启动后默认进入 `/workspace`。

```dockerfile
USER claude
```

作用：后续容器运行时默认使用普通用户 `claude`，不是 root。

```dockerfile
ENV CLAUDE_CONFIG_DIR=/home/claude/.claude
```

作用：明确告诉 Claude Code 配置目录在哪里，方便我们挂载持久化目录。

```dockerfile
ENV DISABLE_AUTOUPDATER=1
```

作用：关闭自动更新，避免企业镜像运行后版本自动变化，保证可审计、可复现。

```dockerfile
ENTRYPOINT ["claude"]
```

作用：容器启动时默认执行 `claude` 命令。

## 三、创建 .dockerignore

执行：

```bash
cat > .dockerignore <<'EOF_DOCKERIGNORE'
.git
node_modules
.DS_Store
*.log
.env
.env.*
EOF_DOCKERIGNORE
```

作用：构建镜像时忽略这些文件，避免把无关文件或敏感 `.env` 文件打进镜像。

## 四、创建构建脚本

执行：

```bash
cat > scripts/build.sh <<'EOF_BUILD'
#!/usr/bin/env bash
set -euo pipefail

CLAUDE_CODE_VERSION="${CLAUDE_CODE_VERSION:-latest}"
NPM_REGISTRY="${NPM_REGISTRY:-https://registry.npmmirror.com}"

docker build \
  --build-arg USER_ID="$(id -u)" \
  --build-arg GROUP_ID="$(id -g)" \
  --build-arg CLAUDE_CODE_VERSION="${CLAUDE_CODE_VERSION}" \
  --build-arg NPM_REGISTRY="${NPM_REGISTRY}" \
  --build-arg HTTP_PROXY="${HTTP_PROXY:-}" \
  --build-arg HTTPS_PROXY="${HTTPS_PROXY:-}" \
  --build-arg NO_PROXY="${NO_PROXY:-}" \
  -t claude-code:enterprise \
  .
EOF_BUILD
```

作用：创建 `scripts/build.sh`，以后用它一键构建镜像。

解释：

```bash
#!/usr/bin/env bash
```

表示这个脚本用 bash 执行。

```bash
set -euo pipefail
```

表示任何一步报错脚本立即停止，并对未定义变量和管道错误更严格。

```bash
CLAUDE_CODE_VERSION="${CLAUDE_CODE_VERSION:-latest}"
```

表示如果你没有指定版本，就默认安装最新版。

```bash
--build-arg USER_ID="$(id -u)"
```

把你当前宿主机用户的 UID 传进 Docker 构建。

```bash
--build-arg GROUP_ID="$(id -g)"
```

把你当前宿主机用户的 GID 传进 Docker 构建。

```bash
-t claude-code:enterprise
```

给镜像命名为 `claude-code:enterprise`。

```bash
.
```

表示使用当前目录下的 Dockerfile 构建。

授权脚本：

```bash
chmod +x scripts/build.sh
```

作用：让 `build.sh` 可以直接执行。

## 五、创建运行脚本

执行：

```bash
cat > scripts/run.sh <<'EOF_RUN'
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
EOF_RUN
```

作用：创建日常运行 Claude Code 的脚本。

解释：

```bash
mkdir -p "$HOME/.claude"
```

创建宿主机上的 Claude 配置目录，用来保存登录状态。

```bash
docker run -it --rm
```

- `-it`：进入交互式终端。
- `--rm`：容器退出后自动删除，避免产生一堆停止状态容器。

```bash
-v "$PWD":/workspace
```

把当前项目目录挂载到容器里的 `/workspace`。

也就是说，你在哪个项目目录执行，Claude Code 就能看到哪个项目。

```bash
-v "$HOME/.claude":/home/claude/.claude
```

把宿主机 `~/.claude` 挂载到容器里。

作用是保存登录状态。否则每次容器删除后都要重新登录。

```bash
-e CLAUDE_CONFIG_DIR=/home/claude/.claude
```

设置 Claude Code 配置目录。

```bash
claude-code:enterprise "$@"
```

使用刚才构建的镜像，并把你传给脚本的参数继续传给 `claude`。

授权：

```bash
chmod +x scripts/run.sh
```

作用：让运行脚本可以直接执行。

## 六、创建 docker-compose.yml

执行：

```bash
cat > docker-compose.yml <<'EOF_COMPOSE'
services:
  claude:
    image: claude-code:enterprise
    stdin_open: true
    tty: true
    working_dir: /workspace
    volumes:
      - .:/workspace
      - ${HOME}/.claude:/home/claude/.claude
    environment:
      - CLAUDE_CONFIG_DIR=/home/claude/.claude
      - DISABLE_AUTOUPDATER=1
      - HTTP_PROXY=${HTTP_PROXY:-}
      - HTTPS_PROXY=${HTTPS_PROXY:-}
      - NO_PROXY=${NO_PROXY:-}
EOF_COMPOSE
```

作用：用 Docker Compose 启动 Claude Code。

解释：

`stdin_open: true` 和 `tty: true`

作用：让容器支持交互式终端。

`working_dir: /workspace`

作用：进入容器后默认在项目目录。

`volumes: - .:/workspace`

作用：把当前目录挂载进容器。

`- ${HOME}/.claude:/home/claude/.claude`

作用：持久化 Claude Code 登录和配置。

注意：这里不写 `restart: unless-stopped`，因为 Claude Code 是命令行工具，不是后台常驻服务。

## 七、开始构建镜像

执行：

```bash
./scripts/build.sh
```

作用：构建 `claude-code:enterprise` 镜像。

成功后你会看到类似：

```text
Successfully tagged claude-code:enterprise
```

检查镜像是否存在：

```bash
docker images | grep claude-code
```

作用：查看本地是否已经有 `claude-code:enterprise` 镜像。

## 八、验证 Claude Code 是否安装成功

执行：

```bash
docker run --rm claude-code:enterprise --version
```

作用：启动容器并执行 `claude --version`。

成功现象：输出 Claude Code 版本号。

## 九、验证容器不是 root 用户

执行：

```bash
docker run --rm --entrypoint id claude-code:enterprise
```

作用：覆盖默认入口命令，执行 Linux 的 `id` 命令。

成功现象类似：

```text
uid=501(claude) gid=20(claude) groups=20(claude)
```

只要不是：

```text
uid=0(root)
```

就说明非 root 生效。

## 十、验证项目目录权限

在 `claude-code-docker` 目录执行：

```bash
docker run -it --rm \
  -v "$PWD":/workspace \
  --entrypoint bash \
  claude-code:enterprise \
  -lc 'whoami && pwd && touch test-claude-permission && ls -l test-claude-permission && rm test-claude-permission'
```

作用：测试容器里的普通用户是否能在挂载目录创建文件。

解释：

`--entrypoint bash`

临时不用 `claude`，改成进入 `bash`。

`whoami`

查看当前用户。

`pwd`

查看当前路径。

`touch test-claude-permission`

创建测试文件。

`ls -l test-claude-permission`

查看文件权限。

`rm test-claude-permission`

删除测试文件。

成功说明：容器用户对项目目录有写权限。

## 十一、首次登录 Claude Code

执行：

```bash
mkdir -p "$HOME/.claude"
```

作用：先创建宿主机配置目录。

然后执行：

```bash
docker run -it --rm \
  -v "$HOME/.claude":/home/claude/.claude \
  -e CLAUDE_CONFIG_DIR=/home/claude/.claude \
  claude-code:enterprise
```

作用：启动 Claude Code，按终端提示完成登录。

如果你的版本支持 `login` 子命令，也可以执行：

```bash
docker run -it --rm \
  -v "$HOME/.claude":/home/claude/.claude \
  -e CLAUDE_CONFIG_DIR=/home/claude/.claude \
  claude-code:enterprise login
```

作用：专门执行登录命令。

成功后，登录状态会保存在宿主机：

```bash
ls -la "$HOME/.claude"
```

作用：查看 Claude 配置目录里是否生成了文件。

## 十二、日常使用方式

进入你的真实项目目录，例如：

```bash
cd /path/to/your/project
```

作用：进入你要让 Claude Code 分析和修改的项目。

运行：

```bash
/path/to/claude-code-docker/scripts/run.sh
```

作用：把当前项目挂载进容器，然后启动 Claude Code。

如果你就在 `claude-code-docker` 目录里测试，可以执行：

```bash
./scripts/run.sh
```

## 十三、用 Docker Compose 启动

在任意项目目录放入 `docker-compose.yml` 后执行：

```bash
docker compose run --rm claude
```

作用：使用 compose 配置启动 Claude Code。

解释：

`docker compose run`

运行一个临时服务容器。

`--rm`

退出后删除容器。

`claude`

使用 compose 文件里的 `claude` 服务。
