# Plan: Caza de Errores de Atención al Cliente y Jefatura

Fecha: 11/11/2026  
Estado: implementación iniciada el 11/11/2026. SQL111 está instalado en desarrollo; las rutas, capturas y revisión de consecuencias tienen cambios locales. Producción no fue actualizada.

## Objetivo

Dar al Jefe de Sede tres accesos directos de registro, conservar una bandeja común de Auditoría Activa y reflejar correctamente en los dashboards las consecuencias aprobadas para el asesor ATC y, cuando corresponda según el PDF, para su Jefe de Sede. Administración es el superior inmediato del Jefe y conserva la revisión y el registro de las penalidades de Jefatura.

## Reglas confirmadas

1. Las nuevas opciones son tres accesos visibles en los menús de Jefatura. Cada acceso tiene su propia pantalla/listado y formulario de captura inline, siguiendo la estructura de Referidos.
2. Los accesos comparten el expediente de Auditoría Activa y sus listas de seguimiento; no crean tres flujos económicos ni tablas desconectadas.
3. Las tres opciones y sus títulos son:
   - **Mal Flujo SafetyPay** → `ATC_MAL_FLUJO`.
   - **Conversación / Proceso al Aire** → `ATC_ABANDONO_CHAT` o `ATC_PROCESO_AIRE`.
   - **Error en Registro Manual o Código** → `ATC_ERROR_DATOS` o `ATC_ERROR_REGISTRO`.
4. Campos/checkboxes ya acordados:
   - **Mal Flujo SafetyPay:** DNI del cliente con validación de existencia; checks **Monto vacío**, **Monto erróneo**, **Código vacío**, **Respuesta genérica**; **Notas**.
   - **Conversación / Proceso al Aire:** DNI del cliente validado y **Notas**; checks de **Abandono Chat**: **Demora excesiva (+20 min)**, **Chat desatendido**, **Pago/voucher ignorado**; checks de **Proceso al Aire**: **Datos de cuenta incompletos**, **Datos de tarjeta incompletos**.
   - **Error en Registro Manual o Código:** DNI del cliente validado, **Notas**, checkboxes de **Concepto** (**Error de Datos** o **Error en Registro Manual o Código**, selección exclusiva por código de penalidad) y dropdown **Tipo de error** con **DNI incorrecto**, **Nombre incorrecto**, **Celular incorrecto**, **Correo incorrecto**, **Código de comunidad incorrecto** y **Otro dato incorrecto**. No asignar el concepto por conjetura.
5. Los checks/selectores describen una observación y no son por sí mismos multiplicadores de monto. Los importes se rigen por el concepto y la resolución de Administración.
6. En los tres formularios, DNI identifica y valida la existencia del cliente; se incluye **Notas**, sin input de Evidencia. El label es **Colaborador** (no Responsable), el Jefe logueado es el reportante, se omite el campo redundante Reportante y **Fecha** se coloca al final. La fecha, colaborador y documento conservan validación de servidor.
7. El Jefe registra el hecho de su colaborador ATC. Administración tiene alcance para revisar los casos de todos los roles y decide si aprueba o rechaza cada bono y penalidad que corresponda. El Jefe no se registra ni aprueba una penalidad propia.
8. Un hallazgo aprobado puede producir consecuencias acumuladas para más de una persona: penalidad del ATC, comisión de Auditoría Activa de S/ 1.00 para el Jefe reportante y, si aplica la regla del PDF, una penalidad para el Jefe. Aprobar una consecuencia no elimina las demás.
9. El trabajador ve en su Dashboard sus propios conceptos y el estado pendiente/aprobado/rechazado; no ve los conceptos personales de otros trabajadores.
10. Las dos opciones que agrupan conceptos presentan una selección explícita antes de marcar checks; no se infiere el concepto ni se mezclan checks de conceptos distintos en un mismo reporte.
11. No se fijan importes en el frontend; tarifas y snapshots provienen de la configuración vigente del servidor.

## Estado actual y brechas identificadas

