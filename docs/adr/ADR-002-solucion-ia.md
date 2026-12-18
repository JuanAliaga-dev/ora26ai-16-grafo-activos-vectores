# ADR-002 · Grafo de activos y búsqueda vectorial

Estado: Propuesta
Tema: T10
Responsable previsto: E028
Fase: F4

## 1. Contexto

La empresa necesita identificar los componentes afectados por
una avería y recuperar soluciones aplicadas anteriormente.

El sistema dispone de 200000 activos y 15000 partes históricos.
Debe obtener el impacto exacto y encontrar una solución útil
entre los cinco resultados en al menos el 80 % de los casos.

## 2. Alternativas

### Opción A. Consultas jerárquicas y búsqueda textual

Utilizar CONNECT BY para recorrer las dependencias y búsquedas
por palabras clave para localizar averías.

Presenta una implementación inicial sencilla, aunque la búsqueda
literal puede perder coincidencias entre descripciones equivalentes
redactadas con vocabulario diferente.

### Opción B. SQL/PGQ y búsqueda vectorial

Crear un grafo de propiedades y utilizar GRAPH_TABLE para recorrer
las relaciones entre activos.

Generar embeddings locales de los partes históricos y recuperar
los resultados mediante distancia vectorial.

Esta alternativa introduce necesidades adicionales de memoria,
almacenamiento y evaluación de calidad.

## 3. Decisión propuesta

Seleccionar la opción B y utilizar CONNECT BY como referencia
para comparar exactitud, legibilidad y rendimiento.

Se utilizará una tabla común de activos y otra de relaciones
dirigidas junto con la información contractual de cada planta.

Como candidato inicial se propone un modelo local multilingüe
de 384 dimensiones con representación FLOAT32.

El almacenamiento bruto previsto para 15000 vectores será:

15000 × 384 × 4 bytes = 23040000 bytes.

Esta estimación excluye índices y sobrecarga de almacenamiento.

Se evaluará la búsqueda mediante distancia coseno y el filtrado
por tipo de activo antes de seleccionar los cinco resultados.

Se combinarán los resultados mediante un procedimiento PL/SQL.

La potencia indisponible se estimará sumando la potencia nominal
de los paneles afectados, evitando duplicados.

## 4. Consecuencias

La propuesta permite integrar el análisis de dependencias y la
recuperación semántica en una operación.

Será necesario controlar la calidad de los embeddings, el coste
de generación y las restricciones de acceso.

## 5. Validación

- Comparar SQL/PGQ y CONNECT BY.
- Evaluar al menos 100 consultas de referencia.
- Validar los 50 escenarios específicos de aceptación.
- Obtener impacto exacto en 50 de 50 casos.
- Recuperar una solución útil en al menos 40 de 50 casos.
- Comparar la búsqueda con y sin filtro de tipo.
- Detectar el 100 % de las anomalías sembradas.

Evidencias previstas:

- evidencias/F4/impacto.log
- evidencias/F4/calidad-vectorial.log
- evidencias/F4/consulta-combinada.log
