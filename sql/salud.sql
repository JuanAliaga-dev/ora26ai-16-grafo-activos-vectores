-- ============================================================
-- SolarSur - Caso 16
-- F3 - Monitorizacion del servicio
-- Responsable: E002
-- Informe administrativo de solo lectura
-- ============================================================

WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE

SET SERVEROUTPUT ON
SET VERIFY OFF
SET ECHO OFF
SET FEEDBACK OFF
SET SQLBLANKLINES ON
SET LINESIZE 200
SET PAGESIZE 100
SET TRIMSPOOL ON

ALTER SESSION SET CONTAINER = IAPDB;

PROMPT ============================================================
PROMPT          SOLARSUR - INFORME DE SALUD DEL SERVICIO
PROMPT ============================================================

COLUMN fecha FORMAT A32
COLUMN contenedor FORMAT A15
COLUMN usuario FORMAT A20

SELECT TO_CHAR(
           SYSTIMESTAMP AT TIME ZONE 'Europe/Madrid',
           'DD/MM/YYYY HH24:MI:SS'
       ) AS fecha,
       SYS_CONTEXT('USERENV','CON_NAME') AS contenedor,
       USER AS usuario
FROM dual;

PROMPT
PROMPT === 1. ESTADO DE LA BASE DE DATOS ===

COLUMN name FORMAT A18
COLUMN open_mode FORMAT A18
COLUMN restricted FORMAT A12
COLUMN estado FORMAT A18

SELECT name,
       open_mode,
       restricted,
       CASE
           WHEN open_mode = 'READ WRITE'
            AND restricted = 'NO'
           THEN 'NORMAL'
           ELSE 'REVISAR'
       END AS estado
FROM v$pdbs
WHERE name = 'IAPDB';

PROMPT
PROMPT === 2. ALMACENAMIENTO Y CAPACIDAD ===

COLUMN tablespace_name FORMAT A20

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
       ROUND(
           (f.total_bytes-NVL(l.libre_bytes,0))/1048576,2
       ) AS usado_mb,
       ROUND(
           NVL(l.libre_bytes,0)/1048576,2
       ) AS libre_mb,
       ROUND(
           100*(f.total_bytes-NVL(l.libre_bytes,0))
           /f.total_bytes,2
       ) AS uso_pct
FROM ficheros f
LEFT JOIN libre l
ON f.tablespace_name = l.tablespace_name
WHERE f.tablespace_name IN (
    'TS_NEGOCIO','TS_IA','TS_INDICES'
)
ORDER BY f.tablespace_name;

PROMPT
PROMPT === 3. UMBRALES Y ESTADO DEL ESPACIO ===

COLUMN aviso FORMAT A10
COLUMN critico FORMAT A10

SELECT m.tablespace_name,
       ROUND(m.used_percent,2) AS uso_pct,
       t.warning_value AS aviso,
       t.critical_value AS critico,
       CASE
           WHEN t.warning_value IS NULL
             OR t.critical_value IS NULL
           THEN 'SIN UMBRAL'
           WHEN m.used_percent >= TO_NUMBER(t.critical_value)
           THEN 'CRITICO'
           WHEN m.used_percent >= TO_NUMBER(t.warning_value)
           THEN 'ADVERTENCIA'
           ELSE 'NORMAL'
       END AS estado
FROM dba_tablespace_usage_metrics m
LEFT JOIN dba_tablespace_thresholds t
ON m.tablespace_name = t.tablespace_name
AND t.threshold_type = 'EXPLICIT'
AND t.metrics_name = 'Tablespace Space Usage'
WHERE m.tablespace_name IN (
    'TS_NEGOCIO','TS_IA','TS_INDICES'
)
ORDER BY m.tablespace_name;

PROMPT
PROMPT === 4. CUENTAS DE SERVICIO ===

COLUMN username FORMAT A20
COLUMN account_status FORMAT A25
COLUMN default_tablespace FORMAT A20

