# ADR-006 · Continuidad y recuperación del servicio

Estado: Propuesta
Tema: T9
Responsable previsto: E002
Fase: F8

## 1. Contexto

SolarSur establece los siguientes objetivos de continuidad.

- RPO máximo de 24 horas.
- RTO máximo de 4 horas.

El escenario principal de fallo será una modificación incorrecta
del inventario que reasigne strings a un inversor equivocado.

La recuperación deberá conservar la funcionalidad del grafo y
de la búsqueda vectorial.

## 2. Alternativas

### Opción A. Exportaciones lógicas mediante Data Pump

Permiten transportar objetos y datos entre instalaciones y
facilitan la distribución del proyecto.

Una exportación diaria limita la recuperación al estado
disponible en la última exportación válida.

### Opción B. RMAN con ARCHIVELOG

Permite realizar copias físicas, validar backups y recuperar
la base de datos utilizando registros archivados.

Requiere mayor planificación y almacenamiento adicional.

### Opción C. Recuperación lógica selectiva

Utilizar Flashback Table o versionado para revertir errores
localizados en el inventario cuando sea técnicamente viable.

Esta opción necesita una estrategia adicional ante una pérdida
completa del almacenamiento.

## 3. Decisión propuesta

Seleccionar RMAN con ARCHIVELOG como mecanismo principal de
continuidad.

Se propone inicialmente:

- Backup completo diario.
- Copia de registros archivados cada seis horas.
- Conservación de una ventana de recuperación de siete días.
- Validación periódica de las copias.
- Almacenamiento separado del volumen de datos principal.

La política dependerá de la disponibilidad del equipo local
y deberá validarse mediante pruebas reales.

Se evaluará Flashback Table o versionado para corregir
modificaciones erróneas del inventario.

Data Pump se utilizará adicionalmente para la distribución
y restauración lógica del proyecto en F9.

## 4. Consecuencias

La estrategia permite abordar tanto errores humanos como
fallos que requieran una recuperación del conjunto completo.

Se incrementa el espacio necesario para backups y registros
archivados.

La disponibilidad de las copias y su validez deberán comprobarse
periódicamente.

## 5. Validación

1. Realizar una copia completa.
2. Validar la copia mediante RMAN.
3. Registrar el estado inicial del inventario.
4. Guardar resultados de consultas de impacto y similitud.
5. Simular una modificación incorrecta.
6. Ejecutar el procedimiento de recuperación.
7. Medir el tiempo transcurrido.
8. Comparar los resultados anteriores y posteriores.
9. Verificar los objetos e índices utilizados por la IA.
10. Comprobar la restauración del volumen completo.

El objetivo será demostrar un RTO máximo de cuatro horas y
un RPO máximo de veinticuatro horas.

El procedimiento se documentará en docs/runbook-recuperacion.md.

Evidencias previstas:

- evidencias/F8/rpo.log
- evidencias/F8/rto.log
- evidencias/F8/restauracion.log
