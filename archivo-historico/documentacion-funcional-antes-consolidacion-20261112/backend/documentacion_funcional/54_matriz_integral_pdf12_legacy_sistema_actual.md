# Matriz integral de compensaciones: PDF 12, legacy y sistema actual

Fecha de revisión: 17/10/2026, America/Lima.

## 1. Resultado y alcance

Objetivo: conservar los flujos útiles del legacy, incorporar todos los conceptos del PDF y demostrar que cada ingreso o descuento aplicable llega una sola vez al sueldo correcto, con evidencia y periodo identificables.

Este documento es un levantamiento y una propuesta de cobertura. No concede permisos, cambia tarifas, crea periodos ni confirma pagos. La inspección de las dos webs se realizó con sus sesiones administrativas existentes, sin guardar formularios ni resolver solicitudes. Las vistas de los otros perfiles no fueron probadas nuevamente en esta revisión.

La matriz contiene 45 conceptos del PDF (26 ingresos/bonos/comisiones y 19 descuentos/penalidades), 7 elementos adicionales del legacy, el mapeo de sus 21 opciones de navegación y una propuesta de acceso a las 23 opciones actuales de Compensaciones. Un concepto agrupado puede tener varias tarifas por cargo: no son 45 menús nuevos.

Conclusiones principales:

- Hay pantallas y contratos de cálculo existentes, pero eso no equivale a cobertura de extremo a extremo validada.
- Colaborador del mes por atenciones, Meta SafetyPay y Equipo puntual usan actualmente pantallas de evidencia; falta contrastar sus resultados con las fuentes y condiciones particulares del PDF.
- El reconocimiento por calificaciones necesita diferenciarse de la comisión por cada calificación.
- Todos los Registros del legacy es un registro operativo de clientes. Todos los registros de Compensaciones es una bandeja de evidencias. No son equivalentes.
- El legacy ya distingue bono compartido de sede al 80% y bono de jefe al 100%; deben conservarse ambos resultados.
- El legacy separa estados de pago de sueldo y comisiones. El código actual contempla componentes de pago; la equivalencia requiere conciliación.
- En la consulta estable de localhost a Sueldos se mostró «Sin mes disponible» y «No existe un período de compensaciones». No se preparó uno durante este levantamiento; no se comprobó un sueldo completo calculado con los 45 conceptos.
- Los importes distintos entre PDF y legacy son decisiones pendientes; no se reemplazan automáticamente.

## 2. Fuentes y nivel de evidencia

