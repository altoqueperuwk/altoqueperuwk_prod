# Comparación visual legacy / desarrollo — 03 de octubre de 2026

## Resultado

La integración conserva parcialmente la estructura legacy, pero todavía no ofrece una experiencia equivalente. Asistencia y Colaboradores son las aproximaciones más claras. Configuración conserva los bloques iniciales, aunque sigue exponiendo demasiado detalle. Liquidaciones, Cierres, Reportes y la unificación de evidencias requieren mayor adaptación del lenguaje y distribución.

No se asigna un porcentaje de semejanza: no se realizó una medición de imágenes ni prueba de usabilidad con el cliente. Esta es una inspección visual y del DOM, no una certificación de cálculos o de funcionalidades completas.

## Método y límites

- Se consultaron las capturas locales de producción; no se ingresó ni modificó la web productiva.
- Se recorrieron las nueve rutas de Compensaciones en localhost con la sesión del administrador.
- Se guardaron capturas nuevas en `comparacion_desarrollo/2026-10-03/`, excluidas de Git por posible información interna.
- Se utilizó temporalmente un viewport de 1334 × 890, igual al tamaño de las capturas legacy inspeccionadas, y se restauró el tamaño original al finalizar. Igual viewport no implica igual ancho útil: el legacy tiene sidebar visible; desarrollo mostró un botón para abrir menú.
- Configuración se inspeccionó por DOM completo, inicio, tramo intermedio y pie con desplazamiento vertical. Las demás rutas se inspeccionaron principalmente en su vista inicial.
- Colaboradores y Asistencia contienen datos ficticios. Liquidaciones, Cierres, Reportes y Resumen carecen de período disponible; no se abrió uno, no se calcularon liquidaciones ni se registraron pagos.
- Las capturas legacy `05_colaboradores_top.png` y `05_colaboradores_bottom.png` están desenfocadas por un overlay de carga. Sirven para distribución general, no para comparar detalles finos. Se complementaron con las imágenes de Colaboradores proporcionadas en el chat.
- No se recorrieron todos los modales ni todos los tabs de reportes en esta revisión. No se valida todavía una réplica integral ni comportamiento móvil.

## Comparación por opción

| Desarrollo | Referencia legacy | Evaluación visual | Adaptación prioritaria propuesta |
| --- | --- | --- | --- |
| Resumen | Dashboard / estadísticas | No concluyente: solo estado vacío sin período | Validar la vista poblada antes de juzgar indicadores o gráficos. |
| Colaboradores | Colaboradores | Estructura cercana: tarjetas con información laboral, compensación, jornada y cuentas | Compactar filtros y altura, alinear secciones de tarjetas; priorizar datos conocidos sobre el nombre técnico del plan. |
| Asistencia | Control de Asistencia | Estructura cercana: cabecera, archivo, cinco indicadores y tabla con estados | Compactar cabecera multihorario, unir visualmente filtros y tabla; recuperar acceso reconocible a historial. |
| Evidencias | Calificaciones / Llamadas / Tarjetas erróneas / Referidos | Baja familiaridad de entrada: listado genérico y botón Nueva evidencia sustituyen pantallas específicas | Exponer accesos o pestañas con los nombres legacy y formularios por tipo, conservando la entidad genérica detrás. |
| Incidencias | Reportes de penalidad / Auditoría de pagos | Parcial: mantiene Recibidos, Enviados e Historial, pero cambia indicadores y columnas | Dar entradas claras a Penalidades y Auditoría de pagos; usar vocabulario de cliente/trabajador/motivo cuando corresponda. |
| Liquidaciones | Sueldos | Distribución distinta: apertura/cálculo, cuatro KPIs y tabla administrativa | Presentar Sueldos como nombre reconocible, mes visible/estado y tabla operativa; mantener cálculo y trazabilidad como soporte. |
| Cierres | Cierre mensual | Distinta: política e historial dominan sobre el resumen del mes | Priorizar mes/estado, pendientes antes de cerrar, resumen de dinero y detalle; colocar historial/ajustes después. |
| Configuración | Administración | Parcial: título y bloques familiares, pero volumen mucho mayor | Compactar detalle por cargo y penalidad sin perder configurabilidad; corregir unidades y el tratamiento de fórmulas. |
| Reportes | Reportes | Distinta: pestañas y tablas reemplazan formulario financiero + indicadores + gráficos | Recuperar portada financiera con mes/sede/totales y descarga, después indicadores y resúmenes; conservar tabs especializados como secundarios. |

