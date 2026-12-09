#!/usr/bin/env bash
# Build the two TOS 7 Docker archives (x86_64 and aarch64).
# The archive root contains exactly config.ini, watchstate.lang, watchstate.svg
# and docker-compose.yml (guide chapter 9.2).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

python3 - <<'PY'
import gzip
import io
import json
import tarfile
from pathlib import Path

root = Path(".")
lock = json.loads((root / "image-lock.json").read_text(encoding="utf-8"))
common = root / "package" / "common"
template = (root / "package" / "templates" / "docker-compose.yml.tpl").read_text(encoding="utf-8")
config_src = (common / "config.ini").read_text(encoding="utf-8")
lang = (common / "watchstate.lang").read_bytes()
svg = (common / "watchstate.svg").read_bytes()

if lang.startswith(b"\xef\xbb\xbf") or svg.startswith(b"\xef\xbb\xbf") or config_src.encode().startswith(b"\xef\xbb\xbf"):
    raise SystemExit("BOM is not allowed")
for blob in (lang, svg, config_src.encode(), template.encode()):
    if b"\r" in blob:
        raise SystemExit("CRLF is not allowed")

if "@PLATFORM@" not in config_src:
    raise SystemExit("config.ini is missing @PLATFORM@")
if "__MANIFEST_DIGEST__" not in template:
    raise SystemExit("compose template is missing __MANIFEST_DIGEST__")

forbidden = ("privileged:", "network_mode:", "docker.sock", "cap_add:", ":latest", "ghcr.io", "quay.io")
dist = root / "dist"
dist.mkdir(exist_ok=True)
sums = []

for platform in ("x86_64", "aarch64"):
    digest = lock["architectures"][platform]["manifest_digest"]
    if not digest.startswith("sha256:") or len(digest) != 7 + 64:
        raise SystemExit(f"bad digest for {platform}")
    arch_dir = root / "package" / platform
    arch_dir.mkdir(parents=True, exist_ok=True)

    config_text = config_src.replace("@PLATFORM@", platform)
    config = json.loads(config_text)
    if config["platform"] != platform or config["id"] != "watchstate":
        raise SystemExit("rendered config.ini is inconsistent")
    if config["application_type"] != "docker" or "DockerEngine" not in config["depend"]:
        raise SystemExit("docker metadata is incomplete")
    config_out = (json.dumps(config, ensure_ascii=False, indent=2) + "\n").encode()

    compose = template.replace("__MANIFEST_DIGEST__", digest)
    if any(token in compose for token in forbidden):
        raise SystemExit(f"forbidden token in {platform} compose")
    if f"watchstate:v1.11.1@{digest}" not in compose:
        raise SystemExit("image pin was not rendered")
    compose_out = compose.encode()

    (arch_dir / "config.ini").write_bytes(config_out)
    (arch_dir / "watchstate.lang").write_bytes(lang)
    (arch_dir / "watchstate.svg").write_bytes(svg)
    (arch_dir / "docker-compose.yml").write_bytes(compose_out)

    archive = dist / f"watchstate_{platform}.tar.gz"
    payload = [
        ("config.ini", config_out),
        ("watchstate.lang", lang),
        ("watchstate.svg", svg),
        ("docker-compose.yml", compose_out),
    ]
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.GNU_FORMAT) as tar:
        for name, data in payload:
            info = tarfile.TarInfo(name=name)
            info.size = len(data)
            info.mode = 0o640
            info.uid = 0
            info.gid = 0
            info.uname = "root"
            info.gname = "root"
            info.mtime = 1765238400
            tar.addfile(info, io.BytesIO(data))
    gz = gzip.compress(raw.getvalue(), mtime=0)
    archive.write_bytes(gz)
    import hashlib
    digest_hex = hashlib.sha256(gz).hexdigest()
    sums.append(f"{digest_hex}  {archive.name}")
    print(f"{archive.name} {digest_hex}")

(dist / "SHA256SUMS").write_text("\n".join(sums) + "\n", encoding="utf-8")
PY

python3 -m json.tool package/x86_64/config.ini >/dev/null
python3 -m json.tool package/aarch64/config.ini >/dev/null
if command -v docker >/dev/null 2>&1; then
  docker compose -f package/x86_64/docker-compose.yml config -q
  docker compose -f package/aarch64/docker-compose.yml config -q
fi

echo "archives:"
sha256sum dist/watchstate_x86_64.tar.gz dist/watchstate_aarch64.tar.gz
tar -tzf dist/watchstate_x86_64.tar.gz
tar -tzf dist/watchstate_aarch64.tar.gz
