-- ============================================================
-- SolarSur - Caso 16
-- F3 - Mantenimiento automatico
-- Responsable: E002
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

PROMPT === F3 - Mantenimiento automatico ===

DECLARE
    v_existe NUMBER;
    v_enabled VARCHAR2(5);
BEGIN
    IF SYS_CONTEXT('USERENV','CON_NAME') <> 'IAPDB'
       OR SYS_CONTEXT('USERENV','SESSION_USER') <> 'SOLAR_OWNER'
    THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Debe ejecutarse como SOLAR_OWNER en IAPDB'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_existe
    FROM user_scheduler_jobs
    WHERE job_name = 'JOB_SOLAR_ESTADISTICAS';

    IF v_existe = 0 THEN

        DBMS_SCHEDULER.CREATE_JOB(
            job_name => 'JOB_SOLAR_ESTADISTICAS',
            job_type => 'PLSQL_BLOCK',
            job_action => q'[
                BEGIN
                    DBMS_STATS.GATHER_SCHEMA_STATS(
                        ownname => 'SOLAR_OWNER',
                        options => 'GATHER AUTO'
                    );
                END;
            ]',
            start_date => SYSTIMESTAMP AT TIME ZONE 'Europe/Madrid',
            repeat_interval =>
                'FREQ=DAILY;BYHOUR=3;BYMINUTE=0;BYSECOND=0',
            enabled => FALSE,
            auto_drop => FALSE,
            comments =>
                'Revision diaria de estadisticas de SolarSur'
        );

        DBMS_SCHEDULER.SET_ATTRIBUTE(
            name => 'JOB_SOLAR_ESTADISTICAS',
            attribute => 'logging_level',
            value => DBMS_SCHEDULER.LOGGING_RUNS
        );

        DBMS_OUTPUT.PUT_LINE('Job creado correctamente.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('El job ya existe.');
    END IF;

    SELECT enabled
    INTO v_enabled
    FROM user_scheduler_jobs
    WHERE job_name = 'JOB_SOLAR_ESTADISTICAS';

    IF v_enabled = 'FALSE' THEN
        DBMS_SCHEDULER.ENABLE(
            name => 'JOB_SOLAR_ESTADISTICAS'
        );
    END IF;
END;
/

PROMPT === Configuracion del mantenimiento ===

COLUMN job_name FORMAT A28
COLUMN enabled FORMAT A8
COLUMN state FORMAT A15
COLUMN proxima_ejecucion FORMAT A40

SELECT job_name,
       enabled,
       state,
       TO_CHAR(
           next_run_date,
           'DD/MM/YYYY HH24:MI:SS TZR'
       ) AS proxima_ejecucion
FROM user_scheduler_jobs
WHERE job_name = 'JOB_SOLAR_ESTADISTICAS';

PROMPT === Ejecucion de prueba ===

DECLARE
    v_log_anterior NUMBER;
    v_estado VARCHAR2(30);
    v_error NUMBER;
BEGIN
    SELECT NVL(MAX(log_id),0)
    INTO v_log_anterior
    FROM user_scheduler_job_run_details
    WHERE job_name = 'JOB_SOLAR_ESTADISTICAS';

    DBMS_SCHEDULER.RUN_JOB(
        job_name => 'JOB_SOLAR_ESTADISTICAS',
        use_current_session => FALSE
    );

    FOR i IN 1..60 LOOP
        BEGIN
            SELECT status, error#
            INTO v_estado, v_error
            FROM user_scheduler_job_run_details
            WHERE job_name = 'JOB_SOLAR_ESTADISTICAS'
              AND log_id > v_log_anterior
            ORDER BY log_id DESC
            FETCH FIRST 1 ROW ONLY;

            EXIT;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_SESSION.SLEEP(1);
        END;
    END LOOP;

    IF v_estado IS NULL THEN
        RAISE_APPLICATION_ERROR(
            -20002,
            'Sin resultado tras 60 segundos. Revisar Scheduler.'
        );
    END IF;

    IF v_estado <> 'SUCCEEDED' THEN
        RAISE_APPLICATION_ERROR(
            -20003,
            'Job finalizado con estado ' || v_estado ||
            ' y error ' || v_error
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Mantenimiento ejecutado correctamente.'
    );
END;
/

PROMPT === Historial de ejecuciones ===

COLUMN status FORMAT A15
COLUMN inicio FORMAT A22
COLUMN duracion FORMAT A25

SELECT job_name,
       status,
       error#,
       TO_CHAR(
           actual_start_date,
           'DD/MM/YYYY HH24:MI:SS'
       ) AS inicio,
       run_duration AS duracion
FROM user_scheduler_job_run_details
WHERE job_name = 'JOB_SOLAR_ESTADISTICAS'
ORDER BY log_id DESC
FETCH FIRST 5 ROWS ONLY;

PROMPT === Estadisticas de tablas ===

COLUMN table_name FORMAT A25
COLUMN ultimo_analisis FORMAT A22

SELECT table_name,
       num_rows,
       TO_CHAR(
           last_analyzed,
           'DD/MM/YYYY HH24:MI:SS'
       ) AS ultimo_analisis
FROM user_tables
ORDER BY table_name;

PROMPT === F3 - Mantenimiento completado ===

EXIT SUCCESS
