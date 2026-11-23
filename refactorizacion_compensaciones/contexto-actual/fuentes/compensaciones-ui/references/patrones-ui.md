# Patrones aprobados de Compensaciones

## Jerarquía y texto

- Desde el 06/11/2026, usar Llamadas como referencia de limpieza. El título principal solo contiene el título, sin subtítulo; llevar explicaciones de negocio a una ayuda breve bajo demanda. Conservar errores accionables y avisos necesarios.

- Título principal de página: conservar `CompensacionHeading` y su jerarquía. En popups, usar el título compacto aprobado el 07/11: `text-sm font-medium text-primary`, según «Modales Pop-up».
- Títulos de KPI y cabeceras de paneles: `text-xs font-medium text-tertiary`, igual al KPI Ganancias de Bancos. No sustituirlos por texto grande o negrita fuerte.
- Escribir los títulos con iniciales de palabras principales en mayúscula: **En Seguimiento**, **Bono Habilitado**, **Registrar Cliente Nuevo**, **Filtros de Búsqueda**, **Registro Nuevo y Efectivización**. Conservar conectores como «de» e «y» en minúscula. No transformar automáticamente nombres de personas, mensajes, estados ni todo el texto de la página.
- Etiquetas de campos y celdas conservan los componentes existentes; ayudas y tablas compactas usan `text-xs`.

## Dos cuadros redondeados superpuestos

El patrón combina el título en una capa posterior y el contenido en una capa frontal. El borde y el contraste deben permitir distinguir las dos superficies en ambos temas.

```tsx
<section className="min-w-0 rounded-2xl border border-secondary bg-secondary">
  <h2 className="px-4 pt-3 pb-5 text-xs font-medium text-tertiary">Título del Panel</h2>
  <div className="relative -mx-px -mt-2 -mb-px rounded-xl border border-secondary bg-primary p-4 shadow-xs">
    {/* Contenido real */}
  </div>
</section>
```

- KPI: icono Untitled UI arriba a la derecha, valor destacado con `text-display-xs font-semibold tabular-nums` y ayuda breve debajo. Usar `Clock`/warning para seguimiento, `CheckCircle`/success para habilitados y `AlertCircle`/error para bloqueados cuando esos significados correspondan.
- No inventar porcentajes, comparaciones, tendencias ni ganancias para completar el diseño. El experimento de Atenciones no incluye gráficos.
- Formulario de registro en la pantalla principal: una única cabecera y cuerpo frontal, con campos visibles inline en filas compactas según sus anchos reales. No subdividir en paneles/títulos internos de Datos Personales, Datos Laborales o Compensación, ni añadir un pie independiente: Cancelar/Guardar se integran con los últimos campos y se ajustan al espacio disponible. Pilotos: Registrar Cliente Nuevo y Nuevo Colaborador inline. Mantener todos los campos, validaciones y registros relacionados necesarios. Los popups de edición conservan la cabecera/cuerpo/pie descritos abajo; no trasladar ese chrome a la captura principal.
- Filtros: título **Filtros de Búsqueda** en una franja propia y controles debajo, con borde superior y esquinas redondeadas. Dentro del `toolbar` actual del DataTable, compensar su padding solo en la ruta que usa este patrón. No encerrar únicamente el título y los controles en un mismo bloque plano.

- Los botones de acción principales de formularios deben tener la misma altura que los inputs/selectores contiguos y alinearse por la base del control, como en Filtros de Búsqueda. Con controles `size="sm"`, usar botones de 36 px (`h-9`); no reducir su altura mediante texto/iconos más pequeños. Los disparadores de captura como Cuenta Depósito/Agregar llevan `color="primary"` (fondo de marca), al igual que Guardar; Cancelar conserva `secondary`. Esta regla no aumenta el tamaño de los ButtonUtility de acciones de tabla.

## Modales Pop-up

Decisión del usuario del 07/11/2026: combinar la separación de cabecera/cuerpo/pie de Editar Colaborador con el título sencillo, sin icono decorativo, de Editar Cliente. Sustituye la recomendación anterior de títulos `text-lg font-semibold` en estos popups.

