> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# Plan de Implementación de Compensaciones

31/10/2026 · Al Toque Peru · **23 planes por opción, ocho roles del PDF y Administración**. Este paquete define el destino de la refactorización; no declara implementados los cambios.

Se mantiene el catálogo conocido del legacy: veinte opciones y tres ampliaciones del esquema. Los nombres son transversales y cada rol recibe solo las opciones, acciones y datos permitidos. Dashboard concentra seguimientos automáticos; Sueldos permanece administrativo. No se crea un menú por cada descuento o bono.

Avance de ejecución: [primer bloque ATC, 01/11/2026](../../avances/atc-20261101.md). Allí se distinguen cambios locales, SQL preparado y validaciones pendientes.

## Cómo Ejecutarlo

1. Leer [Contrato Transversal](../00-contrato-transversal.md): reglas, diseño Untitled UI, identidad/permisos, estados, datos y evolución SQL.
2. Seguir [Secuencia y Validación](../24-secuencia-y-validacion.md): dependencias, migración y pruebas de salida.
3. Implementar el archivo de la opción elegida; reutilizar el código citado y contrastar RPC desplegadas antes de modificar. Cada archivo incluye los nueve roles, conceptos, estructura legacy, frontend, backend y criterios verificables.

## Plan por Opción

| N.º | Opción / Plan | Rol Autorizado | Fase | Situación de Ruta |
| --- | --- | --- | --- | --- |
| 01 | [Dashboard](../01-dashboard.md) | Atención al Cliente; Jefe de Tienda; Facturación; Jefe Superior de Pagos; Operador de Alta Demanda; Encargada de Cartera Media; Asistente Virtual de Pagos; Diseño y Marketing; Administrador | F4 | Existente; consolidar aquí el resumen personal y funcional |
| 02 | [Estadísticas](../02-estadisticas.md) | Jefe de Tienda; Administrador | F3 | Ruta nueva propuesta; absorber la selección administrativa de Colaborador del Mes |
| 03 | [Asistencia](../03-asistencia.md) | Atención al Cliente; Jefe de Tienda; Facturación; Jefe Superior de Pagos; Operador de Alta Demanda; Encargada de Cartera Media; Asistente Virtual de Pagos; Diseño y Marketing; Administrador | F1 | Existente; homologar y separar consulta propia de gestión |
| 04 | [Sueldos](../04-sueldos.md) | Administrador | F4 | Ruta existente; etiqueta transversal Sueldos, sin acceso de usuarios ordinarios |
| 05 | [Colaboradores](../05-colaboradores.md) | Jefe de Tienda; Jefe Superior de Pagos; Administrador | F1 | Existente; ficha completa Admin y ficha operativa limitada para supervisores |
| 06 | [Calificaciones](../06-calificaciones.md) | Atención al Cliente; Jefe de Tienda; Jefe Superior de Pagos; Operador de Alta Demanda; Encargada de Cartera Media; Asistente Virtual de Pagos; Administrador | F2 | Existente; unificar Mi Enlace y QR y conservar tablas de operaciones vinculadas |
| 07 | [SafetyPay](../07-safetypay.md) | Atención al Cliente; Jefe de Tienda; Administrador | F2 | Existente; conservar ruta técnica y nombre de menú SafetyPay |
| 08 | [Referidos](../08-referidos.md) | Atención al Cliente; Jefe de Tienda; Facturación; Jefe Superior de Pagos; Operador de Alta Demanda; Encargada de Cartera Media; Asistente Virtual de Pagos; Diseño y Marketing; Administrador | F2 | Existente; conservar menú y trazabilidad de efectivizaciones adicionales |
| 09 | [Llamadas](../09-llamadas.md) | Atención al Cliente; Jefe de Tienda; Administrador | F2 | Existente; conservar captura simple y comisión pendiente legible |
| 10 | [Tarjetas Erróneas](../10-tarjetas-erroneas.md) | Atención al Cliente; Jefe de Tienda; Administrador | F2 | Existente; conservar nombre familiar aunque el concepto PDF sea Seguridad Tarjeta |
| 11 | [Todos los Registros](../11-todos-los-registros.md) | Atención al Cliente; Jefe de Tienda; Facturación; Jefe Superior de Pagos; Operador de Alta Demanda; Encargada de Cartera Media; Asistente Virtual de Pagos; Diseño y Marketing; Administrador | F2 | Existente; cambiar etiqueta Registro de Clientes por Todos los Registros; integrar canal TikTok |
| 12 | [Reportes de Penalidad](../12-reportes-de-penalidad.md) | Jefe de Tienda; Diseño y Marketing; Administrador | F3 | Existente; conservar ruta y renombrar menú Incidencias al nombre legacy |
| 13 | [Auditoría de Pagos](../13-auditoria-de-pagos.md) | Jefe de Tienda; Facturación; Jefe Superior de Pagos; Operador de Alta Demanda; Encargada de Cartera Media; Asistente Virtual de Pagos; Administrador | F3 | Existente; homologar nombre visible y ampliar alcance funcional de Pagos |
| 14 | [Cierre Mensual](../14-cierre-mensual.md) | Administrador | F5 | Existente; distinguir de cierre diario de carteras |
| 15 | [Archivo Mensual](../15-archivo-mensual.md) | Administrador | F5 | Ruta propuesta; reutilizar cierres/exportaciones sin duplicar el motor |
| 16 | [Alertas](../16-alertas.md) | Jefe de Tienda; Administrador | F4 | Ruta propuesta; reunir alertas existentes sin nuevo menú por incentivo |
| 17 | [Administración](../17-administracion.md) | Administrador | F0 | Existente; mantener nombre legacy y configuración versionada |
| 18 | [Grupos por DNI](../18-grupos-por-dni.md) | Administrador | F1 | Ruta propuesta; unificar resolución automática y excepciones de equipos |
| 19 | [Historial de Cambios](../19-historial-de-cambios.md) | Administrador | F0 | Ruta propuesta; reutilizar historiales existentes y cubrir todas las mutaciones |
| 20 | [Reportes](../20-reportes.md) | Facturación; Jefe Superior de Pagos; Administrador | F4 | Existente; separar reporte operativo y financiero por permiso |
| 21 | [Propuesta de Innovación](../21-propuesta-de-innovacion.md) | Atención al Cliente; Jefe de Tienda; Facturación; Jefe Superior de Pagos; Operador de Alta Demanda; Encargada de Cartera Media; Asistente Virtual de Pagos; Diseño y Marketing; Administrador | F2 | Existente; conservar ruta técnica y nombre transversal |
| 22 | [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md) | Facturación; Jefe Superior de Pagos; Operador de Alta Demanda; Encargada de Cartera Media; Asistente Virtual de Pagos; Administrador | F2 | Ruta propuesta; ampliación funcional del PDF, distinta de Cierre Mensual |
| 23 | [Marketing](../23-marketing.md) | Diseño y Marketing; Administrador | F2 | Ruta propuesta; ampliación con capturas reutilizadas y conversiones enlazadas |


