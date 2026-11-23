# Marketing — Bloque 1: Accesos y Resultados Propios

Fecha: 03/11/2026, America/Lima. Desarrollo exclusivamente. Fuente: ESQUEMA 12, página 7 y [plan de tres bloques](../../archivo-historico/compensaciones/plan-implementacion-20261031/roles/marketing-tres-bloques.md).

## Perfil Validado

Cuenta marketing, rol 6, ficha MARKETING DEMO con datos personales de prueba, cargo DISENO_MARKETING, sede Lince, lunes–sábado 09:00–18:00 e inicio 03/11/2026. Cargo comprobado desde su asignación; no se creó otra cuenta ni se cambiaron credenciales.

## Resultado

- Menú: Centro de Trabajo, Dashboard y Asistencia. Dos cards personales equivalentes a sus destinos del menú.
- Dashboard: Seguimiento/Liquidado propios, filtros remotos y detalle paginado de nueve conceptos: Puntualidad, Video Viral, Innovación, Recuperación, Alerta Temprana, Referido, TikTok Live, Uniforme e Indisciplina. El catálogo clasifica; no adjudica premios ni sustituye sus reglas históricas.
- Asistencia: consulta de marcaciones y solicitud de corrección propias. Sin importar Excel, consultar otros colaboradores ni aprobar la solicitud.
- Usuario, colaborador, cargo y asignación activos/vigentes. Cargo distinto, vencimiento o permiso revocado deniegan la consulta.
- Seguimiento consolidado conserva los detalles aprobados. La proyección personal elimina snapshots, sueldo y datos internos ajenos.
- La ficha nueva aún no tiene jornadas consolidadas. El aviso explica esa ausencia; no se fabricaron marcaciones ni importes para quitarlo.

## Permisos y Diseño

La cuenta tenía asignaciones amplias de Compensaciones y reportes. Se conservaron sus filas de permisos; backend y frontend filtran por ruta exacta y perfil de esta etapa. Se deniega gestión global de colaboradores, incidencias, configuración, reportes/sueldos y capturas posteriores. El alias de Mis Bonos y Descuentos requiere Dashboard y lleva a su vista personal.

No se añadieron permisos bancarios, equipos, tarifas ni cuentas para depósito. Jefatura/Administración conservan la gestión laboral. Se reutilizan componentes Untitled UI y el contrato compensaciones-ui, con cabeceras separadas, tablas compactas, fechas y filtros mensuales.

## Verificación

SQL91 requiere SQL90. Seis funciones: helpers privados de perfil/rutas, contexto, navegación, catálogo y datos personales. Sin CREATE/ALTER TABLE; REVOKE para helpers nuevos y consulta DROP informativa al final, sin ejecutar DROP.

Ejecutor: scripts/marketing-bloque-1-development.cjs --apply. Destino de desarrollo fijado, respaldo de funciones/ACL y hash del SQL. Primero prueba en transacción y revierte los fixtures; después instala SQL91. Compara el hash de permisos antes/después.

Seis grupos de servidor: navegación propia; nueve conceptos/helpers privados; asistencia y corrección propias; cargo o permiso no vigente; detalle consolidado inmutable sin datos internos; contratos ATC/Pagos y rollback. No quedaron marcaciones, solicitudes ni liquidaciones de prueba.

Pruebas dirigidas de frontend: 96 aprobadas. Regresión completa: **1041 aprobadas, 14 omitidas, cero fallidas**, tmp/marketing-bloque-1-regresion.json. TypeScript y Vite compilaron; Vite conserva el aviso existente de tamaño de bundles.

Instalación final: [resultado](../ejecuciones/marketing-bloque-1-sql91-2026-11-03T20-51-52-728Z/resultado.json). Seis grupos de servidor aprobados, fixtures revertidos y permisos intactos. SHA256 coincidente con SQL91: eb1140aae8fa1a43457bb4ca7376dd5354e54e7519526aa7d136c2b575d85308.

DOM con la sesión real marketing: Centro con dos cards; sidebar General/Personal y Asistencia; catálogo de nueve conceptos; Dashboard con advertencia explícita de asistencia faltante; solicitudes/jornadas vacías propias. Acceso directo a Colaboradores terminó en 403. Se revisó escritorio, móvil 390×844 (documento y cuerpo con ancho 390) y temas oscuro/claro. Se restauraron tema oscuro y viewport original; queda abierto el Centro. La solicitud de corrección y conservación del detalle consolidado se probaron con fixtures revertidos, sin crear datos de asistencia reales.

Evidencias en [capturas](../../archivo-historico/refactorizacion_compensaciones/capturas/marketing-bloque-1-20261103): 01-centro.png, 02-menu.dom.txt, 03-asistencia.png, 04-acceso-denegado.png, 05-conceptos.dom.txt, 06-dashboard.png, 07-dashboard-mobile.png y 08-dashboard-light.png.

## Continuación

Bloque 2: Campañas de Marketing (Videos/Clientes Recuperados), Alerta Temprana, TikTok Live, Referidos e Innovación; capturas, evidencia y revisión independiente.

Bloque 3: condiciones económicas, atribución/acumulación, cronología laboral y pruebas integrales de pagos/reversas. Fuente de métricas y reglas pendientes conservan las aclaraciones del plan. Producción pendiente.
