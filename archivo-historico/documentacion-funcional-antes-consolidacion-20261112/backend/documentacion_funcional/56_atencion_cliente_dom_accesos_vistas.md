# Atención al Cliente — DOM, accesos y vistas por rol

Fecha: 17/10/2026. Estado: levantamiento y definición objetivo; sin cambios de permisos ni implementación funcional.

## 1. Alcance y evidencia

- Sesión real utilizada: `atc_ivonne`, usuario 24, rol 4, sede Lince. Se inició sesión por la interfaz con la cuenta de prueba facilitada por el cliente.
- Se expandió el menú y se visitaron sus 23 rutas de Compensaciones. Se revisaron formularios y detalles sin guardar, importar, aprobar, rechazar, observar, calcular ni abrir periodos.
- Referencia económica: matriz 54, que documenta PDF 12, legacy y aclaraciones del cliente. No se volvió a inspeccionar el PDF ni el legacy en esta revisión.
- Contraste técnico: guard de rutas, navegación, páginas y SQL fuente 20/27/30/31. El código SQL local no acredita por sí solo qué versión está desplegada.
- No se verificó la cuenta de Nicolle en esta revisión. El aislamiento cruzado entre cuentas/sedes y los rechazos RPC quedan como pruebas pendientes, no como resultados aprobados.

## 2. Hallazgos observados

| ID | Evidencia DOM con el asesor | Consecuencia |
|---|---|---|
| ATC01 | Las 23 opciones de Compensaciones aparecen en el menú y sus pantallas se abren, incluidas Configuración, Cierres y las opciones de Marketing. | El menú concedido está sobredimensionado frente al acceso objetivo. Ajustar desde Permisos de Usuario, sin asumir que todos los asesores tienen hoy la misma asignación. |
| ATC02 | Referidos devuelve 5 registros de Ivonne y solo muestra Historial por fila; no aparecen Validar/Rechazar/Revertir/Agregar efectivización. | Conservar el flujo especializado. La inspección de estas filas no demuestra aislamiento universal ni rechazo de consultas manipuladas. |
| ATC03 | Colaboradores devuelve una ficha propia. Puntualidad devuelve una fila propia. | Hay filtrado personal observable, pero las pantallas conservan filtros de persona/sede/cargo y vocabulario administrativo innecesarios. |
| ATC04 | Asistencia muestra Subir Excel y permite abrir Importar asistencia. No se seleccionó archivo. | En el asesor debe sustituirse por consulta propia y Solicitar corrección; la importación requiere capacidad administrativa explícita. |
| ATC05 | Sueldos muestra Calcular sueldos, Preparar un nuevo mes, Abrir período y enlace a Reportes. No hay mes disponible; Calcular está deshabilitado por ese estado. | No confundir bloqueo por falta de periodo con control por rol. Esas herramientas no deben formar parte de la vista del asesor. |
| ATC06 | Todos los registros muestra Revisar en un referido propio pendiente. Su detalle ofrece Monto base, Comentario de revisión, Observar, Rechazar y Aprobar. Ninguna acción se ejecutó. | Prioridad P0 de alineación visual/capacidades: la ruta genérica no debe reintroducir acciones que Referidos restringe. No se afirma que el backend permita aprobar. |
| ATC07 | Colaborador del mes, Equipo puntual, Meta SafetyPay, Recuperación, Abandono, Videos virales y Alertas tempranas ofrecen Nuevo registro habilitado. | El formulario genérico no distingue seguimiento automático, cargo elegible y tipo de evidencia autorizado. No se intentó registrar. |
| ATC08 | Calificaciones conserva controles Todo el equipo y Requisitos de validez. Reportes ofrece tipos financieros y selector Todas las sedes. Configuración carga parámetros y Cierres muestra herramientas de cierre. | La vista personal no está separada de la administrativa. Sin periodo no se pudo comprobar una nómina o exportación real. |

Evidencias visuales de esta revisión:

- [Detalle genérico con acciones de revisión visibles al asesor](C:/Users/Lenovo/AppData/Local/Temp/atc-hallazgo-revision-propia.png).
- [Bandeja especializada de Referidos con alcance propio](C:/Users/Lenovo/AppData/Local/Temp/atc-referidos-vista-propia.png).

## 3. Contrato del perfil

El permiso de menú habilita la entrada a la ruta. Dentro de ella, la combinación de rol, capacidad, identidad del colaborador, cargo vigente y estado del registro determina datos y acciones.

Para ATC: alcance PROPIO por defecto. El servidor deriva usuario/colaborador; no confía en un beneficiario enviado por el navegador. No tiene aprobación económica, gestión de tarifas, importación masiva, cálculo de planillas, apertura/cierre de periodos ni registro de pagos. Puede conocer el avance agregado autorizado de su sede, pero no los sueldos o cuentas de otros trabajadores.

