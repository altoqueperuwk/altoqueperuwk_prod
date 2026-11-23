# Informe Carril D (backend) · Marketing · 19/11/2026

Estado: D1, D2 y D4 hechos; D3 NO hecho (espera confirmación D-3). SQL 144 y 145 instalados en desarrollo. Nada commiteado. Usuario de prueba: `marketing` (id 91, rol 6, colaborador 51, `hidasor258@macsnipe.com`).

## 1. D1 · Resultado de las pruebas como usuario 91 (antes del arreglo)

| Prueba | Antes | Después |
| --- | --- | --- |
| (a) `rutas_permitidas` incluye `/compensaciones/incidencias` y `/compensaciones/otros-bonos/bono_puntualidad` | NO (la lista blanca de SQL 92 las excluía aunque el usuario tiene los menús) | Sí (SQL 144) |
| (b) `f_get_tb_compensacion_incidencia`, `_personal`, `_catalogo` | Error `Marketing: capturas propias con revision independiente` | Responden en lectura propia (SQL 145) |
| (c) `f_get_compensacion_mis_bonos_descuentos_detalle` `SEGUIMIENTO` con `MKT_UNIFORME` y `MKT_INDISCIPLINA` | Ya respondían (`items: []`, `total: 0`, con nombre del concepto) | Sin cambio. Un código distinto da `Concepto invalido` |
| `f_get_compensacion_marketing` (VIDEO_VIRAL, RECUPERACION_CLIENTE, ALERTA_TEMPRANA) | OK (`puede_registrar: true`, Alerta lista 2 responsables ATC) | Sin cambio |

## 2. SQL 144 y 145 (solo lectura)

- `144.compensaciones_marketing_rutas_incidencias_puntualidad.sql`: redefine `f_private_compensacion_marketing_ruta_permitida` (misma firma) añadiendo las dos rutas. No asigna menús. Siguen fuera Liquidaciones, Colaboradores, Configuración, `/sistema`, `/reportes`.
- `145.compensaciones_incidencias_lectura_marketing.sql`: extiende `f_private_compensacion_incidencias_contexto_lectura()` (creada en SQL 143) con una rama para el rol 6: exige `f_private_compensacion_marketing_perfil` (asignación DISENO_MARKETING vigente) y el menú `/compensaciones/incidencias`; devuelve alcance PROPIO con `solo_responsable=true` y todas las capacidades de escritura en false. La rama de Pagos (rol 2) es idéntica a SQL 143 y los demás perfiles siguen delegando en `f_private_compensacion_contexto`. Las tres RPC de lectura no se tocaron (ya llamaban a esa función).
- Huella md5 de escritura/contexto (119 funciones `f_post_*compensacion*`, `f_put_*compensacion*` y `f_private_compensacion_contexto`) antes y después: `ff1aa4da65e84d03a791b262be964ad9`, idéntica.
- RPC tocadas: `f_private_compensacion_marketing_ruta_permitida` (la usa `f_get_tb_navegacion_x_usuario`) y `f_private_compensacion_incidencias_contexto_lectura`.

Verificador: `refactorizacion_compensaciones/scripts/verificar-marketing-incidencias-lectura.cjs --pg-module=tmp/financial-db-runtime/node_modules/pg [--apply] [--conjunto]` (ROLLBACK por defecto; ya instalado con `--apply`; volver a ejecutarlo da `ROLLBACK correcto`). Comprueba: rutas, Incidencias propias (ve las suyas, no las ajenas, Admin conserva alcance global, Pagos sin menú sigue rechazado), personal UNIFORME/INDISCIPLINA, catálogo, seguimiento MKT_*, Marketing no puede resolver incidencias, `anon` sin EXECUTE, huella de escrituras igual y conteos de `tb_compensacion_evento`/`tb_operacion_proceso` iguales.

## 3. D2 · Quién valida hoy (SQL 91–93, 110, 113) · SOLO INFORMADO, sin cambios (D-1)

Hallazgo: el validador real DIFIERE del Jefe de Tienda en las dos pantallas.

