#!/usr/bin/env bash
# test/test-docker-compose.sh
#
# Validates docker-compose.yml + MinIO init assets for the D2 presigned
# upload flow.
#
# Asserts:
#  - MinIO image is pinned to a specific tag (no :latest)
#  - The pinned tag is RELEASE.2025-01-20T14-49-07Z
#  - CORS_ALLOWED_ORIGINS env is exposed to the MinIO service (or a
#    dedicated init service) so the init script can read it
#  - docker/minio/init.sh exists and is executable
#  - init.sh applies a CORS policy with mc cors set
#  - MINIO_PUBLIC_HOST / MINIO_PUBLIC_PORT are documented in .env.example
#  - The gateway no longer mounts a gateway_uploads volume (the static
#    /uploads/ surface is being retired in D2)
#
# Exits 0 on full pass; non-zero otherwise. Run via `make test` or
# `bash test/test-docker-compose.sh` from the repo root.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COMPOSE="$REPO_ROOT/docker-compose.yml"
ENV_EXAMPLE="$REPO_ROOT/.env.example"
INIT_SH="$REPO_ROOT/docker/minio/init.sh"

fail() { echo "FAIL: $1"; exit 1; }
ok() { echo "  ok: $1"; }

[ -f "$COMPOSE" ] || fail "$COMPOSE not found"
[ -f "$ENV_EXAMPLE" ] || fail "$ENV_EXAMPLE not found"

# ─── 1. MinIO image pin ────────────────────────────────────────────────────

MINIO_IMAGE="$(grep -E '^\s*image:\s*minio/minio:' "$COMPOSE" | head -1 | sed -E 's/^\s*image:\s*//')"

[ -n "$MINIO_IMAGE" ] || fail "MinIO service has no image line"
ok "MinIO image line: $MINIO_IMAGE"

[[ "$MINIO_IMAGE" == *":latest" ]] && fail "MinIO image is pinned to :latest; must be a specific tag"
ok "MinIO image is not :latest"

EXPECTED_TAG="minio/minio:RELEASE.2025-01-20T14-49-07Z"
[ "$MINIO_IMAGE" = "$EXPECTED_TAG" ] || fail "MinIO image must be '$EXPECTED_TAG'; got '$MINIO_IMAGE'"
ok "MinIO image pinned to $EXPECTED_TAG"

# ─── 2. CORS env wiring ────────────────────────────────────────────────────

if ! grep -q 'CORS_ALLOWED_ORIGINS' "$COMPOSE"; then
  fail "docker-compose.yml does not expose CORS_ALLOWED_ORIGINS to any service"
fi
ok "CORS_ALLOWED_ORIGINS is referenced in docker-compose.yml"

if ! grep -q '^CORS_ALLOWED_ORIGINS=' "$ENV_EXAMPLE"; then
  fail ".env.example is missing CORS_ALLOWED_ORIGINS"
fi
ok ".env.example documents CORS_ALLOWED_ORIGINS"

# ─── 3. Init script exists and applies CORS ────────────────────────────────

[ -f "$INIT_SH" ] || fail "$INIT_SH not found (must be created for the D2 init refactor)"
[ -x "$INIT_SH" ] || fail "$INIT_SH is not executable (chmod +x)"
ok "init.sh exists and is executable"

if ! grep -q 'mc cors set' "$INIT_SH"; then
  fail "init.sh does not call 'mc cors set' (the CORS policy is what makes presigned PUTs work from the browser)"
fi
ok "init.sh applies a CORS policy via 'mc cors set'"

# ─── 4. New env vars documented ────────────────────────────────────────────

for var in MINIO_PUBLIC_HOST MINIO_PUBLIC_PORT UPLOADS_V2; do
  if ! grep -qE "^${var}=" "$ENV_EXAMPLE"; then
    fail ".env.example is missing $var"
  fi
done
ok "MINIO_PUBLIC_HOST, MINIO_PUBLIC_PORT, UPLOADS_V2 are documented in .env.example"

# ─── 5. gateway_uploads volume is retired ──────────────────────────────────

if grep -q 'gateway_uploads' "$COMPOSE"; then
  fail "docker-compose.yml still references the gateway_uploads volume (D2 retires the /uploads/ static surface)"
fi
ok "gateway_uploads volume is no longer referenced"

echo ""
echo "PASS: docker-compose.yml and init assets support the D2 presigned-URL flow"
