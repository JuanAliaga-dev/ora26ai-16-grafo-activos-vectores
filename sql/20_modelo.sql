-- ============================================================================
-- SolarSur - Caso 16 · Fase F2 (Modelo y datos de prueba)
-- Archivo: sql/20_modelo.sql
-- Propietario: SOLAR_OWNER (en PDB IAPDB)
-- Dependencias: TS_NEGOCIO, TS_IA, TS_INDICES y SOLAR_OWNER (ADR-001 / F3)
--
-- Nota de diseño para F5 (ADR-003):
--   Aquí solo se crean los índices asociados a claves primarias y únicas
--   (ubicados en TS_INDICES). Los índices secundarios candidatos
--   (RELACIONES.id_destino, PARTES_AVERIA.id_activo, CONTRATOS.id_planta,
--   ACTIVOS.tipo e índice vectorial sobre VECTORES_AVERIA.embedding) se
--   crearán y evaluarán uno a uno en F5 para preservar la línea base.
--
-- Nota de diseño para F8 (ADR-006):
--   ACTIVOS y RELACIONES habilitan ROW MOVEMENT para soportar Flashback Table
--   ante reasignaciones erróneas en el inventario.
-- ============================================================================

WHENEVER SQLERROR EXIT SQL.SQLCODE
WHENEVER OSERROR EXIT FAILURE

SET SERVEROUTPUT ON
SET VERIFY OFF
SET ECHO OFF
SET FEEDBACK ON

DECLARE
    v_pdb  VARCHAR2(128) := SYS_CONTEXT('USERENV', 'CON_NAME');
    v_user VARCHAR2(128) := SYS_CONTEXT('USERENV', 'SESSION_USER');
BEGIN
    IF v_pdb <> 'IAPDB' THEN
        RAISE_APPLICATION_ERROR(-20010, 'sql/20_modelo.sql debe ejecutarse en IAPDB. Actual: ' || v_pdb);
    END IF;
    IF v_user <> 'SOLAR_OWNER' THEN
        RAISE_APPLICATION_ERROR(-20011, 'sql/20_modelo.sql debe ejecutarse como SOLAR_OWNER. Actual: ' || v_user);
    END IF;
    DBMS_OUTPUT.PUT_LINE('Contexto verificado: ' || v_user || '@' || v_pdb);
END;
/

CREATE TABLE ACTIVOS (
    id_activo      NUMBER(10)     NOT NULL,
    codigo_activo  VARCHAR2(40)   NOT NULL,
    nombre         VARCHAR2(120)  NOT NULL,
    tipo           VARCHAR2(20)   NOT NULL,
    potencia_kw    NUMBER(10,3)   NOT NULL,
    estado         VARCHAR2(20)   DEFAULT 'OPERATIVO' NOT NULL,
    CONSTRAINT pk_activos        PRIMARY KEY (id_activo)     USING INDEX TABLESPACE TS_INDICES,
    CONSTRAINT uk_activos_codigo UNIQUE (codigo_activo)      USING INDEX TABLESPACE TS_INDICES,
    CONSTRAINT ck_activos_tipo   CHECK (tipo IN ('PLANTA', 'INVERSOR', 'STRING', 'PANEL')),
    CONSTRAINT ck_activos_pot    CHECK (potencia_kw > 0),
    CONSTRAINT ck_activos_estado CHECK (estado IN ('OPERATIVO', 'AVERIADO', 'MANTENIMIENTO', 'BAJA'))
)
TABLESPACE TS_NEGOCIO
ENABLE ROW MOVEMENT;

COMMENT ON TABLE  ACTIVOS             IS 'Inventario unificado de activos fotovoltaicos de SolarSur en 4 niveles.';
COMMENT ON COLUMN ACTIVOS.potencia_kw IS 'Potencia nominal DC en paneles/strings y nominal AC en inversores/plantas (kW).';

CREATE TABLE RELACIONES (
    id_relacion    NUMBER(10)    NOT NULL,
    id_origen      NUMBER(10)    NOT NULL,
    id_destino     NUMBER(10)    NOT NULL,
    tipo_relacion  VARCHAR2(25)  NOT NULL,
    CONSTRAINT pk_relaciones         PRIMARY KEY (id_relacion) USING INDEX TABLESPACE TS_INDICES,
    CONSTRAINT uq_relaciones_par     UNIQUE (id_origen, id_destino, tipo_relacion) USING INDEX TABLESPACE TS_INDICES,
    CONSTRAINT fk_relaciones_origen  FOREIGN KEY (id_origen)  REFERENCES ACTIVOS (id_activo),
    CONSTRAINT fk_relaciones_destino FOREIGN KEY (id_destino) REFERENCES ACTIVOS (id_activo),
    CONSTRAINT ck_relaciones_no_auto CHECK (id_origen <> id_destino),
    CONSTRAINT ck_relaciones_tipo    CHECK (tipo_relacion IN ('PLANTA_INVERSOR', 'INVERSOR_STRING', 'STRING_PANEL'))
)
TABLESPACE TS_NEGOCIO
ENABLE ROW MOVEMENT;

