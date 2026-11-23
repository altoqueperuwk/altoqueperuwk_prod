# Estado y Continuidad

Corte documental: 12/11/2026. Síntesis vigente: [08-cierre-y-pendientes.md](08-cierre-y-pendientes.md). Las entradas siguientes conservan su secuencia histórica; una decisión/instalación posterior sustituye el estado inicial de la misma tarea. La creación inicial de esta carpeta solo documentaba código local; las entregas posteriores indican explícitamente sus cambios e instalaciones, limitadas al entorno señalado.

## Fase actual

Los bloques de ATC, Jefatura, Facturación, Pagos y Marketing, y los cinco bloques administrativos, tienen avances de implementación en desarrollo. La fase solicitada es refinamiento de las pantallas y sus recorridos. Esto no equivale a aceptación integral, certificación de nómina o despliegue productivo.

Planes de rol: `../plan-implementacion-20261031/roles/`. Leer el archivo `*-tres-bloques.md` correspondiente o `administracion-cinco-bloques.md`, y el avance fechado más reciente del área. Sus checklists históricos pueden conservar tareas sin marcar: el informe de resultado posterior aclara qué se realizó.

## Cambios recientes que sustituyen entendimientos anteriores

| Fecha / referencia | Resultado |
| --- | --- |
| 04/11 — `../avances/administracion-orquestacion-5-20261104.md` | Sueldos y Cierre administrativos, revisión versionada y protección de delegados. |
| 06/11 — `../avances/captaciones-conceptos-20261106.md` | Registro y TikTok con comisión/decisión propia; Referidos recurrentes con coincidencia estricta y ambigüedad protegida. |
| SQL101 / índice backend | Nombres vigentes: Registro Nuevo y Atención Calificada, incluyendo catálogo del Dashboard. |
| SQL102 / índice backend | Llamadas ya no exige enlace de evidencia. |
| 06/11 — `../avances/revision-directa-archivos-20261106.md` | Aprobar/rechazar sin nota obligatoria; historial y archivos privados de Tarjetas. Instalación documentada solo en desarrollo. |
| 06/11 — `../avances/ui-siete-rutas-20261106.md` | Siete rutas ATC con UI limpia, adjuntos por popup, decisiones directas y detalles compactos; sin ampliar capacidades por rol. |
| 07/11 — último ajuste local de Atención Calificada | Distribución de Estrellas y QR pasan a proporción 3/4–1/4 en ancho grande y apilado en móvil; aviso de enlace de desarrollo retirado. Archivos: `calificaciones-page.tsx` y `mi-enlace-qr-panel.tsx`. Compilación `npm run build` exitosa, sin revisión DOM posterior documentada. |

Refinamiento posterior del 07/11: `mi-enlace-qr-panel.tsx` limita el enlace al ancho del panel, con texto truncado e iconos de copiar y renovar dentro del campo, sin título de Enlace de Calificación. Copiar QR y Descargar QR son iconos con tooltip dentro del recuadro del QR, debajo de la imagen. Los resultados de copiar, descargar y renovar usan `useToast`, sin avisos de resultado persistentes en el panel. Conserva la confirmación de regeneración y los errores de carga con reintento. `npm run build` exitoso; revisión visual en navegador local, tema oscuro, viewport de 1110×668 y copia real del QR con alerta flotante visible. No se ejecutó regeneración ni se verificaron descarga, otros temas o anchos en esta entrega.

## Evidencia existente y límites

Mini DataTable de cuentas del 07/11: se sustituye la tabla manual por DataTable compartido, compacto y sin pie de paginacion mediante opcion opt-in `hidePagination` (por defecto el resto de tablas conserva su pie). Columnas estables y edicion inline con controles sin etiquetas visibles repetidas, manteniendo aria-label y acciones de guardar/cancelar/quitar. Se retiran los dos parrafos explicativos permanentes pedidos por el usuario; no cambian contratos de persistencia. Verificado visualmente con cuenta sintetica solo en borrador y descartada sin guardar; controles alineados con Scotiabank completo. Skill compensaciones-ui actualizada con este patron.

Menos envolturas en popups, decision del 07/11: en Cuentas para Deposito se retira el panel/titulo Registrar Cuenta; la fila de captura queda directamente en el cuerpo, conservando el panel separado Cuentas Registradas. Skill compensaciones-ui actualizada: no envolver una captura en otro panel si el titulo del popup ya explica su finalidad; usar paneles para secciones realmente distintas. Verificado visualmente en navegador local a 1110×668, oscuro. Cambio de envoltura/presentacion, sin alterar validaciones ni guardado; sin repetir pruebas de comportamiento.

Cuentas para Deposito del 07/11: registro inline siempre visible arriba (Banco/Tipo/Nro. de Cuenta/Principal/Agregar), con Banco de 10rem para mostrar Scotiabank completo y numero adaptable. Abajo, tabla de cuentas con editar/guardar/cancelar/quitar por fila; se conserva el borrador y el guardado atomico de la ficha. La confirmacion del popup avisa si hay captura sin agregar o fila pendiente de guardar. Icon buttons de fila y cierre compartido usan compensationTableActionClass. Skill compensaciones-ui ampliada con captura arriba/lista abajo, anchos segun textos reales y hover uniforme de marca. Build exitoso y 19 pruebas de popup/Surface aprobadas, incluyendo captura pendiente y cancelar edicion. Verificado visualmente sin persistir cuentas: formulario inicial y seleccion Scotiabank a 1110×668, oscuro; al finalizar se descarto la seleccion de prueba. Sin SQL ni cambios de datos reales.

