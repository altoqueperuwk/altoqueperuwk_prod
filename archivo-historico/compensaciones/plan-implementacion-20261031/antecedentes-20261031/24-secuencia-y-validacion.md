> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# Secuencia, Migración y Validación

Plan de ejecución · 31/10/2026. Leer primero el [Contrato Transversal](../00-contrato-transversal.md). Estos son trabajos futuros, no un reporte de cambios desplegados.

## Dependencias y Fases

| Fase | Trabajo | Salida Verificable |
| --- | --- | --- |
| F0 | Contrato común, Historial de Cambios y Administración | Identidad, perfiles funcionales, permisos, auditoría, versiones y catálogo de reglas. Sin fallback de rol ni escrituras al consultar. |
| F1 | Colaboradores → Grupos por DNI → Asistencia | Identidades/asignaciones/jornadas válidas y equipos resueltos; solicitudes y justificaciones auditadas. |
| F2 | Todos los Registros y capturas: Calificaciones, SafetyPay, Referidos, Llamadas, Tarjetas, Innovación, Cierre Diario, Marketing | Fuentes confiables, estados, vínculos, evidencias privadas e idempotencia; Marketing después del registro común. |
| F3 | Reportes de Penalidad, Auditoría de Pagos y Estadísticas | Revisión independiente, responsabilidad por caso y rankings con fuentes verificables. Sin sanción por denuncia pendiente. |
| F4 | Dashboard, Sueldos, Reportes y Alertas | Resumen coherente, detalle lazy, pagos administrativos segregados y exportaciones del ámbito. Sueldos incorpora adjudicación de Estadísticas. |
| F5 | Cierre Mensual → Archivo Mensual | Snapshot íntegro, inmutable y recuperable; ajustes posteriores trazables. |


Dentro de una fase respetar dependencias explícitas:

| Opción | Depende de |
| --- | --- |
| [Dashboard](../01-dashboard.md) | [Asistencia](../03-asistencia.md); [Colaboradores](../05-colaboradores.md); [Calificaciones](../06-calificaciones.md); [SafetyPay](../07-safetypay.md); [Referidos](../08-referidos.md); [Llamadas](../09-llamadas.md); [Tarjetas Erróneas](../10-tarjetas-erroneas.md); [Todos los Registros](../11-todos-los-registros.md); [Reportes de Penalidad](../12-reportes-de-penalidad.md); [Auditoría de Pagos](../13-auditoria-de-pagos.md); [Propuesta de Innovación](../21-propuesta-de-innovacion.md); [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md); [Marketing](../23-marketing.md) |
| [Estadísticas](../02-estadisticas.md) | [Asistencia](../03-asistencia.md); [Calificaciones](../06-calificaciones.md); [Todos los Registros](../11-todos-los-registros.md); [Reportes de Penalidad](../12-reportes-de-penalidad.md) |
| [Asistencia](../03-asistencia.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Grupos por DNI](../18-grupos-por-dni.md) |
| [Sueldos](../04-sueldos.md) | [Estadísticas](../02-estadisticas.md); [Asistencia](../03-asistencia.md); [Colaboradores](../05-colaboradores.md); [Calificaciones](../06-calificaciones.md); [SafetyPay](../07-safetypay.md); [Referidos](../08-referidos.md); [Llamadas](../09-llamadas.md); [Tarjetas Erróneas](../10-tarjetas-erroneas.md); [Todos los Registros](../11-todos-los-registros.md); [Reportes de Penalidad](../12-reportes-de-penalidad.md); [Auditoría de Pagos](../13-auditoria-de-pagos.md); [Propuesta de Innovación](../21-propuesta-de-innovacion.md); [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md); [Marketing](../23-marketing.md) |
| [Colaboradores](../05-colaboradores.md) | [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Calificaciones](../06-calificaciones.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [SafetyPay](../07-safetypay.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Grupos por DNI](../18-grupos-por-dni.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Referidos](../08-referidos.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Llamadas](../09-llamadas.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Tarjetas Erróneas](../10-tarjetas-erroneas.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Todos los Registros](../11-todos-los-registros.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Reportes de Penalidad](../12-reportes-de-penalidad.md) | [Asistencia](../03-asistencia.md); [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Grupos por DNI](../18-grupos-por-dni.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Auditoría de Pagos](../13-auditoria-de-pagos.md) | [Colaboradores](../05-colaboradores.md); [Todos los Registros](../11-todos-los-registros.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Cierre Mensual](../14-cierre-mensual.md) | [Sueldos](../04-sueldos.md); [Reportes](../20-reportes.md) |
| [Archivo Mensual](../15-archivo-mensual.md) | [Cierre Mensual](../14-cierre-mensual.md); [Historial de Cambios](../19-historial-de-cambios.md); [Reportes](../20-reportes.md) |
| [Alertas](../16-alertas.md) | [Reportes de Penalidad](../12-reportes-de-penalidad.md); [Auditoría de Pagos](../13-auditoria-de-pagos.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md); [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md) |
| [Administración](../17-administracion.md) | [Historial de Cambios](../19-historial-de-cambios.md) |
| [Grupos por DNI](../18-grupos-por-dni.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Historial de Cambios](../19-historial-de-cambios.md) | Contrato común / base transversal |
| [Reportes](../20-reportes.md) | [Reportes de Penalidad](../12-reportes-de-penalidad.md); [Auditoría de Pagos](../13-auditoria-de-pagos.md); [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Propuesta de Innovación](../21-propuesta-de-innovacion.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md) | [Colaboradores](../05-colaboradores.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |
| [Marketing](../23-marketing.md) | [Colaboradores](../05-colaboradores.md); [Todos los Registros](../11-todos-los-registros.md); [Administración](../17-administracion.md); [Historial de Cambios](../19-historial-de-cambios.md) |


Historial es fundamento y continúa con cada módulo; la fase F0 no implica terminar de registrar eventos de funciones que aún no existen. Autorización y diseño común se fijan antes de migrar el menú; cada módulo se habilita solo con servidor seguro. Se permite implementar componentes visuales en paralelo a contratos estables, sin publicar rutas parcialmente autorizadas.

## Migración Controlada

1. Tomar inventario de contratos reales, firmas SQL instaladas, permisos y volumen de datos en ambiente de pruebas. El código de referencia no demuestra versión en servidor. Conservar cambios locales ajenos a este plan.
2. Respaldar y comparar identidades, cargos, asignaciones, periodos y referencias. Cuentas genéricas/dummy no son fichas laborales; marcar discrepancias sin fabricar DNI o fechas.
3. Crear evolución compatible y versionada: campos/tables nuevos con valores desconocidos explícitos; transformación idempotente; restricciones tras validar anomalías. Cambios estructurales solo junto al CREATE de su tabla.
4. Comparar resultados actuales/objetivo en lectura paralela con misma fuente y periodo. Explicar variaciones por regla/vigencia; no corregir silenciosamente importes ya cerrados ni convertir Pendiente en cero.
5. Migrar menú/aliases sin borrar fuentes: comprobar cada acceso antiguo del índice y que nunca atraviese un módulo administrativo desde perfil personal.
6. Habilitar por capacidad funcional/perfil con feature flag si la arquitectura lo permite. Ante fallo, deshabilitar nueva entrada/consulta y conservar esquema compatible; no revertir eliminando movimientos confirmados. Evidencias de almacenamiento conservan referencia y permisos.
7. Publicación posterior con revisión de resultados, respaldo, auditoría y pruebas. Este paquete no autoriza pagos ni mutaciones del legacy en producción.

## Matriz Mínima de Pruebas

| Área | Casos Obligatorios | Resultado |
| --- | --- | --- |
| Roles | Nueve perfiles, URL directa/RPC/IDs manipulados/exportación/storage; perfil sin cargo y ficha ajena | Denegación segura sin fuga de campos; menús del índice exactos. |
| Segregación | Decisor es beneficiario, autor o implicado; misma sede; Admin propio | Escala a revisor autorizado independiente; nunca autoaprobación. |
| Clientes/LIVE | DNI existente; doble alta simultánea; editar documento tras validación; respuesta antigua | Unicidad atómica; validación actual y guardado coherentes; evidencia LIVE preservada. |
| Siete días | Pago en alta, exactamente +168h, +168h+1s; varias operaciones | Dos primeros límites elegibles, último no; una captación, no N comisiones. |
| Pago Deuda | Pasos previos vs paso4 cobro de comisión; pendientes/cancelados | Solo final real habilita; estado operativo separado del bono. |
| Calificaciones | Varias operaciones; general/preferencial/POS/Link; estrellas3/4/5 | S/2 una vez solo en elegibles, no multiplicar; QR seguro y privado segregado. |
| SafetyPay | 79.99/80/99.99/100%; sede origen vs operador; caso chats pendiente/confirmado | Bolsa comercial al80%; jefe200 al100% con condición propia; sin cuotas ni doble bolsa. |
| Liderazgo | Cuatro subordinados, uno incumple; equipo válido sin grupo manual; pagos en misma sede | S/90 y explicación individual; equipo automático comercial; Pagos excluido. |
| Puntualidad | 09:05/09:06, turno especial, justificación pendiente, Virtual remoto | Tolerancia/6min correctos por tarifa; sin minuto Virtual o uniforme remoto. |
| Premios del Mes | Pancake ausente; empate; dos criterios mismo ganador | Revisión por fuente faltante; bolsa100 por criterio, reparto exacto y hasta200 al mismo ganador. |
| Incidencias | Duplicado por dos reporteros; mismo dato en ErrorManual/Datos; uniforme primer/recurrente | Un caso/mismo hecho sin doble cargo; revisión independiente y recurrencia acreditada. |
| Porcentajes | 1/2/3errores; fraude confirmado; error crítico sin base | 30/60/90 único; reemplazo sobre misma base; dato faltante no inventa descuento. |
| Innovación/Marketing | Aprobación sin implementación; jefe tope; umbrales incompletos; recuperación60d | Sin pago prematuro; topes correctos; &gt;60 estricto y atribución previa. |
| Cierre Diario | Dos envíos; multa por varios vouchers; caída justificada; cuota mensual | Sin duplicado; una jornada/causa; caso revisado; CuadrePerfecto mensual único. |
| Cierre Mensual | Dos cierres simultáneos; cambio tarifa; reversa posterior; JSONalterado | Snapshot íntegro e idempotente; ajuste en periodo abierto; importación inválida rechazada. |
| Rendimiento | Tabla/detalle con volumen representativo y cambios rápidos de filtros/usuario | Sin N+1 ni respuestas obsoletas; medir p95 objetivo inicial&lt;=2s, corregir consultas si falla. |
| UI | 1920/1440/1207/1013/862/390/360, claro/oscuro, teclado/reducedmotion | Panels/labels/iconos/tablas consistentes; no overflow de página ni dígitos partidos. |


Para SafetyPay añadir prueba de reparto: S/300 entre tres participantes comerciales válidos = S/100 cada uno; al100% el jefe conserva esa cuota y suma su S/200 personal cuando no hay descuido confirmado. Un pendiente no anula definitivamente y no transfiere ese candado a los ATC.

## Automatización y Revisión

- Pruebas de dominio y contratos para cálculos, deduplicación, transiciones, permisos y concurrencia. Pruebas SQL sobre datos de prueba dentro de transacciones/entorno aislado; nunca comprobar un pago haciendo un pago real.
- Pruebas de integración de evento de operación pagada → evaluación → Dashboard → Sueldos → Cierre/Archivo; reversa y evento repetido incluidos.
- En frontend ejecutar npm test y npm run build al implementar; añadir pruebas útiles para comportamiento nuevo, no snapshots de clases CSS que repiten la implementación.
- Revisar por DOM y visualmente cada composición con datos representativos, vacíos, errores y nombres largos. Separar evidencia visual de verificación económica.
- Guardar resultados por módulo: entorno/versión, datos de prueba, esperado/obtenido y limitaciones. Un build correcto no prueba permisos SQL; una tabla verde no prueba desembolso.

## Cierre del Trabajo de Implementación

- [ ] Los 23 destinos tienen acceso y nombre coherentes; ningún rol obtiene opciones solo por compartir nombre de banco o sede.
- [ ] Las 124 filas económicas tienen tarifa/condición y fuente; Por Evaluar y datos faltantes quedan explícitos, no abonados automáticamente.
- [ ] Se retiraron menús redundantes preservando alias, histórico y fuentes; Dashboard responde a seguimientos sin exponer Sueldos.
- [ ] Backend protege todas las consultas/mutaciones/exportaciones/storage y no hay autoaprobación.
- [ ] Cálculos de frontera, concurrencia, reversas, vigencia y cierre aprobados con evidencia.
- [ ] Diseño Untitled UI revisado por perfil y tamaño; formulario inline y acciones compactas según plan.
- [ ] Migración probada, comparación de importes explicada y reversión compatible documentada.
- [ ] Archivos SQL modificados cumplen AGENTS.md y entrega por archivo/función; despliegue identificado por separado.

## Alcance de la Entrega Documental Actual

Se generaron y verificaron estructura, referencias locales, vínculos Markdown, cobertura de catálogo/roles y distribución de las 124 filas. No se ejecutaron pruebas funcionales, build, mutaciones SQL o inspección nueva del legacy como parte de esta redacción. Queda trabajo de implementación y validación real descrito arriba, no una promesa de resultados ya comprobados.