- Usar `src/features/compensaciones/shared/compensacion-dialog-chrome.tsx`: `CompensacionDialogHeader` para título y X de cierre, `CompensacionDialogFooter` para acciones. La tipografía del título es `text-sm font-medium text-primary`. No añadir avatar, icono decorativo, subtítulo ni negrita grande junto al título.
- Cabecera con borde inferior, cuerpo independiente y pie con borde superior. Cabecera/pie con `shrink-0`, `px-4 py-3`; cuerpo con `min-h-0 flex-1 shrink! overflow-y-auto p-4` y separación compacta entre campos. Cuando haya scroll, solo se desplaza el cuerpo, manteniendo visibles título/cierre y acciones.
- Mantener `CompensacionSurface` y su comportamiento de foco, Escape, retorno al disparador y bloqueo de cierre al guardar (`busy`). La X es un `ButtonUtility` con tooltip «Cerrar», deshabilitado mientras se guarda. Pasar el mismo cierre autorizado que usa Cancelar.
- En el pie, acciones a la derecha y con ajuste en móvil: Cancelar (`secondary`, XClose) antes de Guardar (`primary`, Save01). Conservar bloqueo contra doble envío y estados de carga. Los botones de decisión existentes conservan sus acciones/permisos.
- Ajustar el ancho al contenido: Editar Cliente usa `max-w-md`; Editar Colaborador, `max-w-4xl`. No convertir todos los popups a un ancho grande ni fijar alturas vacías. Mantener bordes redondeados y tokens semánticos en ambos temas.
- Pilotos: `atenciones/cliente-nuevo-form.tsx` (solo variante popup) y `colaboradores/colaborador-popup.tsx`; cuentas de depósito también reutiliza el chrome. Formularios frecuentes inline siguen inline y conservan su jerarquía de panel. No aplicar reglas de títulos del popup a los KPI o al título de página.
- Al extender el patrón, modificar solo los modales solicitados y sus componentes compartidos necesarios; preservar validaciones, datos, contratos de guardado, permisos y confirmaciones. Esta guía no certifica que todos los popups existentes hayan sido migrados.

```tsx
<CompensacionSurface title="Editar Cliente" onClose={onClose} busy={saving}>
  <div className="mx-auto flex w-full max-w-md flex-col overflow-hidden! rounded-xl border border-secondary bg-primary shadow-xl">
    <CompensacionDialogHeader title="Editar Cliente" onClose={onClose} busy={saving} />
    <div className="min-h-0 flex-1 shrink! space-y-3 overflow-y-auto p-4">{/* Campos */}</div>
    <CompensacionDialogFooter>{/* Cancelar y Guardar */}</CompensacionDialogFooter>
  </div>
</CompensacionSurface>
```

## Formularios y distribución

- Placeholders de dropdowns: usar «Seleccionar + objeto», sin artículos ni frases largas. Ejemplos aprobados en Nuevo Colaborador: «Seleccionar usuario», «Seleccionar cargo», «Seleccionar sede» y «Seleccionar horario». Mantener la etiqueta visible y no cambiar las opciones, el valor seleccionado ni las validaciones para abreviar el texto. Esta regla corresponde a selectores; los inputs pueden conservar pistas útiles como «8 dígitos» o «Según cargo».

### Compactar modales grandes

Aplicar al refactorizar los popups pendientes solicitados por el usuario. Objetivo aprobado: formulario administrable, fácil de entender, compacto y minimalista, manteniendo su funcionalidad. Usar Editar Colaborador como piloto de organización y Editar Cliente como piloto de formulario breve; no copiar todos sus campos o reglas a otros flujos.