Patron de popups aprobado el 07/11: nuevo `shared/compensacion-dialog-chrome.tsx` (Header/Footer) aplicado a Editar Colaborador, Cuentas para Deposito y Editar Cliente en `atenciones/cliente-nuevo-form.tsx`. Cabecera sin icono decorativo, titulo `text-sm font-medium text-primary`, cierre X con tooltip y bloqueo al guardar; pie separado, Cancelar secundario y Guardar primario con iconos. Cuerpo desplazable y ancho acorde al formulario. Skill local `compensaciones-ui` y su referencia `patrones-ui.md` actualizadas para futuras migraciones, sin refactor global automatico. Build y 27 pruebas de Colaborador/Clientes Nuevos/Surface aprobados. Revision visual de Editar Colaborador a 1110×668, oscuro; el perfil administrador actual no ofrece Editar Cliente en Registro Nuevo, por lo que ese recorrido se verifico con las pruebas existentes. Frontmatter y referencias locales de la skill comprobados con Node; validador Python no disponible, sin instalar dependencias. No se guardaron fichas/clientes ni se alteraron SQL/permisos.

Ajuste final de etiquetas y cese del 07/11: segunda fila de Compensacion con etiqueta Cuenta Deposito sobre boton Agregar; Cuenta Principal permanece enmascarada y ahora esta deshabilitada, ademas de solo lectura. Cese Laboral siempre desplegado, sin texto Opcional ni plegado, con boton visible Quitar Fecha de Cese (XClose y texto). Revisado en navegador local a 1110×668, tema oscuro; no se guardaron datos.

Segunda fila de Compensacion del 07/11: Cuenta Deposito pasa de la cabecera al contenido, debajo de Sueldo Mensual; a su lado se muestra Cuenta Principal en un input de solo lectura, manteniendo el numero enmascarado recibido del servidor. Refleja el borrador confirmado de cuentas y omite cuentas marcadas para retirar. Ambos paneles (Datos Laborales/Compensacion) estiran sus superficies a la misma altura. La ayuda sobre vigencia de importes se conserva en el tooltip de Sueldo Mensual. Revisado en navegador local, administrador a 1110×668, tema oscuro y sin cuenta principal. Prueba del popup ampliada para validar numero enmascarado, solo lectura y actualizacion al retirar la principal; no se guardaron fichas reales.

Refinamiento posterior de Editar Colaborador del 07/11: Usuario del Sistema deshabilitado y proteccion de identidad tambien en servicio/RPC, incluso sin historial. Compensacion incluye boton Cuenta Deposito; popup con borrador para agregar/editar/quitar cuentas (las guardadas requieren confirmacion y baja logica), con confirmacion final atomica al guardar la ficha. Motivo de Cese reutiliza CompensacionNoteField, con ampliacion al desbordar y boton de ampliacion. SQL105 instalado selectivamente SOLO en desarrollo mediante `scripts/colaborador-edicion-development.cjs --apply-development`, tras 6 escenarios en esquema aislado con ROLLBACK (los helpers de autorizacion se simulan en fixtures; no es una certificacion nueva de todos los permisos). 41 pruebas de UI/servicios/campo ampliable aprobadas y build exitoso. Navegador local: usuario bloqueado, apertura de cuentas, agregar/cancelar borrador y ampliar/volver en motivo. No se guardaron fichas/cuentas reales; produccion no modificada.

Editar Colaborador del 07/11: selector Usuario del Sistema muestra solo nombre, sin username/rol. Modal reducido de max-w-5xl a max-w-4xl mediante opcion local de CompensacionSurface (predeterminado compartido intacto); cabecera/footer compactos, datos personales en dos filas de escritorio, Datos Laborales y Compensacion alineados y cuentas por fila con Principal/quitar junto a sus campos. Cese Laboral plegable cuando no tiene datos, abierto al cargar un cese existente, con fecha/motivo accesibles sin formulario adicional. Se preservan contratos y validaciones; no se guardaron cambios reales. Revision visual local con administrador a 1110×668, tema oscuro, desplegable de nombres, cuentas y apertura de Cese; build exitoso y 15 pruebas existentes de popup/superficie aprobadas tras actualizar sus etiquetas. No se verificaron otros anchos/temas en esta entrega.

Tabla de Colaboradores del 07/11: `colaboradores-page.tsx` muestra solo las dos primeras palabras del nombre y elimina el username de la celda; el nombre completo permanece en el atributo title y en la ficha/formulario. Cargo y Sede usan Badge sm. Aclaracion vigente del usuario: CADA cargo y CADA sede debe tener su color propio, no un unico color por columna. Se asigna la paleta por posicion del identificador en el catalogo completo ordenado, sin depender del orden de filas ni de los filtros/pagina; gris si falta asignacion. Revisado visualmente con administrador: Lince morado, Sur naranja, Miraflores rosa y cargos diferenciados. Cambio de presentacion, sin alterar filtros, permisos ni datos. Tema oscuro a 1110×668.

Simetria de Calificaciones del 07/11: la fila de Distribucion de Estrellas y Mi Enlace y QR estira ambos paneles a la altura completa de su fila y distribuye su contenido en columna con centrado vertical. Cambio local en `calificaciones-page.tsx`, conservando apilado bajo el breakpoint lg. Revisado visualmente en navegador a 1110×668, tema oscuro y estado vacio: cabeceras y bordes inferiores alineados. No se repitio compilacion para este ajuste de clases CSS.

