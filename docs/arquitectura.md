# Arquitectura de SolarSur

## 1. Descripción general

La arquitectura propuesta utiliza Oracle AI Database 26ai Free
como plataforma de almacenamiento y procesamiento de la información.

El inventario se representa mediante un modelo relacional sobre
el que se define un grafo de propiedades SQL/PGQ.

Los partes históricos incorporan representaciones vectoriales
que permiten recuperar averías semánticamente similares.

El procesamiento se realizará localmente para mantener la
independencia de servicios externos y garantizar la reproducibilidad.

## 2. Arquitectura de despliegue

```mermaid
flowchart TD
    A["Windows"] --> B["Ubuntu · WSL 2"]
    B --> C["Docker"]
    B --> P["Python · Generador y embeddings locales"]

    subgraph CONT["Contenedor oraia-16"]
        D["Oracle AI Database 26ai Free"]
        E["PDB · IAPDB"]
        D --> E

        E --> F["TS_NEGOCIO"]
        E --> G["TS_IA"]
        E --> H["TS_INDICES"]

        F --> I["Inventario, contratos y partes"]
        G --> J["Vectores de averías"]
        H --> K["Índices relacionales y vectoriales"]
    end

    C --> D
    P --> E
    D --> L["Volumen persistente oraia-16-data"]
    D --> M["Repositorio local de backups"]
```

## 3. Configuración de infraestructura

| Parámetro | Valor previsto |
|---|---|
| Contenedor | oraia-16 |
| Imagen | container-registry.oracle.com/database/free:latest |
| Puerto del anfitrión | 1516 |
| Puerto del contenedor | 1521 |
| Volumen persistente | oraia-16-data |
| PDB | IAPDB |
| CPU máxima de Oracle Free | 2 |
| Memoria máxima de Oracle Free | 2 GB |
| Límite de datos del proyecto | Inferior a 1 GB |

La infraestructura será independiente del entorno de laboratorios.
Las credenciales se almacenarán en config/.env y permanecerán
excluidas del repositorio.

## 4. Organización lógica y seguridad

```mermaid
flowchart TD
    A["Técnicos"] --> R1["ROL_TECNICO"]
    B["Operaciones"] --> R2["ROL_OPERACIONES"]
    C["Gestores"] --> R3["ROL_GESTOR"]

    R1 --> V["VPD por planta"]
    V --> T["Consulta técnica sin contratos ni precios"]

    R2 --> O["Consulta de impacto, producción y contratos"]
    R3 --> G["Mantenimiento del inventario"]

    T --> P["API PL/SQL con permisos controlados"]
    O --> P
    G --> P

    P --> S["SOLAR_OWNER · Objetos de negocio"]
    S --> AU["Auditoría unificada"]

    APP["SOLAR_APP"] --> P
    OPS["SOLAR_OPS"] --> M["Mantenimiento y monitorización"]
```

### 4.1. Esquemas y cuentas

| Cuenta o rol | Función |
|---|---|
| SOLAR_OWNER | Propietario de tablas, grafos, índices y procedimientos |
| SOLAR_APP | Cuenta de servicio con acceso limitado a la API |
| SOLAR_OPS | Operación, monitorización y mantenimiento |
| ROL_TECNICO | Consulta restringida a plantas autorizadas |
| ROL_OPERACIONES | Consulta de impacto, contratos y producción |
| ROL_GESTOR | Mantenimiento del inventario |

Las cuentas de los usuarios finales serán individuales.
El propietario de los objetos no se utilizará para las operaciones
habituales de la aplicación.

Se crearán como mínimo tres usuarios por cada rol funcional.

Las políticas VPD restringirán las filas disponibles para cada técnico.
Las vistas y procedimientos limitarán el acceso a columnas sensibles.

La API comprobará la identidad y los permisos del solicitante antes
de devolver información. El filtrado por planta se aplicará también
a las consultas de averías similares.

## 5. Modelo de datos propuesto

### 5.1. Entidades y relaciones

