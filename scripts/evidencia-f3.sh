#!/usr/bin/env bash

set +x
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

source config/.env

ALUMNO="${1:?Indique el codigo del estudiante}"

: "${ORACLE_CONTAINER:?Falta ORACLE_CONTAINER}"
: "${SOLAR_OPS_PWD:?Falta SOLAR_OPS_PWD}"

[[ "$ORACLE_CONTAINER" == "oraia-16" ||
   "$ORACLE_CONTAINER" == "oraia-16-test" ]] || {
    echo "ERROR: Contenedor incorrecto."
    exit 1
}

mkdir -p evidencias/F3

DESTINO="evidencias/F3/almacenamiento.log"

TEMPORAL="$(mktemp)"

trap 'rm -f "$TEMPORAL"' EXIT

{
    bash scripts/evidencia.sh F3-operacion "$ALUMNO"

    echo
    echo "============================================================"
    echo "SOLARSUR - E03 - ORGANIZACION DE LA OPERACION"
    echo "============================================================"

    echo "Rama: $(git branch --show-current)"
    echo "Commit: $(git rev-parse --short HEAD)"
    echo "Contenedor: $ORACLE_CONTAINER"

    docker exec -i "$ORACLE_CONTAINER" sqlplus -s / as sysdba <<'SQL'
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
SET VERIFY OFF
SET ECHO OFF
SET TRIMOUT ON
SET TAB OFF
SET SERVEROUTPUT ON
SET SQLBLANKLINES ON

ALTER SESSION SET CONTAINER = IAPDB;

SET SERVEROUTPUT ON SIZE UNLIMITED

COLUMN username FORMAT A20
COLUMN account_status FORMAT A22
COLUMN default_tablespace FORMAT A20
COLUMN tablespace_name FORMAT A20
COLUMN grantee FORMAT A20
COLUMN granted_role FORMAT A25
COLUMN privilege FORMAT A35
COLUMN table_name FORMAT A40
COLUMN segment_name FORMAT A32
COLUMN segment_type FORMAT A20

PROMPT
PROMPT === E03.1 - TABLESPACES Y CONFIGURACION ===

SELECT t.tablespace_name,
       t.status,
       ROUND(f.bytes/1048576,2) AS total_mb,
       ROUND(f.user_bytes/1048576,2) AS util_mb,
       f.autoextensible
FROM dba_tablespaces t
JOIN dba_data_files f
ON t.tablespace_name = f.tablespace_name
WHERE t.tablespace_name IN (
    'TS_NEGOCIO','TS_IA','TS_INDICES'
)
ORDER BY t.tablespace_name;

PROMPT
PROMPT === E03.2 - CUENTAS DE SERVICIO ===

SELECT username,
       account_status,
       default_tablespace,
       temporary_tablespace
FROM dba_users
WHERE username IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
)
ORDER BY username;

PROMPT
PROMPT === E03.3 - CUOTAS POR USUARIO ===

SELECT u.username,
       t.tablespace_name,
       ROUND(NVL(q.bytes,0)/1048576,2) AS usado_mb,
       CASE
           WHEN q.max_bytes = -1 THEN 'ILIMITADA'
           ELSE TO_CHAR(ROUND(NVL(q.max_bytes,0)/1048576,2))
       END AS cuota_mb
FROM dba_users u
CROSS JOIN dba_tablespaces t
LEFT JOIN dba_ts_quotas q
ON q.username = u.username
AND q.tablespace_name = t.tablespace_name
WHERE u.username IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
)
AND t.tablespace_name IN (
    'TS_NEGOCIO','TS_IA','TS_INDICES'
)
ORDER BY u.username,t.tablespace_name;

PROMPT
PROMPT === E03.4 - ROLES ASIGNADOS ===

SELECT grantee, granted_role, default_role
FROM dba_role_privs
WHERE grantee IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
)
ORDER BY grantee,granted_role;

PROMPT
PROMPT === E03.5 - PRIVILEGIOS DE SISTEMA ===

SELECT grantee, privilege
FROM dba_sys_privs
WHERE grantee IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS',
    'ROL_SOLAR_APP','ROL_SOLAR_OPS'
)
ORDER BY grantee,privilege;

PROMPT
PROMPT === E03.6 - PERMISOS SOBRE OBJETOS ===

SELECT grantee, owner, table_name, privilege
FROM dba_tab_privs
WHERE grantee IN (
    'ROL_SOLAR_APP','ROL_SOLAR_OPS'
)
ORDER BY grantee,table_name;

PROMPT
PROMPT === E03.7 - SEGMENTOS DEL PROYECTO ===

SELECT segment_name,
       segment_type,
       tablespace_name,
       ROUND(bytes/1048576,3) AS mb
FROM dba_segments
WHERE owner = 'SOLAR_OWNER'
ORDER BY bytes DESC;

PROMPT
PROMPT === E03.8 - VALIDACIONES AUTOMATICAS ===

DECLARE
    v_total NUMBER;
    v_mb NUMBER;
    v_estado VARCHAR2(30);