La ausencia de filas en las pantallas financieras no demuestra una brecha backend. La diferencia de estructura y etiquetas sí es observable incluso con tablas vacías.

## Hallazgos concretos de Configuración

1. El legacy muestra parámetros generales; bonos de jefatura al lado de tarjetas comerciales; metas por sede a ancho completo; valores por cargo; penalidades. Desarrollo muestra parámetros; bonos al lado de metas; valores por cargo; una tabla adicional de bonos; jornadas; penalidades. La exclusión de tarjetas comerciales es consistente con la directriz de no duplicar ese módulo, pero no exige comprimir las metas en la columna lateral.
2. El DOM actual contiene **8 filas de valores por cargo, 61 de bonos/comisiones y 48 de penalidades**. Esa extensión hace que jornadas y penalidades queden lejos del inicio. El legacy inspeccionado tiene una tabla compacta de penalidades de Atención al Cliente; el nuevo esquema incorpora más reglas, pero estas pueden presentarse agrupadas o filtradas.
3. Los importes se muestran como números sin prefijos/sufijos visibles consistentes `S/`, `%` y `/min`. Por ejemplo, comisión por referido aparece como `0.4` bajo una columna genérica MONTO / PORCENTAJE, y la tardanza como `0.5` sin unidad junto al input. Esto perjudica comprensión aunque los valores sean correctos internamente.
4. Horas extra por tramos aparece repetida como input editable `0`. La interfaz debe distinguir una fórmula de una tarifa fija: mostrar resumen de tramos y acceso a su configuración, no sugerir que cero es el precio de la hora extra. Esta observación no prueba que el cálculo backend sea cero.
5. Bonos de innovación y otras reglas aparecen arriba y también desglosados por cargo. Debe explicarse el ámbito o evitar duplicar controles equivalentes; no se comprobó aquí si ambos controles comparten persistencia.
6. El legacy ofrece Guardar parámetros en una barra persistente inferior. Desarrollo lo muestra en cabecera y al final, pero no mantiene una acción visible en el tramo intermedio capturado. Proponer pie sticky con cambios pendientes y guardado explícito.
7. La configuración avanzada ya es secundaria: se debe conservar ese acierto, evitando volver a exponer planes/versiones/reglas técnicas como entrada habitual.
8. Los cargos y montos del nuevo esquema no deben revertirse a los del legacy solo para igualar la captura. Se replica la distribución y el lenguaje; la fuente de reglas vigente sigue siendo el esquema actualizado y las decisiones confirmadas.

## Principios para el siguiente ajuste

- Conservar Untitled UI, tokens semánticos, accesibilidad, motion/react y componentes compartidos. No copiar colores crudos ni CSS del legacy.
- Mantener identidad del sistema propio; la familiaridad depende sobre todo de títulos, orden, formularios específicos, columnas y acciones, no de copiar cada píxel.
- Usar etiquetas familiares: Sueldos, Cierre mensual, Calificaciones, Llamadas, Referidos y Tarjetas erróneas. No implica duplicar tablas o servicios.
- Aplicar un patrón compacto: título → mes/estado cuando corresponda → indicadores → formulario/filtros → tabla → detalle/historial secundario.
- No quitar validaciones, permisos, versionado, estados congelados ni separación entre sueldo y comisiones para imitar una captura.
- Revisar navegación: en este viewport se vio menú mediante botón, mientras el legacy mantiene las secciones visibles. Verificar el breakpoint y compatibilidad con la convención del proyecto de sidebar fijo de 280px antes de cambiarlo.

## Secuencia recomendada de cambios (no implementada en esta inspección)

1. Configuración: unidades monetarias, compactación por cargo/concepto, fórmulas diferenciadas y guardado persistente.
2. Liquidaciones y Cierres: recuperar composición operativa y nombres familiares, manteniendo los procesos backend.
3. Evidencias e Incidencias: entradas por función legacy, formularios y bandejas específicas sobre los servicios existentes.
4. Reportes: portada consolidada y gráficos/indicadores, con tabs técnicos secundarios.
5. Acabado de Colaboradores/Asistencia y validación responsive, scroll horizontal, modales, estados vacíos/carga/error y accesibilidad.
6. Comparación poblada de finanzas usando un período ficticio autorizado y revisión de todas las acciones sin efectuar pagos reales.

