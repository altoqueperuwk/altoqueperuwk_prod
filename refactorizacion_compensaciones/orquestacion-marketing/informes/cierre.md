# Informe de cierre · Marketing (Ola 2)

Fecha: 19/11/2026. Entorno: desarrollo (localhost:5173), usuario Marketing de desarrollo (usuario 91). Sin commit.

## Verificación técnica

| Paso | Resultado |
| --- | --- |
| `npx tsc --noEmit -p tsconfig.app.json` | Sin errores |
| `npx vitest run src/features/compensaciones src/components` (timeout 30 s) | 1891 pruebas en verde tras corregir `admin-destinos` |
| Prettier sobre archivos tocados | Corregidos 3 archivos |

## Backend instalado en desarrollo

- 147 Jefe de Tienda revisa Alerta Temprana y Recuperación (instalado en desarrollo).
- 144 rutas de Incidencias y Puntualidad para rol 6; 145 lectura propia de Incidencias para Marketing (conserva la rama de Pagos de 143); 146 vínculo bono–penalidad de Alerta Temprana en `f_get_compensacion_marketing`.
- Huella md5 de las 119 funciones de escritura idéntica antes y después.
- Datos de prueba persistentes **cargados** (D3 hecha, marcador `PRUEBA-MARKETING`): campaña 16, videos 356–358, recuperaciones 359–360, alertas 361–362, incidencia 363. Limpieza: `marketing-datos-prueba.cjs --limpiar`. Los disparadores generaron eventos adicionales (16→24) e invalidaciones de seguimiento (3560→3616).

## Verificación con datos (Marketing)

- Alerta Temprana: Contrapartida "Bono Marketing S/ 0.50 | Penalidad del asesor Error de datos · S/ 0.50"; fila pendiente visible.
- Video Viral: filas rechazado, aprobado (S/ 50) y pendiente.
- Recuperación: la aprobada muestra "se requiere revisión antes de consolidar" (no hay cliente con más de 60 días inactivo; aprobación forzada); fila pendiente.
- Dashboard: 7 filas con Origen y flecha correctos, incluida `/compensaciones/incidencias` para Falta de Uniforme.
- Incidencias: la incidencia 363 aparece en la pestaña **Historial** (aprobada, S/ 0.00); la pestaña Recibidos queda vacía porque ya está resuelta.

## Navegador (Marketing, 1366 px, modo oscuro)

- Menú: Centro de Trabajo, Dashboard, Asistencia, Referidos, Recuperación, Puntualidad y Disciplina, Propuesta de Innovación, TikTok Live, Video Viral, Incidencias, Alerta Temprana. Sin Mis Bonos ni Campañas. Centro con 10 opciones y tarjetas propias de Video Viral y Recuperación.
- Video Viral y Recuperación: pantallas separadas, estado Pendiente/Aprobado/Rechazado, sin "Estado de validación" ni "Liquidado"; Recuperación dice "Valida: Jefe de Tienda" y tiene columna Verificación.
- Alerta Temprana: columna Contrapartida, "Valida: Jefe de Tienda", tres estados.
- Incidencias: solo lectura, "Penalidades Aprobadas — Aplicadas a ti", cabecera Colaborador, sin formulario.
- Dashboard: 9 conceptos en el filtro de Concepto, tres estados. Puntualidad abre la vista personal.
- `mis-bonos-descuentos` redirige al Dashboard; `liquidaciones` da 403.
- Corregido en la Ola 2: tablas de Video Viral (1340), Recuperación (1400) y Alerta Temprana (1330) desbordaban 1301 px; se redujeron los `minWidth` y ahora caben sin scroll horizontal.

## Correcciones del orquestador

- Pedidos c-1 (etiquetas Video Viral / Recuperación en el Centro) y c-2 (Puntualidad y tablas `MKT_*`) aplicados; c-3 aceptado: Asistencia muestra los minutos tarde solo como dato informativo.
- `admin-destinos.ts` conserva "Campañas de Marketing" para Administración.