Reinicio global de pruebas del 07/11: `backend/backend_implementacion/07.limpieza_operaciones_global.sql` vacia 55 tablas operativas y conserva TODOS los clientes y su historial. Esta decision posterior del usuario sustituye el alcance anterior de 57 tablas que incluia clientes. Se eliminan los registros/asociaciones operativas de Compensaciones, sin cambiar los datos, atribucion ni fecha de alta de clientes; Registro Nuevo puede seguir mostrando clientes porque lee ese catalogo. Conserva configuraciones, colaboradores, asignaciones, importes, cuentas de pago y sus historiales. Conserva paginas/identidades Pancake, retirando certificacion; cajas/KPI quedan en cero. Valida el identificador real del servidor de desarrollo y la base antes de mutar. Las verificaciones de `scripts/verificar-limpieza-global.cjs --fixtures` consultan catalogos reales y ejecutan el DO solo en un esquema aislado con fixtures simplificados y ROLLBACK, sin probar todos los triggers reales. No se ejecuto la limpieza real ni se borraron archivos fisicos de Storage.

Vista ampliada del QR del 07/11: icono Eye con tooltip «Ampliar QR» y clic directo en el QR abren un popup que muestra únicamente el código ampliado y el control de cierre. Mantiene el mismo enlace, borde blanco proporcional y esquinas redondeadas; usa los modales Untitled UI existentes. Verificados en navegador local ambos accesos, visualización del código ampliado y cierre con X. No se probó escaneo físico con cámara.

Validacion del alcance corregido del reinicio: 21 comprobaciones satisfactorias, incluyendo clientes asociados y no asociados intactos, historial/secuencia de clientes conservados y bloqueo ante cambios inesperados por triggers. Todas las pruebas de mutacion ocurrieron en fixtures aislados y terminaron con ROLLBACK; no se reiniciaron datos reales.

Compatibilidad del editor SQL del 07/11: las comparaciones dinamicas de snapshots usan `format` con literales escapados `%L::text[]` en lugar de placeholders posicionales, para evitar la ventana de enlace de parametros al abrir/ejecutar el archivo completo. No requiere introducir valores manuales; recargar el archivo para evitar ejecutar una copia anterior del editor.

Último ajuste del QR del 07/11: tras la corrección del usuario, se conserva un borde blanco fino de 6 px, módulos cuadrados y tamaño de 144×144. `dotsOptions.roundSize: false` evita el espacio adicional generado al redondear módulos. El margen cero fue sustituido por esta decisión. No se probó escaneo con cámara; la compilación anterior corresponde al ajuste de margen cero.

Ajuste adicional del 07/11: el recuadro del QR y sus iconos ocupa el mismo ancho disponible que el campo del enlace (`w-full`), manteniendo el contenido centrado. Verificado visualmente en navegador local a 1110×668, tema oscuro; cambio de distribución CSS únicamente, sin repetir compilación.

El avance UI del 06/11 documenta 204 pruebas agrupadas más un caso posterior, TypeScript, contratos SQL/servicios y DOM ATC. La evidencia está en `archivo-historico/output/verificaciones/ui-compensaciones-20261106/` y en las ejecuciones enlazadas por ese avance. Son verificaciones anteriores; no se repitieron al escribir esta carpeta.

Pancake auténtico no tiene fuente/API disponible confirmada por el usuario. Existe preparación de importación/adjudicación, pero no declarar integración real ni adjudicación real completa. Consultar `pancake-adjudicacion/` y el avance ATC de cierre.

Pendientes de aceptación: revisar opciones compartidas con los otros roles, recorridos con datos representativos y archivos privados reales autorizados; validar conjunto de reglas con negocio y planificar despliegue productivo por separado. No crear registros económicos reales solo para comprobar una presentación.

## Forma de continuar con bajo costo

1. Leer esta carpeta, AGENTS.md y únicamente la opción pedida. Para UI, consultar skill compensaciones-ui ya existente.
2. Identificar archivo de página, componentes y servicio; buscar la RPC en inventario si cambia comportamiento.
3. Respetar trabajo previo: el árbol del repositorio contiene numerosos archivos modificados y sin seguimiento. Inspeccionar solo las rutas afectadas y no revertir cambios ajenos.
4. Aplicar el ajuste local y verificar según riesgo. Estilos simples no necesitan nuevas pruebas que solo repitan clases. No recorrer todo el DOM ni todo el repositorio por una edición pequeña.
5. Informar alcance y verificación real, y actualizar esta documentación si cambia una regla o contrato.

Preferencia expresa del usuario: sin agentes adicionales por defecto, sin instalaciones innecesarias y con consumo moderado. No instalar Python para editar documentos o código cuando las herramientas presentes bastan.

El servicio local usa `npm run dev` / Vite en puerto 5173. Su estado de ejecución y la sesión/rol del navegador deben comprobarse cuando una tarea lo necesite; no asumir que siguen vigentes por este documento.

Colaboradores del 07/11, captura permanente: retirados el botón que desplegaba Nuevo Colaborador, las pestañas Personal/Equipos, el subtítulo y el contador explicativo. Captura inline de ancho completo; datos personales en una fila desde lg y secciones laborales/compensación en dos columnas. Cancelar limpia y mantiene captura; Guardar reinicia formulario y recarga lista/usuarios elegibles. Selector solo ofrece usuarios sin ficha (RPC ya lo excluía; se refuerza recepción); edición conserva vínculo propio inmutable. KPI de colaboradores, activos, inactivos y sedes distintas calculados en SQL106 con filtros/fecha/alcance idénticos a la tabla, independientes de paginación. No se derivan de la página visible; ausencia/error se muestra como raya, no cero. SQL106 instalado solo en desarrollo tras pruebas transaccionales de resumen/paginación/vacío de administrador, elegibles y sesión requerida. 49 pruebas dirigidas de pantalla/servicio/popup aprobadas y build exitoso; revisión visual oscura en 1110×668 y 390×844, selector sin asociados y acciones de móvil. No se guardaron fichas ni cuentas reales ni se modificó producción.

