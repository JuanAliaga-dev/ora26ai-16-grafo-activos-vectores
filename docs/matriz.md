# Matriz de trazabilidad

## 1. Objetivo

La matriz relaciona los requisitos de SolarSur con las decisiones
técnicas propuestas, los contenidos de la asignatura, las fases de
implementación y las evidencias necesarias para su validación.

Las rutas indicadas corresponden a evidencias previstas que se
incorporarán al repositorio durante las fases de construcción.

## 2. Requisitos funcionales

| ID | Requisito | Decisión técnica | Tema | Fase | Evidencia prevista |
|---|---|---|---|---|---|
| RF1 | Identificar activos y contratos afectados | Grafo de propiedades con relaciones dirigidas y consultas GRAPH_TABLE | T10 | F2, F4 | evidencias/F4/impacto.log |
| RF2 | Estimar potencia perdida | Sumar potencia nominal de paneles afectados sin duplicados | T10 | F4 | evidencias/F4/potencia.log |
| RF3 | Recuperar cinco averías similares | Embeddings locales y búsqueda vectorial filtrada por tipo de activo | T10 | F4 | evidencias/F4/similitud.log |
| RF4 | Combinar impacto y similares | Procedimiento PL/SQL que integra resultados del grafo y búsqueda vectorial | T10 | F4 | evidencias/F4/consulta-combinada.log |

## 3. Requisitos no funcionales

| ID | Requisito | Decisión técnica | Tema | Fase | Evidencia prevista |
|---|---|---|---|---|---|
| RNF01 | 10 técnicos simultáneos | Ejecutar pruebas con 1, 5, 10 y más sesiones independientes | T8 | F6 | evidencias/F6/concurrencia.log |
| RNF02 | Respuesta p95 inferior a 2 segundos | Estadísticas, índices y comparación de planes de ejecución | T6 | F5, F6 | evidencias/F5/rendimiento.log |
| RNF03 | Impacto exacto en 50 averías | Comparar conjuntos de activos y contratos con resultados esperados | T10 | F4 | evidencias/F4/exactitud.log |
| RNF04 | Solución útil en al menos el 80 % del top 5 | Evaluar recuperación vectorial con conjunto de referencia independiente | T10 | F4 | evidencias/F4/calidad-vectorial.log |
| RNF05 | 200000 activos y 15000 partes | Generador Python reproducible mediante semilla fija y carga por lotes | T5 | F2 | evidencias/F2/volumen.log |
| RNF06 | Menos de 1 GB de datos | Separar tablespaces, establecer cuotas y medir segmentos | T5 | F2, F3 | [E03 - Verificada en F3](../evidencias/F3/almacenamiento.log) |
| RNF07 | Confidencialidad de contratos y producción | Roles, mínimo privilegio y VPD por planta | T7 | F7 | evidencias/F7/accesos.log |
| RNF08 | RPO máximo de 24 horas | Copias completas diarias y conservación de redo archivado | T9 | F8 | evidencias/F8/rpo.log |
| RNF09 | RTO máximo de 4 horas | Restauración completa cronometrada y validación posterior | T9 | F8 | evidencias/F8/rto.log |
| RNF10 | Trazabilidad de operaciones relevantes para NIS2 | Auditoría unificada de accesos sensibles y modificaciones del inventario | T7 | F7 | evidencias/F7/auditoria.log |

## 4. Criterios de aceptación

| ID | Criterio y umbral | Método de validación | Tema | Fase | Evidencia prevista |
|---|---|---|---|---|---|
| CA1 | Impacto exacto en 50 de 50 casos | Comparar activos y contratos obtenidos con tests/averias.csv | T10 | F4 | evidencias/aceptacion/CA1.log |
| CA2 | Solución útil en al menos 40 de 50 casos | Comprobar presencia de solución esperada entre los cinco resultados | T10 | F4 | evidencias/aceptacion/CA2.log |
| CA3 | p95 inferior a 2 segundos con 10 técnicos | Medir respuesta combinada mediante scripts/carga.sh | T6, T8 | F5, F6 | evidencias/aceptacion/CA3.log |
| CA4 | Detección del 100 % de anomalías sembradas | Comparar huérfanos y ciclos detectados con el registro del generador | T10 | F2, F4 | evidencias/aceptacion/CA4.log |
| CA5 | 0 accesos a contratos en 10 intentos técnicos | Ejecutar pruebas negativas mediante tests/acceso.sql | T7 | F7 | evidencias/aceptacion/CA5.log |
| CA6 | RTO máximo de 4 horas e impacto idéntico | Comparar resultados antes y después de la recuperación | T9 | F8 | evidencias/aceptacion/CA6.log |

## 5. Restricciones operativas

| ID | Restricción | Decisión | Tema | Fase | Evidencia prevista |
|---|---|---|---|---|---|
| R01 | Entorno independiente | Contenedor oraia-16 con volumen propio y puerto 1516 | T5 | F1 | [E01 - Verificada](../evidencias/F1/E01.log) |
| R02 | Base de datos específica | Crear IAPDB y guardar su estado de apertura | T5 | F1 | [E01 - Verificada](../evidencias/F1/E01.log) |
| R03 | Datos exclusivamente sintéticos | Generación local sin información personal real | T5 | F2 | [E02 - Generación](../evidencias/F2/generacion.log) |
| R04 | Reproducibilidad | Verificar dos generaciones con la misma semilla | T5 | F2 | [E02 - Reproducibilidad](../evidencias/F2/reproducibilidad.log) |
| R05 | Mínimo de 100 pruebas de IA | Preparar conjunto de evaluación con respuestas esperadas | T10 | F2, F4 | evidencias/F4/evaluacion.log |
| R06 | Tres usuarios por actor y 20 pruebas | Crear nueve cuentas de prueba y ejecutar diez accesos permitidos y diez denegados | T7 | F7 | evidencias/F7/accesos.log |
| R07 | Recuperación del volumen completo | Restaurar inventario, partes, vectores y objetos necesarios | T9 | F8 | evidencias/F8/restauracion.log |
| R08 | Despliegue reproducible | Automatizar despliegue, restauración y verificación | T5, T9 | F1, F9 | evidencias/F9/despliegue-limpio.log |
| R09 | Procesamiento local | Utilizar un modelo de embeddings ejecutado localmente | T10 | F4 | evidencias/F4/modelo.log |

## 6. Preguntas abiertas del caso

| Pregunta | Alternativas | Propuesta inicial | Validación prevista |
|---|---|---|---|
| A8.1 | Tabla común de activos y relaciones frente a tablas por nivel | Tabla común de activos y relaciones | Comparar almacenamiento y complejidad de consultas |
| A8.2 | CONNECT BY frente a SQL/PGQ | SQL/PGQ con GRAPH_TABLE | Comparar legibilidad, exactitud, p95 y planes |
| A8.3 | Búsqueda vectorial con o sin filtro previo | Filtrado por tipo de activo | Comparar porcentaje de soluciones útiles y latencia |
| A8.4 | Potencia nominal del inversor frente a suma de paneles | Suma de paneles afectados sin duplicados | Comparar error respecto a casos de referencia |

## 7. Seguimiento

Cada fase deberá incorporar sus resultados reales con la cabecera
de evidencia correspondiente.

Las decisiones se actualizarán cuando las mediciones permitan
confirmar o descartar las propuestas iniciales.

Antes de la entrega se comprobará que todas las evidencias existen,
que los resultados son reproducibles y que los criterios de aceptación
pueden ejecutarse mediante scripts/aceptacion.sh.
