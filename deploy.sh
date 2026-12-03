#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

for bin in docker git; do
  command -v "$bin" >/dev/null || { echo "Missing command: $bin" >&2; exit 1; }
done
docker compose version >/dev/null || { echo 'Docker Compose v2 plugin required' >&2; exit 1; }
if [[ ! -f .env ]]; then
  cp .env.example .env
  echo 'Created .env. Set CACHE_IP to the host LAN IP (and optionally DNS_FORWARDERS), then run ./deploy.sh again.'
  exit 1
fi
# Load just CACHE_IP to ensure the example default wasn't left unchanged.
CACHE_IP="$(sed -n 's/^CACHE_IP=//p' .env | tail -1)"
if [[ -z "$CACHE_IP" || "$CACHE_IP" == 192.168.1.50 ]]; then
  echo 'Edit .env and set CACHE_IP to the Docker host LAN IP.' >&2
  exit 1
fi
if [[ ! -f upstream/etc/nginx/nginx.conf ]]; then
  if [[ -e upstream ]]; then
    echo 'upstream/ exists but nginx.conf is missing. Fix/remove upstream/ first.' >&2
    exit 1
  fi
  git clone --depth 1 --branch debian https://github.com/AurumWorksTech/nginx_lancache.git upstream
fi
mkdir -p logs
# Validate the substituted Compose model before building.
docker compose config --quiet
docker compose up -d --build
printf '\nDeployment status:\n'
docker compose ps
printf '\nTest DNS: dig @%s dl.google.com +short\n' "$CACHE_IP"
printf 'Monitor: http://%s:19999 (restrict to management network)\n' "$CACHE_IP"
printf 'Cache logs: tail -f logs/access.log\n'
