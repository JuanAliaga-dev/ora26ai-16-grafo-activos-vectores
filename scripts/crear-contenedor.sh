#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [[ ! -f config/.env ]]; then
    echo "ERROR: falta config/.env"
    exit 1
fi

source config/.env

: "${ORACLE_IMAGE:?Falta ORACLE_IMAGE}"
: "${ORACLE_CONTAINER:?Falta ORACLE_CONTAINER}"
: "${ORACLE_VOLUME:?Falta ORACLE_VOLUME}"
: "${ORACLE_PORT:?Falta ORACLE_PORT}"
: "${ORACLE_PWD:?Falta ORACLE_PWD}"

echo "=== SolarSur - Infraestructura Oracle ==="

if docker container inspect "$ORACLE_CONTAINER" >/dev/null 2>&1; then

    echo "El contenedor ya existe."

    if [[ "$(docker inspect -f '{{.State.Running}}' "$ORACLE_CONTAINER")" != "true" ]]; then
        echo "Iniciando contenedor existente..."
        docker start "$ORACLE_CONTAINER"
    else
        echo "El contenedor ya está en ejecución."
    fi

else

    echo "Preparando volumen persistente..."
    docker volume create "$ORACLE_VOLUME"

    echo "Creando contenedor Oracle..."

    export ORACLE_PWD

    docker run -d \
        --name "$ORACLE_CONTAINER" \
        -p "127.0.0.1:${ORACLE_PORT}:1521" \
        -e ORACLE_PWD \
        -v "${ORACLE_VOLUME}:/opt/oracle/oradata" \
        "$ORACLE_IMAGE"

    unset ORACLE_PWD

fi

echo "Esperando disponibilidad de Oracle..."

for intento in $(seq 1 90); do

    estado=$(docker inspect \
        --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' \
        "$ORACLE_CONTAINER")

    echo "Intento $intento/90 - Estado: $estado"

    if [[ "$estado" == "healthy" ]]; then
        echo "Oracle disponible correctamente."
        exit 0
    fi

    if [[ "$estado" == "exited" || "$estado" == "dead" ]]; then
        echo "ERROR: el contenedor se ha detenido."
        exit 1
    fi

    sleep 10

done

echo "ERROR: Oracle no está disponible tras 15 minutos."
exit 1