| Fuente | Referencia | Uso y límite |
|---|---|---|
| F01 | [ESQUEMA 12.pdf](<C:/Users/Lenovo/Downloads/ESQUEMA 12.pdf>) | Siete páginas: portada; ATC; jefatura; Facturación; Pagos superior; otros cargos de Pagos; Marketing. Revisión visual de tablas. No es una matriz de permisos. |
| F02 | [Legacy](https://registros-atk.vercel.app/) | Sesión administrativa. La URL permanece en `/`; las opciones cambian la vista interna. Menú, formularios, metas, auditoría, sueldo, cierre, archivo y parámetros observados. No se ejecutaron escrituras ni se verificaron algoritmos internos. |
| F03 | [Sistema actual](http://localhost:5173/) | Sesión administrativa. Menú real; pantallas Colaborador del mes, Meta SafetyPay, Puntualidad, Penalidades y auditoría, Sueldos, Cierres y Todos los registros. Algunos estados iniciales de carga se excluyeron de las conclusiones de datos. |
| F04 | [Navegación actual](D:/empresa/altoqueperuwk_prod/src/features/compensaciones/shared/compensaciones-navigation.ts) | Clasificación y rutas de las 23 opciones. |
| F05 | [Catálogo económico](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/17.compensaciones_personal_configuracion.sql) y [tipos de evento](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql) | Existencia en código de conceptos, tarifas semilla y subtipos. No demuestra que una tarifa esté publicada o vigente en la base. |
| F06 | [Asistencia](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/25.compensaciones_asistencia_importacion_funciones.sql), [Puntualidad](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql) y [Preliquidación](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql) | Rutas de cálculo por jornadas, operaciones, eventos aprobados, incidencias, ajustes, puntualidad y meta compartida. Revisión estática, no nueva ejecución de liquidaciones. |
| F07 | [Detalle de sueldo actual](D:/empresa/altoqueperuwk_prod/src/features/compensaciones/liquidaciones/liquidacion-detail-modal.tsx) | Consulta de simulación, aprobaciones y pagos; componentes SUELDO/COMISIONES/TOTAL. No se registró pago. |
| F08 | [Levantamiento Personal](D:/empresa/altoqueperuwk_prod/levantamiento_web_legacy/02_personal.md), [Operaciones](D:/empresa/altoqueperuwk_prod/levantamiento_web_legacy/03_operaciones.md), [Control](D:/empresa/altoqueperuwk_prod/levantamiento_web_legacy/04_control.md), [Sistema](D:/empresa/altoqueperuwk_prod/levantamiento_web_legacy/05_sistema_y_reportes.md) | Antecedentes de DOM, incluidos detalles de sueldo y gratificaciones. Las decisiones antiguas basadas en ESQUEMA 9 no sustituyen F01 ni las aclaraciones posteriores del usuario. |
| F09 | Conversación del usuario y [alineación de permisos](D:/empresa/altoqueperuwk_prod/backend/documentacion_funcional/42_compensaciones_menu_permisos_alineacion.md) | Pagos consulta asistencia y sueldo; ATC/jefatura registra Referidos; administrador los resuelve; referido admite registro posterior a la operación; tolerancia de 5 minutos; salida anticipada sin tolerancia. |

Estados usados:

- **Conservar:** capacidad legacy identificada que debe mantenerse, adaptada al diseño actual.
- **Parcial:** existe pantalla, catálogo o código, pero faltan condiciones específicas, fuente o comprobación del recorrido completo.
- **Por verificar:** no se demuestra su equivalencia funcional; no significa que el concepto no exista.
- **Reservado:** concepto de Marketing, incluido en cobertura pero fuera de los cinco perfiles iniciales.
- **Decisión:** las fuentes difieren o no permiten definir una fórmula segura.

«No observado» significa que no se identificó una pantalla/regla específica en el menú y antecedentes inspeccionados. No prueba ausencia de un Excel o proceso externo. No se tuvo acceso a esos archivos externos.

## 3. Matriz de ingresos, bonos y comisiones del PDF

Abreviaturas: A = Atención al Cliente; J = Jefe de Tienda/Sede; F = Facturación; P = Área de Pagos; M = Marketing; ADM = Administrador. M permanece reservado. ADM gestiona conceptos; no recibe automáticamente bonos por tener ese rol.

Las tarifas siguientes describen el PDF, no una instrucción para reemplazar la configuración vigente.

| ID | Concepto / PDF | Beneficiario y condición del PDF | Legacy identificado | Actual / pantalla destino | Fuente, validación y llegada al sueldo / brecha |
|---|---|---|---|---|---|
| I01 | Sueldo base, pp. 2-7 | A 1250; J 1500; F/M 1500; P según cargo 3000/2500/2000/1500 soles | Colaboradores, Administración, Sueldos | Colaboradores, Configuración, Sueldos | Asignación laboral vigente + jornadas -> sueldo calculado. **Conservar / Decisión** sobre diferencias de valores, prorrateo y vigencia; no copiar salarios automáticamente. |
| I02 | Puntualidad y disciplina, pp. 2-7 | A/F/M 50; J 70; P superior 150, alta demanda 100, cartera media 75. Tolerancia 5 min; condiciones disciplinarias por área | Valores por cargo y detalle de sueldo | Puntualidad + Asistencia + Incidencias | Excel confirmado/correcciones e incidencias aprobadas -> evaluación mensual -> línea de bono. Código contempla uniforme/indisciplina; **Parcial**, validar pérdida/restauración, cargo virtual y tarifas discrepantes. |
| I03 | Colaborador del mes por atenciones, p. 2 | A: 100; mayor número de atenciones efectivas en bandeja mensual Pancake; sin pérdida del bono de puntualidad/disciplina | Contador web desde atenciones vigentes vinculadas a operación pagada; preselección administrativa | `/compensaciones/otros-bonos/colaborador_mes_atenciones` | Preselección por atenciones; asistencia completa y puntualidad conservada. Desempate inferido: más calificaciones 4/5, luego menos minutos tarde reales. Empate persistente exige motivo ADM. La validación registra evento aprobado y se incorpora a preliquidación. |
| I04 | Colaborador del mes por calificaciones, p. 2 | A: 100; mayor cantidad de 4/5 estrellas y atención presencial; sin pérdida de puntualidad/disciplina | Eventos presenciales aprobados/liquidados; preselección administrativa | `/compensaciones/otros-bonos/colaborador_mes_calificaciones` | Preselección por calificaciones 4/5; asistencia completa y puntualidad conservada. Desempate inferido: más atenciones efectivas, luego menos minutos tarde reales. Empate persistente exige motivo ADM. Validación con evento aprobado; separado de comisión S/2. |
| I05 | Propuesta de innovación, pp. 2-7 | Todas las áreas: 50 por propuesta/solución validada; condiciones de implementación según área | No observado un flujo específico; pueden existir bonos manuales | Ideas de mejora | Propuesta + evidencia + resultado/implementación -> revisión ADM en representación de Gerencia -> bono. **Parcial**: formulario no acredita implementación. La mención de hasta 400 soles en J no se interpreta como fórmula automática. |
| I06 | Seguridad de tarjeta, p. 2 | A: 10 por detectar tarjeta de tercero, referencia de últimos cuatro dígitos | Tarjetas erroneas: pendiente/aprobada/rechazada; aprobación por jefe | Tarjetas erróneas | Reporte identificado, detector, fecha, cliente y sustento -> jefe autorizado/ADM, sin autoaprobación -> bono. **Conservar**; confirmar tarifas de otros cargos antes de habilitar beneficiarios. |
| I07 | Meta de área compartida, p. 2 | Bolsa de 300 para la sede al 80% de meta; PDF no desarrolla toda la población/reparto | SafetyPay: acumulado de monto depositado de operaciones pagadas; configuración por sede. Umbral/bolsa configurables en matriz | Configuración + resumen de metas + Sueldos; cálculo `BONO_META_AREA` | Si el acumulado alcanza el umbral, bolsa fija de S/300 se reparte entre ATC presencial de la sede con al menos 15 días pagables; centavos sobrantes se asignan por orden estable de ID, por lo que la suma nunca supera la bolsa. Pendiente validar con muestra real pagada: desarrollo no dispone de operaciones SafetyPay elegibles suficientes. No confundir con `BONO_META_SEDE` de jefatura. |
| I08 | Registro nuevo y efectivización, pp. 2-3 y 6 | A 0.70; J 0.30; otros P 0.70; cliente nuevo y operación dentro de primeros 7 días | Todos los Registros, registro válido y Sueldos | Atención al Cliente/Operaciones/Seguimientos -> Sueldos | Primer alta, identidad, autor y operación pagada elegible -> atribución única -> comisión. Código tiene fuente por operaciones. **Parcial**: demostrar enlace de registros con fuente legacy, plazo y autor; no crear doble registro manual. |
| I09 | Atención presencial calificada, pp. 2-3 | A/J 2; 4/5 estrellas; presencial; operación general 1%/2% o pago deuda; excluye preferenciales/comunidades | Calificaciones con validez, ranking, aprobar/rechazar | Calificaciones | Encuesta + asesor + interacción presencial + operación -> decisión válida -> comisión. **Conservar / Parcial**: confirmar todas las condiciones comerciales, no solo estrellas y campos completos. |
| I10 | Referido, pp. 2-7 | A/J/F/P/M: 0.40%, sujeto al 1% de efectivización | Referidos, historial y Agregar efect. por fila | Referidos con operaciones por fila e historial | Registro pendiente -> ADM comprueba operación real elegible -> comisión y referencia única por operación. **Conservar** con decisiones posteriores: admite registro tardío; solo ADM valida/revierte. Acceso de F/P no se deduce automáticamente de elegibilidad. |
| I11 | Llamada/contacto, pp. 2-3 | A/J 0.20 por llamada entrante contestada vía Pancake | Llamadas: captura DNI/nombre, jefe aprueba | Llamadas | Captura manual con referencia/origen mientras no exista integración -> jefe/ADM distinto del registrador -> comisión. **Conservar**; demostrar soporte de llamada real, no pagar por solo crear una fila. |
| I12 | TikTok Live, pp. 2-3 y 5-7 | PDF: A 0.70; J 0.30; P/M 1.00; registra y opera dentro de 7 días, con función atribuible según cargo | Todos los Registros distingue plataforma; no flujo monetario dedicado demostrado | TikTok Live | **Decisión posterior del cliente:** se elimina el plazo para TikTok Live; se admite cualquier fecha de depósito. El sistema aún valida cliente, estado PAGADO, operación no duplicada, evidencia y atribución. No modifica el plazo de I08 ni otras reglas del PDF. Falta capturar campaña/live y confirmar atribución por cargo. Prueba PostgreSQL cubre operación antigua, impaga y cliente distinto. |
| I13 | Meta de sede de jefatura, p. 3 | J: 200 al 100% de meta, calidad/cuota; Norte/Sur 350 mensajes y 175 respuestas, Lince 300/150; condiciones de margen y abandono | SafetyPay muestra bono jefe 100%; Administración tiene importe | Meta SafetyPay + Configuración | Avance de sede + evidencia de calidad mensual -> validación ADM -> bono J. DOM actual es evidencia genérica. **Parcial**: vista de avance y condiciones; Miraflores no figura en cuotas PDF, no asignar una cuota sin definición. |
| I14 | Atención/registro presencial, pp. 3 y 5-6 | J/P: 0.30 por atención presencial registrada y que califica | Todos los Registros; parámetros J sobre aprobar calificación no prueban igualdad del hecho | Fuente operativa -> registro/seguimiento -> Sueldos | Interacción presencial identificada + autor/beneficiario + elegibilidad -> comisión/bono correspondiente. **Parcial**: separar del pago de 2 soles por calificación y de aprobar como jefe. |
| I15 | Liderazgo por subordinado puntual, p. 3 | J: 30 por subordinado con bono puntualidad/disciplina del mes pasado | Grupos por DNI identifica jefe/equipo; bono específico no observado | Equipo puntual + asignaciones | Equipo vigente y resultado mensual anterior -> cálculo/propuesta -> confirmación ADM -> bono J. **Parcial**: DOM usa evidencia; no tomar el mes actual ni todos los usuarios de sede como subordinados sin relación explícita. |
| I16 | Auditoría activa / caza-errores, p. 3 | J: 1 por detectar/reportar/ordenar corrección antes de escalar a Pagos/Facturación | Auditoría/penalidades; parámetro J por penalidad aprobada no equivale necesariamente | Penalidades y auditoría, subtipo `AUDITORIA_ACTIVA` | Hallazgo + fecha de detección/corrección + responsable -> otro aprobador -> comisión J y eventual incidencia vinculada. **Parcial**: confirmar secuencia antes del escalamiento. |
| I17 | Detección de error de pago, p. 4 | F: 20 por error de monto/cuenta antes o después de pago | Auditoría de pagos es genérica; no demostrado flujo específico de 20 soles | Penalidades y auditoría, `DETECCION_ERROR_PAGO` | Operación + error + detector F + responsable -> ADM/flujo independiente -> bono F y efecto al responsable vinculado. **Parcial**, concepto existe en catálogo; no asumir que aplica regla legacy 1/2 soles. |
| I18 | Operación extra recuperada, p. 4 | F: 0.20 por operación real no registrada por tienda o Pagos | No observado flujo específico | Penalidades y auditoría, `OPERACION_EXTRA` | Evidencia de operación real + ausencia previa + recuperación + autor -> validar unicidad -> bono F. **Parcial**: revisar cobertura del formulario e integración contable/laboral sin duplicar operación. |
| I19 | Reporte de abandono comercial, pp. 5-6 | P: 1 por detectar abandono de tienda por más de 20 minutos y ejecutar/reportar | Auditoría de pagos, reportes entre sedes | Abandono comercial + Incidencias | Conversación y tiempos + detector + responsable -> jefe/ADM sin conflicto -> bono P y descuento relacionado. **Parcial**: P solo consulta asistencia/sueldo por decisión del usuario; ADM debe poder registrar por beneficiario o definirse otra fuente. |
| I20 | Detección/corrección de error manual o código, pp. 5-6 | P: 1 por corregir dato errado antes de transferir | Auditoría de pagos: incentivo 1 y descuento según error | Penalidades y auditoría, `DETECCION_ERROR_MANUAL` | Operación, dato anterior/correcto, momento anterior a transferencia -> aprobación independiente -> bono P + descuento del responsable. **Conservar / Parcial** respecto de fuente y doble movimiento. |
| I21 | Auditar nuevos registros/efectivización, p. 5 | Jefe superior de P: 0.30; cliente nuevo opera dentro de 7 días | No observado flujo específico de atribución al auditor | Penalidades y auditoría, `AUDITAR_NUEVOS` | Cliente/operación + auditor real -> aprobación y deduplicación -> comisión. **Parcial**: no confundir rol P con cargo Jefe superior ni sustituir I08 de otros cargos. |
| I22 | Cuadre perfecto, pp. 5-6 | P: superior 100; alta demanda 75; cartera media/virtual 50 | Administración configura bono por cuadre; criterios de evaluación no demostrados | Penalidades y auditoría, `CUADRE_PERFECTO` + Sueldos | Evidencia bancaria/cierres operativos del periodo + ausencia de diferencias según política -> confirmar -> bono por cargo. **Decisión**: PDF indica cuadre perfecto sin periodicidad explícita; catálogo actual lo denomina mensual. |
| I23 | Cumplimiento general y disciplina virtual, p. 6 | Asistente virtual P: sujeto a evaluación, sin importe fijo explícito | No observado flujo específico | Configuración/Incidencias/Sueldos, sin nuevo menú obligatorio | Evaluación documentada -> ADM -> importe aprobado o no aplica. **Decisión**: antecedentes del proyecto lo desactivan; no inventar monto ni convertirlo en puntualidad presencial. |
| I24 | Video viral, p. 7 | M: 50; en el mes al menos 10000 vistas, 500 reacciones y 5 comentarios reales | No observado flujo específico | Videos virales | Publicación + métricas auditables/fecha -> ADM -> bono. **Reservado / Parcial**; falta probar límites y autenticidad. |
| I25 | Recuperación de cliente, p. 7 | M: 5 por cliente inactivo más de 60 días que vuelve por campaña | No observado flujo específico | Clientes recuperados | Última operación + inactividad estrictamente mayor a 60 días + campaña atribuida + operación de retorno -> ADM -> bono. **Reservado / Parcial**; no conceder a A/J por defecto. |
| I26 | Co-fiscalización / alerta temprana, p. 7 | M: 0.50 por alerta a jefe por error/chat sin respuesta más de 20 min; PDF relaciona descuento al asesor | Centro de Alertas legacy no es esta bonificación | Alertas tempranas + Incidencias | Reporte oportuno + responsable + decisión -> bono M y descuento vinculado según política definida. **Reservado / Parcial**: no tratar alertas del sistema como eventos pagables. |

## 4. Matriz de descuentos y penalidades del PDF

Regla de integración propuesta: un reporte no descuenta dinero por sí solo. Debe quedar aprobado por el actor habilitado, con responsable, periodo, base e importe; después se incorpora al detalle del sueldo. Las fuentes de asistencia tienen su propio cálculo automático, sujeto a correcciones trazables y aprobación de liquidación.

| ID | Concepto / PDF | Responsable / tarifa PDF | Legacy identificado | Actual / destino | Validación, efecto y brecha |
|---|---|---|---|---|---|
| D01 | Tardanza, pp. 2-6 | A 0.50/min; J/F 0.70/min; P superior 1.50/min, alta demanda/media 1/min; virtual excluido | Asistencia, tarifa por cargo/individual, sueldo por día | Asistencia, Puntualidad, Sueldos | Excel -> horario vigente -> 5 min tolerancia por aclaración del usuario -> si supera, todos los minutos tarde. **Conservar / Decisión** por importe superior y límite de segundos. No descontar al virtual. |
| D02 | Error de datos, p. 2 | A: 2 | Penalidades, Administración | Incidencias, catálogo por cargo | Dato incorrecto detectado por F/J -> decisión -> descuento. **Conservar**, separar de D06 cuando un mismo hecho no deba duplicarse. |
| D03 | Abandono de chat, p. 2 | A: 2; más de 20 min, visto/ignorar comprobante | Penalidades / auditoría | Incidencias + Abandono comercial | Conversación + intervalo + responsable -> revisión -> descuento; vincular eventual bono I19, sin duplicar el mismo reporte. **Parcial** sobre evidencia temporal. |
| D04 | Mal flujo CMR/Safety, p. 2 | A: 2 por omitir protocolo obligatorio | Penalidades, tipo visible en Administración | Incidencias | Pasos omitidos y conversación/operación -> decisión -> descuento. **Conservar**, reglas de protocolo explícitas. |
| D05 | Dejar proceso al aire, p. 2 | A: 2 por datos obligatorios incompletos, detectado por P | Penalidades, tipo visible | Incidencias | Reportante P o registro ADM por cuenta de detector -> validación sede -> descuento. **Conservar / Parcial** por acceso P restringido. |
| D06 | Error de registro manual/código, p. 2 | A: 2 por DNI/nombre/celular/correo/comunidad, detectado antes de transferir | Penalidades y Auditoría de pagos | Incidencias | Un evento debe poder vincular descuento A y bono I20 al detector. **Conservar / Parcial**, validar atomicidad/reversa de ambos lados. |
| D07 | Falta de uniforme, pp. 2-7 | A/F/M 10/día; J 20/día; P 30/día | Catálogo legacy A; valores para otras áreas no demostrados en flujo | Incidencias + Puntualidad | Primera pérdida de bono y descuentos posteriores según texto por cargo. **Parcial / Decisión**: confirmar cronología y no duplicar pérdida de bono y descuento indebidamente. |
| D08 | Indisciplina recurrente activa, pp. 2-7 | A/J/F/M 15 por incidencia; P 40 | No observado tipo específico en catálogo visible legacy | Incidencias + Puntualidad | Evidencia, fecha, responsable y aprobación -> pérdida de bono cuando corresponda + descuento recurrente. **Parcial**: distinguir primer hecho/reincidencia según área. |
| D09 | Tolerancia cero digital / antifraude, p. 2 | A: pérdida del 100% de comisiones del mes por manipulación/falsificación detectada | No observado flujo específico | Incidencias + decisión ADM + Sueldos | Investigación/evidencia -> resolución autorizada -> anular comisiones afectadas sin alterar sueldo base por inferencia. **Parcial**: no extender automáticamente a otros cargos; validar reversa y periodo cerrado. |
| D10 | Error de supervisión, p. 3 | J: 2 por error del personal detectado recién por Facturación | Reportes; automatismo solidario no demostrado | Incidencias | Evento del asesor vinculado al hecho de omisión del jefe -> ADM/actor independiente -> descuento J. **Parcial**: no duplicar sin demostrar responsabilidad de supervisión. |
| D11 | Abandono solidario, p. 3 | J: 2 por chat de su personal sin responder más de 20 min | No demostrado cálculo solidario | Incidencias | Relación jefe/equipo vigente + conversación + incidente asesor -> resolución independiente -> descuento J vinculado. **Parcial**. |
| D12 | Queja tardía / omisión de reporte, p. 3 | J: 50 por reclamo antiguo no atendido/reportado oportunamente | No observado flujo específico | Incidencias, subtipo de catálogo | Reclamo, fechas y responsabilidad -> ADM -> descuento. **Parcial**: política de oportunidad y sustento verificable. |
| D13 | Error en cuadro de comisiones, pp. 3 y 5-6 | J/P: tramos 30/60/90% sobre comisiones | No observado flujo específico | Incidencias + ajustes/regla de liquidación | Base de comisiones identificada + hechos aprobados -> un descuento escalonado del periodo. **Decisión / Parcial**: PDF lista tramos sin detallar toda la asignación por cantidad; proyecto usa 1/2/3+ y ajustes. Probar base, acumulación y evitar porcentaje sobre sueldo. |
| D14 | Error con solución omitido, p. 4 | F: 100 | No observado tipo específico | Incidencias | Error que F no detectó, observado por Gerencia -> ADM -> descuento. **Parcial**: diferenciar del error de P y conservar evidencia. |
| D15 | Error sin solución omitido, p. 4 | F: 200 | No observado tipo específico | Incidencias | Error crítico omitido por F -> ADM -> descuento, con referencia al caso. **Parcial**. |
| D16 | Error de pago crítico, pp. 5-6 | P: 100%, mínimo 40; significado de base requiere política explícita | Auditoría genérica no demuestra deuda ni cuotas | Incidencias + ajustes/deuda + Sueldos | Proyecto interpreta monto perdido y cuotas, no 100% de sueldo. **Decisión / Parcial**: validar base y mínimo, saldo/recuperación por meses y trazabilidad antes de automatizar. |
| D17 | Descuadre no justificado, pp. 5-6 | P: 5 por evento | Administración tiene cuadre; flujo específico no demostrado | Incidencias | Diferencia Excel/banco + responsable + justificación/decisión -> descuento. **Parcial**: no crear descuentos por diferencia sin revisión. |
| D18 | Cierre diario incompleto, pp. 5-6 | P superior 150; alta demanda 100; media/virtual 75 | Cierre mensual es otra función; no demuestra sanción diaria | Incidencias con referencia al cierre operativo diario | Fecha/cartera y requisito incumplido -> ADM -> descuento por cargo. **Parcial**: no confundir cerrar planilla con cerrar operación bancaria. |
| D19 | Retraso de vouchers, pp. 5-6 | P superior 50; alta demanda 35; media/virtual 25 | No observado flujo específico | Incidencias | Voucher, plazo exigido, fecha real y responsable -> ADM -> descuento. **Parcial / Decisión**: PDF no desarrolla todos los plazos. |

## 5. Elementos legacy/adicionales que se deben conservar sin atribuirlos al PDF

| ID | Elemento | Evidencia / diferencia | Destino y decisión |
|---|---|---|---|
| E01 | Horas extra | Asistencia y sueldo legacy las desglosan; PDF no formula su valorización | Asistencia + detalle Sueldos; conservar reglas vigentes documentadas y probar normal/extra. No inventar fórmula desde el PDF. |
| E02 | Salida anticipada | Detalle legacy la identifica; usuario definió descuento por minuto sin tolerancia | Puntualidad + Asistencia + Sueldos. Mantener separado del bono y de D01; probar corrección/justificación. |
| E03 | Gratificaciones | Antecedente DOM de Sueldos tiene tabla propia; PDF no la define | Preservar capacidad o marcar módulo pendiente; requiere reglas específicas y conciliación. No calcularla a partir del PDF de bonos. |
| E04 | Jefe: aprobar calificación | Administración legacy muestra 0.30 por esta acción | No equiparar automáticamente con I14. Confirmar hecho generador, beneficiario y acumulabilidad antes de replicar como concepto pagable. |
| E05 | Jefe: validar operación | Administración legacy muestra 0.30 | No equiparar automáticamente con I08. Reconciliar con registro de cliente/operación y evitar pago doble por el mismo hecho. |
| E06 | Jefe: penalidad aprobada | Administración legacy muestra 1.00 | No equivale por sí sola a caza-errores I16. Preservar la observación; definir si se mantiene como regla adicional o se reemplaza con vigencia. |
| E07 | Tarjetas comerciales | Módulo operativo y reglas de comisión/deposito 8% visibles en Administración | Permanecer en Operaciones. La comisión comercial no es automáticamente comisión del trabajador ni bono por tarjeta de tercero. Probar la correspondencia con POS/Link Pago antes de declarar reemplazo completo. |

## 6. Mapeo de las 21 opciones del legacy

URL legacy común: `https://registros-atk.vercel.app/`. La columna «Actual» contiene ruta existente cuando está identificada; las descripciones sin ruta son propuestas, no nuevas rutas implementadas.

| Legacy | Finalidad que debe conservarse | Actual / equivalencia | Estado / siguiente verificación |
|---|---|---|---|
| Dashboard | Resumen y clasificaciones operativas | `/compensaciones/resumen` + reportes/métricas operativas | Parcial. No usar clasificación de operaciones de hasta 7 días como ganador mensual de Pancake. |
| Estadisticas | Analítica de actividad | Reportes operativos y `/compensaciones/reportes` | Por verificar indicadores y población, sin duplicar módulos. |
| Asistencia | Excel, marcaciones, correcciones e historial | `/compensaciones/asistencia` | Conservar; comprobar efectos en I01/I02/D01/E01/E02. |
| Sueldos | Detalle y pagos por componente | `/compensaciones/liquidaciones` (título actual Sueldos) | Parcial hasta conciliación por concepto y componente. En DOM actual sin periodo disponible. |
| Colaboradores | Ficha, jornada, cargo, cuentas | `/compensaciones/colaboradores` | Conservar. Separar rol de acceso de cargo económico y usar vigencias. |
| Calificaciones | Encuestas, validez, decisiones y ranking | `/compensaciones/calificaciones` | Conservar I09; completar I04 sin confundir ranking con reconocimiento. |
| Safetypay | Operaciones, conciliación y avance de metas | `/operaciones/safetypay`, métricas y metas de Compensaciones | Parcial. Reutilizar fuente operativa, pero conservar avance 80%/100% y calidad. No copiar solamente formulario de bono. |
| Tarjetas comerciales | Operación financiera/comercial | `/operaciones/pos`, `/operaciones/linkpago` como candidatos a equivalencia | Por verificar empresa, tipo, comisión/deposito, importación y exportación. No declarar equivalencia por nombre. |
| Referidos | Captura, historial, operaciones y validación | `/compensaciones/referidos` | Conservar con registro posterior admitido y decisión exclusiva ADM. |
| Llamadas | Captura de llamada y decisión | `/compensaciones/llamadas` | Conservar origen Pancake, atribución y no autoaprobación. |
| Tarjetas erroneas | Detección de terceros, decisión y bono | `/compensaciones/tarjetas-erroneas` | Conservar. Nombre sugerido: Tarjetas de terceros. |
| Todos los Registros | Registros/operaciones de clientes, modalidad y plataforma | Atención al Cliente + Operaciones/Seguimientos; no equivale a `/compensaciones/evidencias` | Brecha P0 de correspondencia y atribución. Conservar acceso a la fuente operativa desde el detalle del sueldo. |
| Reportes de penalidad | Recibidos/enviados, revisión entre sedes | `/compensaciones/incidencias` | Conservar flujo, sede responsable, reportante y responsable. |
| Auditoría de pagos | Bono detector y descuento responsable | `/compensaciones/incidencias`, categoría `AUDITORIA_PAGO` | Parcial. Mantener identificación visible de auditorías y ambos movimientos del mismo evento. |
| Cierre mensual | Pendientes, pagos y foto final | `/compensaciones/cierres` | Conservar con snapshot e historial; probar bloqueo/reapertura/ajuste. |
| Archivo mensual | Consulta de JSON archivado | Historial/snapshots de Cierres; importador JSON no demostrado | Conservar consulta histórica integrada. Decidir migración/importación del JSON sin sobrescribir datos vivos. |
| Alertas | Pendientes, expirados, duplicados y día 6 | Bandeja operativa y seguimiento existentes | Por verificar equivalencia de cada cola. No confundir con bono Alertas tempranas de M. |
| Administracion | Parámetros generales/cargos/metas | `/compensaciones/configuracion` | Conservar explicación simple; diferencias de importes requieren decisión con vigencia. |
| Grupos por DNI | Jefe y miembros sin cambiar roles/sueldos | Asignaciones de colaboradores; relación explícita jefe/equipo por verificar | Parcial. Sede y rol no reconstruyen por sí solos el equipo para I15 ni sanciones solidarias. |
| Historial de cambios | Auditoría transversal | Historial por entidad/evento y revisión de liquidación | Parcial. Auditoría distribuida no demuestra una consulta global equivalente. |
| Reportes | Exportaciones y conciliación mensual | `/compensaciones/reportes` | Conservar; conciliar reporte con líneas y snapshot del mismo periodo, no otra fuente independiente. |

## 7. Acceso y vistas de los cinco perfiles iniciales

Esta tabla es la **definición objetivo propuesta**, no una afirmación de permisos ya concedidos ni una nueva prueba DOM por rol. La asignación continúa en Sistema -> Permisos de Usuario. El rol habilita capacidades dentro del alcance; un permiso de ruta no convierte al usuario en aprobador.

Leyenda: CP consulta propia; CS consulta de sede; RP registro propio; RS registro del equipo autorizado; VS revisión de sede de hechos ajenos permitidos; G gestión global; P pendiente de decisión; - sin acceso por defecto. Se conservan únicamente las aprobaciones de jefatura que el flujo ya admite, nunca sus propios eventos ni los que la involucran. Cualquier efecto económico fuera de esas delegaciones requiere ADM. Pagos mantiene la decisión expresa del usuario: solo Asistencia y Sueldos.

| Opción actual | ATC, rol 4 | Jefe, rol 3 | Facturación, rol 5 | Pagos, rol 2 | Administrador, rol 1 |
|---|---|---|---|---|---|
| Resumen | CP | CP + CS operativa | CP, propuesto | - | G |
| Colaboradores | CP, sin edición económica | CS operativa; datos económicos ajenos restringidos | CP, propuesto | - | G |
| Asistencia | CP + solicitar corrección | CS + revisión permitida | CP + solicitar corrección | CP + solicitar corrección | G + importación/corrección autorizada |
| Calificaciones | CP | CS + VS permitida | - | - | G |
| Puntualidad | CP | CP + CS | CP, propuesto | -; resultado dentro de asistencia/sueldo | G |
| Colaborador del mes | CP de elegibilidad/resultados | CS de candidatos | - | - | G + confirmación |
| Equipo puntual | - | CP y detalle de subordinados | - | - | G + confirmación |
| Llamadas | CP + RP | CS + RS + VS | - | - | G, sin autoaprobación |
| Referidos | CP + RP | CS + RP/RS según atribución | P: PDF sí contempla comisión | -; ADM gestiona si corresponde | G; único que valida/rechaza/revierte |
| Tarjetas erróneas | CP + RP | CS + VS; registro propio sujeto a tarifa | - | - | G; beneficiario real, no automático por rol |
| Clientes recuperados | - por defecto | - por defecto | - | - | G para M reservado |
| Abandono comercial | CP de incidencias propias, sin premio P | CS y VS permitida | P como detector, sin premio por inferencia | -; ADM registra por detector real | G |
| Meta SafetyPay | CS del avance y reparto propio | CP + CS con calidad | - | - | G; separar 80% y 100% |
| Ideas de mejora | CP + RP | CP + RP/RS | CP + RP, propuesto | -; ADM registra por beneficiario | G + validar implementación |
| TikTok Live | CP + RP si participa | CP/CS + RP si participa | -, no figura en tabla F del PDF | -; ADM gestiona si corresponde | G |
| Videos virales | - | - | - | - | G para M reservado |
| Incidencias | CP recibidos/enviados y descargo | CS + RS/VS permitidos | Registro de auditorías de su función, propuesto | -; conservar reporte por otra vía autorizada | G; casos críticos y conflictos |
| Alertas tempranas | - | Recepción de alertas de M, no premio automático | - | - | G para M reservado |
| Todos los registros de compensación | CP | CS | CP, propuesto | -; detalle desde sueldo | G |
| Liquidaciones / Sueldos | CP | CP; estado operativo de sede sin salarios ajenos por defecto | CP | CP | G; calcular, revisar, aprobar y registrar pago |
| Cierres | - | CS de estado, propuesto | - | - | G; cerrar/reabrir con controles |
| Configuración | - | - | - | - | G con vigencia |
| Reportes | Descarga propia desde sueldo | CS operativa, propuesto | Descarga propia desde sueldo | Descarga propia desde sueldo | G |

El perfil Facturación no debe terminar sin capacidad de reportar las auditorías que el PDF le atribuye. A la vez, el documento económico no otorga automáticamente permiso de aprobar ni acceso a nóminas ajenas. Esa delegación queda separada y pendiente de cerrar con esta matriz.

Usuarios de ejemplo referenciados únicamente por identidad operativa, sin contraseñas ni tokens:

| Perfil | Usuarios de ejemplo | Uso de pruebas futuro |
|---|---|---|
| Administrador | id 20 | Gestión global, configuración, validación y cierre |
| ATC | ids 24 y 30 | Propio y aislamiento Lince/Sur |
| Jefatura | ids 13, 14, 15 y 21 | Alcance de sede; relación jefe/equipo; diferencias Miraflores |
| Facturación | id 19 | Identidad Auth/vínculo laboral por verificar antes de probar acceso |
| Pagos | id 8 | Consulta propia de asistencia/sueldo; cargo económico independiente del nombre de usuario |

## 8. Diferencias y decisiones que no se resuelven cambiando valores en silencio

Los valores legacy siguientes fueron leídos en los inputs numéricos de la tabla Valores por cargo el 17/10/2026. Son referencias; la propia pantalla advierte que no pisan importes individuales.

| ID | Tema | PDF 12 | Legacy / decisión posterior | Resolución necesaria |
|---|---|---|---|---|
| X01 | Sueldo ATC | 1250 | Personal Registro: 1300 | Confirmar equivalencia de cargo y valor vigente; preservar histórico/importe individual. |
| X02 | Sueldo Jefe | 1500 | Jefe de Sede: 1700 | Definir tarifa vigente con fecha, no recalcular meses cerrados. |
| X03 | Tardanza P superior | 1.50/min | Jefe de Pagos: 1.00/min | Confirmar versión; no aplicar 1.50 automáticamente. |
| X04 | Puntualidad P cartera media | 75 | Encargado de Pagos: 100 | Confirmar equivalencia de cargo y versión. |
| X05 | Puntualidad Marketing | 50 | Referencia Marketing: bono 0 y tardanza 0 | Mantener reservado; conciliar antes de habilitar rol. |
| X06 | Fuente de ganador mensual | Pancake mensual y elegibilidad disciplinaria | Ranking de operaciones recientes / ranking de estrellas | No igualar métricas. Definir fuente, periodo y regla de desempate de cada reconocimiento. |
| X07 | Alcance de Pagos | PDF permite bonos por referidos, innovación y detección | Usuario limita acceso a asistencia/sueldo | Conservar derechos económicos aplicables, gestionados por ADM/fuente autorizada. No habilitar pantallas por inferencia. |
| X08 | Cargo virtual | Sin tardanza por minuto; cumplimiento sujeto a evaluación | Antecedentes beta desactivan cumplimiento; rol sigue siendo Pagos | No requerir marcación presencial ni inventar un bono fijo; documentar política elegida. |
| X09 | Referido antes/después | PDF no exige literalmente registrar antes; reglas antiguas sí | Usuario permite registro posterior sin límite de hora/día | Mantener aclaración del usuario y validación ADM de operación/atribución. |
| X10 | Supervisión, abandono y cuadro | PDF incluye efectos sobre J/P | Flujos legacy no demuestran todas las fórmulas | Definir hechos, bases y vínculos; casos negativos/no duplicidad antes de automatizar. |
| X11 | Marketing en Recuperación/Alertas | PDF atribuye I25/I26 a M | Propuesta antigua contemplaba otros roles | Reservar esos premios a beneficiario elegible; una jefatura puede revisar sin cobrarlo. |
| X12 | Innovación J: hasta 400 | 50 adicional y texto sobre sumar hasta 400 junto a meta | Sin fórmula concluyente para número/topes | No deducir multiplicador ni tope operativo sin decisión expresa. |
| X13 | Cuotas meta Miraflores | PDF lista Norte/Sur/Lince | Legacy y usuarios incluyen Miraflores | Definir cuota/calidad de Miraflores; no copiar otra sede por nombre. |
| X14 | No hay periodo en vista actual | Debe existir sueldo mensual consolidado | DOM localhost indica sin periodo disponible | Preparar periodo solo en una tarea de implementación/pruebas autorizada; luego reconciliar líneas y pagos. |
| X15 | Archivo y gratificaciones legacy | No detallados en PDF | Capacidades legacy documentadas | Decidir conservación/migración explícita, sin excluirlas por no figurar en PDF. |

## 9. Pantallas finales y reglas comunes de integración

No es necesario crear una ruta por cada importe. Se propone conservar los grupos actuales y desarrollar experiencias específicas dentro de estas pantallas:

| Pantalla / ajuste | Qué debe mostrar | Resultado económico |
|---|---|---|
| Puntualidad | Una fila por persona/mes, horario, tardanzas, salidas, incidencias que retiran bono y motivo | Bono y descuentos separados; no cambiar sueldo base por perder el bono |
| Colaborador del mes | Dos reconocimientos, candidatos, métricas mensuales, elegibilidad y evidencia de decisión | Dos conceptos separados, no una comisión por encuesta |
| Metas de sede | Fuente operativa, objetivo, 80% asesores, 100% jefe, población/reparto y calidad | Bolsa individualizada y bono J distintos |
| Equipo puntual | Subordinados reales, vigencia de equipo y resultado del mes anterior | 30 por elegible, con periodo explicado |
| Auditorías dentro de Control | Tipos de hallazgo, detector, responsable, operación, tiempos y resolución | Bono detector y descuento responsable vinculados, cuando ambos correspondan |
| Incidencias | Uniforme, disciplina, supervisión, errores F/P, cierres diarios, vouchers y descargos | Descuentos aprobados por cargo; casos críticos con ADM |
| Sueldos / Mi sueldo | Sueldo, horas/extra, bonos, comisiones, descuentos, detalle de origen, pendientes y pagos por componente | Total conciliable y sin dobles contabilizaciones |
| Cierre / Historial | Checklist, saldos, snapshot, reapertura/ajuste, consulta de archivos antiguos | Resultado inmutable por periodo y trazabilidad de cualquier corrección |

Cadena objetivo por movimiento:

`Fuente identificada -> evento/jornada/operación -> validación aplicable -> regla vigente -> línea de preliquidación -> aprobación de sueldo -> pago por componente -> snapshot de cierre`.

Contrato mínimo de una línea: beneficiario, cargo/asignación vigente, periodo del hecho e imputación, naturaleza ingreso/descuento, concepto, origen e ID de fuente, evidencia, autor, decisión/aprobador cuando aplica, base/cantidad/tarifa/porcentaje, regla/versión, importe, estado y referencias de reversa. Un pendiente o rechazado puede mostrarse como seguimiento, pero no sumarse al importe aprobado a pagar.

Condiciones transversales:

1. No duplicar comisión comercial de la empresa como remuneración laboral.
2. No pagar dos veces por reimportar Excel, repetir solicitud, recalcular o reaprobar una operación.
3. La corrección de una fuente debe invalidar/recalcular lo provisional y respetar lo cerrado mediante reversa o ajuste controlado.
4. Los permisos se verifican en ruta y backend; ocultar un botón no restringe los datos por sí solo.
5. Una sede no reemplaza una relación jefe/subordinado y el rol no reemplaza el cargo económico.
6. Un aprobador no resuelve su propio hecho ni un incidente que lo involucra. Debe existir alternativa administrativa.
7. La aprobación de evidencia no registra automáticamente pago ni cierra planilla.
8. Mostrar el desglose propio aunque el trabajador no tenga acceso al formulario administrativo del concepto.

## 10. Plan de cierre de brechas y pruebas de aceptación

Prioridad P0: impide asegurar dinero/atribución/permisos. P1: completa cálculo o gestión. P2: consulta/migración/experiencia. Marketing queda en reserva, sin perder sus filas en la matriz.

| Orden | Entrega | Prioridad | Criterio de aceptación |
|---|---|---|---|
| 1 | Resolver X01-X05 y asignaciones/cargos vigentes, sin sustituir históricos | P0 | Cada trabajador tiene rol, cargo, sede/jornada, tarifas y regla vigente explícitos. |
| 2 | Completar acceso y vista de A/J/ADM; definir F; mantener P solo consulta | P0 | URL/RPC denegadas sin permiso, propio/sede/global correctos, sin exposición de sueldo/cuentas ajenas. |
| 3 | Identificar fuente operativa equivalente a Todos los Registros y operaciones pagadas | P0 | Cada comisión por registro/operación tiene autor, cliente, fechas, tipo, tasa e identidad única. |
| 4 | Preparar periodo de desarrollo y conciliación de una liquidación por cada cargo | P0 | Suma de líneas = sueldo + bonos + comisiones - descuentos; saldo = total - pagos; ningún pendiente cuenta como aprobado. |
| 5 | Puntualidad/disciplina y horarios | P0 | 5 min conserva; 6 min pierde bono y aplica todos los minutos; correcciones, uniforme/indisciplina aprobados, virtual y salida anticipada sin tolerancia. |
| 6 | Dos reconocimientos mensuales + Equipo puntual | P1 | Fuente mensual, sin pérdida de bono, mes anterior para subordinados, cero duplicados y resolución de empates definida. |
| 7 | Metas compartida y J + fuente SafetyPay + calidad | P1 | 79.99/80% y 99.99/100%, calidad cumplida/incumplida, reparto conciliable, Miraflores definido y sin doble evento manual. |
| 8 | Auditorías y penalidades de J/F/P | P1 | Tipo correcto, cargo/tarifa, detector y responsable; dos movimientos vinculados cuando aplica; reversa coherente. |
| 9 | Porcentajes, fraude y pérdidas/recuperaciones | P0 antes de pagar esos conceptos | Bases explícitas, no descontar sueldo por regla de comisiones, cuotas/saldo conciliados y controles de periodo cerrado. |
| 10 | Reportes, componentes de pago y snapshots | P0 antes de cierre real | Exportación y cierre coinciden con liquidación; pagos parciales/por componente sin descuadre; ninguna prueba mueve dinero bancario. |
| 11 | Archivo JSON, agrupación jefe/equipo, auditoría global y gratificaciones | P2 o P1 si condiciona un concepto | Equivalencia legacy documentada; datos históricos consultables sin sobrescribir periodo vivo. |
| 12 | Marketing | Reserva | Dar de alta perfil después; probar métricas, inactividad >60 días, alerta vinculada y tarifas propias. |

Casos mínimos por concepto manual: permitido/denegado por perfil, datos obligatorios, cargo no elegible, periodo correcto, aprobación/rechazo, no autoaprobación, doble envío, recálculo, reversa y mes cerrado. Casos por concepto automático: cero/normal/límite, reimportación, corrección de fuente, atribución y reconciliación hasta la línea de sueldo.

Esta revisión no ejecutó esas pruebas de escritura. La siguiente fase debe usar un periodo y datos de desarrollo identificados y revertibles; ningún resultado de esta matriz implica que todo el sistema ya fue probado.
