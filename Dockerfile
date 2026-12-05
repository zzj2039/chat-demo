# syntax=docker/dockerfile:1

# ---------- 构建阶段：rspack 打包出静态产物 ----------
FROM node:24-bookworm-slim AS build

# 默认 API 地址见 rspack.config.ts，构建时可覆盖：
#   docker build --build-arg API_ORIGIN=https://api.example.com .
ARG API_ORIGIN=""
ENV API_ORIGIN=${API_ORIGIN}

ENV PNPM_HOME=/pnpm
ENV PATH=${PNPM_HOME}:${PATH}

WORKDIR /app

RUN npm install -g pnpm@12.6.0 \
 && pnpm config set store-dir /pnpm/store

# 先装依赖，源码变动时仍能命中层缓存
COPY package.json pnpm-lock.yaml ./
RUN --mount=type=cache,id=pnpm-store,target=/pnpm/store \
    pnpm install --frozen-lockfile

COPY . .
RUN pnpm build

# ---------- 运行阶段：nginx 托管 dist ----------
FROM nginx:stable-alpine AS runtime

LABEL org.opencontainers.image.title="chat-demo" \
      org.opencontainers.image.description="Static DeepSeek chat demo served by nginx" \
      org.opencontainers.image.licenses="MIT"

COPY docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1/ >/dev/null 2>&1 || exit 1
