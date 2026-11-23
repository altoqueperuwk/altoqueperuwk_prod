# Cierre parcial F1/F2 — Datos ficticios y permisos de desarrollo

Fecha: 2026-10-03. Datos persistidos **solo en desarrollo** para la siguiente inspección DOM. No es aceptación del recorrido HTTP, del diseño completo ni del proceso de pagos.

## Lote disponible

Periodo visual: octubre de 2026 (`2026-10-01` a `2026-10-31`); marcaciones del 1 y 2 de octubre.

| Entidad | Cantidad |
|---|---:|
| Colaboradores y asignaciones | 5 de cada una |
| Cuentas bancarias ficticias | 5 |
| Plan / versión ficticios | 1 de cada uno |
| Reglas de referencia ficticias | 13 |
| Cargas sintéticas | 2 |
| Jornadas | 10 |

Las fichas se identifican por `[FICTICIO DOM]`: General Puntual, Operador Tarde, Part Time Mañana, Part Time Tarde y Virtual sin Marcación. Representan dos sedes existentes, horario general 09:00–18:00, parciales 08:00–12:00 y 14:00–18:00, y perfil virtual. Se incluyen entrada dentro de tolerancia, tardanza, salida anticipada, extras, falta de entrada/salida y NO_APLICA para virtual.

Los importes son referencias sintéticas para probar tarjetas, no una certificación de la política de remuneraciones. El plan `DOM_BETA_FICTICIO` tiene una versión **PUBLICADA exclusivamente dentro de ese plan de prueba**, porque la ficha solo muestra montos de configuraciones publicadas. No se publicó ni modificó la matriz preexistente. No se crearon periodos monetarios, liquidaciones, pagos o cierres.

Las cargas se identifican por `DOM_BETA_FICTICIO_sede_*.xlsx`. Son metadatos sintéticos confirmados para probar la cabecera; **no son archivos Excel subidos ni una prueba de importación**. Las jornadas tienen fuente MANUAL y observación de síntesis directa. No existe un archivo descargable detrás de la ruta `synthetic-fixture://not-an-upload`.

## Identidad y alcance

Cada ficha referencia por FK a uno de cinco usuarios de desarrollo activos, no administradores y previamente sin colaborador. No se creó ni modificó `tb_usuario`, sus roles, sus contraseñas o sus cuentas Auth. Los nombres/documentos/emails/cuentas de la ficha son ficticios; el nombre y username de sistema que devuelve la RPC siguen correspondiendo a la identidad de desarrollo referenciada.

No se concedieron accesos nuevos persistentes. Para verificar permisos se modificó temporalmente `tb_compensacion_acceso` dentro de un savepoint, que se revirtió junto con sus historiales. Si se desea ensayar perfiles en el navegador, deben utilizarse cuentas con accesos vigentes apropiados o autorizar una configuración de prueba dedicada; este lote no promete que todos los usuarios referenciados puedan entrar al menú.

## Validación realizada

62 comprobaciones aprobadas sobre PostgreSQL, invocando RPC con `SET LOCAL ROLE authenticated` y claims de usuarios activos de desarrollo:

- Administrador: cinco fichas y diez jornadas; referencias disponibles y cuentas enmascaradas.
- Usuario no administrador con GLOBAL: conjunto completo, pero permiso financiero PROPIO limita montos a su ficha.
- SEDE: solo dos fichas/cuatro jornadas de su sede; filtros ajenos no amplían el alcance y el archivo pertenece al conjunto visible.
- Permiso financiero de otra sede: no exporta sueldo ni reglas de las fichas consultadas.
- PROPIO: una ficha y dos jornadas; no crea/edita la ficha; archivo restringido y sin información sobre múltiples cargas. Pedir asistencia ajena se rechaza explícitamente.
- Consulta sin edición: la mutación se rechaza. Intentos de edición ajena o propia no autorizada no alteran registros.
- Sin capacidad de consulta/sin sesión: rechazo. `anon` no ejecuta las RPC; helpers privados no ejecutables por authenticated.
- Hashes de usuarios, accesos y datos anteriores al lote permanecen iguales. Los fixtures también permanecen iguales después de las pruebas negativas.
- Ensayo de limpieza exacta: elimina únicamente IDs del manifiesto dentro de savepoint y revierte; las 10 jornadas y las cinco fichas siguen guardadas.

