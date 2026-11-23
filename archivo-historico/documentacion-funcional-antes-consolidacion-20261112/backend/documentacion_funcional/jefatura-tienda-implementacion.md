> Plan de trabajo actualizado el 02/11/2026: [02-jefe-de-tienda.md](../../refactorizacion_compensaciones/plan-implementacion-20261031/roles/02-jefe-de-tienda.md). El cuerpo siguiente conserva su contexto y evidencia histórica; las inferencias o menús anteriores no sustituyen el nuevo contrato, las páginas específicas ni las responsabilidades acordadas. Esta nota no declara nuevos cambios desplegados.

# Jefe de Tienda — implementación de responsabilidades

Referencia: **ESQUEMA 12.pdf, página 3**. Implementación de desarrollo del 29/10/2026. El rol de sistema es `id_rol=3` y la asignación laboral utiliza `JEFE_TIENDA`; no se deducen relaciones de liderazgo únicamente por compartir sede.

## Navegación y alcance

| Grupo | Opciones |
| --- | --- |
| Mi Sede | Responsabilidades y Pendientes, Equipo de Mi Sede, Asistencia y Correcciones, Calificaciones |
| Registros | Registro Nuevo y Efectivización, Llamada / Contacto, Referidos, Seguridad Tarjeta |
| Bonos | Puntualidad y Disciplina, Bono Liderazgo, Meta de Sede SafetyPay, Aporte e Innovación Operativa, TikTok Live, Mis Bonos y Descuentos |
| Supervisión | Auditoría Activa, Incidencias de Mi Sede, Revisión del Equipo |

Los menús se proyectan desde permisos activos del servidor. La migración 64 agrega las dependencias faltantes únicamente a jefes que ya tenían Compensaciones: panel de responsabilidades, clientes nuevos, auditoría activa y resumen propio. Retira opciones administrativas o de otros cargos. La consulta propia no admite otro usuario ni otra sede como parámetros.

Administración conserva configuración, fichas laborales, importación de asistencia, publicación de matrices, asignación explícita de equipos de liderazgo, liquidaciones, cierres y pagos. El jefe consulta su equipo y revisa registros ATC de su sede. No resuelve ingresos propios, registros creados por él ni incidencias donde participa como reportante o responsable. Los referidos continúan sujetos a aprobación administrativa.

## Conceptos del PDF

Las cifras de esta tabla son referencias documentales. Los cálculos consumen la configuración efectiva por fecha y colaborador del motor existente, o versiones publicadas cuando no hay snapshot efectivo; el frontend no fija estas tarifas.

| Concepto | Referencia PDF | Fuente y tratamiento |
| --- | --- | --- |
| Puntualidad y disciplina | S/70 | Asistencia consolidada y correcciones aprobadas; uniforme e indisciplina confirmados pueden retirar el bono. |
| Meta de sede SafetyPay | S/200 | Operaciones pagadas de la sede, 100% de meta mensual y ausencia de descuido de chats confirmada con evidencia. Cuotas, respuestas, margen y filtrado quedan fuera de la evaluación. Reportes pendientes mantienen revisión; abandono confirmado impide el bono. Ver safetypay-meta-jefatura-chats.md. |
| Aporte e innovación operativa | S/50 | Propuesta propia sustentada y aprobación independiente. Se controla el tope conjunto con meta, configurado en la matriz. |
| Atención/registro presencial | S/0.30 | Línea automática por calificación propia aprobada. Se mantiene separada de la comisión por estrellas y se evita duplicar un registro presencial manual histórico. |
| Liderazgo | S/30 por subordinado | Equipo explícito y resultado confirmado del mes pactado; conserva el flujo aprobado de mes anterior. No hay registro manual del premio. |
| Registro nuevo y efectivización | S/0.30 | Cliente creado por el jefe y primera operación final pagada dentro de 168 horas. Conserva validación de documento, edición condicionada y estados operativos separados del bono. |
| Atención presencial calificada | S/2 | QR/enlace propio, 4/5 estrellas y operación elegible enlazada por DNI. Efectivización general a 1%/2% sin mínimo fijo o Pago Deuda final; revisión independiente. |
| Auditoría activa | S/1 | Incidencia con cliente/operación y sustento; revisión independiente. Reutiliza la recompensa al reportante y evita crear un segundo premio por el mismo hecho. |
| Llamada / contacto | S/0.20 | Registro propio y revisión independiente; supervisión de llamadas del ATC de la sede. |
| Referido | 0.40% | Operación elegible a tasa 1%, referencias únicas y aprobación administrativa. |
| TikTok Live | S/0.30 | Cliente nuevo con captura de origen, operación final pagada en siete días y validación independiente de cuota de sede para Jefatura. |
| Tardanza | S/0.70 por minuto | Cálculo de asistencia desde la tarifa configurada, sin duplicar la jornada como incidencia manual. |
| Error de supervisión | S/2 | Incidencia atribuida y sustentada al jefe; no replica automáticamente cada falta de un ATC. |
| Abandono de chat solidario | S/2 | Reporte sustentado de más de 20 minutos y revisión independiente. |
| Queja tardía / omisión de reporte | S/50 | Incidencia con evidencia y decisión administrativa. |
| Falta de uniforme de Jefatura | S/20 por día | El primer hecho que retira puntualidad no se vuelve a cobrar como multa; descuentos posteriores y deduplicación diaria. |
| Error en cuadro de comisiones | 30/60/90% | Hechos confirmados del mes y un único tramo sobre comisiones, según configuración; no se suman porcentajes por cada incidente. |
| Indisciplina recurrente activa | S/15 | Hechos posteriores a la pérdida de puntualidad, sustentados y confirmados. |

