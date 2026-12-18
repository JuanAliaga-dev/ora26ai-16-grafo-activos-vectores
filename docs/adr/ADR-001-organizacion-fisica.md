# ADR-001 · Organización física de la base de datos

Estado: Propuesta
Tema: T5
Responsable previsto: E002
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

## 3. Decisión propuesta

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