No se crea una ruta diferente para cada rol. La misma URL muestra la vista personal o administrativa, con autorización también en backend. No se usarán acordeones para esconder herramientas: las acciones no autorizadas se omiten y las permitidas se presentan directamente.

## 4. Mapa de las 23 opciones

Todas las rutas siguientes conservan el prefijo `/compensaciones/`. Esta es la definición objetivo propuesta, todavía no aplicada a los permisos persistidos.

| Opción actual | Ruta después del prefijo | Acceso ATC objetivo | Vista y acciones específicas |
|---|---|---|---|
| Resumen | `resumen` | Consulta propia | Mi resumen: sueldo estimado/aprobado separado, bonos, descuentos y pendientes propios. Sin totales globales. |
| Colaboradores | `colaboradores` | Consulta propia | Mi ficha: cargo, sede, horario, referencias económicas y cuentas propias. Sin alta de personas, edición de sueldo, asignación o cargos. |
| Asistencia | `asistencia` | Consulta + solicitud propia | Mi asistencia: entradas, salidas, minutos y estado; Solicitar corrección con sustento. Sin Subir Excel, edición directa ni resolver solicitudes. |
| Calificaciones | `calificaciones` | Consulta propia | Mis calificaciones, estrellas y estado/ganancia. Reutilizar Mi enlace y QR de Atención al Cliente. Sin selector de otros asesores ni edición de requisitos/aprobación. |
| Puntualidad | `otros-bonos/bono_puntualidad` | Consulta propia automática | Mi puntualidad: horario, tardanzas, salidas anticipadas, descuentos y bono mensual. Sin registro manual ni aprobación. |
| Colaborador del mes | `otros-bonos/colaborador_mes_atenciones` | Consulta propia | Mi elegibilidad, métricas del mes y resultado confirmado; contemplar reconocimientos por atenciones y calificaciones. Sin autopostular un bono monetario mediante Nuevo registro. Fuentes, ranking y desempate requieren implementación/definición. |
| Equipo puntual | `otros-bonos/liderazgo_subordinado` | Sin menú ATC | Beneficio de liderazgo/jefatura. Si existe un importe atribuible al trabajador, su desglose personal sigue accesible desde Sueldos. |
| Llamadas | `llamadas` | Registro + consulta propios | Mis llamadas, Nueva llamada, estado y comisión. Beneficiario fijado al asesor; sin elegir terceros ni aprobar/rechazar. |
| Referidos | `referidos` | Registro + consulta propios | Mis referidos, Nuevo referido e Historial propio. Admite registro posterior a la operación, sin límite por hora/día. Solo administrador agrega/valida efectivizaciones, rechaza o revierte. |
| Tarjetas erróneas | `tarjetas-erroneas` | Registro + consulta propios | Mis reportes de tarjetas, Nueva tarjeta y seguimiento. Sin editar el bono aprobado ni resolver el reporte. |
| Clientes recuperados | `otros-bonos/recuperacion_cliente` | Sin menú por defecto | Reservado al beneficiario elegible de Marketing conforme a matriz 54. No otorgar el premio al asesor por tener permiso de ruta. |
| Abandono comercial | `otros-bonos/reporte_abandono` | Sin menú independiente por defecto | Los hechos que afecten al asesor se consultan en Mis incidencias/Mis registros/Sueldos. No habilitar un formulario genérico para adjudicarse el premio de otro cargo. Si se necesita reporte ATC, definir capacidad y tipo de hallazgo sin conceder el premio. |
| Meta SafetyPay | `otros-bonos/meta_sede_safetypay` | Consulta de avance autorizado y beneficio propio | Meta de mi sede: avance y parte propia del bono compartido (80%), separado del beneficio del jefe (100%). Sin Nuevo registro manual ni edición de meta/reparto. La ruta puede compartirse, no el tipo de evento económico de jefatura. |
| Ideas de mejora | `otros-bonos/propuesta_innovacion` | Propuesta + consulta propias | Mis propuestas y sustento; borrador/envío cuando corresponda. Administrador confirma implementación y beneficio. Sin capturar monto aprobado. |
| TikTok Live | `otros-bonos/tiktok_live` | Registro + consulta si participa y es elegible | Mis participaciones, registros/operaciones vinculados y estado. No equivale al premio de Video viral. Evitar duplicar comisiones automáticas por registrar una evidencia. |
| Videos virales | `otros-bonos/video_viral` | Sin menú por defecto | Reservado a Marketing en la definición actual. |
| Incidencias | `incidencias` | Consulta y reporte permitido propios | Mis incidencias recibidas/enviadas, sustento/descargo y estado. Sin selección libre de responsables/beneficiarios ajenos, auditorías de otro cargo ni aprobar descuentos. Descargo: capacidad objetivo pendiente de contrastar/implementar, no confirmada por el DOM. |
| Alertas tempranas | `otros-bonos/alerta_temprana` | Sin menú por defecto | Reservado a Marketing; los efectos sobre el asesor se muestran en sus incidencias/sueldo. |
| Todos los registros | `evidencias` | Consulta propia consolidada | Mis registros: origen, estado, aprobado/pendiente y enlace al detalle especializado. Sin Nuevo registro genérico ni Aprobar/Rechazar/Observar. No confundir con los registros operativos de clientes del legacy. |
| Liquidaciones | `liquidaciones` | Consulta propia | Mi sueldo: periodo, desglose, bonos, comisiones, descuentos, pagos y saldo propios; comprobante propio si se habilita. Sin abrir/calcular/aprobar/pagar ni resumen global. |
| Cierres | `cierres` | Sin menú ATC | El estado del periodo se informa dentro de Mi sueldo. No cerrar/reabrir ni registrar ajustes. |
| Configuración | `configuracion` | Sin acceso | Parámetros, cargos, tarifas, metas y reglas: administrador. El asesor conoce sus condiciones desde su ficha, no desde esta pantalla global. |
| Reportes | `reportes` | Sin menú global ATC | Descarga personal desde Mi sueldo; no habilitar el reporte financiero global para ofrecer un comprobante propio. La descarga personal aún debe verificarse/implementarse. |

