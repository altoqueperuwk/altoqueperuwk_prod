# Frontend simple por pantalla — bloque 11

Fecha: 2026-10-05. Alcance: primera pasada transversal de presentación y simplificación operativa. No equivale a paridad completa con el legacy ni aceptación financiera.

## Referencia

Levantamiento: `levantamiento_web_legacy/02_personal.md`, `03_operaciones.md`, `04_control.md` y `12_plan_simplificacion_compensaciones.md`. Se conserva la distribución familiar de cabecera, indicadores, formulario, filtros y listado. Untitled UI sigue siendo la base, con tokens semánticos; no se copia la apariencia del legacy literalmente.

## Cambios aplicados

| Ruta | Presentación | Cambio de este bloque | Siguiente comprobación específica |
|---|---|---|---|
| Resumen | Resumen | Cabecera compacta y ayuda de una línea | Totales y enlaces con un mes poblado |
| Colaboradores | Colaboradores | Cabecera, ingreso en tarjeta en lugar de plan; alta y cambio laboral sin selector técnico; ficha muestra horario | Guardado del alta/cambio y comparación de tarjetas/modal con legacy |
| Asistencia | Asistencia | Cabecera uniforme; tarea principal descrita como subir marcaciones y revisar correcciones | Importación y correcciones; tabla/historial poblados |
| Evidencias | Bonos y comisiones | Accesos explícitos a las seis categorías; sin filtro de categoría duplicado; tipo solo si hay varios; filtros/listado en un bloque | Calificaciones: estrellas/ranking/validez; detalle y decisiones pobladas |
| Incidencias | Penalidades y auditoría | Accesos a reportes de penalidad y auditoría; sin categoría duplicada; mensajes sin códigos técnicos | Formulario/revisión por sede y cuotas de descuento |
| Liquidaciones | Sueldos | Cabecera y descripción corta; se conserva el desglose y aprobación/pagos | Detalle poblado y estados de sueldo/comisiones |
| Cierres | Cierre mensual | Cabecera y descripción corta; se conserva el control de pendientes/cierre | Bloqueos, detalle y reapertura con datos |
| Configuración | Administración | Cabecera común; se conservan bloques económicos y guardado existentes | Controles simples de condiciones complejas pendientes |
| Reportes | Reportes | Cabecera orientada a elegir mes/sede y descargar | Comparación de tablas/gráficos y archivos descargados |

La primera pasada en Resumen, Asistencia, Sueldos, Cierres y Reportes es una unificación de cabecera/textos, no una reconstrucción de sus tablas o formularios. Los controles ya implementados se preservan. No se deben anunciar esos recorridos como cerrados por este bloque.

## Contrato con backend

- No se modificó ni compiló SQL; no se escribió en la base. Se reutilizan los servicios y RPC existentes.
- Alta laboral: `idPlan` se obtiene exclusivamente del código `PLAN_COMPENSACIONES_GENERAL`. No se elige el primer plan ni uno ficticio. Sin configuración general se bloquea el guardado con aviso comprensible.
- Cambio de cargo/horario: conserva `idPlan` anterior si existe. El identificador sigue en el payload, no en el formulario.
- Limpiar filtros en una categoría de bonos conserva esa categoría y reinicia búsqueda/estado/tipo/fechas/página.
- Referidos permanece de consulta en esta pantalla; no se incorpora un alta manual ni se inventa una comisión. Esta diferencia con el legacy sigue visible y documentada.
- No se eliminaron permisos, requisitos de evidencia, separación de funciones ni confirmaciones financieras.
- Rutas, etiquetas del menú global y breadcrumbs se conservan. Los títulos internos de negocio no renombraron el catálogo de navegación.

## Validación

- 115 pruebas focalizadas aprobadas en 19 archivos de Compensaciones, incluyendo selección segura del plan interno y limpieza de filtros sin abandonar la categoría. No `npm run build`.
- TypeScript: `npx tsc --noEmit -p tsconfig.app.json --pretty false`, aprobado.
- Navegador autenticado de desarrollo; servidor iniciado mediante `npm run dev -- --host 127.0.0.1`.
- Las nueve rutas abren a 1280 y 390 píxeles sin desbordamiento horizontal del documento en las observaciones registradas. Esto no prueba tablas pobladas ni ausencia de errores posteriores en todos los RPC.
- Capturas en `capturas/frontend-simple-11/`: nueve de escritorio y nueve móviles. Algunas se tomaron durante carga o con listas vacías; no usarlas para certificar contenido completo.
- Colaboradores tiene cinco fichas ficticias existentes: se esperó la carga y se reemplazó su captura de escritorio. Se abrió el formulario Nuevo sin guardar y se comprobó que no muestra Plan.
- Evidencia del modal en `colaborador-nuevo.png`; pantalla Llamadas tras terminar la consulta en `llamadas-final.png`. Medidas y limitaciones en `validacion-responsive.json`.
- No se cambiaron tema global, usuarios, permisos, operaciones, parámetros, pagos ni cierres mediante navegador.

## Cierre pendiente

Continuar la revisión detallada por pantalla: formularios, modales desplazados, tablas pobladas, gráficos y decisiones. El smoke responsive y las pruebas unitarias no sustituyen la comparación funcional con el legacy. Se mantiene el avance global conservador anterior; este bloque no certifica aceptación del encargado.
