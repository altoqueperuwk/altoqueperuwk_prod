# Plan UI Reutilizable — Compensaciones

Fecha: 06/11/2026. Estado: implementación aplicada en desarrollo para las siete opciones; revisión visual por los demás roles pendiente. Véase [resultado y verificación](avances/ui-siete-rutas-20261106.md).

## 1. Objetivo y alcance

Homologar siete opciones usando **Llamadas como referencia visual de limpieza**: título, KPI, registro inline cuando corresponda y filtros con tabla. Aplicar Untitled UI y los patrones de `compensaciones-ui`.

Esta decisión actualiza las indicaciones anteriores: aprobar y rechazar serán acciones directas, sin confirmación ni formulario. No cambia quién puede resolver, los requisitos del bono ni su liquidación.

La referencia es la composición de Llamadas; su implementación actual de rechazo todavía solicita un motivo y también debe adaptarse.

## 2. Contrato visual compartido

- Título principal sin subtítulo. Ayuda de negocio, si es necesaria, en botón informativo con concepto, tipo, monto configurado y condición breve.
- Mantener KPI y paneles de dos capas redondeadas, con una sola separación entre cabecera y contenido; evitar barras vacías y bordes duplicados.
- Cabeceras de paneles y KPI: `text-xs font-medium text-tertiary`. Conservar jerarquía del título principal y títulos de diálogos.
- Registro frecuente inline; no convertir toda la captura en popup. Etiquetas cortas de una línea y anchos acordes al dato; permitir varias filas en pantallas pequeñas.
- No mostrar el selector del propio usuario al capturar para sí mismo. Resolver su identidad en servidor. Mostrar selector solo si el flujo permite registrar para otra persona.
- Botones del formulario juntos a la derecha: **Adjuntar**, cuando corresponda; **Borrador**, si existe ese estado; **Guardar | Cancelar**. Mantener tamaños y alturas consistentes.
- Guardar y Cancelar llevan `Save01` y `XClose`. Guardar usa color primario del proyecto; Cancelar, secundario. Cancelar limpia el alta inline; en edición cierra sin guardar.
- Eliminar textos explicativos permanentes y datos técnicos de consulta. Conservar errores accionables, validación de campos y estados de carga. Éxito mediante toast.
- Tabla compacta: DNI antes de Cliente, documento sin pill y sin cortes; estados con pill; fecha y hora en líneas separadas; importe PEN legible.
- Conservar filtros pertinentes, paginación y alcance en servidor. Periodo sincroniza Desde/Hasta cuando el flujo utiliza fechas mensuales.

## 3. Acciones de fila

Usar `ButtonUtility`, `size="xs"`, `color="tertiary"`, `compensationTableActionClass`, icono Untitled UI, tooltip breve y nombre accesible. Las acciones dependen del permiso y del estado; no todas aparecen para todos.

| Acción | Interacción objetivo | Condición |
| --- | --- | --- |
| Aprobar | Un clic, sin popup; indicador de proceso y toast | Revisor autorizado, registro resoluble y requisitos cumplidos |
| Rechazar | Un clic, sin popup; indicador de proceso y toast | Revisor autorizado y registro resoluble |
| Editar | Popup con campos editables y Guardar/Cancelar | Titular o perfil autorizado; estado editable según el módulo |
| Eliminar | Popup corto de confirmación con Eliminar/Cancelar | Estado y permiso admitidos; conservar trazabilidad |
| Adjuntar / Ver adjuntos | Popup de archivos | Cuando el flujo admita o exija evidencia |
| Enviar borrador | Confirmación breve y envío | Borrador propio válido; conservar este comportamiento ya definido |
| Nota | Popup pequeño con texto y Guardar/Cancelar | Si el módulo tiene notas; independiente de aprobar/rechazar |
| Ver detalle | Popup breve con la información útil de la fila y contenido truncado | Solo cuando aporte información adicional |

Eliminar utiliza la anulación/baja admitida por el módulo; no implica borrado físico del historial. Un registro aprobado o liquidado no se vuelve eliminable por esta homologación.

### Acción directa y contrato del servidor

