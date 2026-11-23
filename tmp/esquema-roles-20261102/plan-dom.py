"""Prepare text corrections from the documented October 31 DOM. Read-only XLSX use."""
import json
from pathlib import Path
from openpyxl import load_workbook

root=Path('tmp/esquema-roles-20261102')
source='outputs/esquema-roles-safetypay-20261102/Esquema_Roles_Conceptos_corregido.xlsx'
w=load_workbook(source,data_only=False)
edits={}
def put(sheet,cell,value):
    if w[sheet][cell].value!=value: edits.setdefault(sheet,{})[cell]=value
def menu(row,capture,actor,addition,note):
    for col,value in zip('DEFH',[capture,actor,addition,note]):put('Menú final',f'{col}{row}',value)

put('Menú final','E1','Quién registra (propuesto)')
put('Menú final','F1','Cambio propuesto frente al legacy')
put('Menú final','H1','Evidencia y límites del DOM')
menu(2,'No','—','Consolidar bonos y descuentos por rol y enlazar sus evidencias; conservar Sueldos como opción propia.','DOM 31/10: resumen y detalle por colaborador. No acredita todas las reglas de bonos ni descuentos automáticos.')
menu(3,'No','—','Conservar estadísticas; la adjudicación del premio mensual requiere un flujo propio.','DOM 31/10: General, Sede, Colaborador, ranking y distribuciones. No se confirmó integración Pancake ni premio automático.')
menu(4,'Sí (correcciones)','Colaborador solicita; responsable revisa','Consolidar asistencia y efectos de incidencias confirmadas; definir tratamiento del personal remoto.','DOM 31/10: resumen, historial y editor. Declara Zlink y refresco de 15 s; sincronización no probada. No es solo importar Excel.')
menu(5,'Sí (ajustes y pagos)','Administración / responsable autorizado','Desglosar cada concepto y origen; mantener ajustes con autorización e historial.','DOM 31/10: pagos, detalle y bonos manuales. ATC: innovación S/50, máx. 8; jefe: además liderazgo S/30, máx. 50. Acciones no ejecutadas.')
menu(6,'Sí (ficha y acceso)','Administración / responsable autorizado','Añadir cartera bancaria vigente y modalidad remota; reutilizar cuentas, jornada y calendario existentes.','DOM 31/10: ficha, acceso, cuentas e historial. Alta recorrida solo hasta Crear usuario; sin cargo Asistente Virtual visible.')
menu(7,'Sí (revisión)','Cliente califica; responsable revisa','Vincular operaciones elegibles y separar atención propia de comisión por aprobar; tarifa por rol.','DOM 31/10: cinco vistas, ranking, editor y Aprobar/Rechazar. Parámetro S/2; S/0.30 del jefe por aprobar no prueba pago por atención propia.')
menu(8,'Sí (códigos SafetyPay)','Atención al Cliente y Jefe de Tienda','Mantener captura de códigos y vincular operación bancaria. Aplicar meta y revisión de calidad según la regla acordada.','DOM 31/10: captura, reparto ATC+jefe, bolsa S/300 al 80% y bono jefe S/200 al 100%. Registrado no prueba Pagado; cotejo y calidad no verificados.')
menu(9,'Sí (registro comercial)','Administración / responsable autorizado','Conservar la operación comercial y evitar duplicarla como formulario de bonos.','No incluida entre las 20 opciones del DOM 31/10. Antecedente DOM 07/10: empresa, POS, cliente, banco, comisión, depósito y exportación.')
menu(10,'Sí','Los 8 roles','Unificar acceso por rol, atribución y operación pagada elegible; resolver diferencia sobre efectivizaciones adicionales.','DOM 31/10: captura y menú Agregar efect./Eliminar; no Editar. Aprobación restringida según texto. No se probó enlace bancario automático.')
menu(11,'Sí','Atención al Cliente y Jefe de Tienda','Conservar captura y aprobación; asegurar trazabilidad antes de generar comisión.','DOM 31/10: DNI/nombre; aprobadas S/0.20 y Bloqueado. Sin pendientes/rechazadas para comprobar su menú de decisión.')
menu(12,'Sí','Atención al Cliente','Conservar captura y revisión; añadir evidencia y vínculo con operación cuando corresponda al negocio.','DOM 31/10: DNI, nombre, fecha y notas; pendiente Aprobar/Rechazar. Sin campo de últimos 4 dígitos ni selector de operación observado.')
menu(13,'Sí (edición/validación)','Responsable autorizado','Conservar consulta transversal y definir permisos de edición/validación; no duplicar capturas de clientes.','DOM 31/10: editor de modalidad, plataforma, fecha de operación y notas; Validar/Rechazar. No es únicamente consulta.')
menu(14,'Sí','Atención al Cliente, Jefe de Tienda, Pagos (4 roles)','Capturar cliente nuevo y seguir primera operación pagada en 7 días; tarifa por rol.','Propuesta de pantalla propia. DOM 31/10: Todos los Registros edita/valida; Reportes describe 7 días. Coincidencia bancaria y tarifa por rol no comprobadas.')
menu(15,'Sí','Los 7 roles del PDF (excepto Facturación)','Capturar cliente y evidencia TikTok; seguimiento de operación pagada en 7 días y tarifa por rol.','Propuesta de pantalla propia. DOM 31/10 no mostró canal TikTok ni captura/evidencia específica; esto no demuestra ausencia absoluta en backend.')
menu(16,'Sí','Los 8 roles','Capturar usuario, título, descripción y fecha; borrador/revisión y decisión con historial, sin exigir enlace de evidencia.','Nueva captura de propuestas, no un bono inexistente: DOM 31/10 muestra innovación manual en Sueldos para ATC y jefatura (S/50, máx. 8).')
menu(17,'Sí','Diseño y Marketing','Capturar métricas de video y recuperación atribuida a campaña; revisar evidencia antes de acreditar.','Propuesta de pantalla propia. DOM 31/10 no mostró estos flujos; Alertas de antigüedad no acredita recuperación por campaña.')
menu(18,'Sí','Facturación','Registrar operación extra con evidencia y control de duplicidad antes de acreditar.','Propuesta de pantalla propia. No se observó captura ni regla específica de Operación Extra en el DOM 31/10.')
menu(19,'Sí (reportes)','Reportante y responsable revisor autorizado','Mantener reportes y descargos como fuente de incidencias; descontar solo después de la decisión válida.','DOM 31/10: seis tipos, Nuevo Reporte e Historial. No prueba detección automática; indisciplina recurrente no está en el catálogo visible.')
menu(20,'Sí (solicitudes)','Pagos, Facturación, Jefe de Tienda y Marketing','Ampliar tipos del PDF; una incidencia enlaza bono y descuento tras revisión, evitando duplicados.','DOM 31/10: texto Pagos→jefatura, S/1 al reportante y S/2 al responsable. Cero solicitudes: no se comprobaron casos ni reglas de los otros roles.')
menu(21,'Sí (cerrar/reabrir)','Administración / responsable autorizado','Checklist, congelación y reapertura con motivo; separar del cierre diario bancario.','DOM 31/10: octubre abierto y septiembre cerrado. Cerrar bloqueado hasta pagar sueldos/comisiones; Reabrir visible. No se ejecutaron acciones.')
menu(22,'Carga JSON para consulta','Administración / responsable autorizado','Conservar visor de meses archivados; verificar generación del archivo y acceso antes de ampliar.','DOM 31/10: control para cargar JSON; sin archivo cargado. Interior del visor y acción Archivar y limpiar no comprobados.')
menu(23,'No','—','Conservar alertas y enlaces a pendientes; verificar sus reglas automáticas antes de usarlas como bloqueo.','DOM 31/10: Día 6, Expirados, Duplicados y pendientes. No se generaron/resolvieron alertas ni se probó su automatismo.')
menu(24,'Sí (configuración)','Administración','Completar tarifas de los 40 conceptos preservando parámetros por cargo, calendario y excepciones.','DOM 31/10: Pagos/Parámetros y Calendario; prioridad individual>sede>empresa. Configuración no modificada; permisos de otros roles no probados.')
menu(25,'Sí (grupos)','Administración / responsable autorizado','Conservar grupos y definir su relación con equipos de bonos; no alterar fichas ni salarios por agrupar.','DOM 31/10: jefe e integrantes; un DNI por grupo. La ayuda aclara que no cambia roles, sueldo ni historial; no prueba liderazgo automático.')
menu(26,'No','—','Registrar también acciones de administradores y decisiones económicas; consultar antes/después sin permitir su alteración.','DOM 31/10: ocho categorías y muestras Antes/Después. Declara excluir Admin General; no puede asumirse auditoría íntegra del legacy.')
menu(27,'No (consulta/exporta)','—','Añadir desglose por concepto y descuento; conservar vistas financieras y productividad.','DOM 31/10: general, por colaborador y exportación PDF identificada, no ejecutada. Puntaje no demuestra premio mensual ni integración Pancake.')