BEGIN
    SELECT COUNT(*)
    INTO v_total
    FROM dba_tablespaces
    WHERE tablespace_name IN (
        'TS_NEGOCIO','TS_IA','TS_INDICES'
    )
    AND status = 'ONLINE';

    IF v_total <> 3 THEN
        RAISE_APPLICATION_ERROR(-20001,'Tablespaces incorrectos');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: tres tablespaces ONLINE.');

    SELECT COUNT(*)
    INTO v_total
    FROM dba_users
    WHERE username IN (
        'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
    );

    IF v_total <> 3 THEN
        RAISE_APPLICATION_ERROR(-20002,'Faltan cuentas');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: tres cuentas de servicio.');

    SELECT COUNT(*)
    INTO v_total
    FROM dba_ts_quotas
    WHERE username = 'SOLAR_OWNER'
    AND (
        (tablespace_name = 'TS_NEGOCIO'
         AND max_bytes = 400*1048576)
        OR
        (tablespace_name = 'TS_IA'
         AND max_bytes = 250*1048576)
        OR
        (tablespace_name = 'TS_INDICES'
         AND max_bytes = 200*1048576)
    );

    IF v_total <> 3 THEN
        RAISE_APPLICATION_ERROR(-20003,'Cuotas incorrectas');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: cuotas de propietario correctas.');

    SELECT COUNT(*)
    INTO v_total
    FROM dba_role_privs
    WHERE (grantee = 'SOLAR_APP'
           AND granted_role = 'ROL_SOLAR_APP')
       OR (grantee = 'SOLAR_OPS'
           AND granted_role = 'ROL_SOLAR_OPS');

    IF v_total <> 2 THEN
        RAISE_APPLICATION_ERROR(-20004,'Roles incorrectos');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: roles de servicio asignados.');

    SELECT NVL(SUM(bytes),0)/1048576
    INTO v_mb
    FROM dba_segments
    WHERE owner = 'SOLAR_OWNER';

    IF v_mb <= 0 OR v_mb >= 1024 THEN
        RAISE_APPLICATION_ERROR(-20005,'Ocupacion inesperada');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: segmentos inferiores a 1 GB: ' ||
        ROUND(v_mb,2) || ' MB.'
    );

    SELECT COUNT(*)
    INTO v_total
    FROM dba_scheduler_jobs
    WHERE owner = 'SOLAR_OWNER'
    AND job_name = 'JOB_SOLAR_ESTADISTICAS'
    AND enabled = 'TRUE';

    IF v_total <> 1 THEN
        RAISE_APPLICATION_ERROR(-20006,'Job no habilitado');
    END IF;

    SELECT status
    INTO v_estado
    FROM dba_scheduler_job_run_details
    WHERE owner = 'SOLAR_OWNER'
    AND job_name = 'JOB_SOLAR_ESTADISTICAS'
    ORDER BY log_id DESC
    FETCH FIRST 1 ROW ONLY;

    IF v_estado <> 'SUCCEEDED' THEN
        RAISE_APPLICATION_ERROR(-20007,'Ultimo job fallido');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: job habilitado y ejecutado.');

    SELECT COUNT(DISTINCT tablespace_name)
    INTO v_total
    FROM dba_tablespace_thresholds
    WHERE tablespace_name IN (
        'TS_NEGOCIO','TS_IA','TS_INDICES'
    )
    AND threshold_type = 'EXPLICIT'
    AND metrics_name = 'Tablespace Space Usage'
    AND warning_operator = 'GE'
    AND critical_operator = 'GE'
    AND warning_value = '80'
    AND critical_value = '90';

    IF v_total <> 3 THEN
        RAISE_APPLICATION_ERROR(-20008,'Alertas incorrectas');
    END IF;

    DBMS_OUTPUT.PUT_LINE('PASS: alertas del 80% y 90%.');
END;
/

EXIT SUCCESS
SQL

    echo
    echo "=== E03.9 - INFORME ADMINISTRATIVO DE SALUD ==="

    docker exec -i "$ORACLE_CONTAINER" \
        sqlplus -s / as sysdba < sql/salud.sql

    echo
    echo "=== E03.10 - MONITORIZACION CON SOLAR_OPS ==="

    {
        printf 'WHENEVER SQLERROR EXIT FAILURE\n'
        printf 'WHENEVER OSERROR EXIT FAILURE\n'
        printf 'SET ECHO OFF\n'
        printf 'SET VERIFY OFF\n'
        printf 'CONNECT SOLAR_OPS/"%s"@//localhost:1521/IAPDB\n' \
            "$SOLAR_OPS_PWD"
        cat sql/40_monitorizacion_ops.sql
    } | docker exec -i "$ORACLE_CONTAINER" sqlplus -s /nolog

} | tee "$TEMPORAL"

if grep -Eq 'ORA-[0-9]+|SP2-[0-9]+|PLS-[0-9]+' "$TEMPORAL"; then
    echo "ERROR: Se han detectado errores de Oracle."
    exit 1
fi

for clave in "$ORACLE_PWD" "$PDB_ADMIN_PWD" \
             "$SOLAR_OWNER_PWD" "$SOLAR_APP_PWD" "$SOLAR_OPS_PWD"
do
    if [[ -n "$clave" ]] &&
       grep -qF -- "$clave" "$TEMPORAL"; then
        echo "ERROR: Credencial detectada en la evidencia."
        exit 1
    fi
done

unset clave

TOTAL_PASS=$(grep -c '^PASS:' "$TEMPORAL" || true)

if [[ "$TOTAL_PASS" -lt 9 ]]; then
    echo "ERROR: Solo se han registrado $TOTAL_PASS de 9 validaciones."
    exit 1
fi

echo "RESULTADO E03: PASS" | tee -a "$TEMPORAL"

if [[ "${2:-}" == "--solo-verificar" ]]; then
    echo "Verificacion completada sin modificar evidencias."
    exit 0
fi

cp "$TEMPORAL" "$DESTINO"

echo "Evidencia guardada en $DESTINO"