1. Revisar los contratos de cada ruta: permisos, estado, separación de funciones y versión vigente.
2. Desacoplar el texto libre obligatorio de la decisión donde el backend aún lo exija. La nota humana será opcional e independiente; no inventar un motivo escrito por el usuario.
3. Registrar decisión, autor y fecha en auditoría, aun sin nota. Mantener elegibilidad, operación pagada, atribución y restricciones económicas existentes.
4. Bloquear doble clic y acciones incompatibles mientras se guarda; validar también en servidor. Ante un cambio concurrente, informar y actualizar la fila, sin mostrar éxito falso.
5. Actualizar fila, KPI y consulta después de la respuesta. Mostrar errores mediante toast o aviso contextual; no abrir un modal de aprobación/rechazo.

No permitir autoaprobación ni ampliar acceso entre usuarios/sedes. Ocultar un botón no sustituye la validación del servidor.

## 4. Adjuntos mediante botón

El formulario principal no tendrá dropzone ni input de archivo/evidencia visible. **Adjuntar** abre un popup con el control Untitled UI de selección/arrastre, lista de archivos, validación, quitar y botones de retorno.

- Mostrar en el botón un contador o indicador discreto de adjuntos, sin una nueva sección grande.
- Conservar la evidencia al cerrar y volver al formulario; Cancelar del popup descarta solo sus cambios no aplicados.
- Cancelar el alta elimina selecciones temporales. No crear registros de negocio al abrir o cerrar el popup.
- Mantener obligatoriedad por concepto: TikTok Live conserva la captura requerida; Llamadas no recupera la evidencia retirada; Innovación no recupera Enlace de evidencia.
- Donde hoy solo se almacena una URL, revisar soporte de archivos antes de implementar: almacenamiento privado, permisos de lectura, tipos/tamaño permitidos y metadatos. No simular una carga ni guardar rutas locales como evidencia.
- Conservar evidencia histórica consultable. La consulta de un adjunto debe respetar la misma autorización del registro.

## 5. Matriz por pantalla

| Opción y ruta | Ajuste previsto | Conservar del flujo |
| --- | --- | --- |
| Registro Nuevo — `/compensaciones/atenciones` | Mantener formulario compacto, limpiar textos; sustituir confirmaciones de revisión por iconos directos | Validación de cliente nuevo, atribución, ventana de siete días, vinculación y aprobación independientes por concepto; edición solo cuando esté permitida |
| TikTok Live — `/compensaciones/otros-bonos/tiktok_live` | Reemplazar bloque de carga inline por botón Adjuntar y popup; revisión directa | Captura obligatoria, atribución LIVE, plazo y comisión propia; no sumar la comisión LIVE dentro de Registro Nuevo |
| Atención Calificada — `/compensaciones/calificaciones` | Quitar subtítulo y explicación al pie; homologar acciones | QR/enlace y renovación, respuesta del cliente y vínculo de operaciones. Agregar/Visualizar conserva su selector; no convertirlo en aprobación |
| Referidos — `/compensaciones/referidos` | Quitar subtítulo; mantener Guardar/Cancelar, homologar revisión y edición permitida | Cliente nuevo o existente; match declarado por DNI/banco/monto con Efectivización al 1% pagada dentro del plazo definido; no incluir Pago Deuda/POS/Link |
| Llamadas — `/compensaciones/llamadas` | Base visual; adaptar rechazo directo y acciones autorizadas | Evidencia no obligatoria; mantener requisitos propios de contacto y comisión, sin agregar siete días por analogía |
| Tarjetas Erróneas — `/compensaciones/tarjetas-erroneas` | Unificar título con menú; completar Cancelar y trasladar captura de evidencia a Adjuntar; retirar explicación suelta | Detección, evidencia requerida y trazabilidad. No exigir operación pagada cuando el flujo permite intento bloqueado válido |
| Propuesta de Innovación — `/compensaciones/otros-bonos/propuesta_innovacion` | Mantener título corto y usuario propio implícito; Guardar/Cancelar/Borrador; detalle simple y acciones de borrador | Título/Descripción obligatorios, edición/envío/anulación de borrador; aprobación de propuesta e implementación comprobada siguen siendo etapas distintas |

“Guardar” no equivale a “Aprobar”. En Innovación no habilitar comisión únicamente por aprobar la propuesta si su regla exige implementación comprobada.

## 6. Reutilización entre roles

