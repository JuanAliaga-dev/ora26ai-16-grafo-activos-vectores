# ADR-001 · Organización física de la base de datos

Estado: Aceptado
Tema: T5
Responsable: E002
Fase: F3

## 1. Contexto

SolarSur necesita almacenar 200000 activos, sus relaciones,
15000 partes históricos y las representaciones vectoriales
asociadas.

La solución debe mantenerse por debajo de 1 GB de datos y
funcionar dentro de las restricciones de Oracle 26ai Free.

## 2. Alternativas

### Opción A. Tablespace único

Almacenar todos los objetos en un único espacio de usuario.

Ventajas:

- Configuración inicial sencilla.
- Menor número de elementos administrativos.

Inconvenientes:

- Menor visibilidad del crecimiento por tipo de dato.
- Mayor dificultad para controlar el consumo individual.

### Opción B. Tablespaces especializados

Separar los objetos en tres tablespaces.

- TS_NEGOCIO para inventario, contratos y partes.
- TS_IA para representaciones vectoriales.
- TS_INDICES para índices compatibles con esta separación.

Ventajas:

- Monitorización diferenciada.
- Control de cuotas.
- Identificación del crecimiento por categoría.

Inconvenientes:

- Mayor configuración inicial.
- Necesidad de administrar varios espacios.

## 3. Decisión adoptada

Seleccionar la opción B.

Se establecerá inicialmente el siguiente presupuesto de espacio.

| Tablespace | Presupuesto inicial |
|---|---:|
| TS_NEGOCIO | 400 MB |
| TS_IA | 250 MB |
| TS_INDICES | 200 MB |
| Total | 850 MB |

Estas cantidades son estimaciones de diseño y se revisarán
tras cargar el volumen completo.

Se utilizarán cuentas separadas para propiedad de objetos,
ejecución de la aplicación y operación.

## 4. Consecuencias

Se podrá identificar qué categoría de objetos consume más
espacio y ajustar las cuotas según el crecimiento observado.

La separación lógica no implica por sí sola una mejora del
rendimiento físico.

## 5. Validación

- Medir el espacio ocupado mediante las vistas de segmentos.
- Comprobar el consumo total inferior a 1 GB.
- Verificar las cuotas y las cuentas configuradas.
- Configurar una alerta inicial al 80 % de ocupación.
- Estimar el crecimiento mensual bajo escenarios documentados.

Evidencia prevista: evidencias/F3/almacenamiento.log

## 6. Resultado de la implementación

Fecha de validación técnica: 25/12/2026.

Se ha implementado la alternativa B mediante tres tablespaces
permanentes independientes con crecimiento automático
deshabilitado.

| Tablespace | Capacidad | Ocupación medida |
|---|---:|---:|
| TS_NEGOCIO | 400 MB | 25,02 % |
| TS_IA | 250 MB | 2,43 % |
| TS_INDICES | 200 MB | 17,81 % |

Se han creado las cuentas SOLAR_OWNER, SOLAR_APP y SOLAR_OPS,
separando propiedad, aplicación y operación.

SOLAR_OWNER dispone de cuotas explícitas sobre los tres
tablespaces. Las cuentas de aplicación y operación carecen
de cuotas de almacenamiento propias sobre ellos.

Se han configurado dos niveles de alerta:

- Advertencia a partir del 80 %.
- Nivel crítico a partir del 90 %.

El mantenimiento automático se realiza mediante el job
JOB_SOLAR_ESTADISTICAS, programado diariamente a las 03:00
en la zona horaria Europe/Madrid.

La ejecución de prueba finalizó con estado SUCCEEDED,
duración de dos segundos y código de error cero.

El volumen completo de F2 ocupa 61,69 MB en segmentos
del propietario, por debajo del límite académico de 1 GB.

La previsión de capacidad identifica TS_IA como el primer
límite operativo esperado. Se revisará el dimensionamiento
tras implementar los vectores y los índices adicionales
de F4 y F5.

## 7. Evidencias y trazabilidad

La evidencia E03 registra nueve validaciones satisfactorias,
incluyendo almacenamiento, cuotas, roles, mantenimiento,
umbrales y monitorización con privilegios limitados.

- [Evidencia E03](../../evidencias/F3/almacenamiento.log)
- [Arquitectura y previsión de capacidad](../arquitectura.md)
- [Creación de tablespaces](../../sql/10_tablespaces.sql)
- [Cuentas y cuotas](../../sql/15_cuentas.sql)
- [Mantenimiento automático](../../sql/30_mantenimiento.sql)
- [Alertas](../../sql/35_alertas.sql)
- [Monitorización del operador](../../sql/40_monitorizacion_ops.sql)
- [Informe de salud](../../sql/salud.sql)
