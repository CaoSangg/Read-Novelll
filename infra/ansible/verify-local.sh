#!/usr/bin/env bash
# Run from Linux with ansible-core, Jinja2, PyYAML and Compose v2. No EC2 needed.
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

ansible-playbook -i inventory.example.yml prepare.yml --syntax-check
# Force local transport even if the approval assertion regresses.
if ansible-playbook -i inventory.example.yml prepare.yml --check -c local >"$work/check" 2>&1; then
  echo "Missing approval guard" >&2
  exit 1
fi
grep -q 'assertion.*step7b_approved' "$work/check"

python3 - "$work" <<'PY'
import sys
from pathlib import Path

import jinja2
import yaml

target = Path(sys.argv[1])
env = jinja2.Environment(undefined=jinja2.StrictUndefined)
for template in Path("roles").glob("*/templates/*.j2"):
    rendered = env.from_string(template.read_text()).render(
        ecr_registry="123456789012.dkr.ecr.us-east-1.amazonaws.com",
        release_env="lab",
        app_digest="sha256:" + "a" * 64,
        caddy_digest="sha256:" + "b" * 64,
        public_host="reader.example.org",
        admin_ip="192.0.2.10",
        db_private_ip="10.0.2.10",
        postgres_image_id="sha256:" + "c" * 64,
        filesystem_uuid="00000000-0000-0000-0000-000000000001",
    )
    filename = template.stem
    if filename == "compose.yml":
        filename = template.parts[1] + ".yml"
    (target / filename).write_text(rendered)

services = yaml.safe_load((target / "app.yml").read_text())["services"]
assert "ports" not in services["app"]
assert services["app"]["environment"]["TRUSTED_PROXIES"] == services["caddy"]["networks"]["web"]["ipv4_address"]
for service in services.values():
    assert "@sha256:" in service["image"] and service["pull_policy"] == "never"
db = yaml.safe_load((target / "db.yml").read_text())["services"]["db"]
assert db["restart"] == "no" and db["pull_policy"] == "never"
assert not db["volumes"][0]["bind"]["create_host_path"]
assert db["ports"] == ["10.0.2.10:5432:5432"]
unit = (target / "readnovel-db.service").read_text()
for guard in ("mountpoint", "findmnt", ".ebs_mounted_ok", "PG_VERSION", "docker image inspect"):
    assert guard in unit.split("ExecStart=")[0]
PY

touch "$work/runtime.env"
docker compose -f "$work/app.yml" config --quiet
docker compose -f "$work/db.yml" config --quiet
# Syntax only. A controller does not have the guest's EBS or Docker units.
systemd-analyze verify --man=no --recursive-errors=no "$work/readnovel-db.service"
echo "Local checks passed"