## Evidencias de desarrollo

- [Configuración, inicio comparable](comparacion_desarrollo/2026-10-03/configuracion-top-1334.jpg)
- [Configuración, tabla intermedia](comparacion_desarrollo/2026-10-03/configuracion-cargos-bonos.jpg)
- [Configuración, pie](comparacion_desarrollo/2026-10-03/configuracion-bottom-1334.jpg)
- [Colaboradores](comparacion_desarrollo/2026-10-03/colaboradores-top.jpg)
- [Asistencia](comparacion_desarrollo/2026-10-03/asistencia-top.jpg)
- [Evidencias](comparacion_desarrollo/2026-10-03/evidencias-top.jpg)
- [Incidencias](comparacion_desarrollo/2026-10-03/incidencias-top.jpg)
- [Liquidaciones](comparacion_desarrollo/2026-10-03/liquidaciones-top.jpg)
- [Cierres](comparacion_desarrollo/2026-10-03/cierres-top.jpg)
- [Reportes](comparacion_desarrollo/2026-10-03/reportes-top.jpg)
- [Resumen](comparacion_desarrollo/2026-10-03/resumen-top.jpg)

No se modificaron frontend, SQL ni datos de negocio. No se ejecutó npm run build.

## Primera implementación posterior a la inspección: Configuración

El 03 de octubre se aplicó el primer bloque visual en `src/features/compensaciones/configuracion/configuracion-operativa.tsx`:

- Metas por sede a ancho completo; nombres familiares en los parámetros generales.
- Unidades visibles S/, %, /min, /hora, /día y /unidad según tipo de cálculo, sin convertir el valor almacenado.
- Bonos adicionales y jornadas en bloques desplegables. Bonos y penalidades filtrables por cargo, con opción de mostrar todos; se conservan los valores editados al plegar o filtrar.
- Se omiten en la tabla de bonos las mismas reglas que ya tienen control superior; no se fusionan reglas de cargos diferentes.
- Penalidades inicialmente de Atención al Cliente: 8 filas en el conjunto actual frente a las 48 anteriores. Los códigos técnicos quedan en la configuración avanzada, no se eliminan del modelo.
- Horas extra con método RECARGO_TRAMOS se presentan como recargos calculados; otras fórmulas ofrecen acceso a condiciones. No se editan como tarifa cero.
- Barra sticky Guardar parámetros y aviso de cambios pendientes, conservando el guardado explícito y los contratos de servicio existentes.
- No se recrea configuración de tarjetas comerciales ni se revierten cargos/montos del esquema vigente.

Validación: seis pruebas del componente aprobadas (estructura, unidades, tramos, no duplicación, guardado simulado de un porcentaje después de plegar y versión publicada en solo lectura), TypeScript sin emisión y comprobación DOM del selector por cargo, recargos y distribución. No se ejecutó build ni se guardaron parámetros reales durante la revisión del navegador. No hubo cambios SQL ni despliegue backend.

Evidencias: [Inicio refactorizado](comparacion_desarrollo/2026-10-03/configuracion-refactor-top-1334.jpg), [Penalidades compactas](comparacion_desarrollo/2026-10-03/configuracion-refactor-penalidades.jpg).

Los otros ocho módulos mantienen el diagnóstico anterior. Continúan pendientes las fases 2–6; esta entrega no implica que la refactorización visual global haya terminado.

## Segunda implementación: Sueldos y Cierre mensual

El 03 de octubre se completó el siguiente bloque visual, conservando Untitled UI y los servicios existentes:

- Sueldos conserva la ruta Liquidaciones, pero presenta mes visible, filtros y tabla como elementos principales. Se separan sueldo, bonos, comisiones, descuentos, total y pagado. Resumen y apertura de nuevos meses quedan desplegables; la aprobación y el registro de pagos siguen en el detalle existente.
- Cierre mensual presenta mes a cerrar, indicadores, pendientes y resumen de dinero en paralelo. Se añade detalle del mes paginado mediante la consulta existente de liquidaciones. Historial de snapshots y ajustes posteriores permanecen disponibles en bloques desplegables.
- Se ignoran respuestas obsoletas al consultar liquidaciones, historial y prevalidación. Cerrar exige una prevalidación vigente del período seleccionado y mantiene los bloqueos del backend.
- Los agregados no disponibles se muestran como guiones, no como cero ni como sumas de una página. No se inventan cargos, días pagables o estados independientes de sueldo/comisiones que esta consulta no proporciona.
- No hubo modificaciones SQL, nuevas RPC, cambios de permisos, registro de pagos ni cierres reales. No se ejecutó npm run build.

