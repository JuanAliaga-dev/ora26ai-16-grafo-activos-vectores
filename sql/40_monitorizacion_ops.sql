-- ============================================================
-- SolarSur - Caso 16
-- F3 - Monitorizacion con privilegios limitados
-- Responsable: E002
-- ============================================================

WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE

SET SERVEROUTPUT ON
SET VERIFY OFF
SET ECHO OFF
SET FEEDBACK OFF
SET SQLBLANKLINES ON
SET LINESIZE 180
SET PAGESIZE 100
SET TRIMOUT ON
SET TAB OFF

PROMPT ============================================================
PROMPT       SOLARSUR - MONITORIZACION DE OPERACIONES
PROMPT ============================================================

BEGIN
    IF SYS_CONTEXT('USERENV','CON_NAME') <> 'IAPDB'
       OR SYS_CONTEXT('USERENV','SESSION_USER') <> 'SOLAR_OPS'
    THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Debe ejecutarse como SOLAR_OPS en IAPDB'
        );
    END IF;
END;
/

COLUMN usuario FORMAT A20
COLUMN pdb FORMAT A15
COLUMN role FORMAT A25
COLUMN privilege FORMAT A35

PROMPT === Identidad de la sesion ===

SELECT USER AS usuario,
       SYS_CONTEXT('USERENV','CON_NAME') AS pdb
FROM dual;

PROMPT === Roles activos ===

SELECT role
FROM session_roles
ORDER BY role;

PROMPT === Privilegios efectivos del sistema ===

SELECT privilege
FROM session_privs
ORDER BY privilege;

PROMPT === Capacidad de almacenamiento ===

COLUMN tablespace_name FORMAT A20
COLUMN estado FORMAT A20

WITH ficheros AS (
    SELECT tablespace_name,
           SUM(bytes) AS total_bytes
    FROM dba_data_files
    GROUP BY tablespace_name
),
libre AS (
    SELECT tablespace_name,
           SUM(bytes) AS libre_bytes
    FROM dba_free_space
    GROUP BY tablespace_name
)
SELECT f.tablespace_name,
       ROUND(f.total_bytes/1048576,2) AS total_mb,
       ROUND(NVL(l.libre_bytes,0)/1048576,2) AS libre_mb,
       ROUND(m.used_percent,2) AS uso_pct,
       CASE
           WHEN m.used_percent >= 90 THEN 'CRITICO'
           WHEN m.used_percent >= 80 THEN 'ADVERTENCIA'
           ELSE 'NORMAL'
       END AS estado
FROM ficheros f
LEFT JOIN libre l
ON f.tablespace_name = l.tablespace_name
JOIN dba_tablespace_usage_metrics m
ON f.tablespace_name = m.tablespace_name
WHERE f.tablespace_name IN (
    'TS_NEGOCIO',
    'TS_IA',
    'TS_INDICES'
)
ORDER BY f.tablespace_name;

PROMPT === Validacion de privilegios limitados ===

DECLARE
    v_total NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_total
    FROM session_privs
    WHERE privilege IN (
        'SELECT ANY TABLE',
        'DELETE ANY TABLE',
        'UPDATE ANY TABLE',
        'INSERT ANY TABLE',
        'SELECT ANY DICTIONARY',
        'CREATE ANY TABLE',
        'DROP ANY TABLE',
        'UNLIMITED TABLESPACE'
    );

    IF v_total > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20002,
            'Privilegios administrativos excesivos.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_total
    FROM dba_tablespace_usage_metrics
    WHERE tablespace_name IN (
        'TS_NEGOCIO',
        'TS_IA',
        'TS_INDICES'
    );

    IF v_total <> 3 THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'No se pueden consultar los tres tablespaces.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: monitorizacion de los tres tablespaces.'
    );

    DBMS_OUTPUT.PUT_LINE(
        'PASS: sin privilegios amplios de la lista comprobada.'
    );
END;
/

PROMPT === Fin de monitorizacion ===

EXIT SUCCESS