```mermaid
erDiagram
    ACTIVOS ||--o{ RELACIONES : origen
    ACTIVOS ||--o{ RELACIONES : destino
    ACTIVOS ||--o{ CONTRATOS : planta
    ACTIVOS ||--o{ PARTES_AVERIA : registra
    PARTES_AVERIA ||--o| VECTORES_AVERIA : representa
    ACTIVOS ||--o{ USUARIO_PLANTA : autoriza

    ACTIVOS {
        NUMBER id_activo PK
        VARCHAR2 nombre
        VARCHAR2 tipo
        NUMBER potencia_kw
        VARCHAR2 estado
    }

    RELACIONES {
        NUMBER id_relacion PK
        NUMBER id_origen FK
        NUMBER id_destino FK
        VARCHAR2 tipo_relacion
    }

    CONTRATOS {
        NUMBER id_contrato PK
        NUMBER id_planta FK
        NUMBER precio_kwh
        DATE fecha_inicio
        DATE fecha_fin
    }

    PARTES_AVERIA {
        NUMBER id_parte PK
        NUMBER id_activo FK
        VARCHAR2 descripcion
        VARCHAR2 solucion
        DATE fecha_averia
        VARCHAR2 estado
    }

    VECTORES_AVERIA {
        NUMBER id_parte PK, FK
        VECTOR embedding
        VARCHAR2 modelo
    }

    USUARIO_PLANTA {
        VARCHAR2 usuario PK
        NUMBER id_planta PK, FK
    }
```

### 5.2. Volumen previsto

| Tabla | Volumen estimado | Finalidad |
|---|---:|---|
| ACTIVOS | 200000 | Inventario completo, incluidas las 40 plantas |
| RELACIONES | Aproximadamente 199960 | Dependencias entre activos |
| CONTRATOS | 120 inicialmente | Tres contratos sintéticos por planta |
| PARTES_AVERIA | 15000 | Historial de mantenimiento |
| VECTORES_AVERIA | 15000 | Representaciones vectoriales |
| USUARIO_PLANTA | Según asignaciones | Control de acceso por planta |

El número de contratos es una hipótesis inicial de generación.
El volumen de relaciones supone una estructura jerárquica sin
anomalías y se ajustará al introducir los casos de prueba.

### 5.3. Distribución propuesta del inventario

| Tipo de activo | Cantidad |
|---|---:|
| Plantas | 40 |
| Inversores | 400 |
| Strings | 8000 |
| Paneles | 191560 |
| Total | 200000 |

La distribución de paneles será variable para incluir instalaciones
con diferentes tamaños y escenarios límite.

Cada planta dispondrá inicialmente de diez inversores y cada inversor
de veinte strings.

### 5.4. Representación del grafo

```mermaid
flowchart TD
    P["Planta"] --> I["Inversor"]
    I --> S["String"]
    S --> PA["Panel"]
    P --> C["Contrato"]
```

Los activos y contratos actuarán como vértices del grafo.

Las dependencias entre activos se obtendrán de RELACIONES.
La asociación entre planta y contrato se derivará de la clave
foránea id_planta de CONTRATOS.

El recorrido descendente determinará los activos afectados.
El recorrido ascendente permitirá localizar la planta correspondiente
y recuperar sus contratos cuando el usuario esté autorizado.

La implementación limitará los recorridos y comprobará los ciclos
para evitar resultados incorrectos en inventarios inconsistentes.

## 6. Flujo de procesamiento de IA

```mermaid
flowchart TD
    A["Activo averiado y descripción"] --> B["Validación de permisos"]
    B --> C["Consulta de impacto SQL/PGQ"]
    B --> D["Embedding local de la descripción"]

    C --> E["Activos y contratos autorizados"]
    C --> F["Potencia nominal indisponible"]

    D --> G["Filtrado por activo y permisos"]
    G --> H["Búsqueda vectorial"]
    H --> I["Cinco averías similares y soluciones"]

    E --> J["Integración de resultados"]
    F --> J
    I --> J
    J --> K["Respuesta al usuario"]
```

