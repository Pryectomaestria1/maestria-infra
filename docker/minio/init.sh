#!/bin/sh
# docker/minio/init.sh
#
# One-shot init for the MinIO bucket used by the D2 presigned upload flow.
# Idempotent: safe to re-run on every compose up.
#
# Responsibilities:
#   1. Install the mc CLI (Alpine image does not ship it).
#   2. Create the udemy-media bucket if it does not exist.
#   3. Apply an anonymous-download policy so confirmed assets are world-readable.
#   4. Apply a CORS policy so the browser can PUT to the presigned URL
#      without the preflight being aborted.
#
# The CORS allowlist is read from CORS_ALLOWED_ORIGINS (comma-separated).
# Defaults to the local SPA origins when unset.

set -eu

BUCKET="${MEDIA_AWS_S3_BUCKET:-udemy-media}"
ALIAS="myminio"
ENDPOINT="http://minio:9000"
ALLOWED_ORIGINS="${CORS_ALLOWED_ORIGINS:-http://localhost:3000,http://localhost:5173}"

echo "[minio-init] installing mc..."
apk add --no-cache curl >/dev/null
curl -s -L -O https://dl.min.io/client/mc/release/linux-amd64/mc
chmod +x mc

echo "[minio-init] configuring alias to ${ENDPOINT}..."
./mc alias set "${ALIAS}" "${ENDPOINT}" "${MINIO_ROOT_USER}" "${MINIO_ROOT_PASSWORD}"

echo "[minio-init] ensuring bucket ${BUCKET} exists..."
./mc mb "${ALIAS}/${BUCKET}" --ignore-existing

echo "[minio-init] applying anonymous-download policy..."
./mc anonymous set download "${ALIAS}/${BUCKET}"

echo "[minio-init] applying CORS policy for origins: ${ALLOWED_ORIGINS}"

# Build a JSON CORS document from the comma-separated origin list.
# We emit AllowedMethods=[PUT,GET,HEAD] because the browser only does
# PUT (upload), GET (rendering), and HEAD (size probes) against MinIO.
# MaxAge=900 matches the presign expiry; AllowedHeaders=* keeps things
# flexible for whatever the SPA sends (Content-Type, x-amz-meta-*).
ORIGINS_JSON=""
IFS=','
for origin in ${ALLOWED_ORIGINS}; do
  # Trim whitespace
  origin_trimmed="$(echo "${origin}" | xargs)"
  if [ -n "${origin_trimmed}" ]; then
    if [ -z "${ORIGINS_JSON}" ]; then
      ORIGINS_JSON="\"${origin_trimmed}\""
    else
      ORIGINS_JSON="${ORIGINS_JSON}, \"${origin_trimmed}\""
    fi
  fi
done
unset IFS

cat > /tmp/cors.json <<EOF
{
  "CORSRules": [
    {
      "AllowedOrigins": [${ORIGINS_JSON}],
      "AllowedMethods": ["PUT", "GET", "HEAD"],
      "AllowedHeaders": ["*"],
      "ExposeHeaders": ["ETag", "Last-Modified", "Content-Length"],
      "MaxAgeSeconds": 900
    }
  ]
}
EOF

# mc cors set is idempotent: re-applying the same JSON leaves the bucket
# CORS unchanged, so this script is safe to re-run.
./mc cors set "${ALIAS}/${BUCKET}" /tmp/cors.json
rm -f /tmp/cors.json

echo "[minio-init] MinIO bucket ${BUCKET} initialized successfully!"
