# Reglas y Flujos Vigentes

## Modelo compartido

Una opción conserva nombre y presentación entre roles. El rol y los permisos cambian el alcance y las acciones. El menú no concede autorización: las RPC también deben comprobar usuario, sede, estado, versión y separación de funciones.

Roles identificados en `shared/compensacion-perfil.ts`: ATC 4, Jefe de Sede 3, Facturación 5, Pagos 2 y Marketing 6. Administración se resuelve mediante `isAdministrator` del proveedor de autenticación. No asumir que cualquier administrador tiene flag superadmin.

Registrar, cumplir condiciones, aprobar y pagar son etapas distintas. Una operación pagada puede habilitar la evaluación del bono; la aprobación administrativa y el desembolso en Sueldos siguen separados. Las tarifas proceden de configuración vigente, no de constantes visuales. Periodos y sueldos consolidados conservan sus fuentes/snapshots y protecciones.

## Captación y comisiones

| Opción | Flujo acordado |
| --- | --- |
| Registro Nuevo | Alta nueva atribuida al usuario, incluyendo los orígenes operativos habilitados. Seguimiento de primera operación final pagada dentro de 168 horas. Efectivización y Pago Deuda final son fuentes; Pago Deuda requiere su etapa final de comisión cobrada. |
| TikTok Live | Registro LIVE con captura obligatoria. Si el cliente es nuevo también aparece en Registro Nuevo con su canal. Cada concepto tiene decisión y comisión independientes. |
| Referidos | Cliente nuevo o existente, declaración manual de monto/banco. Coincidencia por cliente, banco, importe, efectivización pagada al 1% y plazo de 168 horas. Excluye Pago Deuda, POS y Link. Coincidencias ambiguas requieren revisión. Una operación no remunera dos veces el mismo concepto Referido. |

Referencia acordada para ATC: Registro S/0.70, TikTok S/0.70 y Referido 0.40% del monto, siempre mediante las reglas vigentes. Registro no suma S/1.40 en su propia columna. Sueldos puede recibir dos conceptos distintos aprobados. Marketing permite acumular Recuperación, Referido y TikTok con evidencia/atribución válida sin duplicar el mismo concepto. En Pagos, Registro Nuevo se atribuye al gestor conforme al flujo propio de ese rol.

Una operación pendiente no habilita comisión. El vencimiento sin pago válido bloquea el cumplimiento; las reversas y cambios de fuente deben reevaluarse conservando el historial. La regularización retrospectiva no se debe ampliar por inferencia: revisar el contrato específico vigente antes de admitirla.

## Otras opciones

| Opción | Definición y límites |
| --- | --- |
| Atención Calificada | Respuestas del cliente mediante enlace/QR integrados en la pantalla. ATC vincula operaciones del mismo DNI: Efectivización o Pago Deuda final. Agregar pasa a Visualizar al guardar. Sin input de conversación Pancake. La revisión aplica requisitos y tarifa vigentes. |
| Llamadas | Captura limpia de documento/nombre/celular. Evidencia por enlace dejó de ser obligatoria; mantener historial y revisión independiente. No concede a ATC las RPC administrativas de edición/anulación. |
| Tarjetas Erróneas | Detección sustentada y trazabilidad operativa; admite evidencia privada adjunta y URL histórica. Un intento bloqueado puede revisarse sin operación pagada cuando el contrato lo permite. No retirar requisitos económicos por simplificar UI. |
| Propuesta de Innovación | Título y descripción obligatorios, fecha con hora automática. Usuario propio implícito. Borrador permite acciones autorizadas de enviar, editar y eliminar con confirmación. Aprobación no habilita comisión hasta comprobar implementación. |
| SafetyPay | Captura registra en Interbank/SafetyPay. ATC ve su sede; edición y eliminación solo en estado pendiente y con autorización del servidor. Meta de bono: 100% mensual y ausencia de descuido de chats confirmada. Reporte pendiente queda En Revisión; confirmado puede dejar No Aplica. Cuotas de mensajes/respuestas, margen y filtrado están fuera hasta aclaración. Solicitar Revisión y Resultado de Revisión están dentro de Meta Sede. |
| Puntualidad/Disciplina | Asistencia e incidencias confirmadas alimentan evaluación. Uniforme e indisciplina: primer hecho pierde bono mensual, hechos posteriores descuentan según rol/regla; no descontar todos los hechos sin evaluar cronología. |
| Liderazgo | Seguimiento automático por subordinado vigente de la sede; muestra persona, causa y fecha. Un incumplimiento afecta su aporte, no necesariamente todo el equipo. Pendientes/incompletos quedan Por Evaluar. Seguimiento provisional y bono confirmado del periodo de cierre son distintos. |
| Dashboard | Resumen personal de bonos, comisiones y descuentos por concepto; no confundirlo con Sueldos. Falta de asistencia consolidada no debe ocultar todos los demás conceptos válidos. |
| Centro de Trabajo | Accesos rápidos a las mismas rutas autorizadas del menú, con búsqueda integrada. Dashboard primero y Asistencia después; sin separación redundante entre registrar y consultar. |

