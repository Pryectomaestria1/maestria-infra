# prisma-migrate/Dockerfile
#
# One-shot image: runs `prisma db push` against the four Prisma-using
# databases (user_db, catalog_db, enrollment_db, sales_db) so the
# application services do not crash on Prisma error P2021 during
# stack startup.
#
# The build context for this image is ./prisma-migrate, and the
# four sibling Prisma schemas are injected via named `additional_contexts`
# in docker-compose.yml (user-schema, catalog-schema, enrollment-schema,
# sales-schema). BuildKit is required (default on Docker Engine >= 23).

FROM node:20

# Pinned Prisma CLI matching the sibling services' prisma@^5.22.0.
# Installed globally so `npx prisma` resolves without a local install step.
RUN npm install -g prisma@5.22.0 \
    && npm cache clean --force

WORKDIR /app

# Pull each sibling prisma schema into the image at a stable path the
# entrypoint can reference.
COPY --from=user-schema        prisma/schema.prisma /app/schemas/user-service/schema.prisma
COPY --from=catalog-schema     prisma/schema.prisma /app/schemas/catalog-service/schema.prisma
COPY --from=enrollment-schema  prisma/schema.prisma /app/schemas/enrollment-service/schema.prisma
COPY --from=sales-schema       prisma/schema.prisma /app/schemas/sales-service/schema.prisma

COPY entrypoint.sh ./entrypoint.sh
RUN chmod +x ./entrypoint.sh

ENTRYPOINT ["./entrypoint.sh"]
