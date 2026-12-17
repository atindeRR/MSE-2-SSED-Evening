#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
set -C
hub=${1:-danishmbox}
[[ -z "$hub" || "$hub" =~ ^[a-z0-9][a-z0-9_-]*$ ]] || { echo "Invalid Docker Hub username"; exit 1; }
pg=$(openssl rand -hex 24)
jwt=$(openssl rand -hex 32)
printf 'POSTGRES_USER=taskflow_user\nPOSTGRES_DB=taskflow\nPOSTGRES_PASSWORD=%s\nJWT_SECRET=%s\nDOCKERHUB_USERNAME=%s\n' "$pg" "$jwt" "$hub" > .env
echo "Created .env with fresh local credentials. Keep this file private."