- `AUDITORIA_ACTIVA` ya permite al Jefe reportar a un ATC de su equipo y restringe la revisión a Administración, mediante SQL110 y el RPC de incidencias.
- El catálogo de penalidades contiene los cinco conceptos ATC con penalidad de referencia S/ 2.00 y monto de reportante S/ 1.00.
- La resolución vigente aplica la penalidad a la persona responsable y guarda el importe del reportante usando `BONO_REPORTE_INCIDENCIA`. La tabla de conceptos de Jefatura presenta `COMISION_AUDITORIA_ACTIVA`; alinear el concepto generado para que la comisión de S/ 1.00 se vea con ese nombre y el estado de aprobación correspondiente.
- El flujo vigente no crea un evento de penalidad para el Jefe vinculado al hallazgo ATC. Cuando Administración confirma que corresponde, la penalidad del Jefe debe quedar atribuida a él y enlazada al hallazgo original.
- El PDF indica que el Jefe de área también puede ser penalizado por faltas de su personal y detalla conceptos/condiciones de Jefatura. Sin embargo, no presenta una matriz explícita que empareje uno por uno los cinco conceptos ATC con una penalidad del Jefe. La implementación debe conservar el catálogo del PDF y hacer que Administración determine qué consecuencias se aprueban, sin inferir equivalencias no escritas.
- La resolución y ambos dashboards deben soportar estados pendientes/aprobados/rechazados para cada consecuencia y mostrar cada concepto únicamente al trabajador afectado.
- Hoy el catálogo de Centro de Trabajo deriva sus tarjetas de rutas autorizadas; la política de rutas de Jefatura y el allow-list SQL110 conocen la ruta base `/compensaciones/auditoria-activa`, pero no las tres nuevas rutas.
- `tb_compensacion_evento_referencia` no admite referencias a otro evento. No reutilizarla para el vínculo padre/hijo; añadir una relación con FK y unicidad, o demostrar primero que ya existe un mecanismo equivalente.

## Menús y rutas propuestas

Mantener `/compensaciones/auditoria-activa` como bandeja y consulta de todos los hallazgos. Añadir estos tres destinos de captura, cada uno con modal propio y retorno a la bandeja:

| Destino | Ruta propuesta | Captura inicial |
|---|---|---|
| Mal Flujo SafetyPay | `/compensaciones/auditoria-activa/mal-flujo-safetypay` | `ATC_MAL_FLUJO`; checks de monto/código/respuesta |
| Conversación / Proceso al Aire | `/compensaciones/auditoria-activa/conversacion-proceso` | Check group de `ATC_ABANDONO_CHAT` o de `ATC_PROCESO_AIRE` |
| Error en Registro Manual o Código | `/compensaciones/auditoria-activa/error-registro` | Check group correspondiente a `ATC_ERROR_DATOS` o `ATC_ERROR_REGISTRO` |

Las rutas son propuesta de este plan; conservar nombres de menú aprobados por el usuario. El permiso de bandeja existente no debe conceder automáticamente los tres permisos de captura ni viceversa.

## Flujo de negocio propuesto

1. El Jefe entra desde uno de los tres accesos y registra Colaborador, DNI de cliente, concepto/checks, notas y Fecha al final. El servidor vuelve a validar cliente, asignación y sede vigentes.
2. Se guarda un expediente ATC con el Jefe como reportante y el asesor como responsable. El dashboard del ATC recibe solo sus propios casos.
3. Administración revisa el expediente y decide cada concepto económico que corresponda: penalidad del ATC, comisión de Auditoría Activa del Jefe y, cuando aplique, penalidad del Jefe. La comisión y una penalidad del Jefe pueden coexistir para el mismo hallazgo, según el PDF y la decisión administrativa.
4. Cada consecuencia aprobada o rechazada queda trazada con responsable, concepto, importe calculado por servidor, fundamento, evidencia y revisor. La penalidad del Jefe se enlaza al hallazgo ATC original; no se crea desde el perfil Jefe ni como captura sin contexto.
5. Mientras Administración no decida, cada concepto aparece como pendiente en el Dashboard personal de su trabajador. Una aprobación refleja el importe y estado aprobados; un rechazo mantiene el historial sin aplicar el descuento/bono. Una decisión sobre una persona no cambia la visibilidad de la otra.
6. El Dashboard del Jefe mantiene separados **Comisión de Auditoría Activa** y cada **penalidad personal**. El Dashboard ATC muestra solo los conceptos propios del asesor. Reintentos no duplican ningún evento ni consecuencia.