Nuevo Colaborador inline, aclaración posterior del 07/11: sustituye la separación anterior en paneles internos por una sola superficie de captura, con filas de datos personales, laborales e importes/cuentas. Cancelar/Guardar integrados en la última fila sin footer separado. El popup Editar conserva sus secciones y chrome. Skill compensaciones-ui y patrones-ui actualizados para distinguir formularios de pantalla principal de popups. Build y 15 pruebas de popup aprobados.

Nuevo Colaborador, distribución posterior del 07/11: laptop (lg) usa dos filas: Usuario/Nombre/Tipo Doc./Documento/Cargo/Sede y Modalidad/Horario/Cuenta Depósito/Cuenta Principal/Fecha de Ingreso/Cancelar/Guardar. Tablet (md) usa tres filas y pantallas menores siguen apilando. Importes no se capturan inline: se precargan según cargo/sede/plan/fecha y se mantienen ajustables en Editar Colaborador. Fecha de Ingreso continúa editable en alta. Campos compartidos entre ambas variantes, sin cambios de RPC ni permisos.

Nuevo Colaborador, simetría de botones del 07/11: Agregar Cuenta Depósito, Cancelar y Guardar comparten altura h-9 (36 px) con controles sm. Agregar usa fondo de marca primary; Cancelar mantiene secondary. Se retiran las reducciones text-xs/iconos de las acciones principales. Regla registrada en skill compensaciones-ui y referencias, excluyendo las acciones de fila ButtonUtility. Cambio visual sin SQL ni cambios de guardado.

Corrección posterior del usuario: Nuevo Colaborador SÍ incluye Sueldo Mensual, Penalidad / Min. y Bono Puntualidad editables. Sustituye la inferencia anterior de importes solo en Editar. Los tres inputs permanecen visibles en alta, deshabilitados hasta la precarga autorizada según cargo/sede/plan/fecha; conservan validación y guardado. Se ubican junto a Cancelar/Guardar en una fila adicional, sin paneles internos.

Nuevo Colaborador, distribución final solicitada del 07/11: alta sin selector Tipo Doc. (DNI predeterminado, validación intacta). Laptop: primera fila Usuario/Nombre/Documento/Cargo/Sede/Modalidad/Horario; segunda Cuenta Depósito/Cuenta Principal/Fecha de Ingreso/Sueldo/Penalidad/Bono/Cancelar/Guardar. Se mantienen los tres importes editables, altura de botones h-9 y fondo de marca en Agregar. En anchos menores los campos se redistribuyen sin retirarlos. Editar conserva el tipo documental existente.

Ficha operativa del 07/11: Ver historial laboral ya no abre drawer; usa popup centrado Ficha del Colaborador (colaborador-ficha-popup.tsx). Cabecera/pie compartidos, nombre/estado, resumen laboral y compensación de referencia, pestañas Asignaciones/Cuentas con DataTable compactos sin paginación local. Conserva acciones de gestión, enmascarado, lectura por perfil, controles de respuestas tardías y reintento. La modalidad se resuelve por ID de la asignación consultada, sin sustituirla por la vigente. Skill actualizada con esta referencia. Sin SQL ni cambios de datos.

Corrección final de Ficha del Colaborador del 07/11: es SOLO visualización. Eliminadas pestañas Asignaciones/Cuentas y todas las acciones/editores de gestión de esta ficha. Datos Laborales, Compensación de Referencia, Historial Laboral y Cuentas para Depósito quedan visibles por secciones. Historial compacto y cuentas en bloques informativos sin inputs ni acciones. Se conserva cierre/Escape y reintento de consulta fallida. El botón de fila se llama Ver ficha; Editar Colaborador conserva su flujo. La skill registra esta decisión y sustituye la descripción anterior de ficha con gestión.

Ficha del Colaborador, nuevo diseño final solicitado del 07/11: comparte ColaboradorFichaLayout con Editar Colaborador (Usuario y Datos Personales, Datos Laborales, Compensación, Cese Laboral), con todos los controles deshabilitados. Cuentas para Depósito en panel separado de consulta. Sustituye resumen/historial anterior, sin pestañas ni gestión. getImportes reutiliza la RPC del editor solo si puedeVerCompensacion; fecha de referencia de la tabla y asignación consultada, sin tomar automáticamente la vigente. Preserva números enmascarados y respuestas tardías. No se alteró SQL ni se guardaron datos.

Ficha del Colaborador, referencia HTML final del 07/11: se adapta la cuadrícula de cuatro columnas del archivo aportado por el usuario, con etiquetas/valores de texto y Badge para Estado/Principal. Dos columnas en pantallas estrechas; Motivo de Cese ocupa dos. Cuentas debajo de un separador, filas Banco/Tipo/Nro. de Cuenta/CCI con etiquetas móviles. Se sustituyen los controles deshabilitados de la ficha, sin cambiar Editar Colaborador. Datos reales y máscaras conservados; copiar solo números completos disponibles, mediante icono Untitled UI y toast. Sin SQL.

Reinicio global, corrección de Registro Nuevo del 07/11: SQL07 ahora desvincula únicamente tb_cliente.id_usuario cuyo registrador tenga ficha en Compensaciones. Conserva todos los clientes, datos, fechas, atribuciones ajenas e historial previo, más el snapshot de desvinculación que agrega el trigger existente. Sustituye la decisión anterior de mantener también esas atribuciones, causa de que ATC siguiera viendo registros al limpiar. Mantiene las 55 tablas operativas, cajas/KPI, configuraciones/colaboradores y candado real. scripts/verificar-limpieza-global.cjs --fixtures: 23 comprobaciones aprobadas, con ROLLBACK en esquema aislado y trigger de historial existente; no se ejecutó limpieza de public ni se modificaron datos reales. El usuario debe ejecutar el archivo completo actualizado y refrescar la tabla para ver el efecto.