## Incidencias, responsabilidades y pagos

Colaboradores (07/11): el usuario vinculado se elige al crear y es inmutable al editar, incluso sin historial operativo. Nombre y otros datos autorizados siguen editables. Las cuentas de deposito se gestionan desde Compensacion mediante popup con borrador; se confirman atomicamente con Guardar de la ficha. Quitar una cuenta existente exige confirmacion y la inactiva sin borrar historial de pagos. Motivo de Cese usa el campo compacto ampliable compartido con Notas de Referidos.

Un hecho tiene una incidencia trazable aunque afecte a asesor, jefe y detector. Registrar no equivale a aprobar/descontar. La gestión de penalidades de Jefatura corresponde a Administración; ver el alcance PDF aprobado al final de este documento. Las detecciones operativas de Facturación/Pagos siguen contratos propios, no una jerarquía de aprobación circular.

Pagos: límite acordado de dos días para cierre diario y entrega de vouchers. Cuadre Perfecto requiere conciliación independiente; Descuadre exige discrepancia sustentada, no una inferencia desde texto libre. Revisar SQL90 y el plan de Pagos para detalles temporales implementados.

Desde el 08/11, el período vigente se prepara automáticamente por el reloj de America/Lima, sin administrador conectado: tarea horaria (incluye 00:00) y respaldo al consultar Sueldos, Cierre o seguimiento personal. Solo crea el mes actual faltante como ABIERTO, con apertura_automatica=true y sin actor humano. Nunca reabre ni modifica períodos existentes, ni crea meses futuros por consultar sus filtros. Crear el período no calcula, aprueba, paga ni cierra; esas acciones siguen siendo explícitas y autorizadas. Sueldos ya no muestra Abrir Período. Esta decisión sustituye la apertura manual como requisito operativo.

Sueldos y Cierre son funciones administrativas: simulación/cálculo, revisión, aprobación, pago, reversa, ajuste y cierre conservan fuentes y control de versiones. Una mejora visual no debe abrir delegados internos antiguos ni permitir modificar periodos cerrados.

## UI aprobada

Popups (07/11): cabecera y pie separados del cuerpo, titulo compacto `text-sm font-medium text-primary` sin icono decorativo; cierre X y Escape, Cancelar/Guardar en pie con sus iconos. Reutilizar `compensacion-dialog-chrome.tsx` con CompensacionSurface. Pilotos: Editar Colaborador y Editar Cliente; aplicar en futuras homologaciones sin asumir que ya se migraron todos los popups.

Leer AGENTS.md y la skill `C:/Users/Lenovo/.codex/skills/compensaciones-ui/SKILL.md`. Llamadas es referencia de limpieza y Registro Nuevo de paneles en dos capas.

- Título principal sin subtítulo; explicaciones de concepto/tipo/monto/condición en ayuda breve bajo demanda.
- KPI y cabeceras: `text-xs font-medium text-tertiary`; contenido frontal `bg-primary`, cabecera `bg-secondary` y bordes superpuestos. Alturas coherentes.
- Capturas ATC: documento simple 9 rem (144 px), documento con DNI/CE integrado 12 rem (192 px), sin encogerse; filas flexibles por ancho real del contenido; una sola línea cuando caben campos y acciones, sin esperar a 2xl. Fecha de registro ocupa 10 rem (160 px) desde sm, sin crecer para rellenar espacio; en móvil ocupa el ancho disponible. Conservar mínimos legibles para nombre/descripción y permitir nuevas filas cuando no quepan. Los campos de contenido crecen para ocupar el ancho disponible; acciones agrupadas al extremo derecho incluso cuando pasan a otra fila, sin invertir el orden de lectura. No aplicar este ancho automáticamente a filtros ni a popups de edición.
- Captura frecuente inline; Guardar/Cancelar y Borrador cuando proceda. Adjuntar abre popup, sin dropzone en el formulario principal.
- Acciones con `ButtonUtility`, iconos Untitled UI, tooltip, tamaño xs y `compensationTableActionClass`. Aprobar/rechazar directamente, sin modal ni nota obligatoria; notas independientes. Editar abre formulario y eliminar confirma.
- Documento y Cliente separados, documento sin pill ni dígitos partidos. Fecha y hora en líneas distintas sin coma. Estados con pill; montos legibles.
- Guardar Save01, Cancelar/Limpiar XClose, Actualizar RefreshCw01. Guardar/Limpiar/Actualizar primarios; Cancelar secundario.
- Periodo mensual de Lima sincroniza Desde/Hasta. Filtros y paginación remotos. Confirmación de guardado por toast.
- Criterio del 07/11 para los refinamientos: los mensajes de resultado de acciones con botones se muestran mediante las alertas flotantes existentes (`useToast`), sin avisos persistentes dentro del panel. Mantener los estados de carga, errores de carga con reintento y confirmaciones que requieren una decisión del usuario.
- Registro Nuevo valida documento completo automáticamente; no trasladar esa regla a otros flujos sin revisar su contrato.

