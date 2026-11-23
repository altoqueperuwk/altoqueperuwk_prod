# 28. Menú y Accesos Rápidos

Actualizado: 02/11/2026. **Plan de implementación pendiente; no acredita despliegue ni cambios ejecutados.**

[Índice vigente](README.md) · [Contrato transversal](00-contrato-transversal.md) · [Planes por rol](roles/README.md)

Fuente: [Excel de trabajo aceptado](../../archivo-historico/outputs/esquema-centro-trabajo-20261102/Esquema_Roles_Conceptos_menu_y_cards.xlsx), hoja Menú final. **47 entradas: 40 opciones/páginas, 1 agrupador y 6 opciones rojas sin acceso independiente.** Los 20 accesos específicos nuevos no son 20 motores de datos: pueden componer páginas y servicios compartidos. Centro de Trabajo agrega una entrada, no reemplaza sidebar.

Las rutas técnicas finales están por definir o adaptar; los destinos siguientes son identificadores/nombres funcionales, no endpoints desplegados. Una card nunca concede acceso adicional ni duplica el formulario de destino.

| Opción | Decisión | Grupo de Card | Destino / Integración |
| --- | --- | --- | --- |
| Dashboard | Mantener opción | Consultar Resultados | Dashboard |
| Estadísticas | Sin opción independiente | Sin card propia | Dashboard |
| Asistencia | Mantener opción | Gestionar Asistencia | Asistencia |
| Sueldos | Mantener opción | Consultar Resultados | Sueldos |
| Colaboradores | Mantener opción | Gestionar y Configurar | Colaboradores |
| Calificaciones | Mantener opción | Registrar Actividad | Calificaciones |
| Safetypay | Mantener opción | Registrar Actividad | Safetypay |
| Tarjetas comerciales | Mantener opción | Registrar Actividad | Tarjetas comerciales |
| Referidos | Mantener opción | Registrar Actividad | Referidos |
| Llamadas | Mantener opción | Registrar Actividad | Llamadas |
| Tarjetas erróneas | Mantener opción | Registrar Actividad | Tarjetas erróneas |
| Todos los Registros | Sin opción independiente | Sin card propia | Registro nuevo y efectivización / Reportes |
| Registro nuevo y efectivización | Mantener opción | Registrar Actividad | Registro nuevo y efectivización |
| TikTok Live | Mantener opción | Registrar Actividad | TikTok Live |
| Propuesta de innovación | Mantener opción | Registrar Actividad | Propuesta de innovación |
| Campañas de Marketing | Mantener opción | Registrar Actividad | Campañas de Marketing |
| Operación extra | Mantener opción | Registrar Actividad | Operación extra |
| Incidencias | Agrupador (sin página) | Agrupador | Subopciones específicas de incidencias |
| Auditoría de pagos | Mantener opción | Revisar Pendientes | Auditoría de pagos |
| Cierre mensual | Mantener opción | Revisar Pendientes | Cierre mensual |
| Archivo mensual | Sin opción independiente | Sin card propia | Fuera de esta etapa; conservar datos históricos |
| Alertas | Sin opción independiente | Sin card propia | Dashboard y avisos de cada módulo |
| Administración | Mantener opción | Gestionar y Configurar | Administración |
| Grupos por DNI | Sin opción independiente | Sin card propia | Colaboradores |
| Historial de cambios | Sin opción independiente | Sin card propia | Historial contextual y trazabilidad interna |
| Reportes | Mantener opción | Consultar Resultados | Reportes |
| Centro de Trabajo | Mantener opción | Entrada de Accesos Rápidos | Centro de Trabajo |
| Falta de Uniforme Completo | Mantener opción | Registrar Incidencia / Hallazgo | Falta de Uniforme Completo |
| Indisciplina Recurrente Activa | Mantener opción | Registrar Incidencia / Hallazgo | Indisciplina Recurrente Activa |
| Error de Datos | Mantener opción | Registrar Incidencia / Hallazgo | Error de Datos |
| Abandono de Chat | Mantener opción | Registrar Incidencia / Hallazgo | Abandono de Chat |
| Mal Flujo CMR / Safety | Mantener opción | Registrar Incidencia / Hallazgo | Mal Flujo CMR / Safety |
| Dejar Conversación / Proceso al Aire | Mantener opción | Registrar Incidencia / Hallazgo | Dejar Conversación / Proceso al Aire |
| Error en Registro Manual o Código | Mantener opción | Registrar Incidencia / Hallazgo | Error en Registro Manual o Código |
| Error de Supervisión | Mantener opción | Registrar Incidencia / Hallazgo | Error de Supervisión |
| Queja Tardía / Omisión de Reporte | Mantener opción | Registrar Incidencia / Hallazgo | Queja Tardía / Omisión de Reporte |
| Descuadre | Mantener opción | Registrar Incidencia / Hallazgo | Descuadre |
| Cierre Diario Incompleto | Mantener opción | Registrar Incidencia / Hallazgo | Cierre Diario Incompleto |
| Retraso de Vouchers | Mantener opción | Registrar Incidencia / Hallazgo | Retraso de Vouchers |
| Errores de Pago | Mantener opción | Registrar Incidencia / Hallazgo | Errores de Pago |
| Error con Solución | Mantener opción | Registrar Incidencia / Hallazgo | Error con Solución |
| Error sin Solución | Mantener opción | Registrar Incidencia / Hallazgo | Error sin Solución |
| Error en Cuadro de Comisiones | Mantener opción | Registrar Incidencia / Hallazgo | Error en Cuadro de Comisiones |
| Auditoría Antifraude | Mantener opción | Registrar Incidencia / Hallazgo | Auditoría Antifraude |
| Cuadre Perfecto | Mantener opción | Revisar Pendientes | Cuadre Perfecto |
| Auditoría del Equipo | Mantener opción | Registrar Incidencia / Hallazgo | Auditoría del Equipo |
| Alerta Temprana | Mantener opción | Registrar Incidencia / Hallazgo | Alerta Temprana |

## Conservación de Funciones

- Estadísticas → Dashboard; adjudicación del premio mensual solo con fuente y decisión válidas.
- Todos los Registros → Registro de Clientes y Reportes. TikTok mantiene su opción específica y evidencia; no se absorbe como un simple filtro obligatorio de otro formulario.
- Archivo Mensual → fuera de esta etapa; datos y cierres históricos se conservan. No confundir con eliminar exportaciones o snapshots.
- Alertas → avisos/contadores dentro de módulos y Centro de Trabajo. Alerta Temprana de Marketing es una captura específica diferente de esa página genérica retirada.
- Grupos por DNI → Colaboradores, con jefe y vigencia; no otro catálogo paralelo por DNI.
- Historial de Cambios → historial contextual y trazabilidad del caso; incluir a Administración. Sin página independiente en esta etapa.

Las operaciones bancarias, POS, Link Pago y Pago Deuda de la base actual conservan su menú/permisos operativos. No se duplican como formularios de bonos.
