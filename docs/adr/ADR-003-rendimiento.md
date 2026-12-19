# ADR-003 · Optimización del rendimiento

Estado: Propuesta
Tema: T6
Responsable previsto: E028
Fase: F5

## 1. Contexto

La consulta combinada debe mantener un percentil 95 inferior
a dos segundos con diez técnicos simultáneos.

La solución debe funcionar con los recursos limitados de
Oracle AI Database 26ai Free.

## 2. Alternativas

### Opción A. Búsqueda exacta e índices mínimos

Mantener los índices asociados a restricciones y ejecutar
la búsqueda vectorial exacta.

Permite establecer una referencia de calidad y rendimiento.

### Opción B. Índices relacionales y vectoriales

Crear índices B-tree sobre las columnas utilizadas en recorridos,
uniones y filtros, además de un índice vectorial.

Se estudiarán las alternativas HNSW e IVF considerando memoria,
tiempo de construcción y calidad de recuperación.

## 3. Decisión propuesta

Establecer una línea base mediante la opción A y evaluar
progresivamente la opción B.

Índices relacionales candidatos:

- RELACIONES sobre id_origen.
- RELACIONES sobre id_destino.
- PARTES_AVERIA sobre id_activo.
- CONTRATOS sobre id_planta.
- ACTIVOS sobre tipo cuando su selectividad lo justifique.

Se actualizarán las estadísticas mediante DBMS_STATS.

Se propone evaluar inicialmente IVF y contrastarlo con HNSW
si la memoria disponible permite su utilización.

La selección definitiva dependerá de las mediciones obtenidas.

## 4. Consecuencias

Los índices pueden reducir el tiempo de consulta, aunque aumentan
el almacenamiento y el coste de las operaciones de escritura.

Las búsquedas aproximadas pueden reducir la calidad de recuperación.

## 5. Validación

- Ejecutar al menos 100 consultas por configuración.
- Registrar p50 y p95.
- Comparar planes mediante DBMS_XPLAN.
- Medir lecturas lógicas y almacenamiento de índices.
- Modificar una variable cada vez.
- Comparar recuperación aproximada frente a referencia exacta.
- Confirmar el objetivo de p95 con diez usuarios en F6.

Evidencia prevista: evidencias/F5/rendimiento.log