## Reinicio global de desarrollo

Decisión vigente del 07/11: conservar todos los clientes y su historial previo, pero desvincular su usuario registrador (`tb_cliente.id_usuario = NULL`) cuando ese usuario tenga ficha en Compensaciones. Registro Nuevo lee esa atribución directamente del catálogo, por lo que vaciar eventos/atenciones no basta. Mantener las atribuciones de usuarios sin ficha, documentos y fechas de alta; el trigger agrega un snapshot de desvinculación sin borrar el historial anterior. Esta decisión sustituye la conservación de la atribución indicada antes. El script 07 mantiene su candado real de desarrollo, limpia operaciones/cajas y datos operativos de Compensaciones, y conserva colaboradores/configuración. Modificarlo no implica ejecutarlo contra datos reales.

Dashboard personal, tardanza (08/11): Cantidad representa minutos del motor, con unidad visible. Su detalle muestra únicamente asistencias propias que sustentan ese concepto y los mismos filtros/importes, por fecha real. No usar columnas de clientes/operaciones ni fecha del primer día del mes para estas jornadas. En LIQUIDADO conservar snapshots; horarios no guardados se muestran como ausentes, sin reconstruirlos desde asistencia actual.

Pills responsivos (08/11): el componente base de badges limita el ancho al contenedor y permite etiquetas de varias líneas. Mantiene texto completo, color y borde redondeado; iconos/puntos/imágenes/acciones conservan su tamaño. No invadir columnas vecinas ni sustituir estados largos por elipsis. Se aplica globalmente a sus variantes compartidas.

Equipo operativo de Jefatura (09/11, SQL109): la visibilidad adicional usada por catálogos, colaboradores y otros consumidores procede de asignaciones activas vigentes de la misma sede, sin exigir tb_compensacion_equipo_liderazgo. Seleccionar la última asignación antes de comparar sede/cargo y excluir otras sedes, administración, jefes ajenos y personas inactivas/cesadas/futuras. El reportante no puede ser responsable de su propio reporte. Sin candidatos, la UI explica la ausencia y bloquea el registro. No confundir este helper de visibilidad con el cálculo económico de Liderazgo, que no se modifica en SQL109.


## Jefatura: alcance PDF aprobado el 09/11/2026

Esta decisión sustituye las propuestas históricas de menú de supervisión. El jefe tiene las 11 opciones base: Dashboard, Asistencia, Colaboradores, Registro Nuevo, Atención Calificada, Auditoría Activa del Equipo, Llamadas, Referidos, TikTok Live, Propuesta de Innovación y SafetyPay. Se agregan tres entradas de captura independientes para Caza de Errores: Mal Flujo SafetyPay, Conversación / Proceso al Aire y Error en Registro Manual o Código. Evolución del 12/11: las tres capturas reemplazan la entrada Auditoría Activa del Equipo. Total actual verificado: 13 opciones en Centro de Trabajo; las tres aparecen dentro de Control en el menú lateral, solo con permiso individual activo.

Ser beneficiario o afectado en el PDF no concede permiso de registro/aprobación. Sus penalidades (tardanza, supervisión, abandono solidario, queja tardía/omisión, uniforme, cuadro de comisiones e indisciplina) se consultan desde Dashboard/Resumen, sin opciones individuales. Administración gestiona las penalidades; asistencia sigue calculando tardanzas. La nueva visualización para descargos queda pendiente por decisión del usuario.

Auditoría Activa del Equipo registra hallazgos del propio jefe sobre equipo vigente antes de escalar a Pagos/Facturación; requiere revisión administrativa para la comisión. No permite crear reportes genéricos de penalidad, aprobar incidencias ni modificar penalidades antiguas. Uniforme, Indisciplina, Tarjetas Erróneas, Evidencias generales y Alerta Temprana quedan retiradas de este perfil. Puntualidad/Liderazgo y Mis Bonos mantienen dependencias internas de lectura desde Resumen, sin entradas independientes. No se cambian tarifas, cálculos ni facultades de otros perfiles.