### Regla del PDF y límite de automatización

La regla confirmada es que las consecuencias se acumulan por concepto y Administración decide al final qué aprobar o rechazar. El PDF permite que el Jefe reciba la comisión de S/ 1.00 por el error que detectó/reportó y que también tenga una penalidad por faltas de su equipo. El mismo PDF describe condiciones propias para cada penalidad de Jefatura, pero no muestra una tabla uno-a-uno entre los cinco conceptos de penalidad ATC y esos conceptos de Jefatura:

- `JEFE_ERROR_SUPERVISION` aplica cuando el error supera el filtro del Jefe y lo detecta Facturación; no equivale por defecto a un error que el Jefe detectó y corrigió antes de escalar.
- `JEFE_ABANDONO_SOLIDARIO` requiere chat del equipo sin respuesta por más de 20 minutos; no todos los casos `ATC_PROCESO_AIRE` prueban ese umbral.
- Los demás tipos de penalidad de Jefatura (queja tardía, uniforme, cuadro e indisciplina) tienen condiciones propias y no se deben inferir a partir de cualquier hallazgo ATC.

Por tanto, no automatizar una equivalencia que el documento no establece. Administración resolverá **por consecuencia**: la penalidad del ATC, la comisión del Jefe y la penalidad del Jefe pueden quedar con decisiones independientes aunque nazcan del mismo hallazgo. El sistema conserva sus vínculos y trazabilidad; cada consecuencia mantiene su propio estado pendiente/aprobado/rechazado y solo afecta económicamente al trabajador correspondiente cuando Administración la apruebe.

## Fases de trabajo

### Fase 0 — Contrato de resolución (cerrado)

- Confirmar rutas y etiquetas finales con el usuario; las opciones, labels de checkbox y el orden Fecha al final ya están definidos en este plan.
- Implementar la resolución independiente de cada consecuencia. El PDF y las respuestas del usuario definen que ATC puede recibir su penalidad, el Jefe su comisión de S/ 1.00 y también una penalidad cuando corresponda; no inventar emparejamientos ausentes del documento.
- Determinar cómo Administración indica la penalidad de Jefatura aplicable según concepto/condición y qué fundamento/evidencia persiste.
- Definir el estado pendiente/aprobado/rechazado por consecuencia y su reflejo en cada Dashboard personal.
- Selección de concepto explícita en las dos opciones agrupadas; los checks pertenecen al código seleccionado. DNI y Notas en las tres capturas, sin Evidencia obligatoria. No multiplicar importes por cada check individual.

**Salida:** contrato de resolución, conceptos, permisos, estados, evidencia y selección del concepto definido.

### Fase 1 — Rutas, menús y permisos

- Añadir los tres destinos a `compensationDestinations` y al orden/grupos de `compensaciones-navigation.ts`; mostrarlos en Centro de Trabajo y menú solo cuando la ruta esté autorizada.
- Añadirlos al allow-list frontend `storeManagerRoutes`, guardas y pruebas de rutas.
- Crear los registros de `tb_permiso_menu` y su asignación de permisos por usuario para las cuentas activas de Jefatura que correspondan. Hacer que el administrador pueda asignarlos en el flujo habitual de permisos.
- Evolucionar con SQL incremental la política `f_private_compensacion_jefatura_ruta_permitida` y el contexto de navegación/permisos; no reinstalar SQL110 completo.
- El RPC de captura debe validar permiso exacto de la ruta y subtipo. Poseer `/auditoria-activa` no debe habilitar de forma implícita todos los modales.

**Salida:** tres tarjetas visibles a usuarios Jefe autorizados; rutas denegadas a ATC y demás perfiles salvo asignación explícita autorizada.

### Fase 2 — Modelo de expedientes y relaciones

