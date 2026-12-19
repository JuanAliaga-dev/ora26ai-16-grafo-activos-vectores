-- SolarSur - Caso 16
-- Configuracion de la sesion SQL*Plus
-- Uso: @login.sql E002 o @login.sql E028

SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET HEADING ON
SET PAGESIZE 100
SET LINESIZE 200
SET SERVEROUTPUT ON
SET TAB OFF
SET TRIMSPOOL ON

DEFINE ALUMNO = '&1'

SET SQLPROMPT '[&ALUMNO] _USER@_CONNECT_IDENTIFIER> '

PROMPT ==========================================
PROMPT SolarSur - Oracle AI Database 26ai Free
PROMPT Proyecto 16
PROMPT Estudiante: &ALUMNO
PROMPT ==========================================

SHOW USER
SHOW CON_NAME
