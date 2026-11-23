# Inventario C6–C7 · solo lectura

## C6 · Personal
- Avisos: rutas usan `AlertMessage`/`useAlert`; hallazgo puntual fuera del centro único: `colaboradores/cuentas-deposito-dialog.tsx` renderiza un `role="alert"` persistente para error de carga.
- Asistencia ya usa `CompensacionDataTable` para jornadas y solicitudes; subsiste `<table>` propia para detalle de marcaciones agrupadas en `asistencia/asistencia-page.tsx` (calendario/detalle especial). Estados se delegan a `AsistenciaStatusBadge` → dominio `asistencia`; revisar claves crudas que no estén en el mapa antes de ampliar.
- Colaboradores usa `CompensacionDataTable`, `CompensacionEstado`, diálogos con chrome y celdas estándar. Columnas actuales incluyen DNI, colaborador, cargo, sede, horario, estado, vigencia y acciones; ficha administrativa incluye datos y cuentas, mientras Jefe conserva solo su tabla/KPI.
- Diálogos observados: corrección/solicitud, carga Excel, resolución de solicitudes, ficha, colaborador, asignación, cuenta de pago y depósito. Mayoría usa `CompensacionDialogHeader/Footer`.
- Sin `useToast`, `addToast` o `InlineAlert` detectados en presentación de C6. Pruebas relevantes: asistencia page/service/parser/status/solicitudes y colaboradores page/service/popup/ficha/equipos/cuentas.
- Backend candidato B2 (solo si se confirma que falta): asistencia envía `p_busqueda` en `f_get_tb_asistencia_jornadas`; colaboradores envía `search` al servicio paginado. Verificar igualdad exacta de DNI y nombre parcial en consumidores antes de ticket SQL; no hay evidencia suficiente para modificar SQL desde este inventario.

## C7 · Incidencias
- Avisos centralizados con `AlertMessage`/`useAlert`; `incidencia-popup.tsx` y el formulario nuevo muestran `role="status"` contextual, no toasts propios.
- `incidencias-page.tsx`, `incidencias-equipo-page.tsx` y Caza usan `CompensacionDataTable`; filtros de estado traducen por `estadoVisual("registro", ...)`. Columnas conservan estado/revisión/consecuencia y montos, revisar que todos los estados crudos económicos usen el dominio correcto antes de homogeneizar.
- Diálogos principales (`incidencia-detail-modal`, expediente, operaciones adjuntas) usan chrome compartido. Registro nuevo de Jefatura es inline/formulario; mantener los siete tipos y nunca dar aprobación al Jefe. Caza tiene tres rutas con formularios independientes y repite captura de colaborador, DNI, notas y fecha; candidato obvio para shell/grupo de checkbox, sin variar textos/selección definidos.
- Código legado: `incidencia-popup.tsx` tiene consumidor activo en `incidencias-page.tsx`; `incidencias-page.test.tsx` y `evidencias/bandejas-operativas.test.tsx` lo importan/mockean. No borrarlo sin decidir qué reemplaza la captura administrativa. `incidencia-formulario.test.tsx` cubre ese popup y no es huérfana mientras siga el consumidor.
- Tests: service, incidencias-page, incidencias-equipo-page/form, incidencia-atc, formulario legado, expediente, Caza, revisión administrativa. Cambios de etiquetas afectarán filtros y aserciones de estos archivos.
- Backend: SQL131 preparado para DNI exacto en incidencias de equipo, no instalado según seguimiento. No reabrir permisos/SQL110/126 para Uniforme/Indisciplina; queda bloqueado por decisión vigente. No aparece otro ticket SQL demostrable en lectura superficial.

No se ejecutaron pruebas ni se modificó código/SQL. Este inventario no verifica comportamiento en navegador.