- Mantener el expediente ATC existente como fuente del hecho reportado y de la resolución inicial.
- Crear una tabla de relación entre eventos, con FK a ambos eventos, tipo de vínculo (origen/penalidad derivada), unicidad por consecuencia y auditoría. Usarla para vincular la penalidad del Jefe sin sobrecargar `tb_compensacion_evento_referencia`.
- Fijar snapshots de concepto, penalidad, comisión, configuración y responsables al resolver; los cambios futuros de tarifa no alteran expedientes resueltos.
- Añadir idempotencia y bloqueo por expediente para evitar doble consecuencia en reintentos/concurrencia.
- Adaptar resolución para que cada consecuencia administrativa aprobada se aplique una sola vez con su estado visible; conservar atomicidad entre la decisión y sus movimientos económicos.
- La penalidad derivada debe pasar por política de Jefatura, periodo, elegibilidad de descargo y trazabilidad; no fabricar eventos si el periodo o reglas no permiten la operación.

**Salida:** expediente original y evento derivado con relación auditable, sin efectos económicos parciales ni duplicados.

### Fase 3 — Captura frontend

- Construir tres rutas de acceso que reutilicen el mismo contrato de captura, abran el modal adecuado con categoría/subtipo preseleccionado y regresen a Auditoría Activa tras guardar/cancelar.
- En los dos grupos con conceptos dobles, agrupar los checkboxes por concepto y mantener en el evento el código de penalidad exacto; usar el catálogo para presentar observación y tarifa.
- Implementar DNI validado y Notas en los tres formularios; checks específicos por opción; Fecha al final. Si la selección no determina de forma unívoca uno de los conceptos ATC, presentar una selección explícita del concepto para no inferirlo. No convertir el conteo de checks en conteo de penalidades.
- Aplicar responsive y consistencia de captura según `compensaciones-ui`, incluido el ancho protegido de Documento y wrap de controles/acciones.
- La bandeja actual muestra reportes de todas las rutas, con el concepto específico y enlace entre consecuencias.

**Salida:** el jefe registra cada clase desde una tarjeta directa, sin dropdown global de cinco elementos ni duplicación de bandejas.

### Fase 4 — Dashboard de Atención al Cliente

- Actualizar la consulta de resumen/detalle personal para mostrar el expediente cuando el ATC es responsable: concepto, observación, fecha, estado de revisión, importe aplicado y evidencia permitida.
- Las consecuencias pendientes se muestran al trabajador como pendientes de decisión; rechazadas quedan en historial, sin mostrarse como descuento/bono aplicado. Aprobadas reflejan el snapshot de resolución.
- Mantener acceso al descargo en la superficie que se defina para el Dashboard y usar los RPC autorizados existentes; la UI nunca decide el importe.
- No revelar reportes de otros colaboradores ni la penalidad personal del Jefe.

**Salida:** el ATC ve el hecho y su resultado en su Dashboard y detalle personal.

### Fase 5 — Dashboard de Jefe de Sede

- Presentar por separado el ingreso de `COMISION_AUDITORIA_ACTIVA` y la penalidad propia `JEFE_*` cuando exista.
- Añadir detalle navegable entre penalidad del Jefe y expediente ATC origen, sujeto a alcance y permisos.
- Mostrar periodo, concepto, observación/fundamento, importe, estado y las acciones de descargo que permita la política.
- Mantener fuera las penalidades derivadas que no satisfagan la matriz; no mezclar comisión aprobada con penalidad ni duplicar el mismo expediente en dos líneas de descuento.

**Salida:** el jefe reconoce qué reportes generan comisión y qué hechos originaron su propia penalidad.

### Fase 6 — Verificación e instalación en desarrollo

