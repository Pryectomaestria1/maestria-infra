#!/bin/sh
# prisma-migrate/entrypoint.sh
#
# One-shot migration: pushes the four Prisma schemas to their respective
# logical databases. Runs once per stack startup; exit 0 means the four
# Prisma-using application services are allowed to start.
#
# POSIX sh (not bash) — node:20-alpine ships busybox sh, keeping the
# image small and free of glibc/bash deps.

set -eu

push_schema() {
  svc="$1"
  url_var="$2"

  # Indirect expansion: read the value of the env var whose NAME is in $url_var.
  eval "url=\${$url_var:-}"

  if [ -z "$url" ]; then
    printf '[prisma-migrate] ERROR: env var %s is empty or unset\n' "$url_var" >&2
    exit 1
  fi

  printf '[prisma-migrate] Pushing schema for %s (using %s)\n' "$svc" "$url_var"

  # The Prisma CLI reads DATABASE_URL from the environment. We export it
  # per-iteration so each push hits the correct logical database.
  DATABASE_URL="$url" npx prisma db push \
    --skip-generate \
    --accept-data-loss \
    --schema="/app/schemas/${svc}/schema.prisma"

  printf '[prisma-migrate] %s schema pushed successfully\n' "$svc"
}

push_schema "user-service"       "USER_DATABASE_URL"
push_schema "catalog-service"    "CATALOG_DATABASE_URL"
push_schema "enrollment-service" "ENROLLMENT_DATABASE_URL"
push_schema "sales-service"      "SALES_DATABASE_URL"

printf '[prisma-migrate] All four schemas pushed. Exiting.\n'