## Menú Exacto por Rol

El número entre paréntesis cuenta destinos, no grupos ni permisos adicionales:

### Atención al Cliente (9)

[Dashboard](../01-dashboard.md) · [Asistencia](../03-asistencia.md) · [Calificaciones](../06-calificaciones.md) · [SafetyPay](../07-safetypay.md) · [Referidos](../08-referidos.md) · [Llamadas](../09-llamadas.md) · [Tarjetas Erróneas](../10-tarjetas-erroneas.md) · [Todos los Registros](../11-todos-los-registros.md) · [Propuesta de Innovación](../21-propuesta-de-innovacion.md)

Ámbito: **Propio**. Sin Sueldos, equipo ajeno, cierres, parámetros ni nóminas.

### Jefe de Tienda (14)

[Dashboard](../01-dashboard.md) · [Asistencia](../03-asistencia.md) · [Calificaciones](../06-calificaciones.md) · [SafetyPay](../07-safetypay.md) · [Referidos](../08-referidos.md) · [Llamadas](../09-llamadas.md) · [Tarjetas Erróneas](../10-tarjetas-erroneas.md) · [Todos los Registros](../11-todos-los-registros.md) · [Propuesta de Innovación](../21-propuesta-de-innovacion.md) · [Colaboradores](../05-colaboradores.md) · [Estadísticas](../02-estadisticas.md) · [Reportes de Penalidad](../12-reportes-de-penalidad.md) · [Auditoría de Pagos](../13-auditoria-de-pagos.md) · [Alertas](../16-alertas.md)

Ámbito: **Propio / Sede**. Ficha operativa del equipo; sin salarios, cuentas, credenciales, Sueldos ni cierres mensuales.

### Facturación (8)

[Dashboard](../01-dashboard.md) · [Asistencia](../03-asistencia.md) · [Referidos](../08-referidos.md) · [Todos los Registros](../11-todos-los-registros.md) · [Propuesta de Innovación](../21-propuesta-de-innovacion.md) · [Auditoría de Pagos](../13-auditoria-de-pagos.md) · [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md) · [Reportes](../20-reportes.md)

