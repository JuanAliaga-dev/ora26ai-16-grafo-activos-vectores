# Datos sintéticos y modelo de SolarSur (Caso 16 · F2)

## 1. Modelo relacional (`sql/20_modelo.sql`)

Todas las tablas pertenecen al esquema `SOLAR_OWNER` dentro de la PDB `IAPDB`, siguiendo la organización física definida en `ADR-001`:

| Tabla | Tablespace | Row Movement | Descripción |
| :--- | :--- | :--- | :--- |
| `ACTIVOS` | `TS_NEGOCIO` | `ENABLED` | Inventario en 4 niveles (`PLANTA` -> `INVERSOR` -> `STRING` -> `PANEL`). |
| `RELACIONES` | `TS_NEGOCIO` | `ENABLED` | Aristas dirigidas del grafo (`PLANTA_INVERSOR`, `INVERSOR_STRING`, `STRING_PANEL`). |
| `CONTRATOS` | `TS_NEGOCIO` | `DISABLED` | Contratos PPA/venta asociados a cada planta (`VIGENTE`, `VENCIDO`, `PROGRAMADO`). |
| `PARTES_AVERIA` | `TS_NEGOCIO` | `DISABLED` | Histórico de 15.000 incidencias y soluciones aplicadas en español (sin etiquetas de evaluación). |
| `VECTORES_AVERIA` | `TS_IA` | `DISABLED` | Embeddings `VECTOR(384, FLOAT32)` vinculados 1:1 con `PARTES_AVERIA` (poblado en F4). |
| `USUARIO_PLANTA` | `TS_NEGOCIO` | `DISABLED` | Asignación de plantas por técnico consumida por las políticas VPD en F7. |

* **Línea base para F5 (`ADR-003`):** solo se crean índices de PK/UK en `TS_INDICES` (más el índice LOB interno de `VECTORES_AVERIA` en `TS_IA`). Los índices secundarios y el índice vectorial se evaluarán uno a uno en F5.
* **Soporte a recuperación (`ADR-006`):** `ACTIVOS` y `RELACIONES` habilitan `ENABLE ROW MOVEMENT` para permitir `FLASHBACK TABLE` en F8.

## 2. Generación sintética y reproducible (`datos/generar.py`)

El generador usa solo la biblioteca estándar de Python con semilla fija (`--seed 42`) y sin datos personales reales (`R03`):

* **Activos (200.000):** 40 plantas, 400 inversores (10/planta), 8.000 strings (20/inversor) y 191.560 paneles. `PLT-001` tiene exactamente **5.000 paneles** (escenario límite `CA1`).
* **Relaciones (199.957):** árbol jerárquico con **10 anomalías controladas** en `PLT-036`..`PLT-040` (`CA4`): 5 paneles huérfanos, 2 strings huérfanos y 3 ciclos dirigidos.
* **Contratos (120):** 3 por planta.
* **Partes de avería (15.000):** 20 categorías técnicas (10 % planta, 30 % inversor, 30 % string, 30 % panel).
* **Asignaciones VPD (15):** `TECNICO_01` a `TECNICO_03` (5 plantas cada uno).
* **Conjuntos de prueba independientes (`tests/`):** `averias.csv` (50 casos), `preguntas.csv` (120 casos, `R05`) y `anomalias_esperadas.csv` (10 casos), con impacto calculado mediante BFS propio en Python y consultas parafraseadas.

Los CSV masivos se generan en `datos/generados/` (excluido en `.gitignore`) y son reproducibles bit a bit (`R04`).

## 3. Ejecución y evidencias

~~~bash
# 1. Prueba de humo (~1%: 2.000 activos, 150 partes)
.venv/bin/python datos/generar.py --escala small --seed 42 --out-dir datos/generados/smoke --sin-tests
.venv/bin/python datos/cargar.py --in-dir datos/generados/smoke --batch-size 500 --truncar

# 2. Generación completa reproducible (200.000 activos, 15.000 partes)
.venv/bin/python datos/generar.py --escala full --seed 42 --out-dir datos/generados --tests-dir tests

# 3. Carga por lotes de 5.000 filas + DBMS_STATS
.venv/bin/python datos/cargar.py --in-dir datos/generados --batch-size 5000 --truncar

# 4. Evidencias E02, generacion.log y reproducibilidad.log
bash scripts/evidencia-f2.sh E028
~~~
