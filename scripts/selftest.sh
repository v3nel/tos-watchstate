#!/usr/bin/env bash
# Run TOSAppSelfTestingTool v1.0.3-beta against both archives.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOL_DIR="${ROOT}/tools"
mkdir -p "${TOOL_DIR}"
TOOL="${TOOL_DIR}/TOSAppSelfTestingTool_amd64"
URL="https://github.com/terramaster-tos/tos-app-pkg-tools/releases/download/v1.0.3-beta/TOSAppSelfTestingTool_amd64"
SUM="7d4fdc3ad5515322d1b947f344c293d66df6063a6047b1dbd57d5bdecad11234"

if [ ! -x "${TOOL}" ]; then
  curl -fsSL -o "${TOOL}" "${URL}"
  chmod +x "${TOOL}"
fi
echo "${SUM}  ${TOOL}" | sha256sum -c -

"${TOOL}" -v
fail=0
for arch in x86_64 aarch64; do
  pkg="${ROOT}/dist/watchstate_${arch}.tar.gz"
  echo "=== ${pkg} ==="
  if ! "${TOOL}" -c "${pkg}" -o "${ROOT}/dist/reports"; then
    fail=1
  fi
done
exit "${fail}"