Una misma ruta conserva nombre, composición y componentes. Las capacidades y el estado determinan los controles; evitar páginas duplicadas por rol.

| Perfil | Comportamiento |
| --- | --- |
| ATC | Captura y consulta de registros propios; edición/adjuntos/borrador solo cuando el flujo lo admita. Sin facultades de aprobación por adoptar el diseño |
| Jefe de Sede | Misma composición en opciones compartidas; alcance de sede y controles únicamente conforme a permisos existentes |
| Facturación, Pagos y Marketing | Reutilizar solo las opciones habilitadas para cada perfil; respetar concepto, atribución y requisitos particulares |
| Administración | Revisión con iconos directos en registros autorizados. No añadir captura operativa donde su función sea solo revisar |

Las diferencias exigidas por el PDF o las decisiones de negocio permanecen. Esta homologación no otorga nuevas opciones de menú ni convierte todos los conceptos en la misma regla.

## 7. Implementación en tres bloques

### Bloque 1 — Base reutilizable y piloto

- [ ] Inventariar las siete rutas, sus componentes/RPC y permisos reales de edición, anulación, adjuntos y revisión.
- [ ] Resolver contratos que todavía exigen motivo para rechazar, manteniendo auditoría.
- [ ] Extraer únicamente patrones repetidos: acciones de fila, confirmación de eliminación, editor sencillo y popup de adjuntos. Reutilizar componentes compartidos existentes antes de crear otros.
- [ ] Aplicar el piloto a Llamadas y Registro Nuevo: sin subtítulos, acciones directas, estados de carga/error claros y diseño compacto.
- [ ] Validar con ATC y Administración; preparar comprobaciones del servidor para revisión y concurrencia.

Archivos de partida: `evidencias/llamada-actions.tsx`, `atenciones/captacion-revision-dialog.tsx`, `shared/compensacion-surface.tsx` y `shared/compensacion-table-styles.ts`, dentro de `src/features/compensaciones/`.

### Bloque 2 — Capturas y evidencias

- [ ] Aplicar la base a TikTok Live, Referidos y Tarjetas Erróneas.
- [ ] Implementar botón/popup de adjuntos donde corresponda y verificar almacenamiento/lectura autorizados.
- [ ] Completar Cancelar y restablecimiento de campos, validaciones y archivos temporales.
- [ ] Homologar editar/eliminar sin ampliar estados editables ni perder evidencia histórica.

### Bloque 3 — Calificaciones, Innovación y cierre transversal

- [ ] Aplicar la base a Atención Calificada e Innovación, conservando QR, selección de operaciones y etapas particulares.
- [ ] Revisar las siete rutas con ATC y las capacidades compartidas de los demás roles; comprobar Administración por separado.
- [ ] Verificar temas claro/oscuro, laptop pequeña, escritorio y móvil; tooltips, teclado, foco y retorno desde los popups.
- [ ] Actualizar manuales y `compensaciones-ui` con el patrón implementado y validado; señalar que Llamadas pasa a ser la referencia de limpieza visual.

## 8. Criterios de cierre

- [ ] Las siete páginas muestran únicamente el título principal, sin subtítulo explicativo.
- [ ] Formularios compactos con botones coherentes; no hay zonas de carga de archivos dentro de la captura principal.
- [ ] Aprobar/rechazar no abren popup ni exigen nota; autor, decisión y fecha permanecen auditados.
- [ ] Editar abre formulario breve; eliminar solicita confirmación y conserva historial.
- [ ] Ninguna acción aparece o se ejecuta fuera de permiso/estado; sin autoaprobación ni resolución repetida.
- [ ] Capturas, notas, datos y filtros no se pierden ante errores; adjuntos obligatorios se validan también al guardar.
- [ ] Las mutaciones refrescan tabla y KPI; las reglas de comisiones y su separación entre conceptos no cambian.
- [ ] Pruebas de comportamiento y permisos, verificaciones de SQL si corresponde y capturas DOM representativas. Documentar cualquier ruta no verificada; no afirmar cierre por una revisión visual únicamente.

Las listas anteriores conservan el alcance de aceptación original. El resultado enlazado distingue implementación, pruebas realizadas y revisión pendiente; no supone despliegue en producción.
