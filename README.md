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

Procedimiento previsto para la fase F1.

1. Clonar el repositorio.
2. Copiar config/.env.example como config/.env.
3. Configurar las credenciales locales.
4. Ejecutar bash scripts/desplegar.sh.
5. Ejecutar bash scripts/verificar.sh.

## Flujo de trabajo

Cada fase dispone de un Issue y una rama independiente.
Los cambios se integran mediante Pull Request con revisión cruzada.
Las credenciales locales se mantienen fuera del control de versiones.

## Estado

H1 - Análisis y diseño en desarrollo.