COMMENT ON TABLE RELACIONES IS 'Aristas dirigidas entre activos para el grafo de propiedades SQL/PGQ.';

CREATE TABLE CONTRATOS (
    id_contrato      NUMBER(10)    NOT NULL,
    id_planta        NUMBER(10)    NOT NULL,
    codigo_contrato  VARCHAR2(30)  NOT NULL,
    precio_kwh       NUMBER(8,5)   NOT NULL,
    fecha_inicio     DATE          NOT NULL,
    fecha_fin        DATE          NOT NULL,
    estado           VARCHAR2(20)  DEFAULT 'VIGENTE' NOT NULL,
    CONSTRAINT pk_contratos        PRIMARY KEY (id_contrato)     USING INDEX TABLESPACE TS_INDICES,
    CONSTRAINT uk_contratos_codigo UNIQUE (codigo_contrato)      USING INDEX TABLESPACE TS_INDICES,
    CONSTRAINT fk_contratos_planta FOREIGN KEY (id_planta)       REFERENCES ACTIVOS (id_activo),
    CONSTRAINT ck_contratos_precio CHECK (precio_kwh > 0),
    CONSTRAINT ck_contratos_fechas CHECK (fecha_fin > fecha_inicio),
    CONSTRAINT ck_contratos_estado CHECK (estado IN ('VIGENTE', 'VENCIDO', 'PROGRAMADO'))
)
TABLESPACE TS_NEGOCIO;

COMMENT ON TABLE CONTRATOS IS 'Contratos de venta de energía vinculados a cada planta (acceso restringido en F7).';

CREATE TABLE PARTES_AVERIA (
    id_parte      NUMBER(10)      NOT NULL,
    id_activo     NUMBER(10)      NOT NULL,
    descripcion   VARCHAR2(2000)  NOT NULL,
    solucion      VARCHAR2(2000)  NOT NULL,
    fecha_averia  DATE            NOT NULL,
    estado        VARCHAR2(20)    DEFAULT 'CERRADO' NOT NULL,
    CONSTRAINT pk_partes_averia  PRIMARY KEY (id_parte)  USING INDEX TABLESPACE TS_INDICES,
    CONSTRAINT fk_partes_activo  FOREIGN KEY (id_activo) REFERENCES ACTIVOS (id_activo),
    CONSTRAINT ck_partes_estado  CHECK (estado IN ('ABIERTO', 'EN_CURSO', 'CERRADO'))
)
TABLESPACE TS_NEGOCIO;

COMMENT ON TABLE PARTES_AVERIA IS 'Histórico sintético de 15.000 partes de mantenimiento y sus soluciones.';

CREATE TABLE VECTORES_AVERIA (
    id_parte          NUMBER(10)            NOT NULL,
    embedding         VECTOR(384, FLOAT32)  NOT NULL,
    modelo            VARCHAR2(120)         NOT NULL,
    fecha_generacion  TIMESTAMP             DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_vectores_averia PRIMARY KEY (id_parte) USING INDEX TABLESPACE TS_INDICES,
    CONSTRAINT fk_vectores_parte  FOREIGN KEY (id_parte) REFERENCES PARTES_AVERIA (id_parte) ON DELETE CASCADE
)
TABLESPACE TS_IA;

COMMENT ON TABLE VECTORES_AVERIA IS 'Representaciones vectoriales (384 FLOAT32) de los partes de avería (se puebla en F4).';

CREATE TABLE USUARIO_PLANTA (
    usuario           VARCHAR2(128)  NOT NULL,
    id_planta         NUMBER(10)     NOT NULL,
    fecha_asignacion  DATE           DEFAULT SYSDATE NOT NULL,
    CONSTRAINT pk_usuario_planta        PRIMARY KEY (usuario, id_planta) USING INDEX TABLESPACE TS_INDICES,
    CONSTRAINT fk_usuario_planta_activo FOREIGN KEY (id_planta) REFERENCES ACTIVOS (id_activo),
    CONSTRAINT ck_usuario_upper         CHECK (usuario = UPPER(usuario))
)
TABLESPACE TS_NEGOCIO;

COMMENT ON TABLE USUARIO_PLANTA IS 'Autorizaciones usuario-planta consumidas por las políticas VPD de F7.';

PROMPT === Tablas creadas en SOLAR_OWNER ===
COLUMN table_name FORMAT A22
COLUMN tablespace_name FORMAT A15
SELECT table_name, tablespace_name, row_movement
FROM user_tables
ORDER BY table_name;

EXIT SUCCESS