Ámbito: **Propio / Función**. Reportes operativos; sin nóminas ajenas, Sueldos, parámetros ni ejecución de pagos por este rol.

### Jefe Superior de Pagos (10)

[Dashboard](../01-dashboard.md) · [Asistencia](../03-asistencia.md) · [Calificaciones](../06-calificaciones.md) · [Referidos](../08-referidos.md) · [Todos los Registros](../11-todos-los-registros.md) · [Propuesta de Innovación](../21-propuesta-de-innovacion.md) · [Auditoría de Pagos](../13-auditoria-de-pagos.md) · [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md) · [Colaboradores](../05-colaboradores.md) · [Reportes](../20-reportes.md)

Ámbito: **Equipo / Cartera**. Equipo de Pagos operativo; sin salarios/cuentas de personal, Sueldos ni cierres mensuales.

### Operador de Alta Demanda (8)

[Dashboard](../01-dashboard.md) · [Asistencia](../03-asistencia.md) · [Calificaciones](../06-calificaciones.md) · [Referidos](../08-referidos.md) · [Todos los Registros](../11-todos-los-registros.md) · [Propuesta de Innovación](../21-propuesta-de-innovacion.md) · [Auditoría de Pagos](../13-auditoria-de-pagos.md) · [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md)

Ámbito: **Propio / Cartera**. Sin equipo administrativo, Sueldos, configuración ni nóminas.

### Encargada de Cartera Media (8)

[Dashboard](../01-dashboard.md) · [Asistencia](../03-asistencia.md) · [Calificaciones](../06-calificaciones.md) · [Referidos](../08-referidos.md) · [Todos los Registros](../11-todos-los-registros.md) · [Propuesta de Innovación](../21-propuesta-de-innovacion.md) · [Auditoría de Pagos](../13-auditoria-de-pagos.md) · [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md)

Ámbito: **Propio / Cartera**. Mismos permisos por función, identidades separadas; sin Sueldos ni administración.

### Asistente Virtual de Pagos (8)

[Dashboard](../01-dashboard.md) · [Asistencia](../03-asistencia.md) · [Calificaciones](../06-calificaciones.md) · [Referidos](../08-referidos.md) · [Todos los Registros](../11-todos-los-registros.md) · [Propuesta de Innovación](../21-propuesta-de-innovacion.md) · [Auditoría de Pagos](../13-auditoria-de-pagos.md) · [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md)

Ámbito: **Propio / Cartera**. Uniforme no aplica en home office. No crear importe de bono que el PDF deja por evaluar.

### Diseño y Marketing (7)

[Dashboard](../01-dashboard.md) · [Asistencia](../03-asistencia.md) · [Referidos](../08-referidos.md) · [Todos los Registros](../11-todos-los-registros.md) · [Propuesta de Innovación](../21-propuesta-de-innovacion.md) · [Marketing](../23-marketing.md) · [Reportes de Penalidad](../12-reportes-de-penalidad.md)

Ámbito: **Propio / Campaña**. Sin validar operaciones bancarias ni consultar salarios de otros; sin Sueldos o parámetros.

### Administrador (23)

[Dashboard](../01-dashboard.md) · [Estadísticas](../02-estadisticas.md) · [Asistencia](../03-asistencia.md) · [Sueldos](../04-sueldos.md) · [Colaboradores](../05-colaboradores.md) · [Calificaciones](../06-calificaciones.md) · [SafetyPay](../07-safetypay.md) · [Referidos](../08-referidos.md) · [Llamadas](../09-llamadas.md) · [Tarjetas Erróneas](../10-tarjetas-erroneas.md) · [Todos los Registros](../11-todos-los-registros.md) · [Reportes de Penalidad](../12-reportes-de-penalidad.md) · [Auditoría de Pagos](../13-auditoria-de-pagos.md) · [Cierre Mensual](../14-cierre-mensual.md) · [Archivo Mensual](../15-archivo-mensual.md) · [Alertas](../16-alertas.md) · [Administración](../17-administracion.md) · [Grupos por DNI](../18-grupos-por-dni.md) · [Historial de Cambios](../19-historial-de-cambios.md) · [Reportes](../20-reportes.md) · [Propuesta de Innovación](../21-propuesta-de-innovacion.md) · [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md) · [Marketing](../23-marketing.md)

Ámbito: **Global**. Acceso global no habilita autoaprobar beneficios propios ni borrar historial.

## Organización y Alias

Grupos propuestos de orientación, conservando los nombres de opción. La navegación de un perfil omite grupos vacíos:

