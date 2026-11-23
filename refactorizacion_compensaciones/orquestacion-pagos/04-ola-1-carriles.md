# 04 · Ola 1 · Carriles

Cada tarea cierra con `tsc` limpio, pruebas de su carpeta en verde, vista en navegador con Pagos de desarrollo y un informe.

## Carril A · Control de Pagos (`pagos/**`)

| Id | Tarea |
| --- | --- |
| A1 | Vocabulario: "Importe pendiente de conciliación" → "Monto pendiente de conciliación"; revisar toda la pantalla (cabeceras del glosario, `useAlert`, `StatusBadge`). Estados de cierre/voucher se muestran como datos del flujo, no como Pendiente/Aprobado/Rechazado |
| A2 | Dividir `pagos-control-page.tsx` (466 líneas) en piezas por sección (cierres, vouchers, conciliación) sin cambiar comportamiento; pruebas existentes en verde |
| A3 | Sección **Actividad** dentro de Control de Pagos (sin nueva entrada de menú): operaciones pagadas, monto pagado, derivadas/recibidas, días con cierre a tiempo, carga por cartera; cada fila con flecha "Ver en Operaciones". Solo informa (aviso: "No genera bono ni penalidad"). Consume la RPC de D ([05](05-backend.md) §2) |
| A4 | Vista del **Jefe Superior**: lectura del equipo de Pagos (cierres, vouchers, actividad de todos los cargos) con selector de colaborador; sin acciones de reasignación. Los demás cargos ven solo lo propio |
| A5 | Pruebas: Actividad con datos y vacía, vista Jefe Superior vs. otro cargo, Administrador sin cambios |

## Carril B · Auditoría, Abandono e Incidencias

| Id | Tarea |
| --- | --- |
| B1 | `pagos-detecciones-page.tsx` (448 líneas): dividir; estados Pendiente/Aprobado/Rechazado con `opcionesEstado`; columna Monto efectivizado; `minWidth` en Estado/Acciones; "Valida" solo si la definición lo indica |
| B2 | Abandono Comercial (mismo componente, tipo `REPORTE_ABANDONO`): títulos, columnas y textos propios; sin "Importe" |
| B3 | Incidencias en solo lectura para Pagos: extender la variante ya creada para Facturación (sin formulario, solo propias, "Penalidades aprobadas", cabecera "Colaborador"); Administrador, Jefe y ATC sin cambios |
| B4 | Pruebas de B1–B3 (Pagos y Administrador) |

## Carril C · Dashboard, Centro de Trabajo y verificación

| Id | Tarea |
| --- | --- |
| C1 | Dashboard con Pagos: Origen y flecha correctos para los 16 conceptos; ayuda del concepto con montos por cargo; filtro por grupo de estado |
| C2 | Centro de Trabajo: tarjetas de Pagos acordes al menú (Control de Pagos, Puntualidad, Incidencias); sin tarjetas rotas |
| C3 | Verificar con Pagos (sin editar, salvo pedido): Asistencia (el Asistente Virtual no ve Tardanza por minuto), Atención Calificada, Registro Nuevo, Referidos, Innovación, TikTok, Puntualidad. Hallazgos van a `pedidos/` |
| C4 | Pruebas del Dashboard y del Centro de Trabajo con Pagos |

## Carril D · Backend (ver [05](05-backend.md))

| Id | Tarea |
| --- | --- |
| D1 | Datos de prueba representativos (ver [05](05-backend.md) §3) |
| D2 | SQL 140 `Actividad` + verificador, validado con ROLLBACK e instalado en desarrollo |

## Dependencias

A3/A4 reales ← D2. Mientras tanto A trabaja con servicio simulado. B y C son independientes entre sí; C1 usa el mapa de la Ola 0.