- **Orden y espacio:** agrupar por tarea, con paneles de dos capas cuando haya varias secciones. Aprovechar filas para controles relacionados, ajustar cada ancho a su dato y permitir apilado en pantallas pequeñas. Evitar una fila completa por cada campo, huecos grandes, etiquetas partidas y anchos excesivos. Alinear superficies de secciones contiguas de la misma fila sin añadir contenido o alturas vacías para rellenarlas.
- **Información esencial:** mostrar nombres comprensibles y quitar metadatos redundantes de los selectores. En Usuario del Sistema de Colaboradores se muestra solo el nombre, sin username/rol. Mantener el nombre completo editable en la ficha; la abreviación de dos palabras corresponde a la tabla, no a sus inputs.
- **Vínculos y resúmenes:** distinguir datos editables de referencias informativas. En Editar Colaborador el usuario vinculado queda bloqueado y el servidor rechaza su reasignación; los demás datos autorizados siguen editables. Los resúmenes que solo muestran el resultado de otro editor se presentan como inputs deshabilitados, conservando el enmascarado de datos sensibles. No bloquear otros campos por analogía sin revisar su contrato.
- **Registros relacionados:** sacar del formulario principal las colecciones que lo vuelven grande, mediante un botón con etiqueta clara y un popup propio para agregar/editar/quitar. Mostrar un resumen útil junto al disparador. Piloto aprobado en Compensación: debajo de Sueldo Mensual, etiqueta «Cuenta Depósito» sobre botón «Agregar» y, al lado, input deshabilitado «Cuenta Principal»; ambas secciones se alinean con Datos Laborales. No sustituirlo por un botón sin etiqueta en la cabecera.
- **Captura arriba, registros debajo:** dentro del popup de cuentas, Banco/Tipo/Nro. de Cuenta/Principal/Agregar ya se ven al abrir. Agregar valida e incorpora la cuenta al borrador de registros inferiores; no crea primero un formulario vacío numerado dentro de Cuentas Registradas. Las filas inferiores se leen compactas, con editar/guardar/cancelar/quitar según estado; el formulario nuevo y la fila en edición no deben perder datos al confirmar el popup.
- **Mini DataTable y edición inline:** reutilizar `components/shared/data-table.tsx` con `density="compact"` para colecciones pequeñas dentro de popups. Puede usarse `hidePagination` cuando se muestran todos los registros locales. Mantener anchos de columnas estables al editar, controles pequeños en la misma fila y nombres accesibles con `aria-label`, sin repetir etiquetas visibles como Banco 1/Tipo 1 debajo de la cabecera. No construir otra tabla de apariencia distinta. Retirar párrafos explicativos permanentes que recargan el popup (en cuentas se quitaron las notas sobre guardado del colaborador, enmascarado, soles y vigencia); conservar la lógica y los errores necesarios sin convertir la ayuda en bloques de texto siempre visibles.
- **Sin paneles redundantes:** cuando el popup ya comunica su propósito (p. ej. Cuentas para Depósito), ubicar la captura directamente en el cuerpo. No envolverla en otro panel con borde, fondo y título «Registrar Cuenta». Mantener únicamente el contenedor de distribución necesario para los campos. Cuentas Registradas puede conservar su panel porque identifica un contenido distinto. Aplicar el mismo criterio a otros popups al refactorizarlos: los paneles de dos capas organizan secciones reales, no son una envoltura obligatoria para cada formulario.
- **Anchos según caracteres:** el selector Banco debe permitir leer Scotiabank completo como referencia real del catálogo actual (aproximadamente 10rem en el piloto); Tipo debe admitir Corriente, y Nro. de Cuenta aprovecha el espacio restante. Revisar el catálogo antes de reutilizar el ancho, sin limitar nombres ni longitudes de cuenta por un ejemplo. En pantallas estrechas se apilan controles; solo la tabla puede desplazarse horizontalmente.
- **Borradores y guardado:** en el editor de cuentas, Guardar Cuentas confirma el borrador del popup; el Guardar de la ficha persiste todo en una transacción. Cancelar Cuentas descarta su borrador y Cancelar la ficha no persiste sus cambios. Indicar dónde se confirma el cambio cuando sea necesario para entender el flujo. Conservar la validación de banco/número, cuenta principal, datos enmascarados, pertenencia y autorización. Quitar una cuenta guardada requiere confirmación y baja lógica que conserva pagos/historial; no convertirla en un borrado físico.
- **Textos largos:** reutilizar `CompensacionNoteField` como Notas de Registrar Referido y Motivo de Cese: input compacto que abre un popup al desbordar, con botón para ampliar y un mismo valor compartido. Conservar contenido, selección y regreso al formulario; no dejar una textarea grande permanente para un texto normalmente corto ni recortarlo al cerrar. Respetar los límites reales del campo.
- **Secciones y acciones claras:** no plegar u ocultar información solo para reducir el tamaño. Decisión final en Colaboradores: Cese Laboral siempre desplegado, sin «(Opcional)», fecha y motivo visibles, y botón con icono y texto «Quitar Fecha de Cese». Esto sustituye el diseño anterior plegable y la X aislada. En otros flujos, preservar qué datos son realmente opcionales. Usar texto en acciones cuyo significado no resulte claro; reservar icon buttons con tooltip para acciones reconocibles como cerrar/ampliar y utilidades de fila.
- **Hover uniforme en icon buttons:** aplicar `compensationTableActionClass` de `shared/compensacion-table-styles.ts` a editar, guardar, cancelar, quitar, ampliar y cerrar, también dentro de popups. Sus tokens `hover:bg-brand-solid`, `hover:text-primary_on-brand` y `hover:ring-brand-solid` aseguran el resaltado compartido y contraste; no copiar colores Tailwind literales ni dejar el hover gris predeterminado de ButtonUtility. Mantener `size="xs"`, `color="tertiary"` y tooltip que describa la acción.
- **Avisos:** los resultados de acciones con botones usan las alertas flotantes existentes (`useToast`), sin mensajes persistentes que agranden el modal. Mantener contextualizados los errores que requieren corrección y los estados de carga; no ocultarlos ni representar consultas fallidas como datos vacíos.
- **Comprobación:** revisar composición y scroll con valores reales, textos largos, varias filas relacionadas y estados sin datos; verificar acceso al cierre y al pie, cancelación de borradores y campos bloqueados. No guardar datos reales solo para validar presentación. Distinguir lo revisado en navegador de las pruebas de código y los cambios de servidor efectivamente instalados.

