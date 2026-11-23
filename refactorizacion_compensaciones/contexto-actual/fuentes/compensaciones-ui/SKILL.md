---
name: compensaciones-ui
description: "Homologa la interfaz de Compensaciones de Al Toque Peru con la limpieza visual aprobada en Llamadas y los paneles de Atenciones, usando Untitled UI. Aplicar a KPI, registros, filtros, tablas, diálogos y avisos; conserva reglas de bonos y permisos."
---

# UI de Compensaciones

Usar `/compensaciones/llamadas` como referencia de limpieza visual y `/compensaciones/atenciones` para los paneles de dos capas del proyecto `D:/empresa/altoqueperuwk_prod`. Asistencia, Calificaciones y Operaciones/Bancos siguen siendo referencias para componentes específicos. Esta skill registra decisiones aprobadas; las indicaciones nuevas del usuario prevalecen.

Decisión del 06/11/2026: títulos sin subtítulos, registro inline compacto con Guardar/Cancelar y Borrador cuando corresponda; adjuntos desde un botón que abre un popup. Aprobar/rechazar son acciones directas sin modal ni nota obligatoria, manteniendo autorización y auditoría del servidor; editar abre formulario y eliminar requiere confirmación. No extender capacidades por copiar el diseño. El plan de las siete rutas está en `refactorizacion_compensaciones/74_plan_ui_reutilizable_siete_rutas.md` del proyecto.

Popups, decisión del 07/11/2026: cabecera y pie separados del contenido, título compacto sin icono decorativo (`text-sm font-medium text-primary`), X de cierre y Escape; Cancelar/Guardar en el pie. Reutilizar `CompensacionDialogHeader`/`CompensacionDialogFooter` con `CompensacionSurface`. Referencias: Editar Colaborador y Editar Cliente. Consultar «Modales Pop-up» en [patrones-ui.md](references/patrones-ui.md); aplicar al modal solicitado, sin migrar por defecto todo el menú.

Al refactorizar un modal grande pendiente, aplicar también «Compactar modales grandes» en esa referencia: organizar campos por tarea, ajustar anchos/filas, separar registros relacionados en un popup con resumen en el formulario, usar texto largo ampliable y acciones comprensibles. Conservar visibles las secciones necesarias y los datos existentes; compactar no significa ocultar campos ni cambiar reglas de negocio. Estas decisiones forman parte del patrón, no solo el aspecto de la cabecera y del pie.

En popups de registros relacionados, la captura inline permanece visible arriba y los registros se muestran debajo; no exigir un primer clic en Agregar para descubrir los inputs. Dimensionar selectores por sus textos reales (p. ej. Scotiabank), no por fracciones iguales de todo el ancho. Los icon buttons, incluido Cerrar, usan `compensationTableActionClass` para el hover de marca y texto contrastado; no dejar el hover predeterminado o un azul literal aislado.

Evitar contenedores redundantes: si el título del popup ya explica la captura, sus campos van directamente en el cuerpo, sin otro panel/título que repita «Registrar…». Reservar paneles para secciones distintas que sí necesiten separación, como Cuentas Registradas. Esta aclaración prevalece sobre envolver cada captura en un panel de dos capas.


Formularios de la pantalla principal, aclaración del 07/11/2026: una sola superficie de captura bajo su título, sin paneles ni cabeceras internas de Datos Personales/Laborales/Compensación. Acomodar campos en filas por su ancho real, con Cancelar/Guardar dentro del mismo cuerpo, junto a los últimos campos y sin pie separado. Referencias: Registrar Cliente Nuevo y Nuevo Colaborador inline. Esta regla distingue la captura principal de los popups de edición, que conservan su chrome separado.

Checkboxes en capturas inline: deben integrarse en la misma fila y superficie del formulario como controles hermanos de Input y Select. No encerrarlos en otro panel, borde o `fieldset`, ni añadir un encabezado redundante como «Concepto» u «Observación». Mantener accesibilidad agrupándolos con `role="group"` y `aria-label`; conservar la selección múltiple o exclusiva que requiera el flujo. Aplicado a las tres opciones nuevas de Caza de Errores: las alternativas de Concepto y Observación se distribuyen en columnas con un máximo de dos checkbox apilados por columna, junto a los demás campos. Si hay tres, el tercero inicia otra columna. Textos breves: SafetyPay solo «Monto vacío/erróneo» y «Código vacío»; Conversación con «Abandono de chat» y «Proceso al aire» en checkbox exclusivos; Errores con «Error de datos», «Error Registro Manual» y «Error de Códigos» en checkbox exclusivos. Manual/Código comparten el concepto económico vigente y conservan su distinción en el motivo.

Los botones de acción principales de formularios deben tener la misma altura que los inputs/selectores contiguos y alinearse por la base del control, como en Filtros de Búsqueda. Con controles `size="sm"`, usar botones de 36 px (`h-9`); no reducir su altura mediante texto/iconos más pequeños. Los disparadores de captura como Cuenta Depósito/Agregar llevan `color="primary"` (fondo de marca), al igual que Guardar; Cancelar conserva `secondary`. Esta regla no aumenta el tamaño de los ButtonUtility de acciones de tabla.

