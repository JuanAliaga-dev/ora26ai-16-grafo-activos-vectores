#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

source config/.env

ORIGEN="${1:?Indique el origen de la evidencia}"
ALUMNO="${2:?Indique el codigo del estudiante}"

if [[ "$ALUMNO" != "$ESTUDIANTE_A" &&
      "$ALUMNO" != "$ESTUDIANTE_B" ]]; then
    echo "ERROR: estudiante no reconocido." >&2
    exit 1
fi

if [[ ! "$ORIGEN" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    echo "ERROR: origen no valido." >&2
    exit 1
fi

if [[ "$PROYECTO" != "16" ]]; then
    echo "ERROR: proyecto incorrecto." >&2
    exit 1
fi

docker exec -i "$ORACLE_CONTAINER" sqlplus -s / as sysdba <<SQL
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE

SET HEADING OFF
SET FEEDBACK OFF
SET VERIFY OFF
SET ECHO OFF
SET PAGESIZE 0
SET LINESIZE 500
SET TRIMOUT ON
SET TAB OFF

ALTER SESSION SET CONTAINER = IAPDB;

SELECT '== EVIDENCIA proyecto=${PROYECTO} alumno=${ALUMNO} hora=' ||
       TO_CHAR(SYS_EXTRACT_UTC(SYSTIMESTAMP),
       'YYYY-MM-DD"T"HH24:MI:SS"Z"') ||
       ' origen=${ORIGEN}'
FROM dual;

SELECT '== EVIDENCIA contenedor=' || i.host_name ||
       ' pdb=' || SYS_CONTEXT('USERENV','CON_NAME') ||
       ' dbid=' || d.dbid ||
       ' arranque=' ||
       TO_CHAR(i.startup_time,'YYYY-MM-DD"T"HH24:MI:SS') ||
       ' scn=' || d.current_scn
FROM v\$instance i
CROSS JOIN v\$database d;

EXIT SUCCESS
SQL
