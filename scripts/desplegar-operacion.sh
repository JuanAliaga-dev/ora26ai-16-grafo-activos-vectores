#!/usr/bin/env bash

set +x
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

source config/.env

: "${ORACLE_CONTAINER:?Falta ORACLE_CONTAINER}"
: "${SOLAR_OWNER_PWD:?Falta SOLAR_OWNER_PWD}"
: "${SOLAR_APP_PWD:?Falta SOLAR_APP_PWD}"
: "${SOLAR_OPS_PWD:?Falta SOLAR_OPS_PWD}"

[[ "$ORACLE_CONTAINER" == "oraia-16" ||
   "$ORACLE_CONTAINER" == "oraia-16-test" ]] || {
    echo "ERROR: Contenedor incorrecto."
    exit 1
}

[[ "$ORACLE_PDB" == "IAPDB" ]] || {
    echo "ERROR: PDB incorrecta."
    exit 1
}

puerto=$(docker port "$ORACLE_CONTAINER" 1521/tcp)

[[ "$puerto" == "127.0.0.1:${ORACLE_PORT}" ]] || {
    echo "ERROR: Puerto Docker diferente al configurado."
    exit 1
}

echo "=== Preparacion del entorno Python ==="

if [[ ! -x .venv/bin/python ]]; then
    python3 -m venv .venv
fi

PYTHON=".venv/bin/python"

"$PYTHON" -m pip install -r requirements.txt

ejecutar_owner() {
    {
        printf 'WHENEVER SQLERROR EXIT FAILURE\n'
        printf 'WHENEVER OSERROR EXIT FAILURE\n'
        printf 'SET ECHO OFF\n'
        printf 'SET VERIFY OFF\n'
        printf 'SET SQLBLANKLINES ON\n'
        printf 'CONNECT SOLAR_OWNER/"%s"@//localhost:1521/IAPDB\n' \
            "$SOLAR_OWNER_PWD"

        cat "$1"
    } | docker exec -i "$ORACLE_CONTAINER" \
        sqlplus -L -s /nolog
}

echo "=== F3 - Tablespaces ==="

docker exec -i "$ORACLE_CONTAINER" \
    sqlplus -s / as sysdba < sql/10_tablespaces.sql

echo "=== F3 - Cuentas y cuotas ==="

bash scripts/crear-cuentas.sh

echo "=== F2 - Comprobacion del modelo ==="

estado_modelo=$(
docker exec -i "$ORACLE_CONTAINER" sqlplus -s / as sysdba <<'SQL'
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE
SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET VERIFY OFF

ALTER SESSION SET CONTAINER = IAPDB;

SELECT COUNT(*)
FROM dba_tables
WHERE owner = 'SOLAR_OWNER'
AND table_name IN (
    'ACTIVOS','RELACIONES','CONTRATOS',
    'PARTES_AVERIA','VECTORES_AVERIA','USUARIO_PLANTA'
);

EXIT SUCCESS
SQL
)

estado_modelo=$(printf '%s' "$estado_modelo" | tr -d '[:space:]')

case "$estado_modelo" in
    0)
        echo "Creando modelo de datos..."
        ejecutar_owner sql/20_modelo.sql
        ;;
    6)
        echo "Modelo existente. Se conservan las tablas."
        ;;
    *)
        echo "ERROR: Modelo incompleto o estado inesperado."
        exit 1
        ;;
esac

echo "=== F2 - Comprobacion de datos existentes ==="

estado_datos=$(
docker exec -i "$ORACLE_CONTAINER" sqlplus -s / as sysdba <<'SQL'
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE
SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0

ALTER SESSION SET CONTAINER = IAPDB;

SELECT
    (SELECT COUNT(*) FROM solar_owner.activos) +
    (SELECT COUNT(*) FROM solar_owner.relaciones) +
    (SELECT COUNT(*) FROM solar_owner.contratos) +
    (SELECT COUNT(*) FROM solar_owner.partes_averia) +
    (SELECT COUNT(*) FROM solar_owner.usuario_planta) +
    (SELECT COUNT(*) FROM solar_owner.vectores_averia)
FROM dual;

EXIT SUCCESS
SQL
)

estado_datos=$(printf '%s' "$estado_datos" | tr -d '[:space:]')

if [[ ! "$estado_datos" =~ ^[0-9]+$ ]]; then
    echo "ERROR: No se pudo comprobar el volumen de datos."
    exit 1
fi

if [[ "$estado_datos" == "0" ]]; then

    echo "Generando datos sinteticos..."

    "$PYTHON" datos/generar.py \
        --escala full \
        --seed 42 \
        --out-dir datos/generados \
        --sin-tests

    echo "Cargando datos iniciales..."

    "$PYTHON" datos/cargar.py \
        --in-dir datos/generados \
        --batch-size 5000

else
    echo "Datos existentes: $estado_datos filas."
    echo "Se omite la carga para conservar los datos."
fi

echo "=== F2 - Verificacion de datos ==="

"$PYTHON" datos/verificar_f2.py --db

echo "=== F3 - Mantenimiento ==="

ejecutar_owner sql/30_mantenimiento.sql

echo "=== F3 - Alertas ==="

docker exec -i "$ORACLE_CONTAINER" \
    sqlplus -s / as sysdba < sql/35_alertas.sql

echo "=== F3 - Informe de salud ==="

docker exec -i "$ORACLE_CONTAINER" \
    sqlplus -s / as sysdba < sql/salud.sql

echo "=== Despliegue de F2 y F3 completado ==="
