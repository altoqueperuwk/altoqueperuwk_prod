# 06 · Fases, pruebas y riesgos

## Orden de ejecución

El orden evita borrar algo de lo que depende lo que se queda. Cada fase termina con una verificación y el aviso al usuario antes de pasar a la siguiente.

| Fase | Qué se hace | Termina cuando |
| --- | --- | --- |
| **0 · Preparación** | Acceso a la base de desarrollo; mapa real de dependencias con `pg_depend` de cada objeto retirado; conteo de filas por tabla; preflight de solo lectura en producción | Existe la lista exacta de funciones, vistas y tablas a retirar, y se sabe si el motor de bonos depende de la liquidación |
| **1 · Motor y pantalla nueva** | Si hace falta, separar el motor de bonos de la liquidación; crear las tablas y funciones de Bonos del mes; crear la pantalla | Bonos del mes funciona en desarrollo y su total coincide con Dashboard |
| **2 · Baja en la base de desarrollo** | Script 152: menús, funciones, tablas, columnas y catálogo retirados; ROLLBACK, instalación y verificación de ACL | Las pruebas de lo que se queda pasan sin los objetos retirados |
| **3 · Retiro del frontend** | Quitar rutas y menú; `git rm` de carpetas; ajustar archivos; actualizar políticas de ruta | `npm run build` limpio y cada perfil ve solo sus opciones |
| **4 · Respaldo y baseline** | Mover los `.sql` al respaldo con `git mv`; `MANIFEST.md`; generar el baseline; aplicarlo en una base vacía y comparar con desarrollo | Diferencia cero entre baseline y desarrollo |
| **5 · Documentación** | Actualizar `AGENTS.md`, índice SQL, README del dossier y documentación funcional al nuevo alcance; archivar lo que describe lo retirado | Un chat nuevo puede retomar el proyecto desde el README sin leer lo retirado |
| **6 · Verificación integral** | Pruebas SQL y de frontend, build, recorrido por perfil, revisión de seguridad de las funciones nuevas | Lista de verificación de abajo completa |
| **7 · Despliegue a producción** | Documento 04, sección 7, solo con autorización explícita | Aceptación de los perfiles en producción |

Las fases 2 y 3 se pueden hacer en paralelo solo si no tocan los mismos archivos. Las fases 1 → 2 → 4 son estrictamente secuenciales.

## Qué requiere del usuario

| Fase | Se necesita |
| --- | --- |
| 0 | Pegar de nuevo las credenciales de desarrollo en el chat (no se guardan en archivos) |
| 0 | Quién puede hacer el preflight de solo lectura en producción |
| 1 | Respuestas a las preguntas abiertas 1–3 del documento 01 |
| 4 | Decidir si C y D también se mueven al respaldo (documento 04, sección 6) |
| 7 | Autorización explícita |

## Lista de verificación final

- [ ] `npm run build` sin errores.
- [ ] Pruebas de Compensaciones en verde (las eliminadas ya no existen; las demás pasan).
- [ ] Búsqueda de `asistencia`, `liquidacion`, `cierre`, `sueldo`, `puntualidad`, `tardanza`, `liderazgo` en `src/` y en los `.sql` del baseline: solo menciones justificadas.
- [ ] Baseline aplicado en una base vacía; comparación con desarrollo en cero.
- [ ] Cada una de las 26 opciones abre para los perfiles que la hoja *Opciones entregadas* marca y se niega a los demás.
- [ ] Un perfil sin permiso recibe rechazo desde el servidor, no solo desde el menú.
- [ ] Los 39 conceptos distintos coinciden en monto con el ESQUEMA 12 (hoja *Conceptos del esquema*).
- [ ] Bonos del mes: descuento por bloque, total, anulación, confirmación y exportación probados.
- [ ] `MANIFEST.md` del respaldo con hash de cada archivo movido.
- [ ] Nada modificado bajo `/operaciones/*`.
- [ ] Ninguna credencial en archivos, informes ni prompts.

## Riesgos

| N° | Riesgo | Probabilidad | Mitigación |
| --- | --- | --- | --- |
| 1 | El motor de bonos depende de tablas de liquidación; borrarlas rompe Dashboard y Mis Bonos | Alta | Fase 0 lo confirma; Fase 1 lo separa antes de borrar |
| 2 | Funciones grandes (30, 87, 90, 93, 95, 97, 99, 100, 118, 123) mezclan lo que sale con lo que se queda | Alta | Se reescriben desde la base limpia, no a mano sobre los archivos |
| 3 | Se borran funciones que usa lo que se queda (sin `CASCADE` a ciegas) | Media | Lista de `pg_depend` y prueba con ROLLBACK antes de instalar |
| 4 | Sin rama de respaldo, el trabajo sin commit del frontend no se recupera tras borrar | Alta | El usuario aceptó eliminar directamente; el respaldo de SQL sí se conserva. Se recomienda al menos un commit del estado actual antes de la Fase 3 |
| 5 | Tolerancia Cero y Error en cuadro dependen de reglas aún por fijar (preguntas 1–2) | Media | Respuestas antes de la Fase 1 |
| 6 | Producción ya tiene Compensaciones parcialmente | Baja | Preflight de solo lectura en Fase 0 |
| 7 | Conceptos que pedían puntualidad (Colaborador del mes, Uniforme, Indisciplina) pierden su validación automática | Media | La confirma el administrador en Bonos del mes; queda registrada con nota |
| 8 | Permisos y menús de las rutas retiradas quedan asignados a usuarios | Media | La baja desactiva las filas de menú y permisos, y se verifica por perfil |
| 9 | El baseline difiere de desarrollo sin que se note | Media | Comparación automática en base vacía antes de cerrar la Fase 4 |

## Convenciones del proyecto que se respetan

- Imports de React Aria con prefijo `Aria*`; archivos en kebab-case.
- Cambios SQL: tabla/evolución → funciones → consulta informativa de `DROP FUNCTION` solo de las funciones afectadas.
- Instalación solo en desarrollo, tras ROLLBACK y con la guarda de entorno. Producción solo con autorización explícita.
- Resumen de cambios en `.sql` con el formato exacto de `AGENTS.md`.
- Nada de commit ni push sin que el usuario lo pida.