SELECT username,
       account_status,
       default_tablespace
FROM dba_users
WHERE username IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
)
ORDER BY username;

PROMPT
PROMPT === 5. SESIONES DE SOLARSUR ===

SELECT COUNT(*) AS sesiones_totales,
       COUNT(CASE WHEN status = 'ACTIVE' THEN 1 END)
           AS activas,
       COUNT(CASE WHEN status = 'INACTIVE' THEN 1 END)
           AS inactivas,
       COUNT(blocking_session) AS bloqueadas
FROM v$session
WHERE username IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
);

PROMPT
PROMPT === 6. MANTENIMIENTO AUTOMATICO ===

COLUMN job_name FORMAT A28
COLUMN enabled FORMAT A8
COLUMN state FORMAT A18
COLUMN proxima_ejecucion FORMAT A25

SELECT job_name,
       enabled,
       state,
       run_count,
       failure_count,
       TO_CHAR(
           next_run_date AT TIME ZONE 'Europe/Madrid',
           'DD/MM/YYYY HH24:MI:SS'
       ) AS proxima_ejecucion
FROM dba_scheduler_jobs
WHERE owner = 'SOLAR_OWNER'
AND job_name = 'JOB_SOLAR_ESTADISTICAS';

PROMPT
PROMPT === 7. ULTIMAS EJECUCIONES ===

COLUMN status FORMAT A15
COLUMN inicio FORMAT A22
COLUMN duracion FORMAT A25

SELECT job_name,
       status,
       error#,
       TO_CHAR(
           actual_start_date AT TIME ZONE 'Europe/Madrid',
           'DD/MM/YYYY HH24:MI:SS'
       ) AS inicio,
       run_duration AS duracion
FROM dba_scheduler_job_run_details
WHERE owner = 'SOLAR_OWNER'
AND job_name = 'JOB_SOLAR_ESTADISTICAS'
ORDER BY log_id DESC
FETCH FIRST 5 ROWS ONLY;

PROMPT
PROMPT === 8. INTEGRIDAD DE LOS OBJETOS ===

SELECT COUNT(*) AS objetos_invalidos
FROM dba_objects
WHERE owner = 'SOLAR_OWNER'
AND status = 'INVALID';

SELECT COUNT(*) AS restricciones_deshabilitadas
FROM dba_constraints
WHERE owner = 'SOLAR_OWNER'
AND status = 'DISABLED';

SELECT COUNT(*) AS indices_inutilizables
FROM dba_indexes
WHERE owner = 'SOLAR_OWNER'
AND status = 'UNUSABLE';

PROMPT
PROMPT === 9. ESPACIO POR SEGMENTOS DE SOLAR_OWNER ===

SELECT tablespace_name,
       COUNT(*) AS segmentos,
       ROUND(SUM(bytes)/1048576,2) AS mb
FROM dba_segments
WHERE owner = 'SOLAR_OWNER'
GROUP BY tablespace_name
ORDER BY tablespace_name;

SELECT ROUND(NVL(SUM(bytes),0)/1048576,2) AS total_mb
FROM dba_segments
WHERE owner = 'SOLAR_OWNER';

PROMPT
PROMPT === 10. ALERTAS ACTIVAS DE ALMACENAMIENTO ===

SELECT COUNT(*) AS alertas_activas
FROM dba_outstanding_alerts
WHERE object_name IN (
    'TS_NEGOCIO','TS_IA','TS_INDICES'
);

COLUMN object_name FORMAT A20
COLUMN reason FORMAT A90

SELECT object_name,
       reason
FROM dba_outstanding_alerts
WHERE object_name IN (
    'TS_NEGOCIO','TS_IA','TS_INDICES'
);

PROMPT
PROMPT ============================================================
PROMPT             FIN DEL INFORME DE SALUD
PROMPT ============================================================

EXIT SUCCESS
