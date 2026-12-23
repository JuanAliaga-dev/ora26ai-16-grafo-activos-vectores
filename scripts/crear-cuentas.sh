#!/usr/bin/env bash

set +x
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

[[ -f config/.env ]] || {
    echo "ERROR: Falta config/.env"
    exit 1
}

source config/.env

: "${ORACLE_CONTAINER:?Falta ORACLE_CONTAINER}"
: "${SOLAR_OWNER_PWD:?Falta SOLAR_OWNER_PWD}"
: "${SOLAR_APP_PWD:?Falta SOLAR_APP_PWD}"
: "${SOLAR_OPS_PWD:?Falta SOLAR_OPS_PWD}"

if [[ "$ORACLE_CONTAINER" != "oraia-16" &&
      "$ORACLE_CONTAINER" != "oraia-16-test" ]]; then
    echo "ERROR: Contenedor distinto del proyecto."
    exit 1
fi

for clave in "$SOLAR_OWNER_PWD" "$SOLAR_APP_PWD" "$SOLAR_OPS_PWD"
do
    if [[ ! "$clave" =~ ^[a-zA-Z0-9]{12,30}$ ]]; then
        echo "ERROR: Formato de credencial no admitido."
        exit 1
    fi
done

unset clave

echo "=== SolarSur - F3 - Configuracion de cuentas ==="

{
    printf 'SET ECHO OFF\n'
    printf 'SET VERIFY OFF\n'
    printf 'DEFINE SOLAR_OWNER_PWD = "%s"\n' "$SOLAR_OWNER_PWD"
    printf 'DEFINE SOLAR_APP_PWD = "%s"\n' "$SOLAR_APP_PWD"
    printf 'DEFINE SOLAR_OPS_PWD = "%s"\n' "$SOLAR_OPS_PWD"
    cat sql/15_cuentas.sql
} | docker exec -i "$ORACLE_CONTAINER" \
    sqlplus -s / as sysdba |
    sed -E 's/[A-Za-z0-9]{28}/[REDACTED]/g'

echo "=== Configuracion completada ==="