Validación: siete pruebas nuevas aprobadas (cuatro de detalle del mes y tres de controles de cierre), seis pruebas de Configuración aún aprobadas, TypeScript sin emisión y revisión DOM de ambas rutas. Las pruebas usan servicios simulados. En desarrollo no había períodos financieros: la evidencia DOM valida distribución y estados vacíos, no una liquidación poblada ni un pago end-to-end.

Capturas: [Sueldos refactorizado](comparacion_desarrollo/2026-10-03/sueldos-refactor-top.jpg), [Cierre mensual refactorizado](comparacion_desarrollo/2026-10-03/cierre-refactor-top.jpg).

Próximo bloque: Evidencias e Incidencias. Continúan pendientes Reportes, acabado responsive global y validación financiera poblada; no se considera terminada la refactorización completa.

## Tercera implementación: Evidencias e Incidencias

Se recuperan las entradas familiares del legacy sin agregar rutas ni alterar contratos backend:

- Evidencias incorpora Calificaciones, Llamadas, Tarjetas erróneas, Referidos y Otros bonos. Cambiar opción consulta su categoría desde el servicio, reinicia paginación/tipo/estado y actualiza el título. No filtra únicamente las filas de una página.
- Llamadas, tarjetas y calificaciones muestran el formulario de registro dentro de la página, con los mismos requisitos vigentes del backend (colaborador, cliente, fecha y sustento según tipo). Tipo se omite si hay una única opción; notas y sustento adicional quedan desplegables, abiertos inicialmente para calificaciones. Todas las evidencias mantiene el alta mediante modal.
- Las tablas de esas tres categorías incorporan cliente/DNI desde el snapshot disponible y quién registró. No inventan datos faltantes; se retiran PK visibles.
- Referidos permanece como consulta y revisión de evidencia vinculada a operaciones. No se agrega un alta manual ni un cálculo de comisión separado del proceso existente.
- Incidencias separa Reportes de penalidad y Auditoría de pagos, conservando Recibidos, Enviados, Historial y Todos. Nuevo reporte despliega un formulario en la página con catálogo limitado a la categoría elegida. Responsable y reportante siguen siendo selecciones explícitas; no se presupone una sede ni se asigna automáticamente el usuario a un colaborador.
- Revisar/decidir permanece en los modales de detalle existentes: no se agregan aprobaciones directas que omitan requisitos, descargos o pasos de revisión. Tampoco se fijan tarifas históricas de S/ 0.20, S/ 2 o S/ 10 en la interfaz.
- Protección contra respuestas obsoletas en ambas bandejas y en la consulta de penalidades por responsable/fecha. Ante error, resumen no disponible y mensaje visible, en lugar de aparentar cero casos.

Validación: seis pruebas nuevas con servicios y formularios simulados para categorías, catálogo del formulario, Referidos sin alta manual, cambio de bandeja, respuesta obsoleta y error de acceso. Revisión DOM real de Llamadas y del formulario de Auditoría de pagos sin ingresar ni enviar datos. No se probó el alta end-to-end ni una aprobación económica real. No hubo cambios SQL ni despliegue backend; no se ejecutó build.

Evidencias: [Llamadas y formulario](comparacion_desarrollo/2026-10-03/evidencias-llamadas-refactor.jpg), [Auditoría y nuevo reporte](comparacion_desarrollo/2026-10-03/incidencias-auditoria-refactor.jpg).

Siguiente bloque: Reportes. Permanecen pendientes la validación poblada y el acabado visual/responsive de conjunto. Esta entrega acerca la navegación y composición al legacy; no certifica equivalencia completa de sus funciones.

## Cuarta implementación: Reportes

Se reemplaza la navegación superior de seis bandejas técnicas por un selector Tipo de reporte, conservando General financiero, Resumen por sede, Conceptos, Asistencia, Productividad y Pagos. La portada financiera presenta mes, sede, estado y fuente, con importes explícitos de sueldo bruto, bonos, comisiones, descuentos, total a pagar, pagado y saldo. El sueldo es bruto: no se renombra como neto ni se vuelven a descontar penalidades de un total ya calculado.

