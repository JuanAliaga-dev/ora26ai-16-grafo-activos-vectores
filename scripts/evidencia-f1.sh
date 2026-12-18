#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

source config/.env

ALUMNO="${1:?Indique el codigo del estudiante}"

mkdir -p evidencias/F1

{
    bash scripts/evidencia.sh F1-infraestructura "$ALUMNO"

    echo
    echo "=== 1. CONTENEDOR DOCKER ==="

    docker ps \
        --filter "name=^/${ORACLE_CONTAINER}$" \
        --format "table {{.ID}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}\t{{.Names}}"

    echo
    echo "=== 2. VOLUMEN PERSISTENTE ==="

    docker inspect \
        --format '{{range .Mounts}}{{.Name}} -> {{.Destination}}{{println}}{{end}}' \
        "$ORACLE_CONTAINER"

    echo
    echo "=== 3. ESTADO DE ORACLE ==="

    docker exec -i "$ORACLE_CONTAINER" sqlplus -s / as sysdba <<'SQL'
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF

COLUMN con_name FORMAT A20
COLUMN name FORMAT A20
COLUMN username FORMAT A20
COLUMN account_status FORMAT A20

PROMPT === VERSION DE ORACLE ===

SELECT banner_full FROM v$version;

PROMPT === ESTADO DE LA CDB ===

SELECT name, open_mode, log_mode
FROM v$database;

PROMPT === PDB DISPONIBLES ===

SHOW PDBS

PROMPT === ESTADO PERSISTENTE DE IAPDB ===

SELECT con_name, state
FROM dba_pdb_saved_states
WHERE con_name = 'IAPDB';

ALTER SESSION SET CONTAINER = IAPDB;

PROMPT === PDB ACTUAL ===

SHOW CON_NAME

PROMPT === ADMINISTRADOR ===

SELECT username, account_status
FROM dba_users
WHERE username = 'IA_ADMIN';

EXIT SUCCESS
SQL

    echo
    echo "=== 4. LISTENER ==="

    docker exec "$ORACLE_CONTAINER" lsnrctl status |
        grep -Ei 'Service "|Instance "|READY|PORT=1521'

    echo
    echo "=== 5. VERIFICACION AUTOMATICA ==="

    bash scripts/verificar.sh

} | tee evidencias/F1/E01.log