- Alerta Temprana: `f_private_compensacion_marketing_revisor` (SQL 93) acepta a Administración y a Jefatura (rol 3, cargo `JEFE%`) de la sede del asesor responsable, que no sea el registrador. `f_post_compensacion_marketing_revision` y `f_post_tb_compensacion_evento_resolver` pasan por ese revisor. **Pero hoy el Jefe de Tienda no puede entrar**: probado con jefe_lince (usuario 15, que tiene los menús asignados), `f_get_compensacion_marketing` y el contexto `BONO:ALERTA_TEMPRANA` devuelven `La opcion no corresponde a las responsabilidades de Jefatura`. Causa: la lista blanca `f_private_compensacion_jefatura_ruta_permitida` instalada (SQL 113) no incluye `/compensaciones/otros-bonos/alerta_temprana` (SQL 93 sí la incluía; 113 la sustituyó), por lo que la revisión y la bandeja del Jefe de Tienda quedan bloqueadas. Hoy solo Administración (super admin) revisa de hecho. Para cumplir la decisión cerrada hay que añadir esa ruta (y, si se quiere, Recuperación/Video) a la lista de Jefatura: pendiente de decisión del usuario.
- Recuperación (y Video Viral): el revisor solo acepta Administración; la rama de Jefatura es exclusiva de `ALERTA_TEMPRANA` (`Revision exclusiva de Administracion o Jefatura de la sede`). Para que valide el Jefe de Tienda haría falta cambiar `f_private_compensacion_marketing_revisor` y la lista de Jefatura (cambio de escritura/validación: no hecho).
- Recuperación: `f_private_compensacion_marketing_validar` sí verifica los 60 días (historial previo y pago posterior a más de 60 días sin operar, operación final pagada, mismo mes, campaña registrada antes del retorno).
- Vínculo bono-penalidad en Alerta Temprana: al aprobar, `f_private_compensacion_marketing_confirmar` guarda en `datos.revision_marketing` el `id_penalidad_tipo`, `id_concepto_descuento`, `codigo_penalidad` (ATC_ERROR_DATOS o ATC_ABANDONO_CHAT según el motivo) y `importe_descuento`; la penalidad del asesor sale como descuento `MARKETING_ALERTA_DESCUENTO:<id evento>` en la liquidación (`f_private_compensacion_marketing_descuentos`), salvo que ya exista otra penalidad aprobada de esa conversación/día (`..._alerta_cubierta`). **El payload de lectura `f_get_compensacion_marketing` NO expone ese vínculo**: devuelve solo `captura`, `responsable`, `importe`, `estado_calculo`, `aviso_fecha`, `resultado`. Para Carril B3-B5: o se amplía el payload con `revision_marketing` (cambio de lectura que puedo hacer en un SQL 146 si el orquestador lo pide) o la UI lo omite. Importe: el bono lo fija la regla (S/ 0.50) en `importe_aprobado`; ese mismo importe es el descuento.

## 4. D4 · Menús del usuario de Marketing (usuario 91)

No falta ninguno: `tb_permiso_usuario` ya tiene activos `resumen`, `incidencias`, `bono_puntualidad`, `video_viral`, `recuperacion_cliente`, `alerta_temprana`, `referidos`, `tiktok_live`, `propuesta_innovacion`, `asistencia`, `mis-bonos-descuentos` y además otros de Compensaciones (atenciones, calificaciones, cierres, colaboradores, configuración, liquidaciones, reportes, etc.). Esos extras los oculta el servidor (`rutas_permitidas` ya filtra: Marketing recibe solo las rutas de la lista blanca). No asigné nada.

## 5. D3 · No ejecutado

Sin datos persistentes. El verificador crea en un SAVEPOINT descartable (siempre revertido) un conjunto representativo: 1 campaña, 3 videos (pendiente, aprobado, rechazado), 1 Recuperación pendiente, 2 alertas (pendiente y aprobada con `revision_marketing` ligada a ATC_ERROR_DATOS) y 3 incidencias (Uniforme aprobada propia, Indisciplina pendiente propia, una ajena). `--conjunto` imprime los ids creados y descartados. Solo escribe `tb_compensacion_marketing_campana` y `tb_compensacion_evento` dentro del savepoint; no toca `tb_operacion_proceso`. Con ese conjunto: Video Viral muestra 3 (kpis 1/1/1), Recuperación 1, Alerta 2 (sin `puede_revisar` para el propio Marketing), Incidencias las 2 propias y no la ajena, y Administración ve las 3.

Nota para la QA: en desarrollo no hay incidencias reales de ningún tipo; hasta que se confirme D-3 las pantallas de Marketing mostrarán listas vacías. La función `f_get_tb_compensacion_incidencia_catalogo` devuelve el catálogo general (lectura), no solo MKT_*.

## 6. Otros hallazgos

- No volver a ejecutar `verificar-incidencias-lectura-pagos.cjs --apply` (SQL 143): reinstalaría la versión 143 de `f_private_compensacion_incidencias_contexto_lectura` y quitaría la rama de Marketing. Solo con ROLLBACK es inocuo.
- La lista de Jefatura de SQL 113 tampoco incluye `/compensaciones/incidencias`, `bono_puntualidad` ni `liderazgo_subordinado`, aunque SQL 93 sí las listaba. Fuera del alcance de Marketing; avisar si afecta al Jefe de Tienda.

## 7. SQL 146 · vínculo bono-penalidad de Alerta Temprana (pedido del orquestador) · instalado en desarrollo

`146.compensaciones_marketing_alerta_vinculo_lectura.sql` redefine `f_get_compensacion_marketing(text,date,text,text,integer,integer)` (misma firma, mismos filtros y permisos: anon sin EXECUTE, authenticated con EXECUTE). Cada item añade `id_colaborador_responsable` y `vinculo_penalidad` (solo ALERTA_TEMPRANA; null en Video Viral y Recuperación):

