#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

source config/.env

: "${ORACLE_CONTAINER:?Falta ORACLE_CONTAINER}"
: "${ORACLE_PDB:?Falta ORACLE_PDB}"
: "${PDB_ADMIN_PWD:?Falta PDB_ADMIN_PWD}"

echo "=== SolarSur - Verificacion del entorno ==="

echo "[1/5] Comprobando contenedor..."

estado=$(docker inspect \
    --format '{{.State.Health.Status}}' "$ORACLE_CONTAINER")

if [[ "$estado" != "healthy" ]]; then
    echo "FAIL: contenedor no disponible."
    exit 1
fi

echo "PASS: contenedor healthy."

echo "[2/5] Comprobando volumen persistente..."

volumen=$(docker inspect \
    --format '{{range .Mounts}}{{if eq .Destination "/opt/oracle/oradata"}}{{.Name}}{{end}}{{end}}' \
    "$ORACLE_CONTAINER")

if [[ "$volumen" != "$ORACLE_VOLUME" ]]; then
    echo "FAIL: volumen incorrecto."
    exit 1
fi

echo "PASS: volumen $volumen."

echo "[3/5] Comprobando IAPDB y SAVE STATE..."

docker exec -i "$ORACLE_CONTAINER" sqlplus -s / as sysdba <<'SQL'
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE

SET SERVEROUTPUT ON
SET FEEDBACK OFF
SET SQLBLANKLINES ON

DECLARE
    v_abierta NUMBER;
    v_guardada NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_abierta
    FROM v$pdbs
    WHERE name = 'IAPDB'
    AND open_mode = 'READ WRITE'
    AND restricted = 'NO';

    SELECT COUNT(*)
    INTO v_guardada
    FROM dba_pdb_saved_states
    WHERE con_name = 'IAPDB'
    AND state = 'OPEN';

    IF v_abierta <> 1 OR v_guardada < 1 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'IAPDB no disponible o estado no guardado'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: IAPDB abierta y estado guardado.');
END;
/
EXIT SUCCESS
SQL

echo "[4/5] Comprobando listener..."

listener=$(docker exec "$ORACLE_CONTAINER" lsnrctl status)

if ! grep -qi 'Service "IAPDB"' <<< "$listener"; then
    echo "FAIL: servicio IAPDB no registrado."
    exit 1
fi

echo "PASS: servicio IAPDB registrado."

echo "[5/5] Comprobando conexion de IA_ADMIN..."

resultado=$(
    {
        printf 'WHENEVER SQLERROR EXIT FAILURE\n'
        printf 'WHENEVER OSERROR EXIT FAILURE\n'
        printf 'SET ECHO OFF\n'
        printf 'SET VERIFY OFF\n'
        printf 'CONNECT IA_ADMIN/"%s"@localhost:1521/%s\n' "$PDB_ADMIN_PWD" "$ORACLE_PDB"
        printf 'SET HEADING OFF\n'
        printf 'SET FEEDBACK OFF\n'
        printf 'SET PAGESIZE 0\n'
        printf 'SET LINESIZE 300\n'
        printf "SELECT USER || '@' || SYS_CONTEXT('USERENV','CON_NAME') FROM dual;\n"
        printf 'EXIT SUCCESS\n'
    } | docker exec -i "$ORACLE_CONTAINER" sqlplus -L -s /nolog 2>&1
) || {
    echo "FAIL: error de conexion con IA_ADMIN."
    grep -oE '(ORA|SP2|TNS)-[0-9]+' <<< "$resultado" || true
    exit 1
}

if grep -qE '(ORA|SP2|TNS)-[0-9]+' <<< "$resultado"; then
    echo "FAIL: error de SQLPlus."
    grep -oE '(ORA|SP2|TNS)-[0-9]+' <<< "$resultado"
    exit 1
fi

if ! grep -q 'IA_ADMIN@IAPDB' <<< "$resultado"; then
    echo "FAIL: usuario o PDB incorrectos."
    exit 1
fi

echo "PASS: conexion IA_ADMIN@IAPDB."

echo "======================================"
echo "RESULTADO: 5/5 comprobaciones superadas"
echo "======================================"

if [[ "${1:-}" == "--solo-f1" ]]; then
    exit 0
fi

echo "=== F2 - Verificacion del modelo ==="

if [[ ! -x .venv/bin/python ]]; then
    echo "ERROR: Entorno Python no disponible."
    exit 1
fi

.venv/bin/python datos/verificar_f2.py --db

echo "=== F2 - Comprobacion de volumen minimo ==="

docker exec -i "$ORACLE_CONTAINER" sqlplus -s / as sysdba <<'SQL'
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE

SET FEEDBACK OFF
SET SQLBLANKLINES ON

ALTER SESSION SET CONTAINER = IAPDB;

SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_activos NUMBER;
    v_partes NUMBER;
    v_plantas NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_activos
    FROM solar_owner.activos;

    SELECT COUNT(*) INTO v_partes
    FROM solar_owner.partes_averia;

    SELECT COUNT(*) INTO v_plantas
    FROM solar_owner.activos
    WHERE tipo = 'PLANTA';

    IF v_activos < 200000
       OR v_partes < 15000
       OR v_plantas < 40 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Volumen inferior al requerido por SolarSur'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: volumen minimo de F2 verificado.');
END;
/
EXIT SUCCESS
SQL

echo "=== F3 - Verificacion de la operacion ==="

bash scripts/evidencia-f3.sh "$ESTUDIANTE_A" --solo-verificar

echo "=========================================="
echo "RESULTADO GLOBAL: F1, F2 Y F3 SUPERADAS"
echo "=========================================="