Corrección del reinicio tras error real del 07/11: el UPDATE de tb_cliente dispara f_private_compensacion_seguimiento_evento y reinsertaba invalidaciones después del TRUNCATE. SQL07 ahora desvincula primero y ejecuta después el TRUNCATE global; conserva triggers, auditoría, candado y comprobaciones finales. La prueba anterior de 23 casos no incluía seguimiento. El verificador ahora clona las dos funciones reales instaladas de evento/encolar en el esquema aislado, reproduce el orden fallido y comprueba el orden corregido. 25 comprobaciones aprobadas con ROLLBACK, sin limpieza ni cambios de datos en public.

## 07/11 — Capturas compactas del menú ATC

- Revisadas las diez rutas de `atc-route-policy.ts`: Innovación, Referidos, Tarjetas y SafetyPay ajustan captura por contenido; Llamadas, Registro Nuevo y TikTok Live ya usan filas flexibles. Resumen, Asistencia y Calificaciones no tienen formulario equivalente de alta manual.
- Innovación deja de esperar a 2xl para alinear título, descripción, fecha y acciones. Referidos y Tarjetas sustituyen columnas forzadas por ajuste natural; SafetyPay reduce controles cortos según su contenido. Fecha de captura: 10 rem desde sm, ancho completo en móvil. Las descripciones mantienen ampliación; no cambian RPC, permisos, validaciones ni persistencia.
- Verificación: compilación correcta y 97 pruebas existentes aprobadas (Referidos, Tarjetas, SafetyPay, página y diálogo de Innovación). Revisión visual local con perfil ATC a 1366/1024/768 px; sin guardar registros de prueba.

### Precisión posterior: anchos protegidos y ocupación del espacio

- Se restaura Nro. Documento a 144 px simple y 192 px con DNI/CE integrado; no se encoge para forzar una línea. Fecha conserva 160 px desde sm. Operación y Comunidad crecen en SafetyPay para cerrar la fila a la derecha; Nombre/Notas y campos de contenido distribuyen espacio en las otras capturas.
- Acciones agrupadas y alineadas al extremo derecho al envolver en Innovación, Referidos, Tarjetas y Llamadas. Registro Nuevo y TikTok Live comparten el ajuste de cliente-nuevo-form; no se altera el orden de lectura.
- Actualizada la skill compensaciones-ui y su referencia: anchos protegidos, campos flexibles y revisión también en pantalla amplia.
- Verificación: build correcto y 123 pruebas existentes en seis archivos aprobadas. Recorrido local de las siete capturas ATC; medidas de composición en tablet (768 px), móvil (390 px) y pantalla amplia (1920 px), además de laptop. No se guardaron registros.

## 08/11 — Período vigente automático

Decisión: no depender del administrador al cambiar de mes. Instalados selectivamente los dos bloques de evolución 107 de SQL19 y SQL107 solo en desarrollo: apertura automática identificada sin actor humano, job pg_cron horario activo y respaldo autorizado al consultar Sueldos/Cierre/seguimiento. Noviembre 2026 está ABIERTO, con cero cálculos. No se modifican estados de períodos existentes, ni se crean meses futuros por filtrar; no se ejecutan cálculo guardado, aprobación, pago ni cierre. Sueldos elimina apertura manual y conserva cálculo explícito.

Verificación: 15 comprobaciones SQL con reloj/concurrencia y contratos reales; pruebas revertidas y esquema desechable eliminado. 26 pruebas frontend aprobadas y build correcto. UI local confirma mes disponible sin formulario de apertura; no se pulsó Calcular. Producción pendiente de aplicar los dos bloques de SQL19 y SQL107. Detalles y pasos: `../avances/periodo-automatico-20261108.md`.

## 08/11 — Dashboard personal: detalle de tardanzas

El concepto PENALIDAD_TARDANZA muestra cantidad en minutos. Nuevo popup compacto de asistencia propia (fecha, entrada programada/real, minutos, tarifa y descuento), en lugar de columnas de clientes/operaciones. SQL108 corrige la fecha diaria antes de filtrar y proyecta campos limitados; LIQUIDADO usa snapshots sin sustituir horas por datos actuales. Tarifas, cálculo y permisos intactos. Instalado únicamente en desarrollo. Caso revisado: tres jornadas, 44 min y S/22.00. Seis comprobaciones SQL en ROLLBACK, 32 pruebas frontend y build correctos; revisión visual local. Ver `../avances/dashboard-tardanza-20261108.md`.

## 08/11 — Pills responsivos globales

El componente base `src/components/base/badges/badges.tsx` conserva su tamaño natural, limita el ancho al contenedor y permite texto en varias líneas; etiquetas flexibles e iconos/puntos/imágenes/botón sin compresión. Aplica a las variantes de pill y badge de todos los módulos. `CompactBadgeLine` de Operaciones retira truncate para heredar el patrón. Colores y bordes intactos. Skill compensaciones-ui y referencia actualizadas.

Verificación: Dashboard local, estado Con Importe Habilitado de dos líneas en un pill de 114 px dentro de una columna de 130 px, sin invadir Importe Habilitado. 37 pruebas existentes de DataTable, Dashboard y estados de Asistencia aprobadas; build correcto. Sin SQL. Captura: tmp/pills-responsivos-dashboard.png.

## 09/11 — Homologación UI de Jefe de Sede