```
vinculo_penalidad: { importe_bono, id_colaborador_responsable, asesor_responsable,
  id_penalidad_tipo, codigo_penalidad, nombre_penalidad, importe_descuento,   // null hasta que se aprueba
  penalidad_propia_previa }   // true si otra penalidad aprobada del mismo asesor/conversación/día ya cubre el descuento (no se duplica); null si no está aprobada
```

Verificado en el SAVEPOINT: alerta aprobada con código ATC_ERROR_DATOS, bono 0.5 y asesor 15; alerta pendiente con código null; Video Viral sin vínculo. Huella md5 de escritura idéntica (`ff1aa4da65e84d03a791b262be964ad9`, 119 funciones). Nota: `importe_descuento` y `id_penalidad_tipo` provienen de `datos.revision_marketing`, que se escribe al aprobar.

## 8. Verificador SQL 143 a prueba de reinstalación

`verificar-incidencias-lectura-pagos.cjs` ahora aplica el SQL 145 a continuación del 143 en la misma transacción si el archivo existe, de modo que `--apply` deja ambas ramas (Pagos y Marketing) y no pisa la de Marketing. Comprobado con ROLLBACK (pasa). Sustituye la advertencia del §6.

## 9. D3 · Datos de prueba persistentes (script listo; `--apply` pendiente de ejecutar)

Script: `refactorizacion_compensaciones/scripts/marketing-datos-prueba.cjs --pg-module=tmp/financial-db-runtime/node_modules/pg` con `--simular` (ROLLBACK), `--apply` o `--limpiar`. Marca: título/nombre que empieza por `PRUEBA-MARKETING`. `--limpiar` borra solo eso y sus filas dependientes (por clave foránea de `tb_compensacion_evento`) y la campaña marcada. Usa las funciones reales: captura como usuario 91, revisión como Administración (usuario 1), incidencia registrada por Administración, descargo del usuario 91 y resolución por el usuario 20. No escribe en `tb_operacion_proceso` (Recuperación solo lee las operaciones 832 y 772).

Estado: `--simular` pasa y se descarta (último ids de la simulación no persisten). El `--apply` persistente fue bloqueado por el clasificador de permisos del entorno y NO se ha ejecutado: no hay datos persistentes todavía. Hay que correrlo con permiso explícito del usuario.

Conjunto (noviembre 2026, usuario 91, colaborador 51): 1 campaña; 3 videos (pendiente, aprobado con S/ 50, rechazado con respuesta); Recuperación pendiente y otra "aprobada"; Alerta Temprana pendiente (asesor 15) y otra aprobada; 1 incidencia MKT_UNIFORME aprobada.

Verificado en la simulación con las RPC como usuario 91:
- `f_get_compensacion_marketing`: Video Viral kpis 1/1/1, aprobado con importe 50 y rechazado con `resultado`; Recuperación 2 filas; Alerta 2 filas. La alerta aprobada trae `vinculo_penalidad` = `{importe_bono 0.5, codigo_penalidad ATC_ERROR_DATOS, nombre "Error de datos", id_penalidad_tipo 8, importe_descuento 0.5, asesor_responsable "IVONNE MARÍA RUIZ ANGELES", penalidad_propia_previa false, id_colaborador_responsable 15}`.
- Incidencias (SQL 145): devuelve la incidencia de Uniforme aprobada.
- `f_get_compensacion_mis_dashboard`: kpis neto 50.5 (bonos 50, comisiones 0.5, pendientes 4) y filas, todas con `origen: EVENTO`: `EVENTO:<alerta aprobada>` COMISION_ALERTA_TEMPRANA 0.5 PROVISIONAL; `EVENTO:<video aprobado>` BONO_VIDEO_VIRAL 50; pendientes de video, recuperación y alerta; `FACTURACION_REVISION:<recuperación aprobada>` EN_REVISION; `INCIDENCIA_DESCUENTO:<incidencia>` MKT_UNIFORME PROVISIONAL (importe 0, la penalidad MKT_UNIFORME no tiene monto en el catálogo).

Limitación: la Recuperación "aprobada" no puede aprobarse por el flujo real (ningún cliente de desarrollo tiene más de 60 días sin operar y la campaña de prueba se registra después del pago: "La campana debe estar registrada antes del retorno"). El script la deja en APROBADO por UPDATE directo con su paso de revisión marcado `prueba`; el servidor la muestra como `EN_REVISION` en el Dashboard y `estado_calculo EN_REVISION` en la pantalla, sin importe.

Efectos de triggers/funciones (conteos, simulación): `tb_compensacion_evento` +8, `tb_compensacion_evento_his` +24, `tb_compensacion_evento_referencia` +4, `tb_compensacion_evento_revision` +16 (incluye avisos de Jefatura de la alerta), `tb_compensacion_marketing_campana` +1, `tb_compensacion_seguimiento_invalidacion` +56 (cola de invalidación, sin importes). Sin cambios en operaciones, cajas ni liquidaciones. La limpieza vuelve a encolar invalidaciones.
