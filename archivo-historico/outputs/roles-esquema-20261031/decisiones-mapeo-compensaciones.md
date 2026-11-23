# Decisiones de Mapeo de Compensaciones

31/10/2026. Base: ESQUEMA 12.pdf, páginas 2–7; auditoría DOM de las veinte opciones del legacy; acuerdos explícitos de esta conversación. **P = PDF, A = acuerdo, I = inferencia adoptada.** Son decisiones de diseño para la refactorización, no cambios ejecutados ni permisos comprobados de otros perfiles.

## Menú y acceso

Se conservan las veinte opciones del legacy y tres ampliaciones: Propuesta de Innovación, Cierre Diario de Pagos y Marketing. Los nombres son transversales; cambian alcance y acciones. Dashboard es la vista personal de incentivos, no sustituye Sueldos ni implica acceso a nóminas. No hay menús independientes para puntualidad, liderazgo, cada descuento o Colaborador del Mes.

| Rol | Opciones visibles | Ámbito |
|---|---:|---|
| Atención al Cliente | 9 | Propio |
| Jefe de Tienda | 14 | Propio / Sede |
| Facturación | 8 | Propio / Función |
| Jefe Superior de Pagos | 10 | Equipo / Cartera |
| Operador de Alta Demanda | 8 | Propio / Cartera |
| Encargada de Cartera Media | 8 | Propio / Cartera |
| Asistente Virtual de Pagos | 8 | Propio / Cartera |
| Diseño y Marketing | 7 | Propio / Campaña |
| Administrador | 23 | Global |

Las listas exactas están en el Excel, sección Accesos Definidos por Rol. Sueldos, Administración, Grupos por DNI, Historial, Cierre Mensual y Archivo Mensual quedan reservados a Administración. Jefatura y Jefe de Sede son el mismo perfil funcional. Facturación y Superior de Pagos acceden a reportes operativos, nunca a nóminas ajenas. Colaboradores para supervisores es una ficha operativa limitada. Nadie aprueba beneficios propios; sus casos escalan a una persona independiente autorizada. Ocultar el menú no reemplaza el control en servidor.

## Reglas adoptadas

