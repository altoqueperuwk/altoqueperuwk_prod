# Plan de trabajo · Pendientes de Facturación, Pagos y Marketing

> **Estado (19/11/2026): ejecutado.** Ver la sección "Ola 4" en `orquestacion-{pagos,marketing,facturacion}/informes/cierre.md`. Próximo SQL libre: **152**.

Fecha: 19/11/2026. Para un agente de mayor capacidad (Opus). Entorno: solo desarrollo. Sin commit ni push salvo pedido. Responder en español, conciso.

## Reglas permanentes

- SQL en desarrollo: validar con ROLLBACK y luego aplicar sin pedir permiso (patrón `scripts/verificar-*.cjs --apply`). Próximo número SQL libre: **149**. Usado hasta ahora: 140–148.
- Nada bajo `/operaciones/*`. No cambiar tarifas, cálculos ni facultades de otros perfiles; toda página compartida se prueba también con Administrador, ATC, Jefe, Facturación, Pagos y Marketing.
- Credenciales de desarrollo: están en el chat de la sesión; nunca escribirlas en archivos, informes ni prompts de subagentes. Se inicia sesión por el DOM del navegador integrado (`http://localhost:5173`, cerrar sesión con `localStorage.clear(); sessionStorage.clear(); location.href='/login'`).
- Verificación: `npx tsc --noEmit -p tsconfig.app.json`; `npx vitest run src/features/compensaciones src/components --testTimeout=30000 --maxWorkers=3`; Prettier solo sobre archivos más nuevos que `orquestacion-*/informes/estado-inicial.txt`.
- Estilo: Untitled UI + React Aria con prefijo `Aria*`, archivos en kebab-case, colores semánticos (`text-primary`, `bg-secondary`…). Vocabulario: Bono y Penalidad; "Monto", nunca "Importe".
- Leer primero: `orquestacion-{facturacion,pagos,marketing}/informes/cierre.md`, `08-seguimiento.md` y `00-alcance-y-contrato.md` de cada perfil.

## Estado de partida

Las tres orquestaciones están ejecutadas hasta la Ola 2/3 con `tsc` limpio y 1892 pruebas en verde (una prueba ajena falla: `shared/compensacion-info-dialog.test.tsx`, archivos nuevos sin seguimiento de otra persona; no tocarla). Datos de prueba persistentes cargados:
- Pagos: operaciones 803–810 (`pagos-datos-prueba.cjs`), eventos 373–377 (`pagos-registros-prueba.cjs`), carga de asistencia 7 (`pagos-asistencia-prueba.cjs`).
- Marketing: campaña 16, eventos 356–363 (`marketing-datos-prueba.cjs`).
- Facturación: reportes de Auditoría 216–219.
- Cada script tiene `--simular`, `--apply` y `--limpiar`.

## Fase 0 · Hallazgo inmediato (Pagos, Dashboard)

Visto en el navegador con el Operador de Pagos: los KPI "Bonos" y "Penalidades Confirmadas" del Dashboard muestran "—" aunque la RPC `f_get_compensacion_mis_dashboard` devuelve bonos 1 y descuentos 58. En `bonos-descuentos/bonos-descuentos-page.tsx` (~línea 579) el valor sale "—" cuando `value == null || (dashboard && incomplete)`. Causa probable: `incomplete` es verdadero porque hay registros pendientes. Decidir con criterio: mostrar el monto habilitado y la cantidad de pendientes aparte (los pendientes ya no se suman), o aclarar con un texto. Probar con Administrador, ATC, Jefe, Facturación, Marketing y Pagos, y actualizar `bonos-descuentos-page.test.tsx`. Es una página compartida: no romper lo existente.

## Fase 1 · Verificación en navegador (todo lo "no visto")

Usuarios de desarrollo en el chat: administrador, jefe de sede (`jefe_lince`), ATC, área de pago (`bcp_uno`, Operador), facturación, marketing. Revisar a 1366×768, en oscuro, buscando desborde horizontal (`document.documentElement.scrollWidth > clientWidth`) y errores de consola/red.

