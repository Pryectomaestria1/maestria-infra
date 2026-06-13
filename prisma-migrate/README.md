# prisma-migrate

One-shot Compose service that runs `prisma db push` against the four
Prisma-using databases (`user_db`, `catalog_db`, `enrollment_db`,
`sales_db`) during `docker compose up` so the application services
do not crash on Prisma error `P2021`. Built on `node:20-alpine` with a
pinned `prisma@5.22.0` CLI; the entrypoint is a POSIX `sh` script that
loops the four sibling schemas, exports the matching `*_DATABASE_URL`
from `.env`, and runs `npx prisma db push --skip-generate --accept-data-loss`.
Exits 0 only when all four pushes succeed; the four Prisma app services
gated on `service_completed_successfully` will not start until then.