put('Mapa legacy','H1','Cobertura DOM 31/10')
put('Mapa legacy','I1','Flujo propuesto')
put('Mapa legacy','J1','Evidencia / diferencia / propuesta')
rows={
2:('Asistencia + Administración + Sueldos','Parcial','DOM: asistencia, tarifas por cargo y retiro de puntualidad por indisciplina en Sueldos. No se probó automatismo ni tratamiento remoto; sujeto a evaluación no equivale a cero.'),
3:('Asistencia + Administración (cargo)','Existe','DOM: tardanzas y tarifas por cargo. El cómputo exacto de tolerancia y excepciones del PDF no se probó; conservar fuente PDF sin sustituirla por la tarifa legacy.'),
4:('Referidos: captura + Agregar efect.','Parcial','DOM: permite efectivizaciones adicionales; no se probó enlace bancario. PDF: comisión sobre primera operación; validar esta diferencia antes de automatizar para los 8 roles.'),
5:('Llamadas: captura y aprobadas','Existe','DOM: captura DNI/nombre, aprobadas S/0.20 bloqueadas. Sin casos pendientes/rechazados para verificar decisión; acceso ATC/jefe es propuesta basada en PDF.'),
6:('Tarjetas erróneas: captura y revisión','Parcial','DOM: DNI, nombre, fecha, notas y revisión; tarifa S/10. No se observó captura de últimos 4 dígitos ni vínculo bancario; no afirmar trazabilidad existente.'),
7:('Calificaciones + parámetro S/2','Parcial','DOM: estrellas, editor y estados; parámetro S/2. No se comprobó condición de comisión 1%/2%, Pago Deuda ni enlace automático a operación pagada.'),
8:('Calificaciones + Sueldos/Administración','Parcial','DOM: S/0.30 del jefe por aprobar calificación y por validar operación. No equivale a atención propia del PDF; mantener conceptos diferenciados hasta validar el flujo.'),
9:('Todos los Registros + Sueldos + Reportes','Parcial','DOM: editor/validación y regla de 7 días; no es solo consulta. Jefatura muestra registros propios a S/0.70, frente a S/0.30 del PDF; no se probó match bancario.'),
10:('Todos los Registros (sin canal TikTok visible)','No observado','DOM: Virtual/Presencial y Web/Drive; sin canal o evidencia TikTok específica. La pantalla y seguimiento por rol son propuestos; no afirmar que backend nunca lo paga.'),
11:('SafetyPay: metas, reparto + Administración','Parcial','DOM: bolsa S/300 al 80%, 5 elegibles ATC+jefe y cuotas S/60. El reparto sí existe; no se verificó elegibilidad completa ni qué estado bancario alimenta la meta.'),
12:('SafetyPay + Sueldos + Administración','Parcial','DOM: S/200 del jefe al 100%, además de cuota compartida. Calidad no acreditada. Regla acordada: meta mensual + sin descuido confirmado; pendiente requiere revisión, sin cuotas de mensajes.'),
13:('Sueldos: desglose y editor + Grupos por DNI','Parcial','DOM: liderazgo S/30 por unidad, editor manual máx. 50; desglose con 2 unidades. No afirmar cálculo inexistente ni automático; propuesta: evaluar subordinados con evidencia diaria.'),
14:('Estadísticas + Reportes (ranking)','Parcial','DOM: rankings/productividad, sin adjudicación mensual ni integración Pancake comprobadas. Propuesta: calcular candidatos, desempatar y confirmar premio con fuente disponible.'),
15:('Sueldos > Ajustes de bonos > Innovación','Parcial','DOM: innovación manual S/50, máx. 8 para ATC y jefatura; Facturación sin bonos manuales. Nueva captura/revisión de propuestas para los 8 roles; bono no ausente del legacy.'),
16:('Sin flujo específico observado','No observado','DOM: no se observó captura de métricas de video viral. PDF: 10,000 vistas, 500 likes y 5 comentarios; propuesta de Campañas de Marketing con evidencia revisada.'),
17:('Alertas (antigüedad, sin atribución a campaña)','No observado','DOM: alertas de vencimiento, no recuperación por campaña acreditada. PDF: S/5 por inactivo +60 días; propuesta: atribución y operación efectivizada verificables.'),
18:('Sin captura específica observada','No observado','DOM: no se observó flujo de Operación Extra. PDF: S/0.20 a Facturación; propuesta con operación real, autorización y control de doble pago.'),
19:('Administración + Sueldos (bono de cuadre)','Parcial','DOM: parámetro por cargo y ajuste manual de cuadre (Subjefe S/75, máx. 1). No acredita conciliación ni cálculo diario automático; definir condición exacta.'),
20:('Reportes de penalidad > Nuevo reporte','Existe','DOM: Uniforme está entre seis tipos; captura y revisión según sede declaradas, sin casos decididos. Pérdida de bono/importe por rol y detección de cámaras no probadas.'),
21:('Sueldos: retiro de bono por Indisciplina','Parcial','DOM: bono puntualidad retirado por Indisciplina; no figura tipo recurrente en catálogo. No acredita sanción S/15 o S/40 ni recurrencia automática; requiere incidencia confirmada.'),
22:('Reportes de penalidad > Error de datos','Existe','DOM: tipo visible y parámetro ATC S/2. No demuestra detección automática; propuesta: incidencia revisada antes del descuento, con responsable y evidencia.'),
23:('Reportes de penalidad > Abandono chat','Parcial','DOM: tipo ATC visible; no prueba detección de chats ni responsabilidad solidaria del jefe. Propuesta: confirmar hecho/responsable antes de descontar.'),
24:('Reportes de penalidad > Mal flujo CMR/Safety','Existe','DOM: tipo visible del catálogo ATC. No prueba detección del flujo erróneo; propuesta: evidencia y decisión registrada antes de aplicar S/2 del PDF.'),
25:('Reportes de penalidad > Dejar proceso al aire','Existe','DOM: tipo visible del catálogo ATC. No prueba integración de chats ni detección automática; propuesta: revisión del caso antes del descuento.'),
26:('Reportes de penalidad > Error manual/código','Existe','DOM: tipo visible del catálogo ATC. El vínculo con premio al detector no se verificó; propuesta: una incidencia aprobada para ambos movimientos sin duplicación.'),
27:('Reportes de penalidad (sin tipo específico)','No observado','DOM: los seis tipos no incluyen Error Supervisión. Un formulario genérico no acredita este descuento al jefe ni enlace automático jefe-subordinado; requiere revisión.'),
28:('Sin tipo específico observado','No observado','DOM: no se comprobó omisión tardía por S/50. Propuesta: revisión de Administración con fecha, responsable y evidencia; conservar discrepancia PDF/beta.'),
29:('Auditoría de pagos: reglas declaradas','Parcial','DOM: Pagos→jefatura, S/1 al reportante y S/2 al responsable; cero solicitudes. No se verificó tipo Abandono ni decisión real. Propuesta: movimientos tras aprobación.'),
30:('Auditoría de pagos: reglas declaradas','Parcial','DOM: regla genérica S/1 y S/2, sin solicitudes consultables. No se comprobó corrección antes de transferencia ni enlace bono/descuento; ampliar tipos con revisión.'),
31:('Auditoría de pagos (sin caso Facturación)','No observado','DOM: regla genérica de Pagos, no premio S/20 a Facturación por monto/cuenta erróneos. Flujo específico del PDF propuesto, sujeto a evidencia y aprobación.'),
32:('Auditoría / Penalidades (sin caso de jefatura)','No observado','DOM: no acredita premio propio del jefe por detectar y corregir. S/1 genérico no demuestra esta regla; propuesta con evidencia anterior al escalamiento.'),
33:('Alertas / Auditoría (sin caso Marketing)','No observado','DOM: no acredita premio S/0.50 a Marketing ni contrapartida al asesor. Propuesta: reportar, revisar y enlazar movimientos tras decisión.'),
34:('Administración (solo bono de cuadre observado)','No observado','DOM: bono de cuadre no prueba descuento por diferencia Excel/banco. PDF: S/5; propuesta de conciliación y confirmación documentada del descuadre.'),
35:('Cierre mensual (distinto al cierre diario)','No observado','DOM: cierre salarial mensual, no cierre bancario diario. PDF: penalidad por cargo; propuesta requiere obligación diaria, plazo y revisión del incumplimiento.'),
36:('Sin regla específica observada','No observado','DOM: no se observó control de retraso de vouchers. Propuesta: plazo verificable, evidencia y confirmación previa; conservar tarifas por cargo del PDF.'),
37:('Sin regla específica observada','No observado','DOM: no acredita pérdida crítica, deuda ni cuotas. PDF: 100% pérdida, mínimo S/40. Propuesta: investigar, decidir y registrar sin generar deuda desde un reporte pendiente.'),
38:('Sin regla específica observada','No observado','DOM: no acredita descuento S/100 a Facturación por error con solución. Propuesta: revisión y decisión de Gerencia, con evidencia; no detección automática supuesta.'),
39:('Sin regla específica observada','No observado','DOM: no acredita descuento S/200 a Facturación por error sin solución. Propuesta: revisión y decisión de Gerencia, con evidencia.'),
40:('Sin regla específica observada','No observado','DOM: no acredita escalones 30/60/90%. PDF: sobre comisiones, no sueldo. Propuesta: errores confirmados, conteo mensual trazable y decisión antes de aplicar.'),
41:('Sin flujo antifraude específico observado','No observado','DOM: no acredita investigación, descargo ni anulación automática. PDF: 100% de comisiones, no sueldo. Propuesta: investigación y decisión autorizada; 48 h es criterio propuesto.')
}
for r,(reference,status,note) in rows.items():
    for col,value in [('G',reference),('H',status),('J',note)]:put('Mapa legacy',f'{col}{r}',value)