- Pruebas SQL en transacción/rollback: usuario Jefe de cada sede, ATC de su equipo, ATC de otra sede, Administrador, usuario sin permiso, periodo bloqueado, descargo, evidencia, reintento concurrente, duplicado y vínculo origen/derivado.
- Pruebas frontend: navegación y permisos por las tres rutas, selección de subtipo, modales, cancelación, vacíos/errores, dashboards ATC/Jefe y consulta del evento enlazado.
- Verificar que cada aprobación aplica el importe configurado una sola vez, cada rechazo no aplica el movimiento económico correspondiente y las consecuencias acumulables se reflejan separadamente en los dashboards de sus trabajadores.
- Instalar en desarrollo mediante script incremental protegido, validando identidad/base instalada y rollback. No ejecutar en producción sin instrucciones explícitas.
- Actualizar inventario/contexto y la skill `compensaciones-ui` una vez estabilizados nombres y UX.

## Avance de implementación 11/11/2026

- Frontend: tres destinos y etiquetas independientes, guardas Jefatura, navegación/breadcrumb, registro con selección explícita de concepto, checks, DNI existente, notas, evidencia HTTPS y fecha al final. Build de producción aprobado.
- Backend local: SQL111 crea la relación de eventos, menús/permisos Jefatura, validación de sede/cliente/código, comisión independiente, envío atómico y creación administrativa de penalidad Jefe por separado. La penalidad de Jefatura se ofrece con selección explícita y motivo; el servidor la limita al plan vigente.
- Dashboard Jefatura: consulta personal de consecuencias vinculadas con estado e importe, limitada a su propia ficha. ATC conserva su hallazgo en el dashboard personal existente.
- SQL111 fue instalado en desarrollo el 11/11/2026 con `scripts/caza-errores-jefatura-development.cjs`. Se comprobó permiso activo para un usuario Jefe por cada ruta nueva. No se instaló en producción.
- Verificación UI con el usuario Jefe de Tienda `jefe_lince`: Centro de Trabajo muestra 14 opciones y el menú lateral presenta Mal Flujo SafetyPay, Conversación / Proceso al Aire y Error en Registro Manual o Código bajo Control. La implementación frontend ya existía; las opciones aparecieron al instalar/recargar los permisos de servidor.
- Corrección de arquitectura y patrón visual: las tres rutas tienen su propia pantalla/listado con cuatro KPI, captura inline en panel **Registrar Hallazgo**, filtros por mes y tabla, siguiendo Referidos. Auditoría Activa del Equipo no se reutiliza como pantalla de las tres opciones. Cada ruta muestra su formulario específico y comparte la lógica interna de captura con los demás.
- Aclaración del 11/11 para Error en Registro: **Concepto** (Error de Datos / Error en Registro Manual o Código) se presenta con checkboxes de selección exclusiva por corresponder a códigos de penalidad distintos. El detalle del campo errado se elige en el dropdown **Tipo de error**.
- Verificación DOM en las tres rutas: título, KPI, formulario inline, filtros y tabla visibles. Auditoría Activa del Equipo se mantiene independiente. `npm run build` aprobado; sin pruebas ejecutadas.
- Pendiente: prueba transaccional ampliada del flujo SQL, recorrer Admin/ATC/Jefe, confirmar liquidación y actualizar evidencia de entrega. No se crearon reportes de prueba.

## Archivos y contratos candidatos

Frontend:

- `src/features/compensaciones/shared/compensacion-destinos.ts`
- `src/features/compensaciones/shared/compensaciones-navigation.ts`
- `src/features/compensaciones/shared/jefatura-route-policy.ts`
- `src/features/compensaciones/centro-trabajo/centro-trabajo-page.tsx`
- `src/features/compensaciones/incidencias/incidencias-page.tsx`
- `src/features/compensaciones/incidencias/incidencia-popup.tsx` y `incidencias.service.ts`
- `src/features/compensaciones/resumen/compensaciones-resumen-page.tsx`, `jefatura-page.tsx` y consultas personales.

Backend candidato, a evolucionar en archivo(s) incremental(es) posteriores a SQL110:

- `f_private_compensacion_jefatura_ruta_permitida`, `f_private_compensacion_contexto` y navegación/permisos.
- `f_get_tb_compensacion_incidencia_catalogo`, `f_post_tb_compensacion_incidencia`, validación de alcance y `f_post_tb_compensacion_incidencia_resolver`.
- RPC del Dashboard ATC y RPC/detalle personal de Jefatura para devolver los snapshots y vínculos.
- Nueva relación de eventos, si no existe otra relación con integridad referencial adecuada.

