# 04 · Ola 1 · Carriles de frontend

Cada carril trabaja solo en sus archivos (matriz 01). Todo lo que necesite de lo congelado va como pedido (02 §5).

## Carril A · Auditoría de Pagos

Ruta: `/compensaciones/auditoria-activa`. Archivos: `evidencias/facturacion-auditoria-page.tsx` (684 líneas), `-route.tsx`, `.service.ts`, pruebas.

| # | Tarea | Criterio |
| --- | --- | --- |
| A1 | **Filtro de Estado:** quitar `LIQUIDADO` de las opciones (hoy línea ~53); quedan Pendiente, Aprobado, Rechazado | El filtro solo ofrece los tres; sin opciones repetidas |
| A2 | **Aprobado incluye liquidados:** verificar con el servicio qué envía el filtro Aprobado y qué devuelve para registros liquidados. Si el servidor trata Liquidado como estado distinto, el filtro Aprobado debe pedir ambos (sin cambiar el servidor) | Prueba con un registro liquidado simulado: aparece al filtrar Aprobado |
| A3 | **Marca de liquidación:** un registro liquidado muestra Estado Aprobado y una columna o marca "Liquidación" (Sí/No) | Prueba de la celda |
| A4 | **Quitar "Estado de operación" como estado** (columna hoy en la línea ~313): la operación vinculada se muestra solo como datos (Operación y Monto efectivizado) | La tabla no contiene un segundo estado |
| A5 | **Cabeceras del glosario:** `DNI · Cliente · Reporte · Fecha · Estado · Operación · Monto efectivizado · Monto · Acciones` (más "Liquidación" si A3 es columna) | Coinciden con `columnas/00-glosario-columnas.md` |
| A6 | **Validador:** la ayuda de los dos reportes (Error de Pago, Operación Extra) dice "Valida: Gerencia" (Administración en el sistema) | Texto visible en el formulario o info del concepto, sin cambiar permisos |
| A7 | **Una sola acción por fila:** Auditoría de Pagos es la opción de origen, así que conserva el modal de detalle y la edición; verificar que no hay dos modales distintos para lo mismo | Una acción por fila, con tooltip |
| A8 | Dividir la página (684 líneas) en piezas por responsabilidad: formulario de registro, filtros, tabla, hook de datos; sin cambiar comportamiento | Cada archivo < 500 líneas; mismas pruebas en verde |
| A9 | Pruebas: actualizar `facturacion-auditoria-page.test.tsx` (233 líneas) a los textos nuevos y probar con rol Facturación y Administrador | Verde |

## Carril B · Opciones personales

Rutas: Asistencia, Mi ficha, Referidos, Puntualidad y Disciplina, Propuesta de Innovación, Incidencias del equipo (lectura). Son páginas **compartidas**: cada cambio genérico va como pedido; aquí solo se hace lo propio de Facturación y se verifica que ATC, Jefe, Pagos, Marketing y Admin no se rompen.

| # | Tarea | Criterio |
| --- | --- | --- |
| B1 | **Asistencia:** tardanza a S/ 0.70 por minuto viene de configuración del cargo, no del front; vocabulario Monto; sin "Importe" | Verificada con Facturación |
| B2 | **Mi ficha:** título de página "Mi ficha" para Facturación; solo lectura (cargo, horario, cuenta de pago, vigencia) | `colaborador-card` sin edición para Facturación |
| B3 | **Referidos:** 0.40 % sujeto al 1 % de efectivización; cabeceras del glosario (Monto efectivizado) | Verificada |
| B4 | **Puntualidad y Disciplina:** bono S/ 50 y tardanza; sin importes visuales fijos | Verificada |
| B5 | **Propuesta de Innovación:** igual que las demás áreas (S/ 50); estados Pendiente/Aprobado/Rechazado | Verificada |
| B6 | **Incidencias del equipo (lectura):** Facturación ve sus propias penalidades (Error con/sin Solución, Uniforme, Indisciplina) en solo lectura; sin formularios de registro; sin vistas por concepto en el menú | `incidencias-page` oculta "Registrar" para Facturación (ya existe `!isFacturacion` en la línea ~258; confirmar que cubre todo) |
| B7 | Estados, filtros y tablas de las seis páginas con el estándar vigente | `tsc` y pruebas de las carpetas en verde con Facturación, Admin y al menos un perfil más |

## Carril C · Dashboard, Centro de Trabajo y accesos

Rutas: `/compensaciones/resumen` y `?vista=centro`. Archivos: `resumen/dashboard-personal.tsx`, `resumen-personal.tsx`, `centro-trabajo/` (solo ajustes acordados con el orquestador).

| # | Tarea | Criterio |
| --- | --- | --- |
| C1 | Verificar con Facturación que el Dashboard muestra Origen y flecha en las 10 clases de concepto (con datos de prueba si el mes está vacío) | Cada flecha lleva a la ruta de la matriz 01 |
| C2 | Tarjetas de Centro de Trabajo y accesos rápidos de `resumen-personal.tsx`: desaparecen las de rutas retiradas (Mis Bonos y Penalidades, Evidencias) y aparece "Mi ficha" | Ninguna tarjeta lleva a una ruta denegada |
| C3 | Filtros del Dashboard: conceptos del catálogo de Facturación sin duplicados, estados Pendiente/Aprobado/Rechazado | Verificado |
| C4 | Pruebas de `resumen/` y `centro-trabajo/` con perfil Facturación | Verde |

## Salida de cada carril

Criterios de "terminado" (00 §4) + informe en `informes/<carril>.md` + revisión del revisor.
