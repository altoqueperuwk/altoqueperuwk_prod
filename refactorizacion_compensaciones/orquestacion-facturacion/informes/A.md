# Carril A · Auditoría de Pagos
Rutas: `/compensaciones/auditoria-activa`   Perfiles probados: Facturación (es_admin=false) y Administrador (es_admin=true) por pruebas con servicio simulado; Pagos y otros perfiles no se tocaron (rutean a otras páginas).

Cambios (carpeta `src/features/compensaciones/evidencias/`):
- `facturacion-auditoria-page.tsx` baja de 684 a 98 líneas; se divide en `use-facturacion-auditoria.ts` (datos y acciones), `facturacion-auditoria-form.tsx`, `facturacion-auditoria-filtros.tsx`, `facturacion-auditoria-columns.tsx` y `facturacion-auditoria-constantes.ts`. Todo < 250 líneas.
- Filtro de Estado: Pendiente, Aprobado, Rechazado. DNI y Estado con placeholder en lugar de etiqueta.
- `facturacion-auditoria.service.ts`: el servidor filtra por igualdad exacta, así que Aprobado pide APROBADO y LIQUIDADO, los une por fecha y suma totales (sin SQL nuevo). Se recorren páginas de 100 hasta cubrir la página pedida.
- Tabla: DNI, Cliente, Reporte, Fecha, Estado, Liquidación (Sí/No), Operación, Monto efectivizado, Monto. Se retira "Estado de operación". Liquidado se muestra Aprobado.
- Texto: "Valida: Gerencia" en el formulario; "Recompensa" pasa a "Monto aprobado"/"Aprobar"; avisos a oración única con punto; "Por aprobar" en Monto pasa a "Por confirmar"; sin "Importe".

Verificado de verdad: `npx tsc --noEmit -p tsconfig.app.json` sin errores; `vitest run evidencias/facturacion-auditoria`: 3 archivos, 27 pruebas verdes (nuevas: opciones del filtro, texto Gerencia, cabeceras, celda Liquidación, unión Aprobado+Liquidado y paginación).
No verificado / límites: no se vio en el navegador (no tengo sesión de Facturación); el filtro Aprobado con liquidados está probado con RPC simulado, no contra la base. La pantalla de lista usa DataTable sin scroll vertical interno (no se activó `stickyHeader`). Sin leer `pagos-detecciones-page` ni `incidencias-page auditoriaOnly` (fuera del carril).
Pedidos a compartidos: ninguno. (Nota: `compensacion-estados.ts` mapea LIQUIDADO a "Liquidado"; se resolvió localmente normalizándolo a APROBADO antes de pintar.)
Decisiones para el usuario: ¿"Monto aprobado" para la tarjeta que decía "Recompensa Aprobada"? ¿La columna Liquidación se muestra también como "No" en pendientes/rechazados (hoy sí, por la regla Sí/No)?
