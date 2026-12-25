-- ============================================================
-- SolarSur - Caso 16
-- F3 - Alertas de almacenamiento
-- Responsable: E002
-- ADR-001 - Organizacion fisica
-- ============================================================

WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE

SET SERVEROUTPUT ON
SET VERIFY OFF
SET ECHO OFF
SET FEEDBACK ON
SET SQLBLANKLINES ON
SET LINESIZE 200
SET PAGESIZE 100

ALTER SESSION SET CONTAINER = IAPDB;

PROMPT === F3 - Alertas de almacenamiento ===

SHOW CON_NAME

DECLARE
    v_total NUMBER;

    PROCEDURE configurar_alerta(
        p_tablespace VARCHAR2
    ) IS
    BEGIN
        DBMS_SERVER_ALERT.SET_THRESHOLD(
            metrics_id =>
                DBMS_SERVER_ALERT.TABLESPACE_PCT_FULL,
            warning_operator =>
                DBMS_SERVER_ALERT.OPERATOR_GE,
            warning_value => '80',
            critical_operator =>
                DBMS_SERVER_ALERT.OPERATOR_GE,
            critical_value => '90',
            observation_period => 1,
            consecutive_occurrences => 1,
            instance_name => NULL,
            object_type =>
                DBMS_SERVER_ALERT.OBJECT_TYPE_TABLESPACE,
            object_name => p_tablespace
        );

        DBMS_OUTPUT.PUT_LINE(
            p_tablespace ||
            ' - Advertencia: 80%, Critico: 90%'
        );
    END;

BEGIN
    IF SYS_CONTEXT('USERENV','CON_NAME') <> 'IAPDB' THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Contenedor incorrecto.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_total
    FROM dba_tablespaces
    WHERE tablespace_name IN (
        'TS_NEGOCIO',
        'TS_IA',
        'TS_INDICES'
    );

    IF v_total <> 3 THEN
        RAISE_APPLICATION_ERROR(
            -20002,
            'Faltan tablespaces de SolarSur.'
        );
    END IF;

    configurar_alerta('TS_NEGOCIO');
    configurar_alerta('TS_IA');
    configurar_alerta('TS_INDICES');
END;
/

PROMPT === Umbrales registrados en Oracle ===

COLUMN tablespace_name FORMAT A20
COLUMN metrics_name FORMAT A40
COLUMN threshold_type FORMAT A12
COLUMN warning_value FORMAT A12
COLUMN critical_value FORMAT A12

SELECT tablespace_name,
       metrics_name,
       threshold_type,
       warning_value,
       critical_value
FROM dba_tablespace_thresholds
WHERE tablespace_name IN (
    'TS_NEGOCIO',
    'TS_IA',
    'TS_INDICES'
)
AND threshold_type = 'EXPLICIT'
ORDER BY tablespace_name;

PROMPT === Validacion automatica de umbrales ===

DECLARE
    v_total NUMBER;
BEGIN
    SELECT COUNT(DISTINCT tablespace_name)
    INTO v_total
    FROM dba_tablespace_thresholds
    WHERE tablespace_name IN (
        'TS_NEGOCIO',
        'TS_IA',
        'TS_INDICES'
    )
    AND threshold_type = 'EXPLICIT'
    AND warning_operator = 'GE'
    AND critical_operator = 'GE'
    AND warning_value = '80'
    AND critical_value = '90';

    IF v_total <> 3 THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'No se han verificado los tres umbrales.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: tres tablespaces con umbrales correctos.'
    );
END;
/

PROMPT === Ocupacion actual ===

COLUMN estado FORMAT A15

SELECT tablespace_name,
       ROUND(used_percent,2) AS uso_pct,
       CASE
           WHEN used_percent >= 90 THEN 'CRITICO'
           WHEN used_percent >= 80 THEN 'ADVERTENCIA'
           ELSE 'NORMAL'
       END AS estado
FROM dba_tablespace_usage_metrics
WHERE tablespace_name IN (
    'TS_NEGOCIO',
    'TS_IA',
    'TS_INDICES'
)
ORDER BY tablespace_name;

PROMPT === F3 - Alertas configuradas ===

EXIT SUCCESS
