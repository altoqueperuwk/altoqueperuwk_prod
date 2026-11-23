# Informe de cierre · Pagos (Ola 2)

Fecha: 19/11/2026. Entorno: desarrollo (localhost:5173), usuario Pagos de desarrollo (Operador, usuario 11). Sin commit.

## Verificación técnica

| Paso | Resultado |
| --- | --- |
| `npx tsc --noEmit -p tsconfig.app.json` | Sin errores |
| `npx vitest run src/features/compensaciones src/components` (timeout 30 s) | 1863 pruebas en verde |
| Prettier sobre archivos tocados | Corregido `compensacion-origen.ts` |

## Backend instalado en desarrollo

- 140 Actividad (RPC `f_get_compensacion_pagos_actividad`), 141 rutas de Incidencias y Puntualidad para rol 2, 142 Control de Pagos para el Jefe Superior, 143 lectura de Incidencias para Pagos (solo propias).
- Datos de prueba persistentes: operaciones 803–810 marcadas `PRUEBA-PAGOS-ACTIVIDAD`. Limpiar con `scripts/pagos-datos-prueba.cjs --limpiar`. Los triggers de seguimiento encolaron 16 filas de invalidación.

## Navegador (Pagos, 1366 px, modo oscuro)

- Menú: igual a la definición, con Puntualidad y Disciplina e "Incidencias". Centro de Trabajo con 12 opciones.
- Control de Pagos: Actividad con datos reales (4 pagadas, S/ 830.50, 2 recibidas, 1 día a tiempo, 2 tardíos, carga BBVA/BCP/Interbank y detalle). "Monto pendiente de conciliación". Sin desborde.
- Incidencias: carga en solo lectura, "Penalidades aplicadas a ti", sin formulario.
- Auditoría de Pagos y Abandono Comercial: cargan con tres estados, columna Monto efectivizado / Conversación; sin desborde.
- Dashboard: Origen para los 16 conceptos, filtro de tres estados.
- `mis-bonos-descuentos` redirige al Dashboard (corregido: antes daba 403).

## Correcciones de la orquestación

- Guarda de Pagos: la redirección precede al 403 (+ prueba).
- Menú: "Incidencias del equipo" → "Incidencias" para Pagos.
- Pedidos c-1 y c-2 atendidos (Origen de Uniforme/Indisciplina → Incidencias; Puntualidad con vista personal para Pagos y tablas PAG_*).
- Pedido c-3 (montos por cargo en la ayuda): se mantiene la ayuda solo con la regla; requeriría que la RPC del Dashboard devuelva el monto configurado.

## No visto / pendiente

- Jefe Superior (usuario 10), Encargados y Asistente: sin menús de Compensaciones en `tb_permiso_usuario`; asignarlos desde Seguridad para probar la vista de equipo y el cargo sin Tardanza por minuto.
- Auditoría, Abandono e Incidencias con registros: sin registros de Pagos en noviembre.
- Asistencia sin confirmar para el usuario 11 (Puntualidad muestra el aviso de asistencia pendiente).
- Confirmaciones D-1 a D-3 aplicadas por defecto: Puntualidad en el menú, "Incidencias", bono S/ 50 del Asistente provisional.

## Ola 3 · Seguimiento (19/11/2026)

- **Menús de equipo (desarrollo):** Jefe Superior (usuario 10) y Encargados (8, 9) recibieron las 11 opciones de la política de Pagos con `scripts/pagos-asignar-menus-dev.cjs --apply`. El Asistente (usuario 12) no tiene sesión de Supabase, por eso no se probó.
- **Datos persistentes nuevos:** `pagos-registros-prueba.cjs` (eventos 373–377: Error Manual aprobado y pendiente, Abandono aprobado y pendiente, Uniforme aprobado; prepara las operaciones 807 y 808 con el cliente de la 543; `--limpiar` las revierte) y `pagos-asistencia-prueba.cjs` (carga de huellero real 7 para los usuarios 11, 10, 8 y 9, del 1 al 18 de noviembre; los demás colaboradores conservan su estado previo; `--limpiar` borra la carga).
- **Lo que ve cada cargo (RPC con datos):** Operador: Dashboard 7 filas (Abandono, Error Manual, Uniforme, Tardanza), Incidencias 1, Actividad propia. Jefe Superior: control y Actividad de 5 personas, Bono Puntualidad S/ 150. Encargados: solo su fila; Encargado 8 con Tardanza de 14 min y sin bono de Puntualidad. Resultado coherente con el contrato (solo el Asistente Virtual queda sin Tardanza por minuto).
- **Pedido c-3 resuelto:** SQL 148 + `use-montos-referencia.ts`: la ayuda del concepto en el Dashboard de Pagos agrega "Monto de tu cargo: S/ X" (Operador: Uniforme 30, Cierre incompleto 100, Retraso de voucher 35; Jefe Superior: 30, 150, 50). Los descuentos porcentuales no llevan monto.
- **Rendimiento:** medido con RPC en desarrollo, `f_get_compensacion_mis_bonos_descuentos_detalle` (SEGUIMIENTO) responde en 0.3–2 s por usuario y el Dashboard en 0.6 s; los ~10 s vistos antes eran la primera lectura con invalidaciones pendientes (cola de seguimiento). Sin cambios de código; la cola tiene índice parcial por pendientes.
- **Verificación técnica:** tsc sin errores; 1892 pruebas en verde. Falla 1 prueba ajena (`compensacion-info-dialog.test.tsx`, archivos nuevos sin seguimiento de otra persona: el foco del diálogo en jsdom).
- **No visto en el navegador** con los usuarios de Pagos (sin sesión disponible en esta tanda); la verificación fue por RPC e interfaz probada con Vitest.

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