Recorrido DOM de los 14 accesos reales del Centro de Trabajo; pantallas compartidas alineadas con ATC y refinamiento de capturas de incidencias/auditoría, asignación de llamadas al equipo y popups de asistencia, SafetyPay, innovación, evidencias y referidos. Centro sin subtítulo redundante; Responsabilidades muestra sede con pill; SafetyPay y Auditoría de Pagos mantienen el nombre del acceso. Fechas/documentos y acciones conservan anchos y ajuste responsivo.

Sin SQL, nuevas rutas, cambios de permisos o reglas económicas; se conservan las capacidades propias de Jefatura y la consulta de colaboradores. DOM a 768/390 px sin controles desbordados, 231 pruebas en 16 archivos aprobadas y build correcto. Aperturas/cancelaciones de diálogos sin guardar datos. Informe: `../avances/jefatura-refinamiento-ui-20261109.md`.

Hallazgo pendiente de datos: Dashboard avisa que no hay ATC asignados a la sede al cierre del mes evaluado; no se alteraron asignaciones ni evaluación económica para ocultarlo.

## 11/11 — Caza de Errores en menú y Centro de Trabajo

SQL111 fue instalado únicamente en desarrollo con `scripts/caza-errores-jefatura-development.cjs`. Se verificó permiso activo para un usuario Jefe en cada una de estas rutas: Mal Flujo SafetyPay, Conversación / Proceso al Aire y Error en Registro Manual o Código. La UI mostró 14 opciones en Centro de Trabajo y las tres rutas bajo Control en el menú lateral con el usuario Jefe de Tienda `jefe_lince`.

No se instaló en producción ni se crearon reportes de prueba. La prueba transaccional ampliada del flujo y su resolución administrativa sigue pendiente. Evidencia de ejecución: `refactorizacion_compensaciones/ejecuciones/caza-errores-jefatura-2026-11-11T13-50-25-051Z`.

## 11/11 — Separación de las tres capturas de Caza de Errores

Corrección de arquitectura solicitada y alineación a Referidos: las tres rutas nuevas ya no montan la pantalla Auditoría Activa con un modal abierto por defecto. Cada ruta presenta su propia pantalla con cuatro KPI, captura inline dentro del panel **Registrar Hallazgo**, filtros por búsqueda/estado/mes y tabla. Auditoría Activa del Equipo sigue siendo una opción separada. Cada opción tiene su formulario con tipo/ruta fijos y lógica de campos/guardado compartida.

Verificación visual/DOM en desarrollo: las tres rutas muestran título, KPI, captura inline, filtros de mes, tabla y formulario específico. `npm run build` correcto; no se ejecutaron pruebas. Sin cambios de SQL ni de permisos.

## 11/11 — Tipo de error como selector

En Error en Registro Manual o Código, las dos alternativas de **Concepto** (Error de Datos / Error en Registro Manual o Código) se presentan como checkboxes de selección exclusiva, porque guardan códigos de penalidad distintos. El campo específico errado (DNI, nombre, celular, correo, comunidad u otro) se selecciona en el dropdown **Tipo de error**. Mal Flujo SafetyPay y Conversación / Proceso al Aire conservan sus checkboxes de observaciones.

## 11/11 — Checkboxes integrados en el registro inline

Para las tres rutas nuevas de Caza de Errores, los checkbox de Concepto y Observación ya no llevan fieldset, borde, panel ni título propio: quedan como controles hermanos de inputs y dropdowns dentro de «Registrar Hallazgo». Se conserva el agrupamiento accesible con `role="group"` y `aria-label`. Esta decisión también se incorporó a la skill `compensaciones-ui`.

En las tres opciones nuevas, los checkboxes de Concepto u Observación se apilan verticalmente junto a los demás campos para usar menos ancho y mantener una composición compacta.

## 09/11 — Responsable vacío en Auditoría de Pagos

Reproducido al abrir el selector: catálogo con cero responsables aunque hay asignaciones vigentes en la sede. La causa era el helper de visibilidad de SQL82, dependiente de una relación manual antigua; no un fallo de apertura de React Aria. SQL109 lo homologa a asignaciones vigentes por sede y mantiene exclusiones de jerarquía/estado/fecha. UI con mensaje y bloqueo cuando no hay candidatos reales. Nuevas pruebas de interacción y catálogo vacío.

Instalado únicamente en desarrollo; 8 responsables disponibles y selección habilita catálogo de penalidades. 54 pruebas frontend, 13 comprobaciones SQL en ROLLBACK y build correctos. No se registraron incidencias. El recorrido visual previo no cubría esta interacción de catálogo vacío; el aviso de datos de Liderazgo no justificaba ignorar el catálogo operativo. Informe: `../avances/responsables-jefatura-20261109.md`.


09/11 — Alcance Jefatura según PDF: 11 destinos operativos, sin opciones individuales de penalidades ni bonos automáticos. Auditoría Activa del Equipo con Registrar Hallazgo, Error Detectado y Comisión Prevista; sin KPI/columnas de sanción ni bandeja Recibidos para este perfil. SQL110 instalado solo en desarrollo tras 9 verificaciones de contratos con ROLLBACK. No se crearon reportes persistentes. Se difiere la nueva visualización de descargos. Evidencia y límites: `../avances/jefatura-alcance-pdf-20261109.md`.


09/11 — Corrección responsiva de Registrar Hallazgo: Motivo y acciones pasan a ser hermanos de los demás campos en el flujo inline; se elimina el grupo anidado con mínimo de 33rem que elevaba Motivo y desalineaba Nombre/Evidencia. Fecha conserva 10rem y documento 9rem desde sm; campos flexibles llenan cada fila y acciones permanecen a la derecha, con wrap en móvil. KPI de Jefatura en tres columnas desde sm. Verificación DOM a 1366, 1110, 768 y 390px sin desbordamiento horizontal; captura 1110: tmp/auditoria-responsive-1110.png. Cambio visual únicamente, sin SQL ni permisos.