put('Cuadro','K1','Cobertura DOM 31/10')
put('Cuadro','M1','Flujo propuesto')
put('Resumen por rol','G1','Opciones de captura (propuestas)')
put('Resumen por rol','A11','Conteos según el flujo propuesto, no permisos probados ni automatismos certificados. DOM: 31/10/2026, sesión Admin General; revisar evidencia y límites en Menú final y Mapa legacy.')
put('Notas','A11','Menú final conserva 26 opciones: 20 observadas por DOM el 31/10/2026, Tarjetas comerciales con antecedente del 07/10 y 5 pantallas nuevas propuestas. Las 21 referencias legacy no equivalen a 21 verificadas el 31/10.')
put('Notas','A12','Flujo propuesto, no funcionamiento certificado: Se registra = captura/revisión humana; Automático = cálculo objetivo previsto; Automático (confirmar) = necesita fuente o decisión. Incidencias no comprobables automáticamente requieren evidencia y decisión válida; un reporte pendiente no genera por sí solo descuento.')
put('Notas','A13','Fuente DOM: https://registros-atk.vercel.app/, 31/10/2026, sesión Admin General; tmp/spreadsheets/roles-esquema-20261031/legacy-deep-audit.json y legacy-dom-facts.json. Existe = componente/regla visible; Parcial = relación incompleta; No observado no significa inexistente. Sin cambios en la web; no se certificaron pagos, backend ni permisos de otros roles.')
put('Notas','A14','Estructura: secciones contrastadas con el menú DOM 31/10. Quién registra y las cinco pantallas nuevas son propuestas por rol; no permisos observados. Sueldos conserva gestión propia. Tarjetas comerciales: refactorizacion_compensaciones/39_auditoria_dom_legacy_actual.md (DOM 07/10/2026); pendiente contraste del 31/10.')
put('Diferencias 12 vs 9','D3','Decisión acordada: meta mensual alcanzada + sin descuido de chats confirmado; revisar reportes pendientes. No aplicar cuotas, respuestas, margen ni filtrado hasta aclararlos.')
put('Diferencias 12 vs 9','D6','DOM 31/10: editor de innovación S/50, máximo 8 para jefatura. No prueba que el tope se combine con meta; definir el parámetro sin alterar el texto del PDF.')
put('Diferencias 12 vs 9','D7','Pendiente definir evaluación y monto. Sujeto a evaluación no equivale a cero; DOM 31/10 no muestra cargo específico Asistente Virtual.')

# The only changed formula results are lookups of the reviewed coverage statuses.
status={w['Mapa legacy'][f'A{r}'].value: rows[r][1] for r in rows}
caches={'Cuadro':{f'K{r}':status[w['Cuadro'][f'B{r}'].value] for r in range(2,137)}}
baseline=load_workbook(source,data_only=True)
preview={s:{c.coordinate:c.value for row in baseline[s] for c in row if w[s][c.coordinate].data_type=='f'} for s in w.sheetnames}
preview['Cuadro'].update(caches['Cuadro'])
plan={'source':source,'output':'outputs/esquema-roles-dom-20261102/Esquema_Roles_Conceptos_DOM_revisado.xlsx','edits':edits,'caches':caches,'preview':preview}
root.joinpath('plan-dom.json').write_text(json.dumps(plan,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps({'text_edits':sum(map(len,edits.values())),'by_sheet':{s:len(v) for s,v in edits.items()},'formula_caches_reviewed':135},ensure_ascii=False))
