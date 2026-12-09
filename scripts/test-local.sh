#!/usr/bin/env bash
# Chapter 13 local run of the generated compose file.
# Default: x86_64 image. Pass --arm to run the aarch64 image under QEMU.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH="x86_64"
if [ "${1:-}" = "--arm" ]; then
  ARCH="aarch64"
fi
COMPOSE="${ROOT}/package/${ARCH}/docker-compose.yml"
DATA="/Volume1/DockerAppData/watchstate/config"
MARK="${DATA}/config/.persist-check"
WAIT_SECS=180
if [ "${ARCH}" = "aarch64" ]; then
  WAIT_SECS=480
fi

if [ ! -f "${COMPOSE}" ]; then
  bash "${ROOT}/scripts/build.sh"
fi
bash "${ROOT}/scripts/prepare-data.sh"

docker_cmd() {
  if docker info >/dev/null 2>&1; then
    docker "$@"
  else
    sudo docker "$@"
  fi
}

echo "=== compose config ${ARCH} ==="
docker_cmd compose -f "${COMPOSE}" -p watchstate config -q

echo "=== up ${ARCH} ==="
docker_cmd compose -f "${COMPOSE}" -p watchstate up -d

cleanup() {
  docker_cmd compose -f "${COMPOSE}" -p watchstate down || true
}
trap cleanup EXIT

echo "=== wait for healthy ==="
deadline=$((SECONDS + WAIT_SECS))
status="starting"
while [ "${SECONDS}" -lt "${deadline}" ]; do
  status="$(docker_cmd inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' watchstate 2>/dev/null || echo missing)"
  echo "health=${status}"
  if [ "${status}" = "healthy" ]; then
    break
  fi
  if [ "${status}" = "unhealthy" ]; then
    docker_cmd logs --tail 120 watchstate || true
    exit 1
  fi
  sleep 5
done
if [ "${status}" != "healthy" ]; then
  docker_cmd logs --tail 160 watchstate || true
  echo "container did not become healthy (last=${status})"
  exit 1
fi

echo "=== identity ==="
id_out="$(docker_cmd exec watchstate id)"
echo "${id_out}"
printf '%s\n' "${id_out}" | grep -q 'uid=1000'
printf '%s\n' "${id_out}" | grep -q 'gid=1000'

echo "=== image pin ==="
docker_cmd inspect --format 'image={{.Config.Image}} user={{.Config.User}} arch={{.Platform}} privileged={{.HostConfig.Privileged}} network={{.HostConfig.NetworkMode}}' watchstate

echo "=== HTTP ==="
code="$(curl -fsS -o /tmp/watchstate-health.json -w '%{http_code}' http://127.0.0.1:18080/v1/api/system/healthcheck)"
echo "health_http=${code}"
test "${code}" = "200"
head -c 300 /tmp/watchstate-health.json || true
echo
ui="$(curl -sS -o /dev/null -w '%{http_code}' http://127.0.0.1:18080/)"
echo "ui_http=${ui}"

echo "=== volume write ==="
docker_cmd exec watchstate sh -c "printf 'ok\n' > /config/config/.persist-check"
grep -q ok "${MARK}"
stat -c 'mark owner=%u:%g mode=%a' "${MARK}"

echo "=== stop keeps data ==="
docker_cmd compose -f "${COMPOSE}" -p watchstate down
test -f "${MARK}"
test -f "${DATA}/config/.env"
# .env must stay mode 600 and must not be printed.
stat -c 'env owner=%u:%g mode=%a' "${DATA}/config/.env"
docker_cmd compose -f "${COMPOSE}" -p watchstate up -d

deadline=$((SECONDS + WAIT_SECS))
status="starting"
while [ "${SECONDS}" -lt "${deadline}" ]; do
  status="$(docker_cmd inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' watchstate 2>/dev/null || echo missing)"
  if [ "${status}" = "healthy" ]; then
    break
  fi
  if [ "${status}" = "unhealthy" ]; then
    docker_cmd logs --tail 80 watchstate || true
    exit 1
  fi
  sleep 5
done
test "${status}" = "healthy"
grep -q ok "${MARK}"
code="$(curl -fsS -o /dev/null -w '%{http_code}' http://127.0.0.1:18080/v1/api/system/healthcheck)"
test "${code}" = "200"
echo "restart_http=${code}"
echo "PASS ${ARCH}"