### Controles y captura

- Ajustar anchos a datos y etiquetas: DNI 8 dígitos, CE 9, WhatsApp 9, últimos dígitos de tarjeta 4 cuando el contrato lo indique. Comunidad necesita espacio para su nombre y el chevron; un nombre completo puede crecer. Estos límites no autorizan nuevas restricciones arbitrarias sobre otros códigos.
- Etiquetas de inputs y dropdowns en una sola línea, con nombres breves siguiendo Atenciones: «Tipo Doc.» cuando corresponda, «Nro. Documento», «Nombre», «Whatsapp», «Comunidad» y «Fecha» cuando el contexto ya identifica su propósito. Evitar «DNI del cliente»/«Nombre del cliente» en formularios de clientes; indicar «8 dígitos» en el placeholder. Ajustar el ancho a la etiqueta y al dato, y pasar el control completo a otra fila antes de partir su etiqueta. No agregar un selector de tipo si el flujo solo admite DNI.
- Evitar columnas iguales para todos los campos y botones estirados. Usar filas responsivas, `min-w-0` y anchos compactos; permitir una nueva fila cuando el ancho real lo requiera.
- **Anchos protegidos de captura ATC:** Nro. Documento simple mantiene 9rem (144 px); con selector DNI/CE integrado mantiene 12rem (192 px), sin encogerse. Fecha conserva 10rem (160 px). Desde sm usar ancho protegido y `shrink-0`; en móvil, ancho disponible. No reducir documento/fecha para forzar una fila ni trasladar automáticamente estas medidas a filtros o popups.
- **Ocupar el ancho y cerrar a la derecha:** distribuir el espacio sobrante entre campos que lo aprovechan (Nombre, Descripción, Notas y código de Operación; en SafetyPay también Comunidad), con mínimos legibles y crecimiento proporcional. Los campos cortos conservan su medida. Las acciones quedan juntas al extremo derecho, incluso si pasan a otra fila; no dejar un bloque vacío después de Guardar ni estirar los botones. Respetar el orden de lectura: no invertir campos mediante RTL o row-reverse. Revisar laptop, tablet, móvil y pantalla amplia. Evitar selectores CSS de hijos que anulen los mínimos responsivos de los campos.
- Mantener el registro principal inline. Reservar diálogos para editar o confirmar/informar cuando el flujo lo necesite. Cancelar un alta inline limpia los campos y conserva el panel visible.
- Acciones de captura a la derecha: Guardar/Cancelar, Borrador si el concepto lo admite y Adjuntar si requiere archivos. Adjuntar abre un popup con selección/arrastre y retorno; no dejar dropzones o inputs de evidencia en el registro principal. Mantener requisitos y límites reales del concepto y almacenamiento privado autorizado; conservar los adjuntos históricos.
- En Editar Cliente: Tipo Doc./Nro. Documento, Nombre, y una fila WhatsApp/Comunidad con mayor proporción para Comunidad. Mantener Guardar y Cancelar juntos a la derecha.
- Botones con iconos Untitled UI: Guardar `Save01`, Cancelar `XClose`, Limpiar `XClose`, Actualizar `RefreshCw01`. Usar `iconLeading`, conservando la etiqueta visible.
- Limpiar y Actualizar usan `color="primary"`, igual que Guardar; Cancelar usa `color="secondary"`. El color primario proviene del tema del proyecto, no de clases azules o moradas literales.
- No copiar Estado a un formulario donde el servidor lo determina. No trasladar campos administrativos a ATC sin revisar sus permisos.

