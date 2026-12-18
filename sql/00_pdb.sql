WHENEVER SQLERROR EXIT SQL.SQLCODE
WHENEVER OSERROR EXIT FAILURE

SET SERVEROUTPUT ON
SET VERIFY OFF
SET ECHO OFF
SET FEEDBACK ON
SET SQLBLANKLINES ON

PROMPT === SolarSur - Configuracion de IAPDB ===

DECLARE
    v_existe NUMBER;
    v_estado VARCHAR2(20);
BEGIN
    SELECT COUNT(*)
    INTO v_existe
    FROM v$pdbs
    WHERE name = 'IAPDB';

    IF v_existe = 0 THEN

        DBMS_OUTPUT.PUT_LINE('Creando IAPDB...');

        EXECUTE IMMEDIATE
            'CREATE PLUGGABLE DATABASE IAPDB ' ||
            'ADMIN USER IA_ADMIN IDENTIFIED BY "&PDB_ADMIN_PWD" ' ||
            'FILE_NAME_CONVERT = (' ||
            '''/opt/oracle/oradata/FREE/pdbseed/'',' ||
            '''/opt/oracle/oradata/FREE/IAPDB/'')';

        DBMS_OUTPUT.PUT_LINE('IAPDB creada correctamente.');

    ELSE
        DBMS_OUTPUT.PUT_LINE('IAPDB ya existe.');
    END IF;

    SELECT open_mode
    INTO v_estado
    FROM v$pdbs
    WHERE name = 'IAPDB';

    IF v_estado = 'MOUNTED' THEN

        EXECUTE IMMEDIATE
            'ALTER PLUGGABLE DATABASE IAPDB OPEN';

        DBMS_OUTPUT.PUT_LINE('IAPDB abierta.');

    ELSIF v_estado <> 'READ WRITE' THEN

        RAISE_APPLICATION_ERROR(
            -20001,
            'Estado inesperado de IAPDB: ' || v_estado
        );

    ELSE
        DBMS_OUTPUT.PUT_LINE('IAPDB ya esta abierta.');
    END IF;

END;
/

UNDEFINE PDB_ADMIN_PWD

ALTER PLUGGABLE DATABASE IAPDB SAVE STATE;

ALTER SYSTEM REGISTER;

PROMPT === PDB disponibles ===

SHOW PDBS

PROMPT === Estado persistente ===

COLUMN con_name FORMAT A20
COLUMN state FORMAT A20

SELECT con_name, state
FROM dba_pdb_saved_states
WHERE con_name = 'IAPDB';

PROMPT === Configuracion finalizada ===

EXIT SUCCESS