Adicionalmente, `validar-base.cjs` ejecutó **47 consultas de solo lectura**, con **0 errores y 0 advertencias** e inventario de 143 funciones.

La comparación de `.env` y de la conexión PostgreSQL coincide en el proyecto Supabase. Esto no certifica los valores que haya cargado un servidor Vite iniciado anteriormente: aún debe comprobarse en el navegador. No se generaron tokens de acceso, no se iniciaron sesiones HTTP y no se ejecutó `npm run build`.

## Evidencias

- [Creación confirmada y manifiesto](ejecuciones/DOM-FIXTURES-2026-10-03T16-30-25-839Z/resultado.json): 54 comprobaciones previas al COMMIT.
- [Validación posterior y ensayo de limpieza](ejecuciones/DOM-FIXTURES-2026-10-03T16-32-21-361Z/resultado.json): 62 comprobaciones, ROLLBACK de cambios temporales.
- [Diagnóstico general](ejecuciones/B0-2026-10-03T16-32-32-651Z/resultado.json).

Los primeros intentos de creación se revirtieron completamente al ajustar expectativas del harness: asistencia ajena en PROPIO se rechaza y claims sin sesión deben omitir `sub`, no contener una cadena vacía. No se corrigió ni debilitó el backend para aprobar esas pruebas. Las secuencias de historial pueden consumir valores aunque las filas se reviertan; no se reinician.

## Repetición y retiro seguro

[fixtures-desarrollo.cjs](scripts/fixtures-desarrollo.cjs) exige `DATABASE_ENVIRONMENT=development` y usa exclusivamente la conexión autorizada de `.env.example`. No modifica funciones ni esquemas SQL. Reserva IDs negativos entre -96999 y -96000 en ocho tablas y rechaza colisiones; no utiliza UPSERT para sustituir fixtures existentes.

```powershell
# Sustituir <ruta_pg> por la instalación local del módulo pg.
node refactorizacion_compensaciones/scripts/fixtures-desarrollo.cjs <ruta_pg> --inspect
node refactorizacion_compensaciones/scripts/fixtures-desarrollo.cjs <ruta_pg> --validate-permissions refactorizacion_compensaciones/ejecuciones/DOM-FIXTURES-2026-10-03T16-30-25-839Z/resultado.json
```

**No repetir `--seed-development`** sobre el lote creado: se detendrá por colisión. Después de las pruebas, y solo cuando se decida retirarlo:

```powershell
node refactorizacion_compensaciones/scripts/fixtures-desarrollo.cjs <ruta_pg> --cleanup-development refactorizacion_compensaciones/ejecuciones/DOM-FIXTURES-2026-10-03T16-30-25-839Z/resultado.json
```

La limpieza valida destino, estado del manifiesto, lista de tablas, IDs y hashes; solo borra esos IDs, en orden de dependencias, sin CASCADE. Si una prueba editó/eliminó un fixture o generó dependencias, se detiene y revierte: revisar el caso antes de autorizar otro retiro. Conserva historiales sintéticos como trazabilidad; no borra usuarios, catálogos, permisos ni datos ajenos.

No se ha ejecutado un retiro definitivo. La matriz real permanece intacta y los datos ficticios no deben migrarse a producción. La siguiente tarea es la inspección DOM de Colaboradores y Asistencia con el administrador de desarrollo, revisando también vacío/restricción, scroll horizontal y formularios sin guardar cambios inadvertidamente.
