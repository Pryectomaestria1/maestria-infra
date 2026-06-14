# Maestria - Orquestador del Stack Completo 🐳

Este repositorio expone el **`docker-compose.yml` autoritativo** del sistema de microservicios. Desde acá se levantan los recursos compartidos (PostgreSQL, RabbitMQ, MinIO, pgAdmin) y los seis microservicios de aplicación (api-gateway, user-service, catalog-service, media-service, enrollment-service, sales-service) con un único comando.

## 🧱 Servicios Incluidos

### Plataforma

| Servicio       | Imagen                    | Puerto host → contenedor | Propósito                                  |
|----------------|---------------------------|--------------------------|--------------------------------------------|
| `postgres`     | `postgres:15`             | `5434 → 5432`            | Persistencia relacional (4 DBs lógicas)    |
| `pgadmin`      | `dpage/pgadmin4`          | `5050 → 80`              | UI de administración de Postgres           |
| `rabbitmq`     | `rabbitmq:3-management`   | `5672`, `15672`          | Broker de eventos (AMQP + UI)              |
| `minio`        | `minio/minio:latest`      | `9000`, `9001`           | Object storage S3-compatible + consola     |
| `minio-create-bucket` | `alpine:latest`   | —                        | Inicializa el bucket `udemy-media`         |

### Aplicación

| Servicio              | Puerto host → contenedor | Transporte        | Persistencia                |
|-----------------------|--------------------------|-------------------|-----------------------------|
| `api-gateway`         | `3000 → 3000`            | HTTP/REST         | —                           |
| `user-service`        | interno (50051)          | gRPC              | `user_db` (Postgres)        |
| `catalog-service`     | interno (50052)          | gRPC              | `catalog_db` (Postgres)     |
| `media-service`       | interno (50053)          | gRPC              | — (stateless, usa MinIO)    |
| `enrollment-service`  | interno (50054)          | gRPC + RabbitMQ   | `enrollment_db` (Postgres)  |
| `sales-service`       | interno (50055)          | gRPC + RabbitMQ   | `sales_db` (Postgres)       |

> Los puertos gRPC quedan internos; para depurar se entra con `docker compose exec <service> sh`.

## 📂 Sibling Layout Requerido

Los seis repos de aplicación deben estar **hermanos** de este:

```
directorio-padre/
├── maestria-infra/                ← correr `docker compose up -d` desde acá
├── maestria-api-gateway/
├── maestria-user-service/
├── maestria-catalog-service/
├── maestria-media-service/
├── maestria-enrollment-service/
├── maestria-sales-service/
└── maestria-grpc-contracts/      ← NO se monta; cada Dockerfile lo clona en build-time
```

## 🚀 Cómo Ejecutar

### Arranque limpio (primera vez)

```bash
cp .env.example .env
docker compose up -d --build
docker compose ps
```

Deberías ver 11 contenedores en estado `running` o `healthy` y, además, dos one-shots ya finalizados: `minio-create-bucket` y `prisma-migrate` en `Exited (0)`.

> **Migraciones Prisma automáticas.** El servicio one-shot `prisma-migrate` corre `prisma db push` contra las cuatro bases lógicas (`user_db`, `catalog_db`, `enrollment_db`, `sales_db`) **antes** de que arranquen los cuatro microservicios de Prisma. Ya no hace falta invocar Prisma a mano — un arranque limpio con `docker volume rm maestria-infra_postgres_data && docker compose up -d --build` debe dejar los seis servicios de aplicación en `healthy` sin pasos manuales. Si modificás un schema, re-ejecutá el push con `docker compose up -d --force-recreate prisma-migrate`.

### Verificación rápida

```bash
# 4 bases lógicas creadas
docker compose exec postgres psql -U udemy_admin -d postgres -c "\l"

# Bucket de MinIO creado
docker compose run --rm minio-create-bucket

# Gateway vivo (responde 401 porque el guard JWT está activo)
curl -i http://localhost:3000/v1
```

### Apagado

```bash
# Conserva datos (volúmenes nombrados)
docker compose down

# Borra datos también (reset completo)
docker compose down -v
```

## 🔄 Upgrade desde el esquema legacy (puerto 5433)

Si ya tenías un volumen `postgres_data` del esquema anterior:

```bash
docker compose down
docker volume rm maestria-infra_postgres_data
docker compose up -d --build
```

El script `postgres/init/01-create-databases.sql` solo se ejecuta en un cluster vacío. Si el volumen conserva datos del esquema 5433, hay que borrarlo.

## ⚙️ Configuración

Todas las variables de runtime se leen desde `.env` (basado en `.env.example`). Las credenciales por defecto son las de desarrollo local y **no deben usarse en staging o producción**.

Las imágenes de la plataforma (`postgres`, `rabbitmq`, `minio`, `pgadmin`) están pineadas a tags específicos para reproducibilidad. Los seis servicios de aplicación se construyen localmente desde sus repos hermanos.

## 🧪 Verificaciones útiles

| Verificación | Comando |
|---|---|
| Sintaxis del compose | `docker compose config --quiet` |
| Servicios declarados | `docker compose config --services` (debe excluir `mongodb` y `mongo-express`) |
| Healthcheck de Postgres | `docker compose exec postgres pg_isready -U udemy_admin` |
| Migración Prisma | `docker compose ps prisma-migrate` — debe mostrar `Exit 0` tras un arranque limpio |
| Cola de RabbitMQ | `http://localhost:15672` (guest/guest) |
| Consola MinIO | `http://localhost:9001` (admin / password123) |
| pgAdmin | `http://localhost:5050` (admin@udemy.com / admin) |
| Logs de un servicio | `docker compose logs -f user-service` |
| Shell en un servicio | `docker compose exec user-service sh` |

## 📁 Contenido del Repositorio

| Archivo | Propósito |
|---|---|
| `docker-compose.yml` | Orquestador autoritativo del stack |
| `.env.example` | Plantilla de variables de entorno |
| `.gitignore` | Ignora `.env`, `.atl/`, `openspec/` |
| `postgres/init/01-create-databases.sql` | Crea las 4 DBs lógicas en primer arranque |
| `README.md` | Este documento |
