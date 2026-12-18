# ADR-005 · Seguridad y auditoría

Estado: Propuesta
Tema: T7
Responsable previsto: E002
Fase: F7

## 1. Contexto

El sistema almacena información de producción, contratos y
mantenimiento con distintos niveles de confidencialidad.

Cada perfil debe acceder únicamente a los datos y operaciones
necesarios para su actividad.

## 2. Alternativas

### Opción A. Control desde la aplicación

Implementar filtros y comprobaciones exclusivamente en la
aplicación cliente.

Su principal inconveniente es que una conexión directa a la
base de datos podría eludir controles mal configurados.

### Opción B. Control desde Oracle

Aplicar roles, privilegios mínimos, vistas, procedimientos,
políticas VPD y auditoría unificada.

Esta alternativa centraliza los controles en la base de datos.

## 3. Decisión propuesta

Seleccionar la opción B.

Se definirán tres roles funcionales.

| Rol | Acceso autorizado |
|---|---|
| ROL_TECNICO | Impacto y averías de sus plantas |
| ROL_OPERACIONES | Impacto, producción y contratos |
| ROL_GESTOR | Mantenimiento del inventario |

Los técnicos no tendrán acceso a contratos ni precios.
Operaciones no podrá modificar el inventario.
Los gestores no podrán consultar partes cerrados.

Se utilizarán políticas VPD para limitar las plantas accesibles
por cada técnico.

Se auditarán inicialmente:

- Modificaciones del inventario.
- Accesos a información contractual.
- Intentos de acceso denegados.
- Cambios relevantes en privilegios y roles.

Se propone una retención inicial de 90 días como política
interna del proyecto, sujeta a evaluación de espacio y riesgo.

Este periodo constituye una decisión de diseño y no una
afirmación de cumplimiento normativo completo de NIS2.

## 4. Consecuencias

Se reduce la exposición de información sensible y se facilita
la investigación de operaciones no autorizadas.

Las políticas y la auditoría requieren mantenimiento y pueden
introducir costes adicionales de ejecución y almacenamiento.

## 5. Validación

- Crear al menos nueve usuarios de prueba.
- Ejecutar diez pruebas de acceso permitido.
- Ejecutar diez pruebas de acceso denegado.
- Verificar cero accesos técnicos a contratos en diez intentos.
- Comprobar el aislamiento entre plantas.
- Revisar los registros de UNIFIED_AUDIT_TRAIL.
- Revisar privilegios innecesarios.

Se añadirán pruebas adicionales cuando las restricciones de
otros perfiles no queden cubiertas por los veinte casos mínimos.

Evidencias previstas:

- evidencias/F7/accesos.log
- evidencias/F7/auditoria.log