La portada reúne indicadores de clientes nuevos, efectivización en siete días, operaciones pagadas, calificaciones, jornadas con tardanza y días pagables. Puntualidad se describe como cantidad de jornadas con tardanza, no reproduce la fracción ambigua del legacy. Se conserva cada definición del contrato backend; no se inventa un puntaje financiero ni se mezclan operaciones del mes con clientes efectivizados en siete días.

Los gráficos de barras muestran conversión y productividad por sede. Debajo aparecen Resumen financiero por sede y Productividad por colaborador, seguidos del detalle financiero exportable. El historial de exportaciones se mantiene desplegable. No se implementa una torta sumando ingresos con descuentos: son magnitudes de naturaleza distinta, no partes independientes de un total.

Las tres consultas auxiliares (PRODUCTIVIDAD, ASISTENCIA y SEDES) usan el mismo mes y sede y los servicios existentes. Un fallo parcial no elimina el financiero ni habilita acceso adicional; indicadores ausentes se presentan como guiones con aviso. Se ignoran respuestas de filtros anteriores y se bloquea descargar durante la actualización. Tablas con paginación local real; la exportación conserva el conjunto completo del reporte, no solamente la página visible.

No se modificaron SQL, RPC, tarifas o datos. Se preservan PDF/XLSX/CSV y el registro de auditoría de exportaciones. El botón genera el tipo de reporte seleccionado; los indicadores auxiliares de la portada no se añaden al PDF financiero existente. El historial consultado está limitado a los últimos 50 registros por el servicio vigente.

Validación: seis pruebas nuevas con servicios y exportador simulados para totales/indicadores, mes inexistente, fallo parcial de acceso, respuesta obsoleta, auditoría de exportación y paginación sin truncar exportación. DOM real: portada y estados vacíos sin períodos financieros disponibles; no se descargaron archivos ni se generaron registros de exportación reales. TypeScript sin emisión; no se ejecutó build.

Captura: [Portada de Reportes refactorizada](comparacion_desarrollo/2026-10-03/reportes-refactor-top.jpg).

Siguiente fase: acabado global de Colaboradores/Asistencia, responsive, modales y scroll; después validación financiera poblada. Los bloques visuales no sustituyen pruebas end-to-end con períodos y permisos representativos.

## Quinta implementación: responsive, modales y scroll

Se añade `CompensacionSurface`, reutilizando ModalOverlay, Modal y Dialog de Untitled UI/React Aria. Se sustituyen las capas manuales de los formularios y detalles de Compensaciones, incluida la confirmación de cierre y el drawer de Colaboradores. Se preservan los formularios inline sin abrir un diálogo. El contenedor maneja foco modal, Escape, retorno de foco y bloqueo del fondo; durante las operaciones marcadas como ocupadas se bloquea el descarte por Escape/backdrop. Los controles explícitos Cancelar/Cerrar mantienen sus callbacks existentes.

Los paneles tienen altura acotada por `100dvh`, scroll vertical y áreas flexibles con `min-height: 0`. La cabecera del drawer limita su altura al 50% del viewport para dejar accesible el cuerpo en móvil. No se cambiaron cálculos, servicios ni decisiones financieras.

DataTable compartido: ancho mínimo cero, scroll interno accesible por foco/teclado, nombre de región y estado de carga. Paginación centrada y con wrapping; botones anterior/siguiente con nombre accesible y deshabilitados durante carga. Esta mejora es compartida también por otros módulos que usan DataTable, sin alterar sus contratos ni guardados de estado. Las tres tablas operativas de Configuración reciben regiones desplazables accesibles por teclado.

Validación DOM en 390×844: Resumen, Colaboradores, Asistencia, Evidencias, Incidencias, Liquidaciones, Cierres, Configuración y Reportes no desbordaron horizontalmente la página. En páginas con scrollbar vertical, ancho útil de main 375 px y scrollWidth 375 px; body 390 px. Configuración y Resumen se revisaron además a 768×1024 sin desbordamiento horizontal de main. No se alteró la política de sidebar ni sus breakpoints.

