# B2-02 — Cabecera y estados de Asistencia

Fecha: 2026-10-03. Alcance: contrato backend para cabecera y tabla. No modifica el frontend ni declara B2 completo.

## SQL y contratos

Archivo: `25.compensaciones_asistencia_importacion_funciones.sql`.

- Helper privado `f_private_asistencia_estados_visualizacion(timestamptz,timestamptz,timestamptz,timestamptz,integer,varchar,boolean)`.
- RPC aditiva `f_get_tb_asistencia_panel(date,date,bigint,bigint,varchar,varchar,integer,integer)`.

La RPC reutiliza `f_get_tb_asistencia_jornada`: conserva sus parámetros, KPI, filtros, rango obligatorio, paginación y alcance. No reemplaza su firma ni modifica importación, correcciones o el motor monetario.

```text
version_contrato: B2_02
total / pagina / tamano_pagina / total_paginas
resumen: KPI existentes
cabecera
  fecha_desde / fecha_hasta / alcance
  archivo: última carga CONFIRMADA vinculada a jornadas visibles, o null
  estado_archivo / multiples_archivos
  horarios[] / horario_unico / horarios_mixtos
  origen_parametros_horario
  origen_estado_entrada / origen_estado_salida
  ultima_actualizacion_jornadas / sin_jornadas_visibles
items[]
  campos actuales de jornada, incluidas horas programadas/reales y estado_dia
  estado_entrada / estado_salida
  horario: jornada, modalidad, tolerancia, refrigerio, días y requiere_marcacion
```

## Cabecera

- Se calcula sobre **todas las jornadas autorizadas y filtradas**, no solamente la página actual. La última página vacía no borra la cabecera si aún hay jornadas en el conjunto.
- No se selecciona simplemente el último archivo global: debe estar `CONFIRMADA` y vinculado mediante `id_carga` a una jornada del conjunto visible. Una búsqueda/sede/colaborador sin resultados no muestra el archivo de otro conjunto.
- En varias cargas, se devuelve la de confirmación más reciente e indica `multiples_archivos=true`. No se afirma que todas las filas provengan de ese único archivo. Las jornadas manuales sin vínculo no inventan un archivo.
- El archivo incluye ID, nombre, formato, hoja, rango, zona horaria, confirmación, estado y cantidad de jornadas visibles vinculadas. No incluye ruta, hash, usuario importador, errores ni totales globales de filas del archivo.
- `PROPIO` conserva la restricción del recurso de cargas: no recibe el archivo ni información de múltiples cargas. `estado_archivo=RESTRINGIDO_POR_ALCANCE`; puede ver sus jornadas y horarios.
- Con un solo horario presencial, `horario_unico` permite el encabezado compacto. Con varios, `horario_unico=null`, `horarios_mixtos=true` y se muestran `horarios[]`.
- Virtual no exige marcación y no agrega un horario obligatorio a la cabecera.
- Los parámetros de tolerancia, refrigerio, días y horas del catálogo proceden de la **configuración actual de la jornada**, no de un snapshot histórico inexistente. Se indica `CONFIGURACION_JORNADA_ACTUAL`. La UI debe etiquetarlos como horarios configurados y no reconstruir un horario histórico desde ellos.
- Para cada registro histórico, las horas programadas/reales del registro siguen siendo la referencia. La entrada visual usa los minutos de tardanza ya consolidados; no se recalcula aplicando una tolerancia cambiada posteriormente.
- La última actualización de jornadas es distinta de la confirmación del archivo: una corrección puede ser posterior a la carga.

## Estados de visualización

| Condición | Entrada | Salida |
|---|---|---|
| Virtual | NO_APLICA | NO_APLICA |
| Salida real anterior a entrada real | DATOS_INCONSISTENTES | DATOS_INCONSISTENTES |
| JUSTIFICADO / VACACIONES / LICENCIA / DESCANSO / AUSENTE / PENDIENTE | Conserva el estado especial | Conserva el estado especial |
| Marcación faltante | SIN_MARCACION en el lado faltante | SIN_MARCACION en el lado faltante |
| Marcación presente pero horario programado ausente | SIN_HORARIO | SIN_HORARIO |
| Minutos de tardanza consolidados > 0 | TARDE | Según salida |
| Entrada presente sin tardanza consolidada | A_TIEMPO | Según salida |
| Salida antes de la programada | Según entrada | ANTICIPADA |
| Salida a la hora o después | Según entrada | A_TIEMPO |

Los códigos son DTO para traducción visual, no nuevos valores almacenados de `estado_dia`. `ANTICIPADA` no genera por sí misma un descuento nuevo; `A_TIEMPO` de salida tampoco autoriza el pago de extras. Los estados especiales no borran las marcaciones reales del payload. Cruces de medianoche se comparan mediante timestamps completos.

## Seguridad y limitaciones

