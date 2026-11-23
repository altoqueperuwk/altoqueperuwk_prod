# Carril C · Dashboard, Centro de Trabajo y accesos
Rutas: `/compensaciones/resumen`, `/compensaciones/resumen?vista=centro`.   Perfiles probados: Facturación (pruebas con datos simulados); ATC, Jefe, Pagos, Marketing y Administrador solo por las pruebas existentes de las carpetas.

Cambios:
- `centro-trabajo/centro-trabajo-page.tsx`: Facturación recibe Incidencias del equipo como consulta (antes quedaba oculta por el grupo "Supervisar Equipo"), Puntualidad y Disciplina (el catálogo común no la tiene) y ninguna vista por concepto. Mi ficha ya existía.
- `resumen/resumen-personal.tsx`: filtra los accesos con la política de Facturación (no muestra Mis Bonos y Penalidades ni Evidencias aunque el servidor las conceda); texto sin "importes".
- `resumen/dashboard-personal.tsx`: sin cambios (ya es informativo).
- Pruebas: nuevo `resumen/dashboard-personal.test.tsx` (10 conceptos con Origen y flecha, filtro Concepto sin duplicados, Monto), ampliadas `resumen-personal.test.tsx` y `centro-trabajo-page.test.tsx`.

Verificado de verdad: `npx tsc --noEmit -p tsconfig.app.json` limpio. `vitest` de resumen, centro-trabajo y bonos-descuentos: 11 archivos, 90 pasadas, 3 expected-fail (a propósito, ligadas a los pedidos).

No verificado / límites: no se abrió el navegador con el usuario Facturación de desarrollo (no se dispone de sesión). Datos del Dashboard simulados, no de la RPC real, así que el filtro Concepto sin duplicados depende de que el servidor devuelva el catálogo sin repetir. Sin prueba en vivo de Administrador/ATC más allá de los tests existentes.

Pedidos a compartidos:
- C-1 `compensacion-origen.ts`: FAC_UNIFORME y FAC_INDISCIPLINA apuntan a `incidencias?concepto=…` en lugar de `/compensaciones/incidencias` (la vista por concepto abre el formulario de reporte).
- C-2 `bonos-descuentos-page.tsx`: "Importe habilitado del periodo" (KPI) y filtro "Estado de Origen" con estados de pago/operación (Habilitado, Pago parcial, Esperando operación…).

Decisiones para el usuario: si el filtro de Estado del Dashboard de Facturación debe ofrecer Aprobado/Rechazado y el servidor los acepta como `p_estado` (hoy usa los códigos de seguimiento).
