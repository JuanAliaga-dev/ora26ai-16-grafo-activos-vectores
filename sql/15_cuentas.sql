-- ============================================================
-- SolarSur - Caso 16
-- F3 - Cuentas, roles y cuotas
-- Responsable: E002
-- ADR-001 / ADR-005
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

PROMPT === F3 - Creacion de cuentas y roles ===

SHOW CON_NAME

DECLARE
    PROCEDURE crear_usuario(
        p_usuario VARCHAR2,
        p_clave VARCHAR2
    ) IS
        v_existe NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_existe
        FROM dba_users
        WHERE username = p_usuario;

        IF v_existe = 0 THEN
            EXECUTE IMMEDIATE
                'CREATE USER ' || p_usuario ||
                ' IDENTIFIED BY "' || p_clave || '"' ||
                ' DEFAULT TABLESPACE TS_NEGOCIO' ||
                ' TEMPORARY TABLESPACE TEMP' ||
                ' ACCOUNT UNLOCK';

            DBMS_OUTPUT.PUT_LINE(
                p_usuario || ' creado correctamente.'
            );
        ELSE
            DBMS_OUTPUT.PUT_LINE(
                p_usuario || ' ya existe. Se conserva su clave.'
            );
        END IF;
    END;

    PROCEDURE crear_rol(
        p_rol VARCHAR2
    ) IS
        v_existe NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO v_existe
        FROM dba_roles
        WHERE role = p_rol;

        IF v_existe = 0 THEN
            EXECUTE IMMEDIATE 'CREATE ROLE ' || p_rol;
            DBMS_OUTPUT.PUT_LINE(p_rol || ' creado.');
        ELSE
            DBMS_OUTPUT.PUT_LINE(p_rol || ' ya existe.');
        END IF;
    END;

BEGIN
    IF SYS_CONTEXT('USERENV','CON_NAME') <> 'IAPDB' THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Contenedor incorrecto.'
        );
    END IF;

    crear_usuario('SOLAR_OWNER', '&SOLAR_OWNER_PWD');
    crear_usuario('SOLAR_APP', '&SOLAR_APP_PWD');
    crear_usuario('SOLAR_OPS', '&SOLAR_OPS_PWD');

    crear_rol('ROL_SOLAR_APP');
    crear_rol('ROL_SOLAR_OPS');
END;
/

UNDEFINE SOLAR_OWNER_PWD
UNDEFINE SOLAR_APP_PWD
UNDEFINE SOLAR_OPS_PWD

PROMPT === Configuracion de cuotas ===

ALTER USER SOLAR_OWNER QUOTA 400M ON TS_NEGOCIO;
ALTER USER SOLAR_OWNER QUOTA 250M ON TS_IA;
ALTER USER SOLAR_OWNER QUOTA 200M ON TS_INDICES;

ALTER USER SOLAR_APP QUOTA 0 ON TS_NEGOCIO;
ALTER USER SOLAR_APP QUOTA 0 ON TS_IA;
ALTER USER SOLAR_APP QUOTA 0 ON TS_INDICES;

ALTER USER SOLAR_OPS QUOTA 0 ON TS_NEGOCIO;
ALTER USER SOLAR_OPS QUOTA 0 ON TS_IA;
ALTER USER SOLAR_OPS QUOTA 0 ON TS_INDICES;

PROMPT === Privilegios del propietario ===

GRANT CREATE SESSION TO SOLAR_OWNER;
GRANT CREATE TABLE TO SOLAR_OWNER;
GRANT CREATE VIEW TO SOLAR_OWNER;
GRANT CREATE SEQUENCE TO SOLAR_OWNER;
GRANT CREATE PROCEDURE TO SOLAR_OWNER;
GRANT CREATE TRIGGER TO SOLAR_OWNER;
GRANT CREATE JOB TO SOLAR_OWNER;

PROMPT === Privilegios de aplicacion ===

GRANT CREATE SESSION TO SOLAR_APP;
GRANT ROL_SOLAR_APP TO SOLAR_APP;

PROMPT === Privilegios de monitorizacion ===

GRANT CREATE SESSION TO SOLAR_OPS;

GRANT SELECT ON SYS.DBA_TABLESPACE_USAGE_METRICS
TO ROL_SOLAR_OPS;

GRANT SELECT ON SYS.DBA_DATA_FILES
TO ROL_SOLAR_OPS;

GRANT SELECT ON SYS.DBA_FREE_SPACE
TO ROL_SOLAR_OPS;

GRANT ROL_SOLAR_OPS TO SOLAR_OPS;

PROMPT === Verificacion de usuarios ===

COLUMN username FORMAT A20
COLUMN account_status FORMAT A20
COLUMN default_tablespace FORMAT A20
COLUMN temporary_tablespace FORMAT A20

SELECT username,
       account_status,
       default_tablespace,
       temporary_tablespace
FROM dba_users
WHERE username IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
)
ORDER BY username;

PROMPT === Verificacion de cuotas ===

COLUMN tablespace_name FORMAT A20

SELECT username,
       tablespace_name,
       ROUND(max_bytes/1048576,2) AS cuota_mb
FROM dba_ts_quotas
WHERE username IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
)
ORDER BY username, tablespace_name;

PROMPT === Verificacion de roles ===

COLUMN grantee FORMAT A20
COLUMN granted_role FORMAT A25

SELECT grantee, granted_role
FROM dba_role_privs
WHERE grantee IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
)
ORDER BY grantee, granted_role;

PROMPT === Verificacion de privilegios ===

COLUMN privilege FORMAT A35

SELECT grantee, privilege
FROM dba_sys_privs
WHERE grantee IN (
    'SOLAR_OWNER','SOLAR_APP','SOLAR_OPS'
)
ORDER BY grantee, privilege;

PROMPT === F3 - Configuracion de cuentas finalizada ===

EXIT SUCCESS