## Caza de Errores: decisiones vigentes al 12/11

El jefe reporta sobre ATC autorizado de su sede; Administración decide por consecuencia. Un hallazgo puede acumular penalidad ATC, comisión Jefe y penalidad Jefe aplicable; no se compensan ni se fusionan. El reporte no aplica automáticamente todos los descuentos ni asigna por inferencia una penalidad JEFE concreta: Administración selecciona concepto/fundamento según PDF y configuración. Las consecuencias pendientes/aprobadas/rechazadas aparecen en el resultado propio del trabajador.

Tres capturas independientes (Mal Flujo SafetyPay, Conversación / Proceso al Aire, Error en Registro Manual o Código), con Colaborador, DNI de cliente existente, selección de observación/concepto, Notas y Fecha al final; reportante implícito. Checkboxes apilados dentro de la fila del formulario, sin recuadro ni encabezado redundante. Error Registro conserva concepto exclusivo y selector del dato errado.

Decisión expresa: Evidencia se elimina de las tres capturas. No se impone una nueva obligatoriedad a Notas. El frontend envía un arreglo vacío; SQL112 retira el requisito de adjuntos solo para este flujo y consecuencias enlazadas. Los adjuntos históricos se conservan. SQL111 instalado según evidencia del11/11 y SQL112–115 instalados en desarrollo el12/11; alta/envío vigentes en114 y revisión/descargo/corrección en115. Ver [síntesis 08](08-cierre-y-pendientes.md) y [matriz PDF/Legacy](05-cobertura-pdf-legacy.md).

Ajuste UI 12/11 posterior al dossier: máximo de dos checkbox por columna (no cuatro en una pila). SafetyPay reduce observaciones a Monto vacío/erróneo y Código vacío. Conversación sustituye tipo de hallazgo desplegable por Abandono de chat/Proceso al aire en checkbox exclusivos. Error Registro separa Error de datos/Error Registro Manual/Error de Códigos: los dos últimos comparten ATC_ERROR_REGISTRO, con distinción conservada en motivo; el detalle del dato errado sigue en selector.

Decisión posterior del 12/11: retirar Auditoría Activa del Equipo del menú/Centro de Jefatura; quedan 13 opciones autorizadas en el recorrido documentado. Las tres capturas usan rutas directas bajo /compensaciones/: mal-flujo-safetypay, conversacion-al-aire y error-registro-codigo. Títulos finales: Mal Flujo SafetyPay, Conversación al Aire y Error en Registro o Código. SQL112/113 instalados solo en desarrollo; no se declara cierre integral del flujo económico.

Conversación al Aire, refinamiento 12/11: tipos y observaciones siempre visibles. Seleccionar una observación elige el tipo correspondiente y limpia las del otro concepto; conservar código/penalidad y máximo dos filas por columna. No exigir un clic previo para descubrir las opciones disponibles.

Registro Caza de Errores verificado el 12/11: borrador no es una decisión de revisión. El primer paso de historial de la comisión se agrega al ENVIAR. Reintentar un envío propio ya PENDIENTE devuelve el mismo estado sin nueva comisión ni historial duplicado. SQL114 instalado solo en desarrollo; seis variantes de captura verificadas por RPC con rollback.


## 12/11 — Seguimiento y Expedientes de Jefatura (SQL115)

Los cinco puntos de Jefatura fueron aprobados e implementados en desarrollo. Calidad/cuota diaria se captura manualmente con sustento, versión e historial en SafetyPay: Lince300/150; Norte/Sur350/175. Una persona sin captura queda pendiente; sedes sin cuota definida no se suponen conformes. Margen10–15 y conexión Pancake no están resueltos; esta captura no concede/anula automáticamente el bono mensual.

Corrección de hallazgo: autor propio, fecha no futura ni anterior al hecho, quién corrigió y antes de escalamiento. Una comisión vinculada solo puede aprobarse con corrección documentada previa a escalar. La huella administrativa incluye la corrección; no aprobar con contexto antiguo. Penalidad ATC y consecuencias Jefe siguen independientes.

Dashboard de Jefatura incorpora Liderazgo y Mis Observaciones y Consecuencias; no añadir menús individuales para penalidades. Casos rechazados permanecen consultables. Descargo solo del responsable, pendiente/editable, requerido según snapshot y sin respuesta vigente; una comisión no admite descargo de penalidad. El expediente filtra consecuencias económicas por beneficiario/responsable y verifica acceso al ID solicitado.

Liderazgo distingue seguimiento operativo diario por última asignación de sede, base confirmada del mes anterior y snapshots de Liquidado. No sustituir uno por otro. Ver [avance SQL115](../avances/jefatura-seguimiento-expedientes-20261112.md).
