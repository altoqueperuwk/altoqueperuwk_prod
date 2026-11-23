# Ola 0 · Inventario C4–C5 (solo lectura)

## C4 · Meta de Sede e Innovación
- Avisos: las páginas usan `withAlertProvider`; buscar avisos heredados en diálogos compartidos y reemplazar solo los que incumplan el centro único. No se halló `role="alert"`, `addToast` ni `InlineAlert` en capturas principales.
- Estados: SafetyPay usa dominios `operacion`, `registro`, `atribucion` y `elegibilidad`; Innovación usa `registro`. La cuota diaria muestra porcentaje con `StatusBadge` («Por evaluar» cuando falta/error); verificar si es estado o dato auxiliar para no inventar semántica.
- Tablas: `safetypay-meta-page.tsx`, `safetypay-registro.tsx`, `meta-sede-revision-modal.tsx` y `calidad-diaria-panel.tsx` ya usan `CompensacionDataTable`; sin `<table>` propia detectada. Columnas económicas/códigos deben conservarse.
- Modal/info: `innovacion-propuesta-dialog.tsx` gestiona registro/detalle; `meta-sede-revision-modal.tsx` gestiona revisión. No se encontró `CompensacionInfoDialog` de concepto por ruta. La regla de innovación requiere fuente trazable para el importe del Jefe (SQL120); Meta/SafetyPay se documenta en reglas vigentes y SQL116/53/54/70/71.
- Pruebas: `safetypay-meta-page.test.tsx`, `safetypay-registro.test.tsx`, `innovacion-page.test.tsx`, `innovacion-propuesta-dialog.test.tsx` y `innovacion-service.test.ts`; tests pueden depender de «Por evaluar»/etiquetas de estado. Fallo intermitente previo informado en prueba de confirmación de borrado de SafetyPay.
- Backend candidato: B2 revisar búsqueda por nombre/DNI solo si inventario de servicio confirma que no existe y la pantalla la necesita; no se propone SQL de presentación.

## C5 · Dashboard, Centro y Mis Bonos
- Avisos/estados: páginas principales envueltas con `withAlertProvider`; usan `CompensacionEstado` en periodos/bonos y `StatusBadge` aún para valores crudos auxiliares (p. ej. estado, sede, tipo). `bonos-descuentos-page.tsx` conserva KPI «En Seguimiento»; posible texto antiguo a mapear, manteniendo clave RPC. Los campos de estado de origen deben revisarse contra dominio real.
- Tablas: `compensaciones-resumen-page.tsx` mantiene tabla propia para periodos (decisión D7: migrar si conserva sus 8 columnas y acción de detalle). `jefatura-page.tsx`, `facturacion-page.tsx`, `dashboard-personal.tsx` y Mis Bonos ya usan `CompensacionDataTable`. Centro de Trabajo es una cuadrícula de accesos, no tabla.
- Filtros: `MonthPicker` mensual existe en vistas personal/Jefatura/Bonos; comprobar etiqueta Periodo y coherencia de filtros; Centro integra búsqueda local de opciones.
- Modal/info: el Dashboard no requiere registro; detalle de tardanza está en `tardanza-detail.tsx`. No se halló `CompensacionInfoDialog` en Resumen/Centro/Mis Bonos. D6 aplica solo a rutas con reglas de pago trazables, no a accesos del Centro.
- Código compartido/duplicado: `bonos-descuentos-page.tsx` exporta contenido reutilizado por el Dashboard; mantener un solo dueño C5. Formateadores `money`/`Intl.NumberFormat` locales aparecen en varias páginas y pueden pasar a celdas comunes sin alterar resultado.
- Pruebas sensibles a texto: `resumen/jefatura-page.test.tsx`, `facturacion-page.test.tsx`, `bonos-descuentos/bonos-descuentos-page.test.tsx` y pruebas de navegación/destinos. Backend: B5/B6 solo si inventario de consultas confirma paginación cliente o KPI calculado desde páginas parciales; no inferir ticket aquí.

Sin cambios de código, reglas, permisos ni SQL durante este inventario.