| Regla | Criterio | Base |
|---|---|---|
| R01 · Fuentes y vigencia | Acuerdos explícitos prevalecen; PDF define importes por rol. La ficha individual validada conserva su vigencia. Migrar prospectivamente sin recalcular meses cerrados. | P+A+I |
| R02 · Menú y seguridad | 20 opciones legacy + 3 ampliaciones en el catálogo global; cada rol ve su lista. Dashboard reúne seguimiento. Sueldos/cierres mensuales son administrativos; validar permisos también en servidor. | A+I |
| R03 · Estados e importes | Separar elegibilidad y pago. En Seguimiento / En Revisión / Habilitado / No Cumple / No Aplica; luego Liquidado / Pagado. Pendiente no equivale a comisión S/0 definitiva. | A+I |
| R04 · Equipo e identidad | Vincular usuario-colaborador por ID, no por nombre. Resolver equipo comercial por sede, cargo y vigencia; guardar historia y excepciones. Un dato faltante genera revisión, no incumplimiento. | I |
| R05 · SafetyPay | Bolsa S/300 al 80% entre ATC y jefe comercial elegibles, como legacy; no S/300 por persona. Jefe: S/200 personal al 100% sin descuido confirmado; reporte pendiente retiene revisión. | P+A+I |
| R06 · Liderazgo | S/30 por subordinado que conserva puntualidad y disciplina. Seguimiento diario provisional; cada incumplimiento confirmado excluye a esa persona, no elimina el importe de los demás. Cierre mensual automático. | P+I |
| R07 · Puntualidad e incidencias | Horario vigente y tolerancia 5 minutos donde aplica; fuera de tolerancia, cobrar minutos desde inicio. Primer hecho pierde bono; uniforme/indisciplina posteriores requieren confirmación. Virtual sin tarifa por minuto. | P+I |
| R08 · Colaborador del Mes | Dos premios independientes S/100: atenciones Pancake y calificaciones 4/5 con presencialidad. Solo conserva-bono mensual; empate exacto divide la bolsa de su criterio. Falta de fuente mantiene revisión. | P+I |
| R09 · Nuevo cliente y siete días | Documento único validado contra historia. Primera operación pagada dentro de 168 horas habilita una comisión; Pago Deuda exige comisión cobrada/paso 4. Sin operación al vencer: No Cumple. | P+A+I |
| R10 · Calificaciones y presencial | QR identifica al asesor; DNI vincula operaciones elegibles. S/2: 4/5 estrellas y Efectivización general 1/2% o Pago Deuda finalizado. S/0.30 reconoce registro presencial verificable, sin duplicarlo al mismo beneficiario. | P+A+I |
| R11 · Referidos, llamadas y tarjetas | Referido: 0.40% del monto pagado a tarifa 1%, por operación atribuida. Llamada: entrante contestada comprobable. Tarjeta: detección documentada y operación vinculada; una aprobación y premio por evento. | P+A+I |
| R12 · Incidencias y hallazgos | Reporte + evidencia + revisión independiente. Sin descuento por denuncia pendiente; sin autoaprobación. Un caso puede tener responsable, jefe y detector distintos solo si cada regla del PDF lo permite. | P+I |
| R13 · Porcentajes y errores críticos | Cuadro: 30/60/90% por 1/2/3+ errores confirmados, como ajuste mensual único. Error crítico: propuesta 100% de comisión individual de operación afectada, mínimo S/40; nunca capital del cliente o sueldo base. | P+I |
| R14 · Innovación | S/50 por idea distinta aprobada e implementada. Jefe: meta personal + innovación <= S/400 al mes; liderazgo/bolsa compartida fuera de ese tope. Sin doble pago de la misma idea. | P+I |
| R15 · TikTok y duplicados | Canal TikTok en Todos los Registros, con evidencia al alta. Paga según aporte documentado ATC/jefe/Pagos/Marketing y tarifa PDF; general y LIVE son alternativas para una misma captación del mismo beneficiario. | P+A+I |
| R16 · Marketing | Video: los tres umbrales del PDF dentro del mes. Recuperación: >60 días sin operar, campaña previa y pago atribuible; una comisión por reactivación, no por cada operación posterior. | P+I |
| R17 · Cierre Diario de Pagos | Presentar por cartera/responsable/día. Propuesta de plazo: fin de turno +30 min; voucher <=30 min tras pago. Incumplimientos se revisan, no se cargan por cronómetro. Cuadre Perfecto es bono mensual único. | P+I |
| R18 · Liquidación y archivo | Solo Administración liquida/paga/cierra. Guardar snapshot inmutable y archivo consultable al cerrar; corregir después mediante ajuste trazable. Historial incluye a Admin; sin borrar registros fuente. | A+I |
| R19 · Antifraude | Fraude confirmado por Gerencia aplica regla del PDF sobre comisiones del mes; no por alerta automática. Un 100% reemplaza otros porcentajes sobre la misma base para evitar doble descuento. | P+I |

## Precisiones para implementar sin decisiones abiertas

1. **Vigencia y datos.** PDF es la tarifa por defecto, no una orden de recortar fichas salariales individuales vigentes ni periodos pasados. Bases de referencia: ATC S/1,250; Jefe de Tienda S/1,500; Facturación S/1,500; Superior de Pagos S/3,000; Alta Demanda S/2,500; Cartera Media S/2,000; Virtual S/1,500; Marketing S/1,500. Registrar fecha efectiva y regla usada. Asignar cargo por ficha validada, no por usuario llamado bbva/bcp. No crear DNI o fechas reales a partir de datos de prueba. Un dato imprescindible faltante bloquea solo la liquidación afectada, con motivo visible.

2. **Equipo y liderazgo.** Equipo comercial = ATC asignado al jefe/sede y periodo; Pagos o Facturación de la misma sede no se incorporan automáticamente. Resolverlo desde fichas y vigencias, sin exigir configurar un grupo manual si ya existe una relación válida. Guardar cambios de jefe/sede con fecha; el responsable de cada hecho es el vigente entonces. S/30 corresponde a cada subordinado elegible, no a una condición de todo-o-nada. La ausencia de equipo se informa como dato por resolver, no como una infracción. La pérdida del bono personal del jefe no cancela por sí sola el liderazgo.

3. **SafetyPay.** Mantener el reparto comercial ATC + jefe observado en legacy: bolsa única S/300 al alcanzar 80%, en partes iguales entre participantes con asignación comercial y trabajo efectivo en el periodo, congelados al cierre. No extender automáticamente a otros cargos sin concepto equivalente. El jefe puede recibir su cuota y, separadamente, S/200 personal al 100%. El descuido confirmado afecta este último; no se inventa ese candado para la bolsa del ATC. Reporte pendiente deja el bono del jefe En Revisión. Excluir cuotas, margen y filtrado. Meta usa pagos netos de anulaciones, sede comercial de origen y mes de pago en Lima; no la sede del operador central ni códigos solo registrados.

