# Informe Carril C · Pagos (19/11/2026)

## Hecho
- **C1 Dashboard:** el mapa de Origen (Ola 0) ya cubre los 16 conceptos de Pagos; `DashboardPersonal` muestra Origen, flecha "Ver en <opción>", ayuda (regla) y filtro por grupo Pendiente/Aprobado/Rechazado sin editar archivos congelados. Acceso "Control de Pagos" ya existía. Sin cambios de código en `dashboard-personal.tsx`.
- **C2 Centro de Trabajo (solo rama Pagos):** tarjetas Dashboard, Control de Pagos (junto al Dashboard, grupo Consultar Resultados), Asistencia, **Puntualidad y Disciplina** (nueva, tras Asistencia), **Incidencias** (consulta propia, antes oculta en "Supervisar Equipo") y las del catálogo común autorizadas; sin vistas `?concepto=`. Solo aparecen si el servidor concede la ruta. Administrador y otros perfiles sin cambio.
- **C3 Verificación (lectura de código):** Calificaciones, Registro Nuevo, Referidos, Innovación y TikTok reconocen `isPagos`; Asistencia no distingue cargo (muestra minutos tarde, sin tarifa), el Asistente Virtual no tiene marcación; ver hallazgo 1 para Puntualidad.
- **C4 Pruebas:** `dashboard-personal.test.tsx` (+2 con Pagos, +1 `it.fails`), `centro-trabajo-page.test.tsx` (+2, 1 ajustado).

## Verificación
- `vitest` (timeout 30 s, 3 workers): resumen, centro-trabajo, shared, asistencia, evidencias, atenciones en verde.
- `tsc`: sin errores fuera de `pagos/pagos-control-page.tsx` (Carril A, edición en curso al momento de correr).
- Prettier aplicado a los archivos tocados.
- **No visto en navegador:** no dispongo de credenciales de Pagos en este carril; falta ver con datos, 1366 px y modo oscuro (Ola 2).

## Hallazgos y pedidos
1. `pedidos/c-2.md`: **Puntualidad y Disciplina abre la vista de gestión con Pagos** (`puntualidad-page.tsx` no incluye `isPagos`; `DescuentoPersonalTable` solo conoce Facturación).
2. `pedidos/c-1.md`: Origen de Uniforme/Indisciplina de Pagos debe ir a `/incidencias` sin `?concepto=` (`it.fails` lo cubre).
3. `pedidos/c-3.md`: ayuda con montos por cargo no es posible sin cambiar la RPC; y confirmación de rutas de rol 2 (SQL 141 existe; falta confirmar instalación y permisos de usuario).