11/11 — Implementación inicial de Caza de Errores, plan: `../75_plan_integracion_caza_errores_atc_jefatura.md`. Frontend agrega tres rutas/menu/permisos Jefatura y formularios con concepto explícito, checks, DNI validado, notas, evidencia HTTPS y Fecha al final. SQL111 local agrega accesos individuales y eventos vinculados para comisión y penalidad Jefe; la penalidad la selecciona Administración bajo la configuración vigente, sin inferir equivalencias del PDF. Dashboard Jefatura consulta estados/importe de consecuencias de su propia ficha; ATC conserva su evento original en el dashboard existente. `npm run build` correcto; no se ejecutaron pruebas. Estado inicial sustituido: SQL111 fue instalado en desarrollo el 11/11 según resultado enlazado en 02 y plan75; la validación integrada ampliada de funciones/dashboard/liquidación sigue pendiente; no se crearon datos persistentes. Rutas/RPC y archivos en `02-mapa-tecnico.md`; regenerar inventario 04.

## 11/11 — Caza de Errores sin input Evidencia

Se retiró Evidencia de las tres capturas y su bloqueo en Guardar; se envía un arreglo vacío. SQL112 actualiza alta, envío y revisión/aprobación para admitir este flujo sin adjuntos, incluidas las consecuencias vinculadas, manteniendo los requisitos de otras incidencias. No borra evidencias previas ni cambia tablas. Pendiente de instalación y verificación contra base de datos; código frontend compilado en esta entrega.

## 12/11 — Dossier completo para traspaso

Actualizados README, reglas y mapa técnico; síntesis vigente en 08 y guía de nuevo agente en 09. Matriz 05 cruza 135 filas de ocho cargos/40 conceptos; 06 y mapa-proyecto.json inventarían frontend/backend completos y dependencias, scripts, pruebas y contratos; 07 indexa documentos/resultados. Fuentes portables conservan PDF9/PDF12, transcripciones y skill UI con hashes. Revisión estática/documental, sin nuevas pruebas funcionales, DOM, consultas de BD ni instalación SQL. SQL112 permanece pendiente.

## 12/11 — Ajuste final de selecciones Caza de Errores

SafetyPay muestra solo Monto vacío/erróneo y Código vacío. Conversación reemplaza el dropdown de tipo por checkbox exclusivos Abandono de chat/Proceso al aire; observaciones breves. Error Registro presenta Error de datos/Registro manual/Código como tres checkbox exclusivos; Manual/Código mantienen ATC_ERROR_REGISTRO y guardan su distinción en motivo. Todos los grupos tienen máximo dos filas por columna. Al cambiar de concepto se descartan detalles/observaciones anteriores. Skill instalada y copia portable actualizadas. Seis pruebas dirigidas de interacción/envío aprobadas y npm run build correcto. Sin nueva revisión DOM ni modificación/instalación SQL; SQL112 continúa pendiente.

12/11 — Etiquetas finales de checkbox en Error Registro: «Error de datos», «Error Registro Manual» y «Error de Códigos». Sustituye los textos abreviados previos; identificadores y códigos económicos conservados.

## 12/11 — Rutas directas y retiro del acceso anterior

Se retira Auditoría Activa del Equipo de Jefatura (menú, Centro y acceso directo); otros roles conservan Auditoría de Pagos. Nuevos nombres/rutas: Mal Flujo SafetyPay → /compensaciones/mal-flujo-safetypay; Conversación al Aire → /compensaciones/conversacion-al-aire; Error en Registro o Código → /compensaciones/error-registro-codigo. Se actualizan títulos/breadcrumb y se redirigen los tres enlaces antiguos solo si existe permiso de destino. Centro de Trabajo: 13 opciones en el usuario Jefe verificado.

SQL112 y SQL113 instalados exclusivamente en desarrollo con scripts/hallazgos-rutas-development.cjs --apply, después de prueba con ROLLBACK. SQL113 conserva IDs/asignaciones de las tres entradas, inactiva el permiso antiguo solo de jefes ordinarios y adapta el contexto compartido a un acceso específico activo. El helper sin evidencia reconoce referencias históricas y nuevas sin reescribir eventos. Sin cambios de tablas ni tarifas. [Resultado de instalación](../ejecuciones/hallazgos-rutas-directas-2026-11-12T12-57-06-625Z/resultado.json).

Ocho grupos de comprobaciones: versiones base conocidas, rutas, IDs/asignaciones, retiro limitado, otros perfiles, política exacta, navegación/catálogo autenticados y reaplicación idempotente. Se comprobó una cuenta Jefe con permisos vigentes. No se crearon hallazgos ni se probó resolución económica integral. 78 pruebas frontend dirigidas y build aprobados; DOM de las tres rutas, menú y Centro con sesión Jefe. Captura: tmp/hallazgos-menu-rutas-20261112.png.

## 12/11 — Observaciones siempre visibles en Conversación al Aire

Los dos tipos y las cinco observaciones se muestran desde el inicio, sin inserciones condicionales al marcar Abandono de chat/Proceso al aire. Una observación elige automáticamente su tipo y limpia observaciones incompatibles. Máximo dos checkbox por columna, con wrap de columnas. DOM comprobado en navegador local: siete checkbox antes/después, formulario de 136 px de alto en ambos estados; selección automática y Cancelar sin persistir. Captura: tmp/conversacion-observaciones-visibles-20261112.png. Ocho pruebas dirigidas aprobadas y build correcto. Skill instalada/copia portable actualizadas. Sin SQL ni datos económicos nuevos.

## 12/11 — Registro real probado en las tres opciones; SQL114