4. **Puntualidad.** Usar turno/calendario vigente y cinco minutos de tolerancia donde corresponde: 09:05 no pierde por tardanza; 09:06 cuenta seis minutos. Horarios especiales y justificaciones prevalecen. Marketing puede perder su bono por impuntualidad, pero no se inventa una tarifa por minuto ausente del PDF. Virtual no tiene esa penalidad; descanso jueves. Uniforme remoto No Aplica salvo encargo presencial documentado. El primer hecho que quita el bono no genera además multa recurrente por ese mismo hecho; posteriores incidencias distintas confirmadas sí usan la tarifa del rol. Cumplimiento Virtual carece de importe en el PDF: registrar evaluación, no inventar abono; requiere tarifa versionada antes de poder liquidarse.

5. **Colaborador del Mes.** Un premio global de empresa de S/100 por cada criterio, no un premio por cada sede. Criterio 1: atenciones efectivas únicas verificadas en Pancake. No sustituirlas por clientes registrados del ERP. Criterio 2: cantidad de calificaciones validadas 4/5 y, como desempate, atenciones presenciales efectivas. Persistiendo empate se divide la bolsa del criterio a céntimos, sin exceder S/100. Una misma persona puede ganar ambos. Solo ATC que conserva puntualidad/disciplina. Sin fuente Pancake suficiente queda En Revisión; habilitar integración o importación mensual con IDs originales y revisión, no digitación repetida de cada ATC. Ranking provisional diario; adjudicación mensual de Administración.

6. **Registro, operación y pago.** Normalizar tipo/número de documento y validar contra todo el histórico, con unicidad transaccional. Ventana inclusiva: alta <= fecha real de pago <= alta +168 horas. Efectivización, POS, Link Web y Pago Deuda pueden habilitar registro/LIVE; este último solo cuando se cobra comisión, paso 4. La primera operación elegible paga una sola vez por cliente/captación, no cada operación posterior. Editar nombre/documento solo antes del vínculo y del vencimiento, revalidando unicidad. Eventos de pago recalculan; consultas y una tarea de recuperación cubren fallos. Una reversa antes de cierre invalida el beneficio; tras cierre origina ajuste, nunca reescritura.

7. **Calificaciones y QR.** Vincular asesor por ID y token, DNI del cliente y atención real. El S/2 de ATC/Jefe exige 4/5 estrellas y Efectivización a comisión general 1%/2% o Pago Deuda finalizado; no POS/Link ni tarifas preferenciales/comunidades para este concepto. Seleccionar varias operaciones prueba la atención, no multiplica el S/2. S/0.30 al rol que efectivamente registra/valida la atención presencial calificada, sin sumarlo al S/2 del mismo beneficiario por la misma atención. Virtual solo puede documentar apoyo remoto a una atención presencial real de sede. QR y enlace permanecen en Calificaciones; no crear página redundante.

8. **TikTok, referido y atribución.** LIVE es un canal del registro común con evidencia al alta. Identificar captador, coordinador, operador y responsable de campaña efectivos; no acreditar automáticamente a todos los integrantes de un rol. Tarifa por aporte: ATC S/0.70; Jefe S/0.30; Pagos S/1; Marketing S/1. Registro general y LIVE se excluyen para la misma captación y beneficiario; distintos aportes de personas distintas pueden coexistir. Superior de Pagos recibe S/0.30 por auditoría real del registro general; otros Pagos solo reciben S/0.70 si son captadores efectivos. Referido paga 0.40% del monto operado a tarifa 1%, por operaciones vinculadas con atribución previa; no tiene un plazo de siete días impuesto por analogía.

9. **Incidencias.** Jefe/Marketing reportan incidencias comerciales en Reportes de Penalidad; Pagos/Facturación originan hallazgos en Auditoría de Pagos. Un expediente único enlaza premios y cargos. Caza-Errores exige detección propia y corrección antes de escalar. Error de Datos y Error Manual no se acumulan por el mismo dato; el origen/etapa determina el código. Responsabilidad solidaria del jefe requiere la falta y omisión de supervisión confirmadas, no copiar cualquier multa del ATC. El S/0.50 de Marketing se financia del descuento confirmado de la falta, sin añadir otro cargo al asesor por esa misma causa. No automatizar aprobación de una multa por compartir sede, aunque así lo describa legacy.