### 6.1. Procesamiento de datos históricos

1. Generar los partes de avería sintéticos.
2. Obtener una representación vectorial de cada descripción.
3. Almacenar los vectores en VECTORES_AVERIA.
4. Crear el índice vectorial seleccionado.
5. Validar la calidad de recuperación.

### 6.2. Procesamiento de una consulta

1. Recibir el identificador del activo y la descripción.
2. Verificar los permisos del solicitante.
3. Calcular el impacto mediante el grafo.
4. Estimar la potencia nominal perdida.
5. Generar el embedding de la consulta con el mismo modelo.
6. Recuperar las cinco averías similares autorizadas.
7. Integrar los resultados y devolver la respuesta.

La selección definitiva del modelo y del índice dependerá de las
mediciones de calidad, memoria y rendimiento realizadas en F4 y F5.

## 7. Mapa del proceso

```mermaid
flowchart TD
    H1["H1 · Diseño inicial"] --> F1["F1 · Infraestructura"]
    F1 --> F2["F2 · Modelo y datos"]
    F2 --> F3["F3 · Operación"]
    F3 --> F4["F4 · Grafos e IA"]
    F4 --> F5["F5 · Rendimiento"]
    F5 --> F6["F6 · Concurrencia"]
    F6 --> F7["F7 · Seguridad"]
    F7 --> F8["F8 · Recuperación"]
    F8 --> F9["F9 · Cierre y release"]
    F9 --> D["Aceptación y defensa"]
```

Las fases se representan en el orden establecido por el caso.
Las actividades independientes podrán desarrollarse en paralelo.

| Fase | Responsable | Entrada | Decisión principal | Salida |
|---|---|---|---|---|
| F1 | A | Diseño inicial | Configuración del entorno | Contenedor, PDB y E01 |
| F2 | B | Entorno disponible | Modelo y generación reproducible | Datos, pruebas y E02 |
| F3 | A | Modelo y volumen previsto | Organización física y cuotas | Tablespaces, cuentas y E03 |
| F4 | B | Inventario y partes | Grafo, embeddings y filtrado | Consulta integrada y E04 |
| F5 | B | Consulta funcional | Índices y optimización | Comparativa y E05 |
| F6 | A | Servicio disponible | Aislamiento y concurrencia | Pruebas de carga y E06 |
| F7 | A | Modelo y servicio | Privilegios, VPD y auditoría | Pruebas de acceso y E07 |
| F8 | A | Sistema completo | Backup y recuperación | Simulacro y E08 |
| F9 | B con apoyo de A | Solución validada | Distribución reproducible | Release, restauración y E09 |

## 8. Decisiones de arquitectura

Las decisiones técnicas se documentarán individualmente en los
siguientes registros.

| ADR | Tema | Estado |
|---|---|---|
| ADR-001 | Organización física | Propuesta |
| ADR-002 | Solución de IA | Propuesta |
| ADR-003 | Rendimiento | Propuesta |
| ADR-004 | Concurrencia | Propuesta |
| ADR-005 | Seguridad | Propuesta |
| ADR-006 | Continuidad | Propuesta |

Las propuestas deberán revisarse conjuntamente y contrastarse
mediante las pruebas correspondientes antes de su aceptación.

## 9. Previsión de capacidad y crecimiento (F3)

### 9.1. Objetivo

El objetivo es anticipar las necesidades de almacenamiento de
SolarSur, identificar los primeros límites de capacidad y
establecer medidas preventivas antes de que el servicio
pueda verse afectado.

La estimación utiliza las mediciones obtenidas el 25/12/2026
sobre la PDB IAPDB con el volumen completo de datos de F2.

Las cifras de almacenamiento se expresan en MB binarios
(1 MB = 1.048.576 bytes) y se redondean para su presentación.

### 9.2. Capacidad instalada

Se han configurado tres tablespaces permanentes con crecimiento
automático deshabilitado y cuotas específicas para SOLAR_OWNER.

