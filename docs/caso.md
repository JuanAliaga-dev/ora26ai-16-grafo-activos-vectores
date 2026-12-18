# Caso 16 · SolarSur

## 1. Contexto empresarial

SolarSur es una empresa ficticia del sector energético que gestiona
40 plantas fotovoltaicas.

Actualmente, cuando se produce una avería, los técnicos deben
reconstruir manualmente las dependencias entre los componentes
de la instalación y consultar los antecedentes de mantenimiento.

Este procedimiento dificulta la identificación de los activos
afectados, la estimación de la pérdida de producción y la
recuperación de soluciones aplicadas anteriormente.

## 2. Objetivo de la solución

Construir un sistema que centralice la información del inventario
y los partes de mantenimiento en Oracle AI Database 26ai Free.

La solución combinará grafos de propiedades y búsqueda vectorial
para proporcionar una respuesta conjunta sobre el impacto de una
avería y las posibles soluciones basadas en casos históricos.

## 3. Actores del sistema

| Actor | Operaciones permitidas | Restricciones |
|---|---|---|
| Técnico de planta | Consultar impacto y averías de sus plantas | Sin acceso a contratos ni precios |
| Responsable de operaciones | Consultar producción, impacto y contratos | Sin modificación del inventario |
| Gestor de activos | Mantener el inventario | Sin acceso a partes cerrados |

Se aplicará el principio de mínimo privilegio y se crearán al
menos tres usuarios de prueba por cada perfil.

## 4. Requisitos funcionales

### RF1. Identificación del impacto

Obtener los activos dependientes de un componente averiado y
determinar los contratos asociados a las plantas afectadas,
respetando los permisos del usuario.

### RF2. Estimación de potencia perdida

Calcular la potencia nominal correspondiente a los paneles que
dejan de estar disponibles como consecuencia de una avería.

### RF3. Recuperación de averías similares

Obtener los cinco partes históricos más similares a la descripción
de una avería, incluyendo la solución aplicada.

### RF4. Respuesta integrada

Combinar la consulta de impacto y la recuperación vectorial en
una única operación accesible desde la aplicación.

## 5. Requisitos no funcionales

| Código | Requisito | Objetivo |
|---|---|---|
| RNF01 | Concurrencia | 10 técnicos simultáneos |
| RNF02 | Rendimiento | p95 inferior a 2 segundos |
| RNF03 | Calidad de impacto | Exactitud del 100 % en 50 casos |
| RNF04 | Calidad vectorial | Solución útil en el top 5 en al menos el 80 % |
| RNF05 | Volumen | 200000 activos y 15000 partes |
| RNF06 | Almacenamiento | Menos de 1 GB de datos |
| RNF07 | Confidencialidad | Protección de contratos y producción |
| RNF08 | RPO | Pérdida máxima de 24 horas |
| RNF09 | RTO | Recuperación en un máximo de 4 horas |
| RNF10 | Auditoría | Trazabilidad de operaciones relevantes para NIS2 |

## 6. Restricciones técnicas

- Oracle AI Database 26ai Free.
- Máximo de 2 CPU y 2 GB de memoria de base de datos.
- Límite de 12 GB de datos de usuario de la edición Free.
- Objetivo específico del proyecto inferior a 1 GB de datos.
- Ejecución local mediante Docker y Ubuntu sobre WSL 2.
- Contenedor independiente del utilizado en los laboratorios.
- Uso exclusivo de datos sintéticos.
- Ausencia de servicios de pago y procesamiento en la nube.
- Generación reproducible mediante semilla fija.

## 7. Datos de prueba

| Elemento | Volumen previsto |
|---|---:|
| Plantas fotovoltaicas | 40 |
| Activos del inventario | 200000 |
| Partes históricos | 15000 |
| Casos generales de evaluación de IA | 100 como mínimo |
| Averías específicas de aceptación | 50 |
| Usuarios de prueba por actor | 3 como mínimo |
| Pruebas de acceso | 20 |

El generador incluirá tres categorías de escenarios.

- Normal. Avería de un inversor con 20 strings dependientes.
- Límite. Avería de un activo superior con 5000 paneles dependientes.
- Trampa. Activos huérfanos y ciclos introducidos de forma controlada.

Los casos de evaluación tendrán resultados esperados definidos
independientemente de las consultas que se pretende evaluar.

## 8. Criterios de aceptación

| Código | Criterio | Umbral |
|---|---|---|
| CA1 | Impacto exacto en activos y contratos | 50 de 50 |
| CA2 | Solución útil entre los cinco resultados | Al menos 40 de 50 |
| CA3 | Tiempo de respuesta combinado con 10 técnicos | p95 inferior a 2 s |
| CA4 | Detección de huérfanos y ciclos sembrados | 100 % |
| CA5 | Accesos de técnicos a contratos | 0 de 10 |
| CA6 | Recuperación del inventario | RTO máximo de 4 h e impacto idéntico |

Los resultados se comprobarán mediante scripts/aceptacion.sh,
registrando el valor obtenido y el estado PASS o FAIL.

## 9. Decisiones iniciales y aclaraciones

### 9.1. Representación del inventario

Se propone utilizar una tabla común de activos y una tabla de
relaciones dirigidas frente a la alternativa de mantener una tabla
independiente por cada nivel.

La decisión facilita representar dependencias y detectar
inconsistencias mediante consultas de grafo.

### 9.2. Recorrido del grafo

Se propone utilizar SQL/PGQ mediante GRAPH_TABLE y comparar sus
resultados, legibilidad y rendimiento con CONNECT BY.

Ambas consultas se evaluarán sobre el mismo conjunto de datos.

### 9.3. Búsqueda de averías similares

Se propone filtrar por tipo de activo antes de seleccionar los
resultados vectoriales.

Se comparará la calidad de recuperación con y sin filtro para
determinar su efecto sobre la utilidad de los resultados.

### 9.4. Cálculo de potencia perdida

Se propone sumar la potencia nominal de los paneles afectados
sin contabilizar dos veces un mismo panel.

Como alternativa se evaluará la estimación mediante la potencia
nominal del inversor.

La primera aproximación permite representar pérdidas parciales.
La estimación corresponde a capacidad nominal indisponible y no
a una medida de producción instantánea.

## 10. Alcance

La investigación se centra en el diseño, implementación y
evaluación de la solución de base de datos.

La integración con sensores físicos y sistemas reales de
monitorización energética queda fuera del alcance previsto.