Importador real en móvil: apertura sin carga de archivo, Escape y retorno del foco a Subir Excel confirmados. Ficha laboral ficticia revisada sin editar. Asistencia poblada con los datos ficticios preexistentes: tabla de 1347 px dentro de región de unos 325 px; desplazamiento por ArrowRight confirmado con scrollLeft 40 px. No se crearon datos ni se guardaron solicitudes, aprobaciones, pagos o cierres durante esta revisión.

Pruebas: cuatro nuevas para superficie inline/foco/Escape/restauración/bloqueo ocupado y dos para scroll/paginación de DataTable. Regresión seleccionada: 31 pruebas aprobadas en siete archivos (superficie, DataTable, Configuración, Asistencia, Cierres, Evidencias y Reportes). La prueba de foco inicial comprueba el diálogo, que es el destino inicial de React Aria, no asume que deba enfocarse el primer input.

Capturas: [Importador móvil](comparacion_desarrollo/2026-10-03/asistencia-modal-mobile.jpg), [Ficha móvil](comparacion_desarrollo/2026-10-03/colaborador-drawer-mobile.jpg), [Tabla desplazable](comparacion_desarrollo/2026-10-03/asistencia-tabla-mobile-scroll.jpg), [Configuración tablet](comparacion_desarrollo/2026-10-03/configuracion-tablet.jpg). Las capturas son evidencia puntual, no certificación de todos los estados.

Sin cambios SQL, despliegue backend ni build. Pendiente: prueba financiera end-to-end con período poblado, permisos representativos y estados de error/revisión. La revisión responsive no valida pagos reales ni cada formulario financiero con datos.

### Sexta implementación: color y orientación en Configuración

Cambios exclusivos de la vista operativa de Configuración, sin estilos globales ni modificaciones de servicios o SQL. Se conservan la distribución familiar del legacy, los campos y sus valores, los detalles plegables, las condiciones de edición y la barra de guardado.

- Pagos y sueldos: azul; bonos: verde; metas: violeta; horarios: ámbar; descuentos: rojo. Se utilizan tokens utility de Untitled UI, compatibles con los temas existentes, nunca colores Tailwind crudos.
- Cabeceras con iconos, bordes superiores de color y descripciones legibles. Las tarifas y metas se agrupan en tarjetas internas; las tablas usan cabeceras con tinte por categoría.
- Navegación rápida con seis enlaces a secciones. No reemplaza el menú ni las opciones avanzadas. Texto e iconos acompañan al color; horarios sigue siendo un bloque expandible.
- Importes con mayor peso tipográfico y aviso de cambios pendientes resaltado, sin modificar unidades ni fórmulas.

Validación: siete pruebas de Configuración aprobadas, incluyendo enlaces y destinos; TypeScript sin errores. DOM oscuro a 1151 px: acentos diferenciados y enlace Descuentos confirmado. Móvil 390×844: body 390 px, main scrollWidth 375 px, sin desbordamiento horizontal de página. No se guardaron cambios ni se cambiaron preferencias de tema. El modo claro utiliza los mismos tokens, pero no se realizó captura de ese modo en esta pasada.

Capturas: [Configuración con color](comparacion_desarrollo/2026-10-03/configuracion-color-desktop.jpg), [Configuración móvil](comparacion_desarrollo/2026-10-03/configuracion-color-mobile.jpg). Sin build completo.

### Ajuste de textos en Configuración

Etiquetas y cabeceras en estilo oración, sin mayúsculas forzadas. Se retiró “default”, se acortaron ayudas y el título de penalidades, y se mantuvieron unidades, condiciones de solo lectura y conservación de valores históricos. Los nombres de conceptos recibidos del backend no se reescriben. Siete pruebas aprobadas; revisión visual sin guardar datos. [Captura](comparacion_desarrollo/2026-10-03/configuracion-textos-breves.jpg).

### Bloques compactos en fila

Bonos de jefatura y metas por sede comparten una fila cuando el contenedor dispone de al menos 880 px; se apilan por debajo de ese ancho. Las tablas y pagos mantienen ancho completo. Se usa una consulta de contenedor para respetar el espacio real disponible con sidebar, sin cambiar modales ni lógica de guardado.

DOM: a 1151 px ambos bloques tienen el mismo top y 534 px de ancho; a 390 px se apilan, con 327 px de ancho y body sin desbordamiento. [Captura de la fila](comparacion_desarrollo/2026-10-03/configuracion-bloques-en-fila.jpg). Sin build ni cambios SQL.