| Tablespace | Capacidad | Uso actual | Libre | Ocupación |
|---|---:|---:|---:|---:|
| TS_NEGOCIO | 400 MB | 100,06 MB | 299,94 MB | 25,02 % |
| TS_IA | 250 MB | 6,06 MB | 243,94 MB | 2,43 % |
| TS_INDICES | 200 MB | 35,63 MB | 164,38 MB | 17,81 % |
| Total | 850 MB | 141,75 MB | 708,26 MB | 16,68 % |

Las pequeñas diferencias entre totales se deben al redondeo
de las mediciones individuales.

El crecimiento automático se mantiene deshabilitado para
controlar el consumo y exigir una decisión administrativa
explícita antes de ampliar los archivos.

### 9.3. Ocupación real de los segmentos

La consulta de DBA_SEGMENTS identifica 13 segmentos
pertenecientes a SOLAR_OWNER.

| Categoría | Espacio asignado |
|---|---:|
| Tablas de negocio | 32,13 MB |
| Índices | 29,56 MB |
| Segmentos vectoriales | 0 MB |
| Total | 61,69 MB |

La diferencia entre el espacio ocupado de los tablespaces
y el asignado a segmentos se explica principalmente por
el espacio interno de gestión de los datafiles.

La diferencia entre BYTES y USER_BYTES de DBA_DATA_FILES
asciende aproximadamente a 79,97 MB.

Se ha comprobado igualmente que no existen objetos en la
papelera asociados a los tres tablespaces.

Los segmentos del proyecto se encuentran por debajo del
límite académico de 1 GB. Esta comprobación deberá repetirse
después de incorporar los vectores e índices adicionales.

### 9.4. Hipótesis de crecimiento

El caso no establece una tasa mensual de nuevas averías.
Se adoptan dos escenarios de planificación para analizar
la sensibilidad de la capacidad disponible.

| Escenario | Nuevos partes mensuales |
|---|---:|
| Ordinario | 5.000 |
| Intensivo | 15.000 |

Se mantienen las siguientes hipótesis:

- Inventario estable de 200.000 activos.
- Número de contratos y relaciones estable.
- Conservación del histórico de averías sin purgas.
- Un vector por cada parte de avería.
- Vectores de 384 dimensiones en formato FLOAT32.
- Distribución de tamaños similar a los datos iniciales.
- Crecimiento lineal como aproximación de planificación.

Los escenarios son hipótesis de dimensionamiento y deberán
contrastarse con la evolución real del servicio.

### 9.5. Cálculo del crecimiento mensual

Las mediciones realizadas sobre 15.000 partes históricos son:

| Segmento | Tamaño |
|---|---:|
| PARTES_AVERIA | 6 MB |
| PK_PARTES_AVERIA | 0,375 MB |
| Total | 6,375 MB |

El crecimiento estimado de las tablas de partes y su clave
primaria se calcula mediante la siguiente expresión:

G_negocio = (6,375 / 15.000) × nuevos_partes

Cada vector FLOAT32 necesita 4 bytes por dimensión.

Tamaño_vector = 384 × 4 = 1.536 bytes

G_vectorial = (1.536 × nuevos_partes) / 1.048.576

G_total = G_negocio + G_vectorial

| Concepto | Ordinario | Intensivo |
|---|---:|---:|
| Partes e índice asociado | 2,13 MB/mes | 6,38 MB/mes |
| Contenido vectorial | 7,32 MB/mes | 21,97 MB/mes |
| Crecimiento total | 9,45 MB/mes | 28,35 MB/mes |

La carga inicial de los 15.000 vectores históricos supondrá
aproximadamente 21,97 MB adicionales de contenido vectorial.

La ocupación inicial proyectada de segmentos tras esta carga
será de aproximadamente 83,66 MB.

El cálculo vectorial representa exclusivamente el contenido
numérico de los vectores. Quedan pendientes de medición la
sobrecarga de almacenamiento, los índices vectoriales, las
claves adicionales y el espacio auxiliar de las fases F4 y F5.

