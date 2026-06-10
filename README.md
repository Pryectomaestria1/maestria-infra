# Maestria - Infraestructura Docker 🐳

Este repositorio centraliza la configuración de la infraestructura compartida para el sistema de microservicios. Contiene la definición de contenedores para las bases de datos, el message broker y el almacenamiento de objetos.

## 🛠️ Servicios Incluidos

El archivo `docker-compose.yml` levanta las siguientes dependencias locales:
- **PostgreSQL 15** (Puerto `5433` externo): Servidor de base de datos relacional. Aloja las bases de datos lógicas aisladas para `maestria-catalog-service` (`udemy_catalog_db`), `maestria-enrollment-service` (`udemy_enrollment_db`) y `maestria-sales-service` (`udemy_sales_db`).
- **MongoDB** (Puerto `27017` externo): Base de datos NoSQL.
- **RabbitMQ** (Puertos `5672` y `15672` para la consola web): Message broker utilizado para la mensajería asíncrona entre servicios.
- **MinIO** (Puertos `9000` y `9001` para la consola web): Almacenamiento local compatible con las APIs de AWS S3 para archivos de audio y video.

---

## 🚀 Cómo Ejecutar

1. Asegúrate de tener **Docker Desktop** instalado y ejecutándose en tu máquina.
2. Abre una terminal en la raíz de este directorio.
3. Ejecuta el comando:
   ```bash
   docker-compose up -d
   ```
4. Para verificar que todos los servicios estén listos:
   ```bash
   docker compose ps
   ```

---

## 🔐 Configuración de Acceso Local

### PostgreSQL:
- **Host:** `localhost`
- **Port:** `5433`
- **User:** `udemy_admin`
- **Password:** `udemy_password`

### RabbitMQ Management UI:
- **URL:** [http://localhost:15672](http://localhost:15672)
- **User:** `guest`
- **Password:** `guest`

### MinIO Console:
- **URL:** [http://localhost:9001](http://localhost:9001)
- **User:** `admin`
- **Password:** `password123`
- **Bucket pre-creado:** `udemy-media`