Las reglas comerciales almacenadas identifican la tasa y el mínimo de comisión, pero no contienen una etiqueta universal fiable para toda tarifa preferencial/comunidad. La revisión de Calificaciones debe contrastar esa condición comercial; no se infiere del nombre de la comunidad ni se inventa esa información.

## Presentación

Se reutiliza la skill `compensaciones-ui`: títulos y paneles aprobados, KPI de dos superficies con una sola cabecera, filtros separados del contenido, tablas compactas, estados con pills, DNI sin pill y antes de Cliente, fecha/hora en líneas separadas y acciones con iconos Untitled UI y tooltip. Calificaciones distingue mis respuestas de las de la sede. El jefe mantiene su QR propio y sólo adjunta operaciones a sus respuestas pendientes.

## Datos pendientes de administración

En desarrollo la versión de origen estaba en **BORRADOR**, pero el sistema ya tenía configuración efectiva guardada por administración. Se respeta ese contrato de SQL22: el panel y los cálculos consultan los snapshots efectivos por fecha, sin publicar ni cambiar la versión de origen. Cuando faltan tanto una configuración efectiva como una versión publicada, el panel sólo presenta referencias del borrador con advertencia.

`jefe_norte` y `jefe_miraflores` no tenían colaborador vinculado. Si tienen permiso de entrada, se informa ficha pendiente; sin permiso, se deniega el acceso. Los flujos personales fallan de forma cerrada. No se crean fichas, salarios, equipos o publicaciones por conjetura.

El sueldo base del PDF es S/1,500; se mantiene su tratamiento en el motor existente según la asignación y matriz publicada. Un bono habilitado o una simulación no equivale a un desembolso.

## Instalación y verificación

El ejecutor `refactorizacion_compensaciones/scripts/jefatura-development.cjs` exige destino `development`. Instala primero helpers nuevos, después únicamente las definiciones de funciones afectadas y finalmente la migración de permisos. Respalda las definiciones anteriores. La ejecución normal revierte la transacción; `--apply-development` conserva funciones y permisos después de revertir fixtures y comparar los registros económicos iniciales y finales.

No se deben ejecutar archivos antiguos completos para actualizar una sola función. Los generadores `DROP FUNCTION IF EXISTS ...` al final de cada fuente son inventarios de firmas; no eliminan funciones por sí mismos. Esta implementación no añade tablas ni columnas y no modifica producción.

## Resultado de verificación

- Build de Vite y TypeScript aprobados. Se conserva el aviso de tamaño del bundle; no impide compilar.
- Suite de Compensaciones: 706 pruebas aprobadas y 14 omitidas por sus condiciones de ejecución. Tras los últimos cambios, grupos focalizados de 51 y 29 pruebas también aprobados; no se suman esos grupos porque comparten casos.
- Pruebas de contratos SQL/cronología: 27 aprobadas.
- PostgreSQL de desarrollo: 24 verificaciones aprobadas, con aplicación de funciones y permisos y reversión de fixtures. Incluyen límites de sede, autorresolución, contratos ATC, QR, SafetyPay, comisión presencial, cuota TikTok, cronología de descuentos, escala mensual, ajuste manual identificado y tope de meta/innovación.
- Evidencia de ejecución: [reporte PostgreSQL](D:/empresa/altoqueperuwk_prod/refactorizacion_compensaciones/ejecuciones/jefatura-2026-10-29T16-25-08-348Z/report.json), [suite de regresión](D:/empresa/altoqueperuwk_prod/tmp/jefatura-suite-verified.log), [últimos formularios/acciones](D:/empresa/altoqueperuwk_prod/tmp/jefatura-ultimas-tests.log), [últimos paneles](D:/empresa/altoqueperuwk_prod/tmp/jefatura-paneles-final.log).
- Navegador con `jefe_lince`: menú por responsabilidades, panel de sede, calificaciones propias/equipo y QR propio, Auditoría Activa compacta, SafetyPay de Lince, resumen económico propio y denegación de Configuración. No se guardaron aprobaciones, sanciones ni pagos reales desde la UI.

[Resumen de cada archivo y función SQL afectada](D:/empresa/altoqueperuwk_prod/backend/documentacion_funcional/jefatura-cambios-sql.md).

Los equipos explícitos de liderazgo, las fichas faltantes y la aprobación de evidencia externa son datos de administración; no se fabricaron durante esta implementación.