| Perfil | Revisar |
| --- | --- |
| Marketing | Menú, Alerta Temprana, Video Viral, Recuperación, Incidencias, Dashboard con las 7 filas y Origen |
| Pagos (Operador) | Menú, Control de Pagos → Actividad, Auditoría (error manual), Abandono, Incidencias, Puntualidad, Asistencia con la carga 7, Dashboard y tooltip "Monto de tu cargo" (ya confirmado: Uniforme S/ 30.00) |
| Jefe de sede | Ver y revisar Alerta Temprana y Recuperación (SQL 147), rechazar y volver a dejar pendiente con `--limpiar` y `--apply` si hace falta; confirmar que Video Viral le da acceso denegado |
| Facturación | Auditoría de Pagos con 216–219, Incidencias, Dashboard (219 debe verse Aprobado) |

Corregir lo que se encuentre. Documentar con capturas o texto en el `cierre.md` de cada perfil.

## Fase 2 · Pendientes por perfil

### Marketing
1. Motivo "Conversación" del formulario de Alerta Temprana: el servidor solo reconoce `ERROR_DATOS` y `CHAT_SIN_RESPUESTA`. Quitar la opción del cliente (o pedir SQL si el contrato la exige).
2. Recuperación aprobada en datos de prueba figura "En revisión" porque no hay cliente inactivo más de 60 días: crear un cliente de prueba inactivo (con marcador) o aceptar el comportamiento y documentarlo.
3. Falta de Uniforme muestra S/ 0.00 porque `MKT_UNIFORME` no tiene monto en el catálogo: decidir con `perfiles-facturacion-pagos-marketing/marketing/03-decisiones` y, si corresponde, cargar el monto de `tb_compensacion_penalidad_tipo.monto_referencia` mediante SQL 149.
4. Jefe de Tienda revisando Recuperación: probar de punta a punta aprobar y que nazca el bono. Video Viral queda solo con Administración (decisión del usuario).
5. Ola 3 de refinación y cierre.

### Pagos
1. Asistente Virtual (usuario 12) sin sesión de Supabase: no probado. Si el usuario puede tener cuenta de prueba, crearla o simular con RPC; verificar que no vea Tardanza por minuto.
2. Jefe Superior y Encargados (usuarios 10, 8, 9): ver en navegador la vista de equipo en Control de Pagos. Faltan sus credenciales en el chat; pedírselas al usuario o validar por RPC con `scripts/verificar-pagos-perfiles.cjs`.
3. Pedido c-3: tooltip con monto ya hecho para penalidades; evaluar bonos (Cuadre Perfecto, Abandono, Error Manual) con monto configurado.
4. Rendimiento: la función de seguimiento mide 0.3–2 s por RPC; la primera carga tras invalidaciones puede tardar más. Medir en el navegador y, si pasa de 3 s, añadir índice o caché y verificar con `EXPLAIN (ANALYZE)`.
5. Ola 3 de refinación y cierre.

### Facturación
1. Hallazgo 1 del cierre: el filtro de estado en Referidos, Innovación y Dashboard lo resuelve el servidor por clave exacta, por lo que los registros con clave oculta (Anulado, Borrador, Operación pendiente, En revisión) solo aparecen en "Todos". Decidir si el mapeo va en SQL (SQL 149) o solo en pantalla; implementar.
2. Validadores de Uniforme, Indisciplina y Referido: confirmar quién valida y mostrarlo (`valida` en `shared/compensacion-origen.ts`).
3. "Liquidado" en el filtro de Innovación: confirmar y quitar o dejar.
4. Ancho laptop y modo oscuro con datos reales; revisar el reporte 219 en el Dashboard.
5. Ola 3 de refinación y cierre.

## Fase 3 · Cierre transversal

1. Prueba cruzada de las páginas compartidas con los seis perfiles (Dashboard, Incidencias, Centro de Trabajo, Asistencia, Puntualidad).
2. Suite completa verde, `tsc` limpio, Prettier solo en archivos propios.
3. Actualizar `08-seguimiento.md` y `informes/cierre.md` de cada perfil, y el índice `backend/backend_implementacion/00.indice_backend_implementacion.md` si se agrega SQL.
4. No hacer commit: el usuario decide.

## Decisiones ya tomadas (no reabrir)

- Video Viral solo con Administración; Alerta Temprana y Recuperación las revisa el Jefe de Tienda (SQL 147).
- Dashboard solo informativo: Origen + flecha "Ver en <opción>".
- Un solo estado de acción: Pendiente, Aprobado, Rechazado.
- Solo el Asistente Virtual de Pagos queda sin Tardanza por minuto; Operador y Encargados sí la tienen.
- Si surge una consulta, resolverla con la mejor recomendación y registrarla en `09-decisiones.md` del perfil.
