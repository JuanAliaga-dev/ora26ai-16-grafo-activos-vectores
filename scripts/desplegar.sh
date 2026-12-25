#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "======================================"
echo "SolarSur - Despliegue de infraestructura"
echo "Proyecto 16 - Oracle AI Database 26ai"
echo "======================================"

if [[ ! -f config/.env ]]; then
    echo "ERROR: falta el archivo config/.env"
    echo "Copie config/.env.example y configure las credenciales."
    exit 1
fi

source config/.env

if ! docker info >/dev/null 2>&1; then
    echo "ERROR: Docker no esta disponible."
    exit 1
fi

echo "=== F1 - Contenedor Oracle ==="
bash scripts/crear-contenedor.sh

echo "=== F1 - Creacion de IAPDB ==="
bash scripts/crear-pdb.sh

echo "=== Esperando registro del servicio ==="

for intento in $(seq 1 30); do
    if docker exec "$ORACLE_CONTAINER" lsnrctl status 2>/dev/null |
        grep -i 'Service "IAPDB"' >/dev/null; then
        break
    fi
    sleep 2
done

echo "=== F1 - Instalacion de login.sql ==="
docker cp login.sql "${ORACLE_CONTAINER}:/tmp/solarsur-login.sql"

echo "=== F1 - Verificacion ==="
bash scripts/verificar.sh --solo-f1

echo "=== F2 y F3 - Modelo y operacion ==="
bash scripts/desplegar-operacion.sh

echo "=== Verificacion integral ==="
bash scripts/verificar.sh

echo "=== Despliegue finalizado correctamente ==="