Prueba por RPC con contexto de Jefe real y rol authenticated, ATC vigente de su sede y cliente existente. Se detectó que crear la comisión intentaba insertar decision=BORRADOR en un historial que solo admite decisiones de revisión. SQL114 elimina ese paso inválido: el borrador conserva su estado y el historial comienza al enviar. También permite reintentar un envío propio PENDIENTE y agrega historial de comisión solo en su transición desde BORRADOR, con bloqueo período→evento.

SQL114 instalado solo en desarrollo mediante scripts/hallazgos-registro-development.cjs --apply-fix, tras pruebas temporales con ROLLBACK y conservando ACL; cuerpos de las dos funciones verificados después del COMMIT. No se cambió ninguna restricción de tabla, tarifa ni permiso.

Resultado final sin parche temporal: 10 grupos de integración aprobados; seis capturas (SafetyPay, abandono, proceso al aire, datos, registro manual, códigos), alta/consulta/envío sin adjuntos, comisión única pendiente y autor correcto. Bloqueos por concepto/ruta, DNI, responsable propio, permiso individual y rol ATC; reenvío sin duplicar historial. [Ejecución final](../../archivo-historico/compensaciones/ejecuciones/hallazgos-registro-2026-11-12T13-16-39-944Z/resultado.json). [Instalación](../../archivo-historico/compensaciones/ejecuciones/hallazgos-registro-2026-11-12T13-15-42-611Z/resultado.json).

46 pruebas frontend dirigidas en formularios/servicio/política y build aprobados. Pruebas de formularios/servicio con mocks; integración registra por RPC real, sin envío de formularios por navegador en esta entrega. Todas las filas de prueba se revirtieron; cero eventos de prueba restantes. Las secuencias PostgreSQL pueden avanzar pese al rollback. Aprobación/rechazo, descargos y consolidación económica por consecuencia siguen fuera de esta validación de registro.

## 12/11 — Pruebas persistentes para revisar con Ivonne

Por petición expresa posterior a las pruebas con rollback, se dejaron seis hallazgos de PRUEBA contra atc_ivonne: SafetyPay (1), Conversación (2), Registro (3), con su Jefe de Lince como reportante. Claves QA_IVONNE_HALLAZGOS_20261112: y títulos PRUEBA UI; motivos aclaran que no son faltas reales. Todos PENDIENTE, sin descuentos aprobados; seis comisiones vinculadas del Jefe también pendientes. Cliente sintético CLIENTE PRUEBA HALLAZGOS IVONNE sin usuario registrador, sin operación ni atribución de Registro Nuevo.

Script scripts/hallazgos-ivonne-development.cjs: identidad estricta de desarrollo, permisos/equipo reales, claves estables para evitar duplicación; sin flag revierte, --create conserva por solicitud del usuario. [Resultado persistente](../ejecuciones/hallazgos-ivonne-visibles-2026-11-12T13-26-18-762Z/resultado.json). Raíces: 97, 99, 101, 103, 105 y 107. No borrar ni anular automáticamente estos fixtures: el usuario los conservará para revisar el flujo.

El usuario inició sesión personalmente con Ivonne. DOM verificado: Dashboard con 6 pendientes en revisión y detalle con PRUEBA UI · Error Registro Manual / Error de Códigos. Las cinco familias muestran 1/1/2/1/1 pendientes; manual/código comparten familia económica pero mantienen dos registros. El aviso Datos Incompletos procede de decisiones monetarias pendientes; no se aprobaron casos para ocultarlo. Capturas locales tmp/ivonne-hallazgos-pendientes-20261112.png y tmp/ivonne-detalle-errores-prueba-20261112.png. Sesión dejada en Dashboard de Ivonne.

Preferencia permanente guardada en AGENTS.md: al cambiar usuario para pruebas, pedir al usuario que inicie sesión y esperar su aviso; no pedir contraseñas ni buscar credenciales. Esta entrega no cambia SQL, reglas económicas ni permisos.

12/11 — Análisis PDF de Jefatura solicitado: revisión visual de página 3 ESQUEMA12 y contraste con código vigente. Reporte ../avances/jefatura-pdf-opciones-pendientes-20261112.md con cobertura de 18 conceptos y cinco brechas: cuota/calidad, corrección de hallazgos, detalle Liderazgo, descargos propios y expediente de consecuencias. Son propuestas de funciones/vistas en opciones existentes; no autorizan nuevos menús ni reglas económicas. Sin cambios de aplicación, SQL, permisos o datos.


## 12/11 — Seguimiento y Expedientes de Jefatura (SQL115)

El usuario aprobó implementar los cinco puntos del análisis PDF. SQL115 quedó instalado únicamente en desarrollo tras siete grupos RPC con rollback: cuota/auditoría/versiones, alcance por sede/rol, período protegido, Liderazgo operativo, corrección/decisiones independientes/descargos/rechazos y RLS. Regresión de altas/envíos: diez grupos, cero eventos QA residuales; fixtures persistentes anteriores de Ivonne conservados.

Frontend:102 pruebas en11 archivos y compilación correctas. El usuario inició personalmente sesión con Jefatura; DOM verificó SafetyPay/cuota300/150, Liderazgo con causas por tardanza y expediente con solo comisión propia, sin descargo de penalidad sobre comisión. Popups verificados a1024×768 y768×1024; viewport restaurado y Dashboard disponible. No hubo guardados/revisiones desde UI.

Se documentan límites reales: captura diaria manual, margen y candado económico mensual/Pancake pendientes, seguimiento diario separado de base confirmada anterior, aceptación integral y producción abiertas. Ver [avance SQL115](../avances/jefatura-seguimiento-expedientes-20261112.md).
