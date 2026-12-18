# ADR-004 · Concurrencia y consistencia del inventario

Estado: Propuesta
Tema: T8
Responsable previsto: E002
Fase: F6

## 1. Contexto

SolarSur requiere que diez técnicos puedan consultar el impacto
de averías simultáneamente.

Durante estas consultas, un gestor puede modificar las dependencias
entre inversores y strings.

El sistema debe impedir que una consulta combinada utilice estados
incompatibles del inventario.

## 2. Alternativas

### Opción A. READ COMMITTED con consultas independientes

Cada sentencia obtiene una visión consistente de los datos
confirmados al comenzar su ejecución.

El inconveniente es que dos sentencias de una misma operación
pueden observar estados diferentes.

### Opción B. Transacción de solo lectura

Utilizar SET TRANSACTION READ ONLY cuando la respuesta requiera
varias consultas sobre el mismo estado del inventario.

Permite mantener una visión consistente durante la transacción.

### Opción C. Bloqueos explícitos de lectura

Bloquear filas durante las consultas para evitar modificaciones.

Esta alternativa puede generar esperas innecesarias y reducir
la capacidad de atención simultánea.

## 3. Decisión propuesta

Seleccionar la opción B para las operaciones de lectura compuestas
por varias sentencias.

Las modificaciones del inventario se agruparán en transacciones
atómicas mediante COMMIT o ROLLBACK.

Cuando varios gestores necesiten modificar los mismos registros
se evaluará SELECT FOR UPDATE y un orden fijo de adquisición
de bloqueos.

Las consultas de una única sentencia podrán aprovechar directamente
la consistencia de lectura proporcionada por Oracle.

## 4. Consecuencias

Los técnicos podrán consultar un estado coherente del inventario
mientras se realizan modificaciones.

Las transacciones prolongadas pueden incrementar las necesidades
de conservación de UNDO.

## 5. Validación

Se realizarán pruebas con los siguientes niveles de carga.

| Escenario | Sesiones de consulta |
|---|---:|
| Referencia | 1 |
| Carga intermedia | 5 |
| Carga objetivo | 10 |
| Sobrecarga | 15 o más, aumentando progresivamente |

Se simulará una reorganización de strings concurrente con las
consultas de impacto.

Se comprobarán:

- Consistencia antes y después del COMMIT.
- Tiempo de respuesta p95 inferior a dos segundos con 10 técnicos.
- Sesiones bloqueadas mediante V$SESSION.
- Bloqueos mediante V$LOCK.
- Consumo de UNDO mediante V$UNDOSTAT.
- Errores y punto de degradación del servicio.

Evidencia prevista: evidencias/F6/concurrencia.log