## Hallazgos abiertos

1. **Quién revisa (D-1 resuelto, 19/11/2026):** el Jefe de Tienda revisa Alerta Temprana y Recuperación (SQL 147, política de Jefatura y pruebas actualizadas); Video Viral queda solo con Administración, según el contrato. Validado por RPC con ROLLBACK (Jefe de la sede ve y rechaza; de otra sede no ve ni revisa; Marketing no revisa lo propio). No visto en el navegador con el usuario Jefe. En desarrollo se reactivaron para el Jefe 15 las dos opciones que tenía inactivas; en otros entornos las asigna Administración.
2. **Latencia:** `f_get_compensacion_mis_bonos_descuentos_detalle` (`SEGUIMIENTO`) tarda unos 10 s en desarrollo; en Puntualidad las tablas de Uniforme e Indisciplina muestran "—" y "Cargando…" hasta que responde. No es un error de pantalla, es rendimiento de esa función (también afecta a Pagos).
3. "Conversación" figura como motivo de Alerta Temprana en el formulario aunque el servidor solo reconoce Error de Datos y Chat sin Respuesta.
4. Monto de Falta de Uniforme: el catálogo no define importe, por eso Dashboard e Incidencias muestran S/ 0.00.
5. Recuperación aprobada por fuerza en datos de prueba muestra "En revisión"; es esperado hasta que exista un cliente real inactivo.
6. El Jefe de Tienda revisando estas pantallas no se vio (sin permisos ni datos).

## Ola 4 · Plan de pendientes (19/11/2026, ejecutado de punta a punta)

Plan: `../plan-trabajo/pendientes-facturacion-pagos-marketing.md`. Sin commit. tsc limpio; 1897 pruebas en verde (suite de compensaciones y components).

Backend instalado en desarrollo: SQL 149 (Asistente Virtual sin Tardanza en el filtro del Dashboard), 150 (lista de Error en datos manuales de Pagos), 151 (Puntualidad para Pagos y Marketing en el contexto del servidor).

Frontend:
- Dashboard (todos los perfiles): la advertencia EVENTO_PENDIENTE ya no oculta los KPI (los pendientes se cuentan aparte y no se suman). Si una fuente aprobada queda en revisión, el KPI dice "Por revisar: una fuente aprobada está en revisión" en vez de solo "—".
- Dashboard: la primera falta de Uniforme o Indisciplina del mes (monto 0) muestra "Pierde Puntualidad" en vez de "−S/ 0.00".
- Puntualidad: las tablas de Uniforme e Indisciplina agrupan el estado como el Dashboard (PROVISIONAL con monto = Aprobado). Marketing no ve monto de Tardanza (solo minutos informativos).
- Incidencias de solo lectura (Facturación, Pagos, Marketing): abre en "Todos", sin bandejas; Facturación se llama "Incidencias" (título y menú).
- Jefe de Tienda: la ruta de Recuperación abre la pantalla de Marketing con revisión (antes caía en la pantalla genérica).
- `grupoDeEstado`: corregida la expresión regular de espacios (`/s+/`).

Navegador (1366 px, oscuro), con los usuarios de desarrollo: Pagos Operador (Dashboard con KPI S/ 2.00 y S/ 58.00, tooltip "Monto de tu cargo", Auditoría con 2 registros, Control de Pagos, Asistencia 15 jornadas, Puntualidad, Incidencias), Marketing (Dashboard con "Pierde Puntualidad", Puntualidad), Jefe de sede (Alerta y Recuperación con "Revisar registro"; Video Viral 403; aprobar Recuperación de prueba lo frena el servidor por regla de campaña), Facturación (Dashboard, Auditoría 216–219, Incidencias, Puntualidad), ATC y Administrador sin regresión. Sin desborde horizontal.

Datos: `pagos-registros-prueba.cjs` recargado (eventos 378–382; las operaciones 807/808 ahora llevan monto de depósito para que la fuente sea vigente).