10. **Porcentajes, recurrencia y topes.** Cuadro de comisiones: 30/60/90% según 1/2/3+ errores distintos confirmados del mes; una sola corrección sobre comisiones elegibles, sin sumar escalones ni sueldo/bonos. Error de Pago Crítico no define base en el PDF: se adopta por inferencia la comisión individual de la operación afectada, 100% con piso S/40, sujeto a Gerencia; nunca capital del cliente ni sueldo base. Si no se conoce esa base, el caso sigue en revisión, no se inventa. Registrar saldo/ajuste sin convertirlo automáticamente en débito bancario o descuento del sueldo base. Fraude confirmado ATC aplica 100% de comisiones del mes y reemplaza porcentajes sobre la misma base. No convertir señales de revisión en fraude.

11. **Innovación y Marketing.** S/50 por propuesta distinta aprobada e implementada, sin trasladar automáticamente el tope de 8 del legacy a roles cuyo PDF no lo define. Jefe: innovación <= max(0, S/400 - meta personal del mes); puede innovar sin ganar meta. Video: >=10,000 vistas, >=500 reacciones, >=5 comentarios reales dentro del mes, por publicación original única; republicaciones/capturas duplicadas no repiten el bono. Recuperación: >60 días desde el último pago, contacto/campaña previo y vínculo al retorno pagado; una recompensa por reactivación. No atribuir a Marketing un retorno solo porque ocurrió durante una campaña.

12. **Cierres y auditoría.** Se infiere cierre diario por jornada/cartera/responsable; publicar SLA configurable inicial de cierre fin de turno +30 min y voucher 30 min tras pago. No aplicarlo retroactivamente ni penalizar por un reloj sin revisar incidencias justificadas. Tarifas de cierre/voucher del PDF son una incidencia por jornada, no por cada voucher; misma causa no duplica multas. Cuadre Perfecto es mensual, condicionado a todos los cierres asignados conformes. Facturación revisa, Superior coordina y Administración valida premios/cargos. Cierre mensual conserva snapshot de reglas, importes y fuentes y genera archivo consultable. No borrar operaciones fuente ni excluir acciones del administrador del historial. CTS queda fuera de la inferencia del esquema; no inventar fórmula ni opción nueva.

## Datos y pruebas de aceptación

Cada resultado conserva beneficiario, rol vigente, periodo, concepto, fuente/caso/operación, importe, versión de regla y revisor. Restricción de unicidad por beneficiario + concepto + evento; grupos excluyentes para captación General/LIVE y S/2/S/0.30 de la misma atención. Separar operación del cliente pagada de comisión del colaborador pagada. Dashboard: Periodo, Tipo, Concepto, Estado, Cantidad, Importe habilitado y Detalle; estados mixtos Parcial abren desglose. No mostrar pendientes como pérdidas definitivas ni saldo de incentivos como sueldo neto.

**Casos a ejecutar al implementar; no se presentan como pruebas ya realizadas:**

- Pago exactamente a las 168 horas habilita; un segundo después no. Tres operaciones posteriores no multiplican la captación.

- Pago Deuda con transferencia/devolución, pero sin comisión cobrada, no habilita; paso 4 válido sí.

- Cuatro subordinados: uno incumple y tres cumplen => liderazgo S/90, no S/0.

- Meta al 85%: solo bolsa compartida; al 100%: bolsa y bono del jefe. Descuido pendiente => revisión, confirmado => no cumple el jefe.

- 09:05 sin cargo; 09:06 con seis minutos a tarifa de rol. Virtual no tiene cargo por minuto ni uniforme en home office.

- Dos ganadores empatados comparten S/100 del criterio; mismo ganador en ambos puede recibir S/200.

- Misma atención con tres operaciones paga una vez; misma captación General/LIVE no paga dos veces al mismo beneficiario.

- Reporte pendiente, propio o duplicado no genera multa/premio; jefe implicado no decide su expediente.

- Reversa después de cerrar genera ajuste trazable; acceder directamente a Sueldos con ATC debe denegarse en servidor.

Con esto queda definido el mapeo objetivo. Lo restante es implementación, carga de fuentes auténticas y ejecución de estas pruebas, no nuevas decisiones de menú por cada concepto.
