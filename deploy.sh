#!/bin/sh
# Cập nhật bản đang chạy trên server: ./deploy.sh
# Server đặt trong .env: COMPOSE_PROJECT_NAME=antam, API_PORT=8080 (giữ DB và cổng tunnel của bản cũ).
set -eu
cd "$(dirname "$0")"
git pull --ff-only
# Giữ bản đang chạy làm đường lui:
#   docker tag antam-mvp2-api:truoc antam-mvp2-api && docker compose up -d --no-build
if docker image inspect antam-mvp2-api >/dev/null 2>&1; then docker tag antam-mvp2-api antam-mvp2-api:truoc; fi
docker compose build --pull     # test đỏ → dừng ở đây, bản cũ vẫn chạy
docker compose up -d
docker compose ps