## Validación y avisos

Elegir el aviso por su función:

| Caso | Patrón |
| --- | --- |
| Registro o edición completados | `useToast().addToast("success", mensaje)`, como Operaciones/Bancos; sin franja permanente debajo del formulario |
| Validación de documento de un cliente nuevo | Popup con `CompensacionSurface` e `InlineAlert`, tanto **Cliente apto** como **El cliente ya existe**, con Entendido |
| Consulta en curso | Estado accesible no bloqueante, como Validando documento |
| Error que necesita corrección o resultado de consulta fallido | `InlineAlert` en el contexto correspondiente; no representar el fallo con contadores cero |

En el flujo de clientes nuevos, validar automáticamente al completar 8 dígitos DNI o 9 CE, con 250 ms de espera breve. Invalidar la validación cuando cambia tipo/número; ignorar respuestas antiguas y cancelar el temporizador al desmontar. Mantener Guardar bloqueado durante consulta, ante duplicado o con datos obligatorios incompletos. Ofrecer reintento si falla la consulta. Cerrar el popup informativo conserva lo escrito. No revalidar al cambiar Nombre o Comunidad ni alterar la validación si la normalización produce el mismo documento.

Aplicar ese automatismo solo a búsquedas pertinentes y soportadas por el servidor. La disponibilidad del documento no sustituye la validación final de duplicados al guardar.

## Tablas y acciones

