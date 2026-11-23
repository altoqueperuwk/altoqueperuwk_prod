# Administración — Cinco Bloques

Actualizado: 04/11/2026. Alcance global autorizado; nombres de opciones transversales a todos los roles.

| Bloque | Entrega | Estado |
| --- | --- | --- |
| 1. Accesos y Visión Global | Menú por permisos exactos, Centro de Trabajo, Dashboard por sede/rol/periodo, pendientes y revisión independiente. | Instalado y comprobado en desarrollo. |
| 2. Personal y Reglas | Colaboradores, cargos, equipos, asignaciones vigentes, asistencia, reglas históricas y parámetros. | Implementado e instalado en desarrollo; ver avance del bloque 2. |
| 3. Registros y Bonos | Revisión de capturas y fuentes operativas; Registro de Clientes, LIVE, Calificaciones, SafetyPay, Referidos, Llamadas, Tarjetas, Innovación y Marketing. | Implementado e instalado en desarrollo con SQL96; ver avance del bloque 3. |
| 4. Incidencias y Auditoría | Casos únicos, evidencia, descargos, decisiones independientes y consecuencias por rol; uniforme e indisciplina según pérdida previa del bono. | Implementado e instalado en desarrollo con SQL97; ver avance del bloque 4. |
| 5. Sueldos y Cierre | Preliquidación, aprobaciones, pagos, reversas, ajustes y cierre mensual; validación integral y manual. | Implementado e instalado en desarrollo con SQL98; ver avance del bloque 5. |

## Contrato Común

- Administrador es responsabilidad de gestión, sin tarifa económica propia inventada desde el PDF.
- Menú y cards llevan al mismo destino y usan el mismo permiso. Acceso global requiere rol administrativo activo y ruta asignada; no basta ocultar botones.
- Registrar, revisar y pagar conservan sus controles independientes. Los conteos no aprueban ni crean consecuencias.
- Un hecho genera un expediente, aunque tenga varias consecuencias; no duplicar multas o recompensas.
- Aplicar `compensaciones-ui`: cabeceras separadas, tokens semánticos, KPI sin gráficos añadidos, filtros y tabla compacta, acciones Untitled UI con tooltip.
- Consultas remotas paginadas; carga/error sin ceros ficticios. Las fuentes ausentes siguen pendientes, no se reemplazan con datos supuestos.

## Bloque 1 Entregado

Dashboard operativo exclusivo de Administración con filtros Sede, Rol y Periodo; indicadores de eventos, correcciones, liquidaciones por revisar y casos que requieren otro revisor. Un módulo no asignado no revela sus casos ni su contador. Los registros LIVE de seguimiento automático no se convierten en aprobaciones manuales.

Centro de Trabajo agrupado en Gestión de Personal, Revisar Registros, Control y Auditoría, Sueldos y Cierre, Consultar Resultados y Configuración. Solo aparecen destinos asignados; Campañas agrupa Videos/Recuperación y QR permanece en Calificaciones.

SQL94 instalado exclusivamente en desarrollo. Las pruebas sintéticas se revierten. No se cambiaron permisos reales, tarifas, periodos ni registros económicos.

En la comprobación inicial del bloque 1, la cuenta `administrador` no tenía acceso a Sueldos. Al retomar el bloque 5 ya tiene Sueldos y Cierres asignados; esta entrega no concede permisos nuevos.

## Bloque 2 Entregado

Colaboradores separa Personal y Equipos; permite consultar asignaciones a una fecha, abrir el historial y editar la ficha autorizada. El equipo se asigna expresamente por meses completos. Cambiar de jefe cierra la relación anterior y conserva la consulta histórica; ciclos y superposiciones se rechazan.

Configuración agrupa parámetros, cargos, bonos, metas, horarios y descuentos. Conserva edición versionada, referencias anteriores y snapshots efectivos; no se cambian tarifas por esta entrega. Asistencia mantiene importación/corrección y revisión independiente, incluyendo solicitudes sobre la propia jornada.

SQL95 corrige además la lista de rutas administrativas que aún heredaba el filtro ATC en SQL94. Solo devuelve permisos realmente asignados y refuerza su comprobación en RPC de Personal, Configuración y Asistencia. No se otorgaron permisos nuevos.

Siete grupos de pruebas SQL aprobados y revertidos antes de instalar. Ver [avance del bloque 2](../../avances/administracion-orquestacion-2-20261103.md).

## Bloque 3 Entregado

La revisión del detalle consulta permisos y fuentes al abrir el expediente. Muestra el bloqueo concreto, exige motivo para la decisión y vuelve a comprobar estado, versión y operación al guardar. Una consulta conjunta no concede permiso para decidir en módulos no asignados. Se impide la autoaprobación por autor, beneficiario o responsable y se protegen periodos/sueldos consolidados, también desde las RPC genéricas anteriores.

Registro de Clientes y LIVE conservan el motor automático, sin aprobación manual alternativa. Calificaciones exige Efectivización pagada o Pago Deuda final con comisión cobrada del mismo cliente; una reversa invalida la versión abierta. Innovación mantiene aprobación sin importe hasta implementación comprobada. Referidos, SafetyPay y Marketing conservan sus revisiones especializadas y condiciones económicas.

SQL96 tiene seis funciones y ocho grupos de pruebas transaccionales aprobados antes de instalar exclusivamente en desarrollo. Ver [avance, verificaciones y límites del bloque 3](../../avances/administracion-orquestacion-3-20261104.md).

## Bloque 4 Entregado

Reportes, Uniforme e Indisciplina comparten expediente, revisión independiente y descargo propio. El panel muestra efecto, fuentes y bloqueo; exige versión y motivo. La cronología distingue pérdida del bono y descuento posterior, conserva las tarifas y se aplica también a la simulación ATC. Reintentos no duplican capturas, envíos ni historial de voucher; un mismo concepto/responsable/operación no crea otro expediente.

Auditoría usa revisión especializada versionada y protección financiera. Control de Pagos mantiene 48 horas para cierre/voucher y conciliación independiente para Cuadre Perfecto, sin descuento por un estado pendiente. SQL97 y trece grupos de pruebas con rollback comprobados en desarrollo. [Avance del bloque 4](../../avances/administracion-orquestacion-4-20261104.md).

## Bloque 5 Entregado

Sueldos separa cálculo, revisión versionada independiente y registro del desembolso. Los pagos por sueldo/comisiones o total conservan saldos y referencias; reintentos idénticos no duplican pagos ni reversas. El importe aprobado permanece congelado; las diferencias posteriores se tramitan con ajustes y revisión independiente.

Cierre Mensual dispone de su catálogo mínimo propio, prevalidación versionada por período/política, confirmación, integridad del snapshot y reapertura motivada sin borrar historial. Las RPC anteriores de decisión y cierre quedan como delegados internos. Consultar no abre períodos automáticamente. Quince grupos SQL con fixtures revertidos antes de instalar SQL98 exclusivamente en desarrollo. [Avance y verificaciones del bloque 5](../../avances/administracion-orquestacion-5-20261104.md) y [manual breve](../../manuales/administracion-sueldos-cierre.md).

Los cinco bloques tienen implementación en desarrollo. Permanecen aceptación funcional por responsables, revisor suplente autorizado para conflictos, fuente externa auténtica de Pancake y puesta en producción. No se ejecutaron decisiones ni desembolsos reales para demostrar el bloque.
