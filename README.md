# SolarSur · Grafo de activos y vectores para el impacto de una avería

Trabajo de investigación de Administración de Bases de Datos.
Caso 16 · Oracle AI Database 26ai Free.

## Equipo

| Estudiante | Código | Rol | Responsabilidad |
|---|---|---|---|
| Juan Aliaga Navarro | E002 | A | Plataforma, concurrencia y continuidad |
| Pablo García Martínez | E028 | B | Datos, IA y rendimiento |

## Objetivo

Desarrollar una solución que permita determinar el impacto de una
avería en una instalación fotovoltaica mediante grafos de propiedades
y recuperar averías históricas similares mediante búsqueda vectorial.

La solución integra almacenamiento, procesamiento, seguridad,
rendimiento y recuperación dentro de Oracle AI Database 26ai Free.

## Entorno

| Componente | Configuración |
|---|---|
| Sistema operativo | Ubuntu sobre WSL 2 |
| Contenedores | Docker |
| Base de datos | Oracle AI Database 26ai Free |
| Contenedor | oraia-16 |
| Volumen | oraia-16-data |
| Puerto | 1516 |
| PDB | IAPDB |

## Documentación

- [Descripción del caso](docs/caso.md)
- [Matriz de trazabilidad](docs/matriz.md)
- [Arquitectura y modelo de datos](docs/arquitectura.md)
- [Decisiones de arquitectura](docs/adr/)

## Despliegue y verificación

### Requisitos

- Ubuntu sobre WSL 2.
- Docker Desktop con integración WSL.
- Git.
- Python 3.12 con pip y soporte para entornos virtuales.
- Puerto 1516 disponible para el despliegue inicial.
- Acceso a Internet para descargar las dependencias.

Las dependencias Python se encuentran en requirements.txt.

### Configuración inicial

~~~bash
sudo apt update
sudo apt install -y python3-pip python3-venv
cp -n config/.env.example config/.env
chmod 600 config/.env
~~~

Completar las siguientes variables en config/.env.

| Variable | Finalidad |
|---|---|
| ORACLE_PWD | Administración del contenedor |
| PDB_ADMIN_PWD | Administración de IAPDB |
| SOLAR_OWNER_PWD | Propietario del modelo |
| SOLAR_APP_PWD | Cuenta de aplicación |
| SOLAR_OPS_PWD | Cuenta de monitorización |

Utilizar contraseñas independientes, alfanuméricas y robustas
de entre 12 y 30 caracteres, con mayúsculas, minúsculas y números.

El archivo config/.env se mantiene excluido de Git.

### Despliegue integral

~~~bash
bash scripts/desplegar.sh
~~~

El proceso automatiza las siguientes operaciones:

1. Creación o reutilización del contenedor y volumen persistente.
2. Creación y apertura de IAPDB.
3. Verificación de la infraestructura.
4. Preparación del entorno virtual Python.
5. Creación y validación de tablespaces.
6. Configuración de cuentas, roles y cuotas.
7. Creación del modelo relacional cuando no existe.
8. Generación y carga de datos con las tablas vacías.
9. Verificación del volumen y los datos de prueba.
10. Configuración del mantenimiento automático.
11. Configuración de alertas de almacenamiento.
12. Ejecución del informe de salud y verificación integral.

Si existen datos, la carga inicial se omite para evitar
duplicidades. Un modelo incompleto requiere revisión.

### Verificación independiente

~~~bash
bash scripts/verificar.sh
~~~

La verificación comprueba infraestructura, volumen de datos,
almacenamiento, mantenimiento y monitorización sin sobrescribir
las evidencias existentes.

Para verificar únicamente la infraestructura de F1:

~~~bash
bash scripts/verificar.sh --solo-f1
~~~

## Organización de la operación

### Almacenamiento

| Tablespace | Capacidad | Advertencia | Crítico |
|---|---:|---:|---:|
| TS_NEGOCIO | 400 MB | 80 % | 90 % |
| TS_IA | 250 MB | 80 % | 90 % |
| TS_INDICES | 200 MB | 80 % | 90 % |

### Cuentas de servicio

| Cuenta | Responsabilidad |
|---|---|
| SOLAR_OWNER | Propiedad del modelo y mantenimiento |
| SOLAR_APP | Ejecución de la futura API |
| SOLAR_OPS | Monitorización limitada del almacenamiento |

### Mantenimiento automático

El job JOB_SOLAR_ESTADISTICAS revisa diariamente las
estadísticas del esquema a las 03:00, hora de Europe/Madrid,
mientras la instancia y el Scheduler estén disponibles.

### Informe de salud

~~~bash
source config/.env
docker exec -i "$ORACLE_CONTAINER" sqlplus -s / as sysdba < sql/salud.sql
~~~

El informe incluye disponibilidad, almacenamiento, umbrales,
cuentas, sesiones, mantenimiento, integridad y alertas activas.

La previsión de capacidad y las hipótesis de crecimiento
se documentan en el apartado 9 de
[arquitectura](docs/arquitectura.md).

## Evidencias

| Evidencia | Descripción |
|---|---|
| [E01](evidencias/F1/E01.log) | Infraestructura Oracle |
| [E01 limpio](evidencias/F1/E01-despliegue-limpio.log) | Despliegue limpio F1 |
| [E02](evidencias/F2/E02.log) | Modelo, carga y estadísticas |
| [R03](evidencias/F2/generacion.log) | Generación sintética |
| [R04](evidencias/F2/reproducibilidad.log) | Reproducibilidad |
| [E03](evidencias/F3/almacenamiento.log) | Organización de la operación |

Para regenerar la evidencia de F3:

~~~bash
bash scripts/evidencia-f3.sh E002
~~~

Este comando sustituye el registro E03 existente tras superar
las comprobaciones de la fase.

## Estado de validación

- F1 validada sobre infraestructura existente y despliegue limpio.
- F2 validada con 200.000 activos y 15.000 partes de avería.
- F3 validada mediante nueve comprobaciones automáticas.
- Despliegue integrado F1-F3 probado sobre el entorno existente.
- Pendiente de validación integral desde cero en un entorno
  independiente y de restauración final en F9.

## Flujo de trabajo

Cada fase dispone de un Issue y una rama independiente.
Los cambios se integran mediante Pull Request con revisión cruzada.
Las credenciales locales se mantienen fuera del control de versiones.

## Estado

| Fase | Estado |
|---|---|
| F1 - Infraestructura | Completada |
| F2 - Modelo y datos | Completada |
| F3 - Organización de la operación | Implementada y validada localmente |
| F4 - Grafos e inteligencia artificial | Pendiente |
| F5 - Rendimiento | Pendiente |
| F6 - Concurrencia | Pendiente |
| F7 - Seguridad | Pendiente |
| F8 - Recuperación | Pendiente |
| F9 - Cierre y restauración | Pendiente |