- Reutilizar `components/shared/data-table.tsx` con `density="compact"`, filtros en `toolbar` y celdas `text-xs`. Paginación centrada: Página X de Y y 20/50/100. No mostrar ID primario.
- En tablas orientadas a clientes, separar las columnas y mantener siempre el orden **DNI | Cliente** (documento primero y nombre después). Documento como texto, `whitespace-nowrap tabular-nums`, sin pill de color. Mantener nombres legibles. No invertir este orden al homologar otra ruta. La agrupación de persona/documento de otras entidades, como colaboradores, puede conservar el documento secundario en su propia línea.
- Celdas fecha/hora: `CompensacionFechaCell`, fecha `dd/mm/yyyy` y hora debajo, sin coma. No romper fecha, documento o monto en varias líneas por falta de ancho.
- Estados con `Badge size="sm"`; códigos pueden usar pill de marca. Montos e importes con formato PEN, `tabular-nums` y `whitespace-nowrap`; usar success para ganancias y tonos coherentes con el significado del dato.
- Diferenciar **Estado operación** de **Estado bono** si existen ambas etapas. Mantener Monto operado separado de Ganancia. Leer tarifas de configuración; no fijar S/ 0.70 en JSX.
- Acciones: `ButtonUtility size="xs" color="tertiary"`, icono Untitled UI, tooltip descriptivo y `compensationTableActionClass`. El estilo compartido define el fondo de marca al pasar el ratón.
- No añadir un ojo de detalle si la fila ya contiene todo lo necesario. Mantener detalles cuando sí aporten información. Mostrar acciones de edición/borrado solo donde los permisos y estados lo permitan, con comprobación final en servidor.
- Aprobar y rechazar actúan directamente, sin modal ni motivo obligatorio. Mantener bloqueo contra doble clic, validación de versión/estado y auditoría con autor/decisión/fecha; las notas son una acción independiente. Adaptar el contrato del backend si exige motivo; no inventar una nota humana para eludirlo. Editar abre formulario sencillo; eliminar abre confirmación y utiliza la baja/anulación trazable del módulo. No convertir una aprobación de propuesta en comisión habilitada si falta comprobar implementación.

## Filtros y periodo

- Buscar debe admitir documento o nombre cuando la tabla trata clientes; no eliminar letras del input de búsqueda. La consulta y su paginación se filtran en servidor, no solo en la página cargada.
- Referencia final de Atenciones: **Buscar | Estado | Desde | Hasta | Periodo | Limpiar | Actualizar**. Se retiró Tipo Doc. de estos filtros; permanece en el formulario. No imponer filtros ajenos a otra ruta.
- Desde/Hasta arrancan con primer/último día del mes actual de Lima. Periodo significa mes; cambiarlo sincroniza ambos límites, incluidos febrero y años bisiestos. Después el usuario puede acotar el rango manualmente.
- En Atenciones, Limpiar borra búsqueda/estado y restaura mes actual y sus límites. Actualizar consulta con los filtros activos. Mantener página 1 al cambiar el criterio.
- Si existe exportación, usar los mismos filtros y alcance de servidor. No filtrar KPIs mensuales con un rango de tabla sin decidir expresamente ese significado.

## Colaboradores: referencia final

Decisiones vigentes del 07/11/2026 para `/compensaciones/colaboradores`. Las correcciones finales del usuario sustituyen las distribuciones intermedias; esta sección describe el piloto, no una migración automática de otros módulos o roles.