| Grupo | Opciones |
| --- | --- |
| General | [Dashboard](../01-dashboard.md); [Estadísticas](../02-estadisticas.md) |
| Personal | [Asistencia](../03-asistencia.md); [Sueldos](../04-sueldos.md); [Colaboradores](../05-colaboradores.md); [Calificaciones](../06-calificaciones.md) |
| Registros | [SafetyPay](../07-safetypay.md); [Referidos](../08-referidos.md); [Llamadas](../09-llamadas.md); [Tarjetas Erróneas](../10-tarjetas-erroneas.md); [Todos los Registros](../11-todos-los-registros.md) |
| Control | [Reportes de Penalidad](../12-reportes-de-penalidad.md); [Auditoría de Pagos](../13-auditoria-de-pagos.md); [Cierre Mensual](../14-cierre-mensual.md); [Archivo Mensual](../15-archivo-mensual.md); [Alertas](../16-alertas.md) |
| Sistema | [Administración](../17-administracion.md); [Grupos por DNI](../18-grupos-por-dni.md); [Historial de Cambios](../19-historial-de-cambios.md); [Reportes](../20-reportes.md) |
| Bonos y Actividad | [Propuesta de Innovación](../21-propuesta-de-innovacion.md); [Cierre Diario de Pagos](../22-cierre-diario-de-pagos.md); [Marketing](../23-marketing.md) |


Las rutas técnicas no se renombran de forma masiva para parecerse a las etiquetas. Mantener compatibilidad:

| Acceso Anterior | Destino | Condición |
| --- | --- | --- |
| Mis Bonos y Descuentos; /compensaciones/mis-bonos-descuentos | Dashboard personal | Consulta propia, sin RPC de Sueldos. |
| /compensaciones/liquidaciones?vista=bonos-descuentos | Dashboard personal | Resolver alias antes de cargar página administrativa; no abrir Sueldos a ATC. |
| Puntualidad; Liderazgo; seguimiento personal Colaborador del Mes | Dashboard filtrado por concepto | Conservar motor/fuentes; no borrar datos. Administración adjudica premios en Estadísticas. |
| /compensaciones/otros-bonos/tiktok_live | Todos los Registros, canal LIVE | Preservar evidencia y atribución, no duplicar registro. |
| /atencion/mi-enlace-qr | Calificaciones, panel Mi Enlace y QR | Token y enlaces públicos válidos se conservan; renovar solo por acción autorizada. |
| Incidencias / Auditoría Activa / Configuración | Reportes de Penalidad / Auditoría de Pagos / Administración | Etiqueta transversal con ruta técnica compatible y guard propio. |
| Videos / Clientes Recuperados / Alertas Tempranas | Marketing / Marketing / Reportes de Penalidad o Alertas según función | Conversión conserva fuente; denuncia no es una penalidad confirmada. |


## Cobertura y Fuentes

Avance ATC: [segundo bloque, automatización, Dashboard e Innovación](../../avances/atc-bloque-2-20261101.md). Incluye diferencias entre implementación local e instalación y pendientes de cierre.

Estado vigente ATC: [cierre técnico en desarrollo](../../avances/atc-cierre-desarrollo-20261101.md). Instalación y programación verificadas; fuente Pancake real todavía no disponible, sin premios ficticios.

- 23 documentos funcionales + contrato común + secuencia + este índice: **26 archivos .md**, sin modificar aplicación ni datos.
- 124 filas económicas del levantamiento conservan Concepto, Rol, Tipo, Monto y Observación fuente, con definición adoptada, repartidas una sola vez por destino primario. Los seguimientos pueden consumirse en Dashboard sin crear nuevas tarifas.
- Referencias locales: [archivo-historico/outputs/roles-esquema-20261031/decisiones-mapeo-compensaciones.md](../../../archivo-historico/outputs/roles-esquema-20261031/decisiones-mapeo-compensaciones.md), [archivo-historico/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx](../../../archivo-historico/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx), [levantamiento_web_legacy/07_inspeccion_dom_scroll_y_modales.md](../../../levantamiento_web_legacy/07_inspeccion_dom_scroll_y_modales.md) y [PDF](C:/Users/Lenovo/Downloads/ESQUEMA%2012.pdf).
- La auditoría DOM previa fue de administrador, sin mutaciones; los planes no afirman validar las demás cuentas ni procesos económicos del legacy. Código local ≠ despliegue confirmado.

No hay preguntas de negocio nuevas dejadas como bloqueo: las inferencias adoptadas están marcadas. Datos auténticos faltantes, importes Por Evaluar y revisión independiente pendiente se manejan como estados explícitos, no se inventan para habilitar un pago.
