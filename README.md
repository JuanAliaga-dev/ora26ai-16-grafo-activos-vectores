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

Requisitos: Ubuntu sobre WSL 2, Docker, Git y Python 3.

1. Clonar el repositorio y acceder a su directorio.
2. Ejecutar `cp config/.env.example config/.env`.
3. Ejecutar `chmod 600 config/.env`.
4. Configurar ORACLE_PWD y PDB_ADMIN_PWD en config/.env.
5. Utilizar contraseñas alfanuméricas robustas de 12 a 30 caracteres.
6. Ejecutar `bash scripts/desplegar.sh`.
7. Ejecutar `bash scripts/verificar.sh`.
8. Generar E01 mediante `bash scripts/evidencia-f1.sh E002` o E028.

El despliegue crea el contenedor, el volumen persistente y la PDB
IAPDB. Si estos recursos ya existen, se reutilizan.

## Evidencias

- [E01 - Infraestructura Oracle](evidencias/F1/E01.log)
- [E01 - Despliegue limpio](evidencias/F1/E01-despliegue-limpio.log)

La infraestructura se ha validado en dos escenarios:

- Entorno original tras reiniciar el contenedor y comprobar SAVE STATE.
- Despliegue desde cero en un contenedor y volumen independientes.

Ambos escenarios han superado las cinco comprobaciones automáticas.


## Flujo de trabajo

Cada fase dispone de un Issue y una rama independiente.
Los cambios se integran mediante Pull Request con revisión cruzada.
Las credenciales locales se mantienen fuera del control de versiones.

## Estado

F1 - Infraestructura Oracle implementada y en validación.
