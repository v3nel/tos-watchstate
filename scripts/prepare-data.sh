#!/usr/bin/env bash
# Prepare /Volume1/DockerAppData/watchstate so uid 1000 can write /config.
# Generates WS_API_KEY and WS_SYSTEM_SECRET once. Never overwrites them.
# Does not create the web administrator: WatchState asks for it on first visit.
set -euo pipefail

APP_ID="watchstate"
DATA_ROOT="${WATCHSTATE_DATA_ROOT:-/Volume1/DockerAppData/${APP_ID}}"
CONFIG_DIR="${DATA_ROOT}/config"
ENV_FILE="${CONFIG_DIR}/config/.env"
UID_NUM=1000
GID_NUM=1000

if [ "$(id -u)" -ne 0 ]; then
  exec sudo --preserve-env=WATCHSTATE_DATA_ROOT "$0" "$@"
fi

install -d -o "${UID_NUM}" -g "${GID_NUM}" -m 0755 \
  "${CONFIG_DIR}/backup" \
  "${CONFIG_DIR}/cache" \
  "${CONFIG_DIR}/config" \
  "${CONFIG_DIR}/db" \
  "${CONFIG_DIR}/debug" \
  "${CONFIG_DIR}/logs" \
  "${CONFIG_DIR}/webhooks" \
  "${CONFIG_DIR}/profiler"

chown -R "${UID_NUM}:${GID_NUM}" "${DATA_ROOT}"
find "${DATA_ROOT}" -type d -exec chmod 0755 {} +

touch "${ENV_FILE}"
chown "${UID_NUM}:${GID_NUM}" "${ENV_FILE}"
chmod 0600 "${ENV_FILE}"

python3 - "${ENV_FILE}" <<'PY'
import secrets
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8") if path.exists() else ""
lines = text.splitlines()
keys = {}
for line in lines:
    if not line or line.lstrip().startswith("#") or "=" not in line:
        continue
    name, value = line.split("=", 1)
    keys[name.strip()] = value

added = []
specs = (
    ("WS_API_KEY", 16),
    ("WS_SYSTEM_SECRET", 32),
)
for name, nbytes in specs:
    current = keys.get(name, "").strip().strip('"').strip("'")
    if current:
        continue
    lines.append(f"{name}={secrets.token_hex(nbytes)}")
    added.append(name)

path.write_text(("\n".join(lines).rstrip() + "\n") if lines else "", encoding="utf-8")
if added:
    print("secrets generated:", ", ".join(added))
else:
    print("secrets already present, left unchanged")
PY

chown "${UID_NUM}:${GID_NUM}" "${ENV_FILE}"
chmod 0600 "${ENV_FILE}"

# The values stay in the env file. Do not print them.
if ! su -s /bin/sh -c "test -w '${CONFIG_DIR}' && test -w '${ENV_FILE}'" "${UID_NUM}" 2>/dev/null; then
  # su to a numeric uid may be unavailable; fall back to a permission check.
  python3 - "${CONFIG_DIR}" "${ENV_FILE}" "${UID_NUM}" <<'PY'
import os, sys
config, env, uid = sys.argv[1:]
uid = int(uid)
st = os.stat(config)
mode = st.st_mode
writable = (st.st_uid == uid and mode & 0o200) or (mode & 0o002)
env_st = os.stat(env)
env_ok = env_st.st_uid == uid and (env_st.st_mode & 0o200)
if not writable or not env_ok:
    raise SystemExit(f"uid {uid} cannot write {config}")
print(f"writable by uid {uid}: {config}")
PY
else
  echo "writable by uid ${UID_NUM}: ${CONFIG_DIR}"
fi