Capturas ATC: respetar anchos protegidos de Nro. Documento y Fecha; hacer crecer los campos de contenido y mantener acciones al extremo derecho para ocupar también pantallas amplias. Consultar «Controles y captura» en la referencia antes de compactar; no reducir controles identificadores para forzar una fila.

Placeholders de selección: breves y directos, con «Seleccionar + objeto» en minúscula: «Seleccionar usuario», «Seleccionar cargo», «Seleccionar sede» y «Seleccionar horario». Evitar «Selecciona un/una…»; conservar la etiqueta visible del campo. Ver «Formularios y distribución» en la referencia.

Colaboradores es el piloto de captura principal compacta, edición por popup y cuentas relacionadas. Su estado final aprobado se recoge en «Colaboradores: referencia final» de [patrones-ui.md](references/patrones-ui.md), incluidas las dos filas de laptop y los tres importes visibles. Consultarlo al retomar esa ruta; sus campos y restricciones no son requisitos universales de otros módulos.

Los pills son responsivos: las etiquetas largas se envuelven dentro de la columna, conservando texto completo y sin invadir celdas vecinas. Usar el componente base compartido; consultar «Pills responsivos» en la referencia.

Para Jefe de Sede, consultar «Jefatura de Sede: alineación con ATC» en la referencia: reutilizar el diseño común conservando sede/equipo, revisión independiente y acciones realmente autorizadas.

## Al homologar otra opción del menú

1. Leer `AGENTS.md` del proyecto y la implementación de la ruta objetivo. Identificar el perfil, sus permisos, las fuentes de datos y los estados reales antes de tocar la presentación.
2. Consultar las secciones pertinentes de [patrones-ui.md](references/patrones-ui.md): jerarquía, paneles, formularios, tablas, filtros y avisos. Leer los componentes piloto indicados allí en vez de copiar una captura o reconstruir componentes ya disponibles.
3. Mantener el orden habitual: título principal, KPI, registro inline si corresponde y tabla con su cabecera de filtros. Ajustarlo a la tarea real de la ruta y a lo pedido por el usuario.
4. Reutilizar Untitled UI, tokens semánticos y utilidades compartidas. En tablas de clientes, mantener el orden **DNI | Cliente**. En formularios, usar etiquetas breves de una línea según Atenciones; consultar los nombres en `patrones-ui.md`. Extraer un componente común cuando una repetición real lo justifique; no modificar todos los módulos o el DataTable global por una petición local.
5. Comprobar el resultado con datos existentes, estados de carga/error/vacío y anchos amplios/reducidos. Si hay navegador disponible, revisar la composición y los temas claro/oscuro. Distinguir esa revisión visual de las pruebas de código.

## Límites al trasladar el diseño

- Homologar la presentación no autoriza a cambiar requisitos económicos, RPC, permisos o datos. Si una necesidad visual requiere filtros de servidor, usar la consulta existente y conservar su alcance por usuario/sede.
- Los siete días, ATK1 por defecto, validación automática de DNI/CE y comisión de S/ 0.70 pertenecen a flujos concretos. No convertirlos en reglas de todos los bonos ni fijar importes en el frontend.
- Mantener estados operativos separados de estados del bono y de pagos de Sueldos. Un aspecto verde no prueba que un bono ya se haya desembolsado.
- Si cambia SQL, seguir el formato de archivos, consulta DROP final y resumen exigidos por `AGENTS.md`. No instalar archivos grandes completos para aplicar una única función ni asumir autorización de producción.
- Para cambios pequeños de estilos o texto, verificar formato y composición; no añadir pruebas que solo repitan clases CSS. Para cambios de comportamiento, verificar validación, respuestas tardías, filtros, paginación y restricciones pertinentes.

## Entrega

Informar qué elementos se homologaron y qué se verificó. No afirmar revisión por DOM, capturas o pruebas que no se hayan realizado. Aplicar esta skill a las rutas solicitadas; no ampliar por defecto el trabajo a todo el menú.

Navegación de hallazgos (12/11): Jefatura muestra tres accesos directos bajo /compensaciones/: mal-flujo-safetypay («Mal Flujo SafetyPay»), conversacion-al-aire («Conversación al Aire») y error-registro-codigo («Error en Registro o Código»). Los títulos de página y breadcrumb comparten estos nombres. Retirar Auditoría Activa del Equipo del menú/Centro de Jefatura; conservar Auditoría de Pagos de otros roles. Los enlaces anteriores redirigen al destino con permiso, sin conservar la jerarquía anterior en la URL visible.

Captura intuitiva en Conversación al Aire (12/11): los tipos y todas sus observaciones permanecen visibles desde el inicio, sin revelar nuevas opciones al marcar un checkbox. Elegir una observación selecciona su tipo correspondiente y descarta observaciones incompatibles del tipo anterior. Mantener máximo dos checkbox por columna y wrap en pantallas pequeñas; el formulario no debe cambiar de altura por esta selección.

Pruebas con diferentes perfiles: solicitar al usuario que inicie sesión con la cuenta requerida y esperar su aviso de que está lista. El usuario realiza el login; el agente verifica el perfil visible y continúa. No solicitar contraseñas ni buscar credenciales. Los fixtures persistentes solicitados por el usuario se conservan para su revisión hasta nueva instrucción.