- Helper no ejecutable por PUBLIC/anon/authenticated; lo consume la RPC autorizada.
- RPC solo para authenticated, con sesión operativa activa y `ASISTENCIA/CONSULTAR`. `GLOBAL`, `SEDE` y `PROPIO` se conservan tanto en la tabla como en la cabecera; un filtro no amplía el alcance.
- No hay `ALTER TABLE`, cambios de firmas existentes, modificación de `tb_usuario`, publicación de matrices, recalculo monetario ni actualización de marcaciones.
- La consulta vieja de cargas es independiente: su listado general no incorpora el filtrado contextual nuevo de esta cabecera. El futuro consumidor debe usar el panel para el encabezado; la revisión de privacidad/paridad de listados antiguos queda registrada para B6 y no se presenta como corregida por esta nueva RPC.
- No se comprueba en este bloque el recorrido HTTP desde frontend ni rendimiento con volumen productivo.

## Aplicación y reversión

[aplicar-b2-02.cjs](scripts/aplicar-b2-02.cjs) exige desarrollo, respalda las dos definiciones y compila solo estas funciones/ACL. Una definición existente con cuerpo distinto detiene la aplicación. Todo se ejecuta en transacción; una prueba fallida provoca ROLLBACK.

```powershell
node refactorizacion_compensaciones/scripts/aplicar-b2-02.cjs <ruta_pg>
node refactorizacion_compensaciones/scripts/aplicar-b2-02.cjs <ruta_pg> --apply-development
node refactorizacion_compensaciones/scripts/validar-base.cjs <ruta_pg>
```

[pruebas-b2-02.cjs](scripts/pruebas-b2-02.cjs) reutiliza regresión B02 y verifica estados puros, medianoche, filtros, vacíos/paginación, cargas múltiples/confirmadas, virtuales y aislamiento por sede/propio. Fixtures y permisos temporales se revierten; no se modifican usuarios ni se guardan sus credenciales/identidades reales. Las secuencias pueden avanzar con los triggers aunque las filas se reviertan.

Para producción:

1. Solicitar autorización explícita y respaldar definiciones/ACL del **destino**. Confirmar dependencias de los SQL 17–25.
2. Crear el helper, revocar acceso API; crear la RPC, revocar PUBLIC/anon y conceder authenticated. No reejecutar todo el archivo 25 ni sus otros flujos.
3. Probar en ensayo filtros cruzados, horario mixto y cargas globales con usuarios de sede y propios. No cargar fixtures en producción.
4. Conectar el adaptador frontend conservando filtros y etiquetado de parámetros actuales. Mantener la consulta anterior para otros consumidores hasta verificar la transición.
5. Guardar resultados/hashes. Para revertir, restaurar el respaldo del destino o retirar las dos funciones nuevas sin consumidores, RPC antes de helper. No usar `CASCADE` ni un respaldo de desarrollo para restaurar producción.

La consulta generadora de DROP al final del SQL es diagnóstica: no ejecuta DROP en el despliegue normal.

## Pendientes

- Adaptador y visualización frontend de cabecera/estados.
- Historial agregado y revisión del resolver por lote ya existente; no asumir que falta una RPC de lote sin revisarla.
- Resumen operativo de B2, acciones laborales y validación de conjunto.
- B6: revisión de listados de cargas antiguos y rendimiento.

## Estado y evidencia

**Aplicado y confirmado exclusivamente en desarrollo.** No se cambió la UI ni se migró a producción.

- [Primer ensayo revertido](ejecuciones/B2-02-2026-10-03T15-06-21-236Z/resultado.json): la prueba comparaba objetos JSON por orden de claves; se corrigió el comparador, sin cambiar el helper. ROLLBACK completo.
- [Ensayo válido](ejecuciones/B2-02-2026-10-03T15-06-38-881Z/resultado.json): 75 comprobaciones, ROLLBACK.
- [Aplicación](ejecuciones/B2-02-2026-10-03T15-09-40-184Z/resultado.json): **75 comprobaciones aprobadas**, COMMIT. [Respaldo previo](ejecuciones/B2-02-2026-10-03T15-09-40-184Z/baseline.json) y [reversión de las dos funciones nuevas](ejecuciones/B2-02-2026-10-03T15-09-40-184Z/rollback.sql), previa comprobación de consumidores.
- [Diagnóstico posterior](ejecuciones/B0-2026-10-03T15-10-58-925Z/resultado.json): **47 consultas, cero errores y cero advertencias**; 143 funciones inventariadas.
- Lectura independiente posterior: cero colaboradores, asignaciones, cargas, jornadas, periodos, liquidaciones y cierres. No quedaron fixtures.

No se modificaron marcaciones reales, cuentas de usuario ni cálculos monetarios. Sin `npm run build`. Quedan pendientes el consumidor frontend, historial/lote y Resumen; B2 no se declara cerrado.
