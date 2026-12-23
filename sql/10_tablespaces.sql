-- ============================================================
-- SolarSur - Caso 16
-- F3 - Organizacion de la operacion
-- ADR-001 - Organizacion fisica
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

PROMPT === F3 - Creacion de tablespaces ===

ALTER SESSION SET CONTAINER = IAPDB;

SHOW CON_NAME

DECLARE
    v_ruta CONSTANT VARCHAR2(200) :=
        '/opt/oracle/oradata/FREE/IAPDB/';

    PROCEDURE crear_tablespace(
        p_nombre VARCHAR2,
        p_archivo VARCHAR2,
        p_mb NUMBER
    ) IS
        v_existe NUMBER;
        v_valido NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_existe
        FROM dba_tablespaces
        WHERE tablespace_name = p_nombre;

        IF v_existe = 0 THEN

            EXECUTE IMMEDIATE
                'CREATE TABLESPACE ' || p_nombre ||
                ' DATAFILE ''' || v_ruta || p_archivo || '''' ||
                ' SIZE ' || p_mb || 'M' ||
                ' AUTOEXTEND OFF' ||
                ' EXTENT MANAGEMENT LOCAL AUTOALLOCATE' ||
                ' SEGMENT SPACE MANAGEMENT AUTO';

            DBMS_OUTPUT.PUT_LINE(
                p_nombre || ' creado correctamente.'
            );

        ELSE
            DBMS_OUTPUT.PUT_LINE(
                p_nombre || ' ya existe. Verificando...'
            );
        END IF;

        SELECT COUNT(*)
        INTO v_valido
        FROM dba_tablespaces t
        WHERE t.tablespace_name = p_nombre
          AND t.status = 'ONLINE'
          AND t.contents = 'PERMANENT'
          AND t.extent_management = 'LOCAL'
          AND t.segment_space_management = 'AUTO'
          AND (
              SELECT COUNT(*)
              FROM dba_data_files f
              WHERE f.tablespace_name = p_nombre
          ) = 1
          AND EXISTS (
              SELECT 1
              FROM dba_data_files f
              WHERE f.tablespace_name = p_nombre
                AND f.bytes = p_mb * 1024 * 1024
                AND f.autoextensible = 'NO'
                AND f.file_name = v_ruta || p_archivo
          );

        IF v_valido <> 1 THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Configuracion inesperada de ' || p_nombre
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            p_nombre || ' verificado: ' || p_mb || ' MB.'
        );
    END;

BEGIN
    IF SYS_CONTEXT('USERENV','CON_NAME') <> 'IAPDB' THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Contenedor incorrecto.'
        );
    END IF;

    crear_tablespace(
        'TS_NEGOCIO',
        'ts_negocio01.dbf',
        400
    );

    crear_tablespace(
        'TS_IA',
        'ts_ia01.dbf',
        250
    );

    crear_tablespace(
        'TS_INDICES',
        'ts_indices01.dbf',
        200
    );

END;
/

PROMPT === Verificacion de tablespaces ===

COLUMN tablespace_name FORMAT A20
COLUMN status FORMAT A12
COLUMN autoextensible FORMAT A15
COLUMN file_name FORMAT A65

SELECT t.tablespace_name,
       t.status,
       ROUND(f.bytes/1048576,2) AS mb,
       f.autoextensible,
       f.file_name
FROM dba_tablespaces t
JOIN dba_data_files f
    ON t.tablespace_name = f.tablespace_name
WHERE t.tablespace_name IN (
    'TS_NEGOCIO',
    'TS_IA',
    'TS_INDICES'
)
ORDER BY t.tablespace_name;

PROMPT === Espacio total reservado ===

SELECT ROUND(SUM(bytes)/1048576,2) AS total_mb
FROM dba_data_files
WHERE tablespace_name IN (
    'TS_NEGOCIO',
    'TS_IA',
    'TS_INDICES'
);

PROMPT === F3 - Tablespaces verificados correctamente ===

EXIT SUCCESS
