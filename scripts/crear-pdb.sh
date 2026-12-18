#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

source config/.env

: "${ORACLE_CONTAINER:?Falta ORACLE_CONTAINER}"
: "${PDB_ADMIN_PWD:?Falta PDB_ADMIN_PWD}"

if [[ ! "$PDB_ADMIN_PWD" =~ ^[a-zA-Z0-9]{12,30}$ ]]; then
    echo "ERROR: formato de credencial no admitido."
    exit 1
fi

if [[ "$ORACLE_CONTAINER" != "oraia-16" && "$ORACLE_CONTAINER" != "oraia-16-test" ]]; then
    echo "ERROR: contenedor distinto del proyecto."
    exit 1
fi

echo "=== SolarSur - Creacion de IAPDB ==="

docker exec -u oracle "$ORACLE_CONTAINER" \
    mkdir -p /opt/oracle/oradata/FREE/IAPDB

{
    printf 'SET ECHO OFF\n'
    printf 'SET VERIFY OFF\n'
    printf 'DEFINE PDB_ADMIN_PWD = "%s"\n' "$PDB_ADMIN_PWD"
    cat sql/00_pdb.sql
} | docker exec -i "$ORACLE_CONTAINER" \
    sqlplus -s / as sysdba

echo "=== Proceso completado ==="
