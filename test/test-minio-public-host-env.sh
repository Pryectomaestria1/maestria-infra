#!/usr/bin/env bash
# test/test-minio-public-host-env.sh
#
# Validates that the MINIO_PUBLIC_HOST and MINIO_PUBLIC_PORT env vars
# are wired into the containers that build canonical URLs returned
# to clients. As of verify-1 (2026-06-14) this was a CRITICAL (C1):
#   - media-service calls loadMediaServiceConfig() at startup, which
#     throws when MINIO_PUBLIC_HOST is unset -> container crashes.
#   - api-gateway is being upgraded in F2.2 to build canonicalUrl
#     from the same env, so it must also receive them.
#
# Approach: run `docker compose config` to render the compose file
# with env interpolation, then assert both containers have the
# expected env entries. The test exits 0 on full pass.
#
# Run via `bash test/test-minio-public-host-env.sh` from the repo
# root. The script does NOT start the stack.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COMPOSE="$REPO_ROOT/docker-compose.yml"
ENV_FILE="$REPO_ROOT/.env"

fail() { echo "FAIL: $1"; exit 1; }
ok() { echo "  ok: $1"; }

[ -f "$COMPOSE" ] || fail "$COMPOSE not found"
[ -f "$ENV_FILE" ] || fail "$ENV_FILE not found (needed to render the compose for the assertion)"

# ─── 1. Render the compose with env interpolation ─────────────────
# `--format json` makes the lookup deterministic. `--env-file`
# points at the active `.env` so `${MINIO_PUBLIC_HOST}` resolves to
# a real value (otherwise the rendered YAML would show
# `${MINIO_PUBLIC_HOST}` as a literal and the test would pass for
# the wrong reason - i.e. the variable is in the file but undefined
# at runtime). stderr is captured separately so warnings don't
# pollute the JSON the test parses.
RENDERED_FILE="$(mktemp)"
STDERR_FILE="$(mktemp)"
trap 'rm -f "$RENDERED_FILE" "$STDERR_FILE"' EXIT
if ! docker compose --env-file "$ENV_FILE" -f "$COMPOSE" config --format json \
     > "$RENDERED_FILE" 2> "$STDERR_FILE"; then
  cat "$STDERR_FILE"
  fail "docker compose config failed"
fi

# ─── 2. Quick sanity grep on the rendered file ────────────────────
for var in MINIO_PUBLIC_HOST MINIO_PUBLIC_PORT; do
  if ! grep -q "\"$var\"" "$RENDERED_FILE"; then
    fail "rendered compose does not declare $var anywhere (no container receives it)"
  fi
  ok "rendered compose references $var"
done

# ─── 3. media-service container has both vars ──────────────────────
# Use python3 for structured lookup because the JSON contains a
# "name=...,value=..." pair per env entry; grep is not enough to
# confirm a var lands in the right container.
python3 - "$RENDERED_FILE" <<'PY' || fail "media-service is missing one or both MINIO_PUBLIC_* env vars (CRITICAL C1)"
import json, sys
with open(sys.argv[1]) as f:
    data = json.load(f)
services = data.get("services", {}) or {}
ms = services.get("media-service")
if not ms:
    print("media-service service block is absent from rendered compose")
    sys.exit(1)
env = ms.get("environment", {}) or {}
missing = [v for v in ("MINIO_PUBLIC_HOST", "MINIO_PUBLIC_PORT") if v not in env]
if missing:
    print(f"media-service environment is missing: {', '.join(missing)}; have {sorted(env.keys())}")
    sys.exit(1)
print(f"  ok: media-service has MINIO_PUBLIC_HOST={env.get('MINIO_PUBLIC_HOST')!r}, MINIO_PUBLIC_PORT={env.get('MINIO_PUBLIC_PORT')!r}")
PY

# ─── 4. api-gateway container has both vars ───────────────────────
python3 - "$RENDERED_FILE" <<'PY' || fail "api-gateway is missing one or both MINIO_PUBLIC_* env vars (needed by C2 fix in api-gateway)"
import json, sys
with open(sys.argv[1]) as f:
    data = json.load(f)
services = data.get("services", {}) or {}
gw = services.get("api-gateway")
if not gw:
    print("api-gateway service block is absent from rendered compose")
    sys.exit(1)
env = gw.get("environment", {}) or {}
missing = [v for v in ("MINIO_PUBLIC_HOST", "MINIO_PUBLIC_PORT") if v not in env]
if missing:
    print(f"api-gateway environment is missing: {', '.join(missing)}; have {sorted(env.keys())}")
    sys.exit(1)
print(f"  ok: api-gateway has MINIO_PUBLIC_HOST={env.get('MINIO_PUBLIC_HOST')!r}, MINIO_PUBLIC_PORT={env.get('MINIO_PUBLIC_PORT')!r}")
PY

echo ""
echo "PASS: media-service and api-gateway both receive MINIO_PUBLIC_HOST and MINIO_PUBLIC_PORT"