### 9.6. Horizonte de agotamiento

Se utiliza la siguiente expresión, redondeando al entero
superior y empleando los valores sin redondear:

Mes de agotamiento = techo((capacidad - ocupación inicial)
                         / crecimiento mensual)

Para el límite académico se consideran 1.024 MB y para
Oracle Database Free se adopta una referencia de 12.288 MB
de datos de usuario.

| Límite | Ordinario | Intensivo |
|---|---:|---:|
| 1 GB del proyecto | Mes 100 | Mes 34 |
| 12 GB de Oracle Free | Mes 1.292 | Mes 431 |

Estas proyecciones globales son teóricas. Suponen que se
amplían previamente los tablespaces y que la capacidad de
datos de usuario de Oracle Free está disponible para SolarSur.
El consumo de otros esquemas y PDB reduciría dicho horizonte.

### 9.7. Identificación del primer cuello de botella

TS_IA dispone inicialmente de 250 MB, de los que 243,94 MB
permanecen libres antes de introducir los vectores.

Tras incorporar el contenido vectorial de los 15.000 partes
históricos se estima una ocupación inicial de 28,04 MB,
incluyendo el espacio actualmente ocupado del tablespace.

| Umbral de TS_IA | Capacidad | Ordinario | Intensivo |
|---|---:|---:|---:|
| Advertencia | 200 MB (80 %) | Mes 24 | Mes 8 |
| Crítico | 225 MB (90 %) | Mes 27 | Mes 9 |
| Agotamiento | 250 MB (100 %) | Mes 31 | Mes 11 |

El primer límite operativo previsto corresponde a TS_IA,
antes de alcanzar el límite general de Oracle Free.

Los plazos podrían reducirse al incorporar los costes reales
de almacenamiento vectorial y los índices de búsqueda.

### 9.8. Medidas preventivas

Se establece la siguiente política de operación:

| Ocupación | Estado | Actuación |
|---|---|---|
| Inferior al 80 % | Normal | Monitorización periódica |
| Desde el 80 % | Advertencia | Revisar tendencia y planificar ampliación |
| Desde el 90 % | Crítico | Intervención prioritaria y revisión de cargas |

Los umbrales se han configurado mediante
DBMS_SERVER_ALERT.SET_THRESHOLD sobre los tres tablespaces.

Antes de ampliar un tablespace se comprobará la cuota del
propietario, el espacio disponible, el tamaño de los segmentos
y el cumplimiento de los límites del proyecto.

Se propone revisar mensualmente la evolución del consumo
y recalcular la previsión tras finalizar F4 y F5.

### 9.9. Mantenimiento y supervisión

El job JOB_SOLAR_ESTADISTICAS se ejecuta diariamente a las
03:00, en la zona horaria Europe/Madrid, mediante DBMS_SCHEDULER.

Utiliza DBMS_STATS.GATHER_SCHEMA_STATS con GATHER AUTO para
actualizar las estadísticas que Oracle considere necesarias.

La primera ejecución de prueba finalizó correctamente el
25/12/2026, con una duración de dos segundos y código de error 0.

El script sql/salud.sql permite comprobar el estado de la PDB,
la ocupación, los umbrales, las cuentas, las sesiones, los
bloqueos, el mantenimiento, los objetos inválidos y las alertas.

La ejecución programada requiere que la instancia y la PDB
estén disponibles y que el Scheduler esté operativo.

### 9.10. Fuentes de las mediciones

- DBA_DATA_FILES y DBA_FREE_SPACE.
- DBA_SEGMENTS y DBA_TABLES.
- DBA_TABLESPACE_USAGE_METRICS.
- DBA_TABLESPACE_THRESHOLDS.
- DBA_SCHEDULER_JOBS y DBA_SCHEDULER_JOB_RUN_DETAILS.
- DBA_OUTSTANDING_ALERTS.
- Scripts SQL de operación de la fase F3.
- Evidencias de operación del directorio evidencias/F3/.