Resultado propuesto: 15 opciones de consulta/registro personal y 8 sin menú independiente por defecto. Los nombres personales son etiquetas según perfil, no nuevas filas/rutas de permisos.

## 5. Bloqueos técnicos a corregir

1. **P0 — Coherencia de revisión:** `evidencia-detail-modal.tsx` permite visualmente revisar cuando no recibe contexto de llamada. Para el asesor, todos los tipos y rutas deben consultar capacidades explícitas. El SQL fuente 27 ya contiene validación de contexto, exclusividad administrativa para Referidos y prohibición de autoaprobación; su versión desplegada debe verificarse sin ejecutar una mutación de prueba no autorizada.
2. **P0 — Menú por usuario:** retirar las rutas ajenas al perfil desde Sistema/Permisos de Usuario, con auditoría antes/después. No basta con ocultar etiquetas en el sidebar; la ruta directa debe devolver 403 y las RPC deben denegar.
3. **P0 — Sueldos y Asistencia:** separar capacidades administrativas de las de consulta/solicitud. Un botón deshabilitado por falta de periodo no sustituye la validación por rol.
4. **P0 — Tipos de registro:** catálogo y creación deben limitarse por rol/cargo, no solo por pertenecer a la categoría OTRO. Mis registros no debe ser una vía alternativa para crear premios reservados o hechos automáticos.
5. **P1 — Vistas personales:** retirar filtros de trabajadores/cargos/sedes ajenas, textos de gestión global y selectores de beneficiario cuando la identidad es fija.
6. **P1 — Seguimiento no es registro:** transformar Colaborador del mes y Meta SafetyPay en consulta de fuentes y resultados propios; no inventar un premio confirmado para poblar la pantalla.

Observación adicional fuera de Compensaciones: el menú operativo de Ivonne mostró Pago Deuda, Clientes y Mi enlace y QR, pero no SafetyPay. Dado que el cliente define que ATC registra SafetyPay, revisar ese flujo específico después; no habilitar toda la operativa bancaria de Pagos por inferencia.

## 6. Ruta de implementación y aceptación

1. Crear un contrato de capacidades consumido por cada pantalla y cubierto en backend; evitar comprobaciones independientes y contradictorias.
2. Cerrar primero el detalle genérico de Mis registros y su catálogo; luego adaptar Sueldos/Asistencia y aplicar la selección de menú aprobada por el administrador.
3. Usar Referidos como flujo piloto: `atc_ivonne` registra -> administrador revisa -> asesor consulta estado y comisión -> integración a sueldo en periodo de desarrollo. No hay aprobación automática por registro.
4. Adaptar Llamadas, Tarjetas e Incidencias; después los seguimientos automáticos y propuestas elegibles.
5. Repetir con `atc_nicolle`: propio/Lince/Sur, URL directa, lectura de IDs ajenos, beneficiario manipulado, estado cerrado y recuperación tras error. No otorgar permisos a Nicolle suponiendo que coinciden con Ivonne.
6. Conciliar un sueldo propio con periodo disponible. Hoy no había periodo en la sesión inspeccionada; no se generó uno para esta auditoría.

Criterios mínimos: cero acciones administrativas en el DOM del asesor; cero catálogos/selecciones que habiliten actuar sobre terceros; datos propios en tablas, detalles, contadores y exportaciones; autorización RPC independiente del navegador; reglas económicas sin cambios; flujo especializado y genérico con la misma política; ningún pendiente sumado como bono aprobado.

## 7. Cambios realizados en esta revisión

Solo este documento de levantamiento. No se modificaron SQL, frontend, permisos, usuarios, tarifas ni registros. El siguiente paso es implementar el contrato de capacidades y las vistas personales, con cambios de permisos trazables cuando se autorice su aplicación.