- **Página:** título sin subtítulo ni contador explicativo; KPI, Nuevo Colaborador inline y tabla con filtros. Alta siempre visible para quien tenga permiso, sin botón para desplegarla ni pestañas Personal/Equipos. Cancelar limpia y mantiene el formulario; Guardar recarga listado y usuarios elegibles. Conservar Mi Ficha y las restricciones de otros perfiles.
- **KPI:** Colaboradores, Activos, Inactivos y Sedes distintas. Valores del servidor con los mismos filtros, fecha y alcance que el listado, antes de paginar; no calcular con la página visible ni representar carga/error como cero.
- **Tabla:** DNI separado y sin pill; Colaborador muestra las dos primeras palabras, sin username, conservando el nombre completo para consulta/ficha. Cada cargo y cada sede tienen un color diferenciado y estable según el catálogo completo, sin cambiar por filtro, página u orden de filas.
- **Nuevo Colaborador en laptop:** primera fila **Usuario del Sistema | Nombre Completo | Nro. Documento | Cargo | Sede | Modalidad | Horario**. Segunda fila **Cuenta Depósito | Cuenta Principal | Fecha de Ingreso | Sueldo Mensual | Pen. por Min. Tarde | Bono Puntualidad | Cancelar | Guardar**. Una sola superficie, sin paneles internos ni pie separado. Ajustar los anchos al contenido; en tablet/móvil permitir más filas sin ocultar campos, cortar etiquetas o forzar estas dos filas.
- **Identidad y datos:** alta con DNI predeterminado y sin selector Tipo Doc.; conservar su validación. Usuario del Sistema muestra solo el nombre y ofrece únicamente usuarios sin ficha. En edición el vínculo está bloqueado y protegido por el servidor; conservar el tipo documental existente. No trasladar estas restricciones a otros flujos por analogía.
- **Compensación:** los tres inputs de importes SÍ permanecen visibles en el alta, además de en edición. Se precargan según cargo/sede/plan/fecha y son editables cuando el contrato autoriza personalizar; mientras cargan o no existe esa capacidad, no habilitar edición. Esta decisión sustituye la interpretación intermedia de ocultarlos y permitir su ajuste solo al editar. Fecha de Ingreso sigue visible y editable.
- **Acciones y cuentas:** botones de la misma altura que los campos (`h-9` con controles sm). Cuenta Depósito lleva etiqueta sobre Agregar con fondo de marca; Cuenta Principal es un input bloqueado y enmascarado. Cancelar es secondary y Guardar primary. El popup de cuentas usa captura arriba, mini DataTable y edición inline; sus cambios son borrador hasta guardar la ficha. Conservar confirmación y baja lógica al quitar cuentas guardadas.
- **Ficha del Colaborador, referencia final del HTML «Ficha del Colaborador (4 columnas).html»:** popup de consulta con cabecera/pie compartidos, datos como etiquetas y valores en una única cuadrícula de cuatro columnas (dos en pantallas estrechas), sin inputs/selectores deshabilitados ni paneles internos. Orden: Usuario/Nombre/Documento/Estado; Cargo/Sede/Horario/Modalidad; Ingreso/Sueldo/Pen. por Min. Tarde/Bono; Cuenta Principal/Cese/Motivo (dos columnas). Estado y cuenta principal usan Badge de Untitled UI. Un separador precede las cuentas, en filas Banco/Tipo/Nro. de Cuenta en tres columnas y etiquetas de apoyo en móvil. CCI se omite por el momento porque aún no se captura ese dato. Conservar máscaras, datos reales, alcance y consulta de importes autorizada. Copiar solo números completos realmente disponibles, con ButtonUtility y toast; no copiar máscaras. Esta referencia sustituye la ficha anterior que imitaba los controles bloqueados de Editar Colaborador; el editor conserva su formulario.
- **Editar Colaborador:** conservar cabecera y pie separados, título compacto sin icono decorativo, cierre/Escape y secciones organizadas. Cese Laboral visible, sin «(Opcional)», Motivo ampliable y botón textual Quitar Fecha de Cese. La captura principal plana no elimina estas secciones del popup.
- **Textos:** en Colaboradores, el campo de penalidad por minuto de tardanza se etiqueta «Pen. por Min. Tarde» en alta, edición, ficha y Mi Ficha; conservar claves técnicas y cálculos. Placeholders «Seleccionar usuario/cargo/sede/horario», sin artículos; conservar etiquetas visibles. Avisos de éxito mediante toast y errores accionables en contexto, sin párrafos permanentes redundantes.

Implementación: `colaboradores/colaboradores-page.tsx`, `colaborador-popup.tsx`, `cuentas-deposito-dialog.tsx` y `cuentas-ficha.tsx`. Para contratos SQL y estado de instalación, consultar únicamente el área de Colaboradores en `refactorizacion_compensaciones/contexto-actual/`; esta skill no autoriza instalaciones ni cambios de permisos.

## Referencias de implementación del proyecto

Rutas relativas a `D:/empresa/altoqueperuwk_prod`; comprobar su versión actual antes de reutilizarlas:

- `src/features/compensaciones/atenciones/clientes-nuevos-page.tsx`: KPI de dos capas, cabecera de filtros, fechas/periodo, tabla y confirmaciones flotantes.
- `src/features/compensaciones/atenciones/cliente-nuevo-form.tsx`: registro inline, distribución compacta, validación automática, popup de resultado y edición.
- `src/components/shared/inline-alert.tsx` y `src/providers/toast-provider.tsx`: alert contextual y confirmación flotante. Los tokens de utilidad existentes son `utility-green-*` / `utility-yellow-*`, no nombres inventados `utility-success-*` / `utility-warning-*`.
- `src/features/compensaciones/shared/compensacion-surface.tsx`: diálogos con foco, Escape y scroll; bloquear cierre durante una mutación en curso.
- `src/features/compensaciones/shared/compensacion-table-styles.ts`: hover y estilo de acciones de fila.
- `src/features/compensaciones/shared/compensacion-date-picker.tsx`, `compensacion-fecha-cell.tsx` y `src/components/application/date-picker/month-picker.tsx`: fechas y periodos.
- `src/features/compensaciones/evidencias/safetypay-meta-page.tsx` y `safetypay-pie-chart.tsx`: tablas SafetyPay y adaptación de Pie chart de Untitled UI cuando la ruta sí necesita distribución gráfica.
- `src/features/operaciones/efectivizacion/shared/components/route-kpi-card.tsx`: tipografía de títulos de KPI de Bancos.

### Pills responsivos

- Los badges/pills respetan el ancho disponible de su celda o contenedor y envuelven etiquetas largas en varias líneas. Conservar el texto completo, colores, bordes redondeados y altura natural; no invadir la columna siguiente ni usar elipsis para ocultar estados.
- El patrón vive en `components/base/badges/badges.tsx`: ancho máximo del contenedor, etiqueta con mínimo cero y saltos de línea; puntos, iconos, imágenes y botones no se comprimen. Reutilizarlo en todos los módulos y variantes; no corregir cada estado con un ancho fijo diferente. En tablas pequeñas, el desplazamiento horizontal sigue perteneciendo a la tabla.

### Jefatura de Sede: alineación con ATC

- Reutilizar diseño y componentes de las opciones compartidas. Cambiar el alcance y las acciones únicamente según permisos/contexto del servidor: sede/equipo, registro por colaborador, revisión independiente y consulta de colaboradores. Tener rol Jefe no concede administración de Sueldos, configuración ni edición de fichas.
- Reportes inline: Fecha de 10rem, Nro. Documento simple de 9rem cuando corresponda, nombres/penalidades/motivo flexibles. La Fecha va al final de los campos, antes de las acciones. En «Registrar Hallazgo» para Jefe de Sede, omitir Reportante (se asigna el usuario autenticado), y llamar «Colaborador» al selector de la persona reportada; otros roles conservan Reportante/Responsable. Error Detectado conserva, en este orden, los conceptos de Atención al Cliente: Error de Datos, Error en Registro Manual o Código, Mal Flujo CMR / Safety, Dejar Conversación / Proceso al Aire y Abandono Chat. Al seleccionar uno, mostrar su observación correspondiente, la penalidad y la comisión por detección con montos provenientes del catálogo del servidor; no fijar tarifas en el frontend. Los inputs dependientes del concepto se incorporan según la definición posterior del usuario. Agrupar Motivo con las acciones cuando evita una última fila de botones aislada; apilar en móvil y mantener ayuda de proceso en el título mediante tooltip.
- La selección autorizada de Colaborador en Llamadas forma parte de la misma captura, con Para mí como opción existente. No convertirla en una sección separada con explicación permanente.
- Mantener Mi Atención / Atención de Mi Sede y revisión del bono de sede como flujos distintos. Popups de solicitud/resultado, correcciones y detalles siguen el marco común: título pequeño, cierre/Escape, cuerpo desplazable y pie separado. El texto extenso usa campo ampliable; no retirar motivos ni validaciones que el contrato exige para resolver.
- Verificar primero los destinos reales del Centro de Trabajo y menú; no publicar automáticamente todas las rutas admitidas por una política de rol. Avisos sobre equipo/asignaciones/configuración se mantienen hasta corregir su causa; una homologación visual no inventa resultados.