Seguir `AGENTS.md`: tablas antes de funciones, consulta DROP final por las funciones realmente reemplazadas, verificación acotada y resumen de cambios SQL.

## Criterios de aceptación

- Los tres nuevos accesos se autorizan de forma independiente y solo se presentan en los menús que tienen permiso.
- Los tres formularios usan los nombres y checkbox labels acordados, guardan el concepto/código correcto y preservan notas/evidencia.
- Los tres formularios validan que el DNI del cliente exista, aceptan Notas, muestran Fecha al final y omiten el campo Reportante redundante.
- Administración puede aprobar/rechazar la penalidad ATC, la comisión de S/ 1.00 del Jefe y una penalidad de Jefatura aplicable; pueden acumularse para el mismo hallazgo.
- Cada trabajador ve en su Dashboard los conceptos que le corresponden y su estado pendiente/aprobado/rechazado. La penalidad del Jefe enlaza el hallazgo original y nunca la registra/aprueba el propio Jefe.
- La penalidad de Jefatura sigue conceptos y condiciones del PDF, evita equivalencias automáticas no documentadas y mantiene descargo/auditoría.
- No se duplica una penalidad, comisión o expediente al repetir la solicitud.

### 11/11 — Capturas sin Evidencia

Decisión vigente: retirar Evidencia de las tres capturas nuevas. Concepto, observaciones y Notas describen el hallazgo. SQL112 admite arreglos vacíos y elimina la exigencia de adjuntos en envío y aprobación exclusivamente para este flujo y sus consecuencias vinculadas. Conserva evidencias históricas. Sustituye las menciones anteriores de evidencia HTTPS obligatoria en estas tres rutas.

### 12/11 — Selección breve y máximo dos por columna

SafetyPay: Monto vacío/erróneo y Código vacío. Conversación: checkbox exclusivos Abandono de chat/Proceso al aire (sustituyen dropdown). Errores: tres checkbox exclusivos Error de datos/Error Registro Manual/Error de Códigos; los dos últimos conservan ATC_ERROR_REGISTRO y se distinguen en el motivo. Cada grupo tiene máximo dos filas por columna. Sin nuevas tarifas, funciones SQL ni cambios de permiso.

## 12/11 — Rutas directas y retiro del acceso anterior

Se retira Auditoría Activa del Equipo de Jefatura (menú, Centro y acceso directo); otros roles conservan Auditoría de Pagos. Nuevos nombres/rutas: Mal Flujo SafetyPay → /compensaciones/mal-flujo-safetypay; Conversación al Aire → /compensaciones/conversacion-al-aire; Error en Registro o Código → /compensaciones/error-registro-codigo. Se actualizan títulos/breadcrumb y se redirigen los tres enlaces antiguos solo si existe permiso de destino. Centro de Trabajo: 13 opciones en el usuario Jefe verificado.

SQL112 y SQL113 instalados exclusivamente en desarrollo con scripts/hallazgos-rutas-development.cjs --apply, después de prueba con ROLLBACK. SQL113 conserva IDs/asignaciones de las tres entradas, inactiva el permiso antiguo solo de jefes ordinarios y adapta el contexto compartido a un acceso específico activo. El helper sin evidencia reconoce referencias históricas y nuevas sin reescribir eventos. Sin cambios de tablas ni tarifas. [Resultado de instalación](ejecuciones/hallazgos-rutas-directas-2026-11-12T12-57-06-625Z/resultado.json).

Ocho grupos de comprobaciones: versiones base conocidas, rutas, IDs/asignaciones, retiro limitado, otros perfiles, política exacta, navegación/catálogo autenticados y reaplicación idempotente. Se comprobó una cuenta Jefe con permisos vigentes. No se crearon hallazgos ni se probó resolución económica integral. 78 pruebas frontend dirigidas y build aprobados; DOM de las tres rutas, menú y Centro con sesión Jefe. Captura: tmp/hallazgos-menu-rutas-20261112.png.
