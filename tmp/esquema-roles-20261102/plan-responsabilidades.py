"""Prepare reviewed responsibilities; reads XLSX without using its writer."""
from pathlib import Path
from collections import Counter
import json
from openpyxl import load_workbook
from openpyxl.utils import get_column_letter as col
root=Path('tmp/esquema-roles-20261102')
source='outputs/esquema-menu-colaboradores-20261102/Esquema_Roles_Conceptos_menu_marcado.xlsx'
w=load_workbook(source,data_only=False); old=load_workbook(source,data_only=True)
values={}; formulas={}; caches={}
def put(s,a,v):
    if w[s][a].value!=v: values.setdefault(s,{})[a]=v
def formula(s,a,f,v):
    if w[s][a].value!=f:formulas.setdefault(s,{})[a]=f
    caches.setdefault(s,{})[a]=v
def cache(s,a,v):caches.setdefault(s,{})[a]=v
headers=['Quién Registra','Quién Revisa / Aprueba','Fuente / Evidencia','Condición de Aplicación','Alcance / Escalamiento','Base de la Definición','Pendiente de Definir','Dónde se Visualiza']
for i,h in enumerate(headers):
    put('Mapa legacy',f'{col(11+i)}1',h)
    put('Cuadro',f'{col(14+i)}1',h)
admin='Administrador autorizado como Gerencia'
supervisor='Jefe de Tienda del equipo / Administrador'
review='Jefe no implicado; Administrador si afecta al jefe o beneficia al revisor'
scope='Equipo y vigencia asignados; propios casos, conflictos y personal sin jefe escalan a Administración.'
proposal='Inferencia por concepto; revisión independiente propuesta.'
visual='Dashboard del afectado y desglose de Sueldos; detalle en su opción de gestión.'
rules={}
def rule(r,reg,rev,src,condition,base=proposal,pending='Sin pendiente adicional de asignación; validar fuente y permisos al implementar.',reach='Solo casos autorizados; nadie aprueba su propio beneficio o sanción.'):
    rules[r]=[reg,rev,src,condition,reach,base,pending,visual]
rule(2,'Sistema desde marcaciones; jefe/administrador corrigen incidencias',supervisor,'Marcaciones, horario, calendario e incidencias confirmadas.','Evaluar puntualidad y disciplina del periodo. Separar pérdida del bono de descuentos; excepción remota no se convierte en cero.','PDF: condiciones por rol. Acuerdo: asistencia/disciplinarias a cargo de jefe y administrador.','Evaluación y monto del Asistente Virtual; condición por rol y periodo.',scope)
rule(3,'Sistema desde marcaciones; jefe/administrador revisan ajustes',supervisor,'Entrada real, horario, tolerancia y justificación.','Calcular minutos según la regla del rol. Corregir marcación antes de recalcular; Virtual sin descuento por minuto.','PDF: tardanza y excepción remota. Acuerdo: gestión por superiores.','Precisar cómputo al superar tolerancia y excepciones, sin alterar el PDF.',scope)
rule(4,'Colaborador que refiere al cliente',review,'Cliente referido, atribución y operación pagada con tasa elegible.','Reconocer comisión según tasa y base del PDF, con operación trazable y sin duplicidad.','PDF: referido sujeto a 1%. Inferencia: capturador y revisor.','Confirmar primera operación o adicionales y base de 0.40%; el legacy permite Agregar efect.')
rule(5,'ATC o Jefe que atendió la llamada',review,'Identificador de conversación/llamada y evidencia de atención.','Llamada entrante contestada y validada; registrar actividad no acredita por sí solo el pago.','PDF: llamada contestada vía Pancake. Inferencia: revisión.','Fuente Pancake aún no disponible; acordar evidencia provisional, sin inventar integración.')
rule(6,'ATC que detecta tarjeta de terceros',review,'Cliente, últimos 4 dígitos, evidencia y operación si corresponde.','Confirmar detección válida, autor y ausencia de duplicado antes de acreditar S/10.','PDF: detección últimos 4 dígitos. Inferencia: revisión y vínculo.','Criterio de tarjeta de terceros y vínculo obligatorio con operación.')
rule(7,'Cliente califica; colaborador vincula la operación',review,'Respuesta original, estrellas, cliente y operación elegible.','4/5 estrellas y efectivización general 1%/2% o Pago Deuda completo; excluir tasas preferenciales/comunidades.','PDF: estrellas y operaciones elegibles. Inferencia: vinculación/revisión.','Regla para varias respuestas u operaciones; no duplicar la misma atención.')
rule(8,'Colaborador registra atención; cliente la califica',review,'Atención presencial, cliente y calificación.','Validar atención propia registrada y calificada; separar del pago al jefe por aprobar respuestas.','PDF: atención/registro presencial. Inferencia: revisión.','Definir califica, evidencia de presencialidad y compatibilidad con comisión S/2.')
rule(9,'Colaborador registra cliente; sistema sigue la operación',review,'Maestro cliente, creador, fecha y operación/familia pagada.','Cliente nuevo y primera operación válida dentro de 7 días; Pago Deuda solo con comisión cobrada. No contar gestor bancario como captador.','PDF: cliente nuevo y 7 días. Acuerdo: seguimiento automático y pago final.','Atribución por cargo, reversas y solapamiento con TikTok/Referido.')
rule(10,'Colaborador registra cliente y evidencia de TikTok Live',review,'Cliente, captura de evidencia, fecha y operación pagada.','Registro y operación dentro de 7 días; cumplir función y tarifa del rol, sin duplicar el mismo beneficio.','PDF: plazo y función por rol. Acuerdo: evidencia al registrar.','Acumulación con registro nuevo/referido y atribución a varios intervinientes.')
rule(11,'Usuario registra códigos; sistema calcula avance',supervisor,'Operaciones SafetyPay válidas, sede y padrón elegible vigente.','Bolsa compartida cuando se cumpla la meta/umbral aplicable. No confundir código Registrado con operación Pagada.','PDF: bolsa S/300 al 80%. DOM: reparto ATC+jefe. Inferencia: elegibilidad.','Precisar elegibles, vigencia y efecto de incidencias sobre reparto; evitar doble conteo.')
rule(12,'Sistema calcula meta; responsable registra incidencia de chats',admin,'Meta mensual, operaciones válidas e incidencias revisadas.','Bono de jefe al 100% de meta y sin descuido de chats confirmado; pendiente se revisa antes de anular. Sin cuotas/margen/filtrado.','Acuerdo de negocio posterior al PDF: excluir cuotas hasta aclaración.','Definir qué hechos confirman descuido y plazo/responsable de revisión; no aplicar cuotas.')
rule(13,'Sistema evalúa equipo; superiores validan incidencias',admin,'Relación jefe-colaborador vigente y elegibilidad de puntualidad.','S/30 por subordinado elegible según PDF; actualizar provisionalmente y cerrar periodo sin premiar al jefe por aprobar su propio bono.','PDF: por cada subordinado. Acuerdo: cálculo automático y equipo con vigencia.','Confirmar si un incumplidor anula todo o solo su unidad; PDF es por subordinado, no sustituirlo.')
rule(14,'Sistema propone candidatos desde fuentes disponibles',admin,'Atenciones efectivas, estrellas y condición de puntualidad/disciplina.','Evaluar los dos criterios mensuales del PDF; adjudicación trazable, sin simular métricas Pancake.','PDF: dos premios/criterios. Inferencia: adjudicación independiente.','Fuente Pancake no disponible; desempate y compatibilidad entre premios.')
rule(15,'Colaborador proponente',admin,'Título, descripción, implementación y resultado verificado.','Aprobada e implementada por Gerencia; presentación o borrador no bastan para acreditar.','PDF: innovación aprobada/implementada. Acuerdo: sin input de enlace obligatorio.','Tope de jefatura y acumulación con meta; editor legacy máx. 8 no resuelve la regla PDF.')
rule(16,'Diseño y Marketing',admin,'Publicación y métricas auditables del mes.','Verificar 10,000 vistas, 500 likes y 5 comentarios reales antes de adjudicar.','PDF: métricas explícitas. Inferencia: aprobador independiente.','Ventana de medición, fuente de métricas y deduplicación por video.')
rule(17,'Diseño y Marketing',admin,'Historial de cliente +60 días, campaña y nueva operación.','Confirmar inactividad, retorno y atribución a campaña antes de pagar S/5.','PDF: recuperación atribuida a campaña. Inferencia: evidencia/revisión.','Criterio de inactividad y convivencia con Referido/TikTok.')
rule(18,'Facturación que detectó la omisión',admin,'Operación real, comprobante y búsqueda de registros previos.','Operación no registrada por Tienda/Pagos, regularizada y sin doble reconocimiento.','PDF: operación real omitida. Inferencia: revisión.','Criterio de omisión y momento de regularización.')
rule(19,'Sistema propone cuadre; Facturación/Jefe Superior aportan control',admin,'Conciliación de operaciones, banco, caja y periodo.','Acreditar cuadre perfecto confirmado con tarifa del cargo; no se deduce de saldo cero.','PDF: importe por cargo; condición exacta no definida. Inferencia: control/revisión.','Definir periodo, tolerancia, documentos y criterio de cuadre perfecto.')
for r in [20,21]:
    name='uniforme' if r==20 else 'indisciplina'
    rule(r,supervisor,review,'Colaborador, fecha, evidencia y estado previo del bono mensual.',f'Confirmar {name}; evaluar pérdida del bono y descuento por separado. Descuento sujeto a bono mensual ya perdido; una sola incidencia.', 'Acuerdo: jefe/administrador gestionan lo no operativo. PDF: descuento una vez perdido el bono.','Precisar si el primer hecho también descuenta y el orden temporal; uniforme remoto requiere criterio explícito.' if r==20 else 'Precisar recurrencia, estado previo del bono y tratamiento del primer hecho.',scope)
rule(22,'Facturación o Jefe que detecta error de ATC',review,'Formulario, dato erróneo, autor y evidencia de corrección.','Confirmar error y responsable antes del descuento; un mismo hecho no genera dos cargos por dos reportantes.','PDF: detector Facturación o Jefe. Inferencia: decisión y duplicidad.')
rule(23,'Jefe/Pagos; Marketing alerta mediante su jefe',review,'Conversación, tiempo, responsables y contexto.','Abandono confirmado conforme al PDF; distinguir sanción del asesor y eventual responsabilidad solidaria del jefe.','PDF: chat +20 min y responsabilidad del jefe. Inferencia: revisión.','Fuente Pancake, pausas justificadas y responsabilidad solidaria. Sin detección automática no comprobada.')
rule(24,'Jefe o área revisora que detecte el mal flujo',review,'Caso CMR/Safety, protocolo, omisión y autor.','Confirmar incumplimiento concreto; error reportado no es descuento aprobado.','PDF: protocolo omitido. Inferencia: actor y revisión.')
rule(25,'Pagos que detectó proceso al aire',review,'Conversación/proceso, datos obligatorios omitidos y responsable.','Confirmar abandono/omisión; no duplicar con Abandono Chat por el mismo hecho sin regla explícita.','PDF: detectado por Pagos. Inferencia: decisión independiente.','Compatibilidad de tipos de incidencia sobre un mismo hecho.')
rule(26,'Pagos antes de transferir',review,'DNI/nombre/celular/correo/código incorrecto y corrección.','Error atribuible y corregido antes de transferencia; enlazar premio del detector solo si la regla lo permite.','PDF: Pagos detecta antes de transferir. Inferencia: revisión.')
rule(27,'Facturación',admin,'Error del equipo, filtro previo del jefe y detección final.','Confirmar que pasó el filtro del jefe; enlazar al hecho original sin duplicar sanción del mismo sujeto.','PDF: doble filtro detectado por Facturación. Inferencia: Administración aprueba.')
rule(28,admin,admin,'Queja antigua, fecha, conocimiento y falta de solución/reporte.','Gerencia confirma omisión oportuna atribuible al jefe; no sancionar una queja sin revisar.','PDF: Gerencia recibe y detecta omisión. Inferencia: usuario autorizado.','Definir tardía/plazo; revisor distinto si Administración está implicada.')
rule(29,'Pagos que detectó y atendió el caso',review,'Chat abandonado, actuación, autor y responsable.','Premio al detector tras confirmación; enlazar descuento del responsable con el mismo ID de incidencia.','PDF: Pagos ejecuta y reporta. Inferencia: revisión independiente.','Acumulación con co-fiscalización y otros detectores sobre un mismo hecho.')
rule(30,'Pagos que detectó y corrigió',review,'Dato erróneo, corrección y fecha anterior a transferir.','Confirmar corrección oportuna antes de acreditar; no aprobar el premio propio.','PDF: detección/corrección de Pagos. Inferencia: aprobación.')
rule(31,'Facturación que detectó error de monto/cuenta',admin,'Operación, cuenta/monto correctos y error documentado.','Detección antes o después del pago, confirmada; distinguir bono al detector y responsabilidad del ejecutor.','PDF: detector Facturación. Inferencia: aprobador.')
rule(32,'Jefe que detectó y ordenó corregir',admin,'Error del equipo y corrección anterior al escalamiento.','Premio propio del jefe requiere revisión externa; no se autoaprueba.','PDF: jefe detecta antes de escalar. Inferencia: aprobación.')
rule(33,'Marketing alerta al Jefe de Tienda',review,'Alerta en tiempo real, hecho, asesor y jefe receptor.','Verificar alerta y responsabilidad; S/0.50 y eventual contrapartida enlazados, sin duplicación.','PDF: Marketing reporta al jefe. Inferencia: revisión.','Acumulación con otros premios/descuentos por el mismo hecho.')
rule(34,'Facturación o Jefe Superior de Pagos',admin,'Conciliación Excel/banco, diferencia y justificación.','Solo discrepancia no justificada confirmada; evidencia de diferencia no basta para atribuir culpa.','PDF: descuadre no justificado S/5. Inferencia: registrador y revisión.')
rule(35,'Jefe Superior de Pagos / Facturación',admin,'Obligación diaria, plazo, cierre y documentación faltante.','Confirmar incumplimiento atribuible; cierre bancario diario no es cierre mensual salarial.','PDF: penalidad por cargo. Inferencia: control y decisión.','Definir checklist, corte y evidencia. Revisar al jefe desde Administración.')
rule(36,'Jefe Superior de Pagos / Facturación',admin,'Voucher, operación, plazo y fecha de entrega.','Confirmar retraso imputable antes de descontar tarifa del rol.','PDF: tarifa por cargo. Inferencia: plazo, registrador y revisión.','Definir plazo y causas justificadas.')
rule(37,'Facturación',admin,'Pago erróneo, responsable, pérdida real y resolución.','Confirmar error crítico y base de pérdida; mínimo y porcentaje según PDF. No generar deuda desde reporte pendiente.','PDF: Facturación detecta; mínimo S/40. Inferencia: decisión.','Base exacta de pérdida, recuperación y tratamiento de deuda/cuotas.')
for r in [38,39]:rule(r,admin,admin,'Hallazgo final de Gerencia y clasificación con/sin solución.','Gerencia confirma error no detectado por Facturación y su clasificación; independiente si hay conflicto.','PDF: Gerencia detecta. Inferencia: Administrador autorizado.','Criterios de con/sin solución y autoridad suplente en conflicto.')
rule(40,'Administrador o auditor autorizado',admin,'Errores confirmados del mes y base de comisiones.','Aplicar escalón 30/60/90% sobre comisiones, no sueldo. No contar varias veces el mismo error.','PDF: escalones. Inferencia: registrador, conteo y aprobación.','Precisar unidad de error, escalón 3+ y base del mes; no decidir por número de reportes.')
rule(41,'Auditoría / Gerencia',admin,'Encuestas/registros cuestionados, evidencia y descargo.','Investigar y decidir antes de anular comisiones del mes; no sueldo. No anular por simple alerta.','PDF: Auditoría o Gerencia detecta fraude. Inferencia: procedimiento.','Plazo de descargo y autoridad suplente; 48 h anterior era propuesta, no regla PDF.')
assert set(rules)==set(range(2,42))

# One authoritative mapping per concept. Gestión differs from personal summary.
for r in range(2,42):
    for i,value in enumerate(rules[r]):put('Mapa legacy',f'{col(11+i)}{r}',value)
    if r>=20 and r not in range(29,34):
        put('Mapa legacy',f'E{r}','CONTROL');put('Mapa legacy',f'F{r}','Reportes de penalidad')
    if r==19:put('Mapa legacy','E19','CONTROL');put('Mapa legacy','F19','Auditoría de pagos')
    flow='Incidencia confirmada' if r>=20 and r not in range(29,34) else 'Registro y validación'
    if r==3:flow='Marcaciones y reglas'
    if r in [2,11,12,13,14,19]:flow='Automático con revisión'
    put('Mapa legacy',f'I{r}',flow)
    # Keep DOM findings, append only where the new agreement supersedes a prior reading.
    if r in [20,21]:put('Mapa legacy',f'J{r}',f'DOM: evidencia parcial; no prueba detección automática. Acuerdo: jefe/administrador registran; aprobar antes de aplicar. Descuento condicionado al bono ya perdido; ver responsabilidades.')
put('Mapa legacy','F1','Opción de Gestión')
put('Mapa legacy','I1','Modo de Aplicación Propuesto')
put('Cuadro','J1','Opción de Gestión');put('Cuadro','M1','Modo de Aplicación Propuesto')

byconcept={old['Mapa legacy'][f'A{r}'].value:r for r in range(2,42)}
role_rows={old['Roles'][f'A{r}'].value:r for r in range(2,10)}
roles=list(role_rows)
for r in range(2,137):
    concept=old['Cuadro'][f'B{r}'].value;role=old['Cuadro'][f'A{r}'].value;mr=byconcept[concept]
    for i,value in enumerate(rules[mr]):
        addr=f'{col(14+i)}{r}';src=col(11+i)
        f=f'=INDEX(\'Mapa legacy\'!${src}$2:${src}$41,MATCH($B{r},\'Mapa legacy\'!$A$2:$A$41,0))'
        formula('Cuadro',addr,f,value)
    # Explicit role exceptions remain visible when the user filters a concept.
    if mr in [2,3,20,21] and role.startswith('Jefe de Tienda'):
        for c,v in [('N','Sistema; Administrador registra/corrige' if mr in [2,3] else 'Administrador'),('O','Administrador; el jefe afectado no decide su propio caso'),('R','Incidencia/corrección del propio Jefe de Tienda; escalamiento directo a Administración.')]:
            formulas['Cuadro'].pop(f'{c}{r}',None);caches['Cuadro'].pop(f'{c}{r}',None);put('Cuadro',f'{c}{r}',v)
    if mr==20 and role=='Asistente Virtual de Pagos':
        formulas['Cuadro'].pop(f'T{r}',None);caches['Cuadro'].pop(f'T{r}',None)
        put('Cuadro',f'T{r}','Confirmar aplicabilidad de uniforme a home office y tratamiento del primer hecho; conservar importe PDF, no aplicarlo automáticamente.')
    for target,mc in [('I','E'),('J','F'),('M','I')]:cache('Cuadro',f'{target}{r}',values.get('Mapa legacy',{}).get(f'{mc}{mr}',old['Mapa legacy'][f'{mc}{mr}'].value))
    if mr==3 and role=='Asistente Virtual de Pagos':
        put('Cuadro',f'M{r}','No aplica')
        caches['Cuadro'].pop(f'M{r}',None)
        for c,v in [('N','No aplica descuento por tardanza por minuto'),('O','Administrador valida la modalidad remota y excepciones'),('Q','No aplicar penalidad fraccionada por minuto al Asistente Virtual, según PDF.')]:
            formulas['Cuadro'].pop(f'{c}{r}',None);caches['Cuadro'].pop(f'{c}{r}',None);put('Cuadro',f'{c}{r}',v)

# Menu decisions are explicit; red rows retain their history.
for c,v in [('I','Decisión de Menú'),('J','Integración / Destino'),('K','Responsabilidad Propuesta')]:put('Menú final',f'{c}1',v)
red={3:'Dashboard',13:'Registro nuevo y efectivización / Reportes',22:'Fuera de esta etapa; conservar datos históricos',23:'Dashboard y avisos de cada módulo',25:'Colaboradores',26:'Historial contextual y trazabilidad interna'}
for r in range(2,28):
    put('Menú final',f'I{r}','Sin opción independiente' if r in red else 'Mantener opción')
    put('Menú final',f'J{r}',red.get(r,'Opción propia; consulta personal en Dashboard/Sueldos cuando corresponda'))
    put('Menú final',f'K{r}','Según concepto y equipo; revisión independiente para beneficio propio o conflicto.')
put('Menú final','F2','Resumen personal por rol de bonos, comisiones y descuentos. Enlaza gestión/evidencia; no sustituye registro, revisión ni Sueldos.')
put('Menú final','F4','Marcaciones y cálculo; jefe/administrador corrigen y revisan excepciones del equipo. Casos del jefe escalan a Administración.')
put('Menú final','E4','Sistema; Jefe de Tienda del equipo / Administrador')
put('Menú final','E19','Detector según concepto; jefe/administrador en disciplina y asistencia')
put('Menú final','F19','Gestionar incidencias, evidencia, revisión y consecuencias. Un hecho puede afectar asesor/jefe/detector, sin duplicar cargos del mismo concepto.')
put('Menú final','H19','Acuerdo: uniforme/indisciplina por jefe del equipo o administrador; propios casos/conflictos escalan. Descuento separado de pérdida del bono. DOM 31/10 solo acredita seis tipos visibles.')
put('Menú final','F20','Auditoría operativa cruzada: hallazgo, operación, revisor y consecuencias enlazadas tras decisión. Control de cuadre por confirmar.')
put('Menú final','F6','Gestionar usuario/cargo, sede, jefe responsable y vigencia; distinguir jerarquía de auditoría funcional. Integrar Grupos por DNI sin duplicar roles.')
put('Menú final','K19','Detector operativo según concepto. Jefe/Administrador: disciplina. Administrador: jefe implicado o conflicto.')
put('Menú final','K20','Pagos/Facturación/Jefe/Marketing detectan según concepto; no aprueban sus premios ni sanciones propias.')
put('Menú final','K6','Administración mantiene equipos y vigencias; supervisión del jefe limitada a equipo asignado.')
menu_count=Counter(values.get('Mapa legacy',{}).get(f'F{r}',old['Mapa legacy'][f'F{r}'].value) for r in range(2,42))
for r in range(2,28):cache('Menú final',f'G{r}',menu_count[old['Menú final'][f'B{r}'].value])

# Organisational responsibilities: preserve all eight PDF role rows and salaries.
for c,h in [('F','Registra / Supervisa (Propuesto)'),('G','Revisa / Escala (Propuesto)'),('H','Alcance y Límites')]:put('Roles',f'{c}1',h)
role_responsibilities={
2:('Actividad propia; puede comunicar errores.','Jefe asignado o Administración.','No se asigna bonos ni descuenta a otros.'),
3:('Equipo asignado; asistencia, uniforme, disciplina y detección comercial.','Administra casos del equipo sin conflicto; escala propios casos/beneficios.','Sede no basta: jefe e integrantes con vigencia.'),
4:('Auditoría final; errores de datos/pagos y operaciones omitidas.','Administración decide sus premios e incidencias graves.','Control funcional de Tienda/Pagos no equivale a jefatura general.'),
5:('Coordina carteras/equipo de Pagos; documenta controles diarios.','Administración revisa su caso; incidencias comerciales al jefe competente.','Asignación de cartera y supervisión laboral se modelan por separado.'),
6:('Ejecuta operaciones y reporta errores/abandono antes de transferir.','Jefe competente; Administración si hay conflicto.','No sanciona ni aprueba el premio propio.'),
7:('Opera multibanco; reporta errores y mantiene evidencia.','Jefe competente; Administración si hay conflicto.','Cartera dinámica bajo coordinación del Jefe Superior.'),
8:('Operaciones asignadas y reportes con evidencia; modalidad remota.','Jefe competente / Administración.','Sin tardanza por minuto; uniforme y bono general requieren definición.'),
9:('Campañas, métricas, recuperación; alerta al Jefe de Tienda.','Jefe no implicado; Administración confirma premio propio.','Co-fiscalización no le otorga jefatura ni permiso para descontar.')}
for r,data in role_responsibilities.items():
    for c,v in zip('FGH',data):put('Roles',f'{c}{r}',v)
for a,v in {'A10':'Administrador / Gerencia (gestión)','C10':'Decisión final, equipos, excepciones y configuración autorizada.','D10':'Actor de gestión añadido por acuerdo; sin sueldo ni conceptos PDF asignados.','F10':'Gestiona equipos; registra/revisa personal sin jefe y casos escalados.','G10':'Autoridad suplente distinta si está implicado o es beneficiario.','H10':'Administrador representa Gerencia solo con autorización expresa.'}.items():put('Roles',a,v)
formula('Roles','E10','=COUNTIF(Cuadro!$A$2:$A$136,A10)',0)

summary_headers={'B1':'Gana: registro y validación','C1':'Gana: cálculo y revisión','D1':'Descuenta: marcaciones','E1':'Descuenta: incidencia confirmada','G1':'Capturas Propias del Beneficiario','H1':'Supervisión / Registro de Otros','I1':'Revisión / Escalamiento','J1':'No Aplica (Conceptos)'}
for a,v in summary_headers.items():put('Resumen por rol',a,v)
for r in range(2,10):
    role=old['Resumen por rol'][f'A{r}'].value
    unique={old['Cuadro'][f'B{i}'].value for i in range(2,137) if old['Cuadro'][f'A{i}'].value==role}
    count=[0,0,0,0];capture_options=set();not_applicable=0
    for concept in unique:
        mr=byconcept[concept];flow=values['Mapa legacy'].get(f'I{mr}',old['Mapa legacy'][f'I{mr}'].value)
        nature=old['Mapa legacy'][f'D{mr}'].value
        if role=='Asistente Virtual de Pagos' and mr==3:
            not_applicable+=1;continue
        idx=(0 if flow=='Registro y validación' else 1) if nature=='Gana' else (2 if flow=='Marcaciones y reglas' else 3)
        count[idx]+=1
        if idx==0:capture_options.add(values['Mapa legacy'].get(f'F{mr}',old['Mapa legacy'][f'F{mr}'].value))
    if role.startswith('Atención') or role.startswith('Jefe de Tienda'):capture_options.add('Safetypay')
    for c,idx in zip('BCDE',range(4)):
        original=w['Resumen por rol'][f'{c}{r}'].value
        if c=='B':updated=original.replace('"Se registra"','"Registro y validación"')
        elif c=='C':updated=original.replace('<>"Se registra"','="Automático con revisión"')
        elif c=='D':updated=original.replace('"Automático"','"Marcaciones y reglas"')
        else:updated=original.replace('"Automático (confirmar)"','"Incidencia confirmada"')
        formula('Resumen por rol',f'{c}{r}',updated,count[idx])
    if not_applicable:
        formula('Resumen por rol',f'D{r}',formulas['Resumen por rol'][f'D{r}'],0)
    nf=f'=SUMPRODUCT((Cuadro!$A$2:$A$136=$A{r})*(Cuadro!$M$2:$M$136="No aplica")/COUNTIFS(Cuadro!$A$2:$A$136,Cuadro!$A$2:$A$136,Cuadro!$B$2:$B$136,Cuadro!$B$2:$B$136))'
    formula('Resumen por rol',f'J{r}',nf,not_applicable)
    formula('Resumen por rol',f'F{r}',f'=SUM(B{r}:E{r},J{r})',sum(count)+not_applicable)
    assert sum(count)+not_applicable==len(unique)
    put('Resumen por rol',f'G{r}',', '.join(sorted(capture_options)))
    rr=role_rows[role]
    for c,rc in [('H','F'),('I','G')]:
        f=f'=INDEX(Roles!${rc}$2:${rc}$9,MATCH($A{r},Roles!$A$2:$A$9,0))'
        formula('Resumen por rol',f'{c}{r}',f,role_responsibilities[rr][0 if rc=='F' else 1])
put('Resumen por rol','A11','Conteos distintos, no importes/permisos instalados. Total incluye conceptos No aplica, separados en J: el Virtual no tiene tardanza por minuto. Capturas propias no incluyen toda revisión de terceros. 8 roles beneficiarios y Administración como gestor. Reporte pendiente no descuenta.')

# Per-concept notes keep PDF transcription separate from agreed implementation.
for r in range(2,42):
    name=old['Conceptos únicos'][f'A{r}'].value;mr=byconcept[name]
    if mr in [20,21]:put('Conceptos únicos',f'P{r}','Acuerdo: jefe/administrador registran según equipo y vigencia. Propios casos/conflictos a Administración. Evaluar pérdida de bono y descuento por separado; ver Cuadro N:U.')
    if mr==13:put('Conceptos únicos',f'P{r}','PDF: S/30 por subordinado elegible. Cálculo automático propuesto; aclarar si un incumplimiento afecta unidad o bono total. Equipo vigente en Colaboradores.')
    if mr==19:put('Conceptos únicos',f'P{r}','Importe por cargo conservado. Condición, periodo y evidencia de cuadre perfecto pendientes; no inferirlo de caja cero.')
notes={
11:'Menú: 26 filas de referencia, 20 opciones mantenidas y 6 sin opción independiente (rojo). Se conserva la evidencia DOM 31/10 de 20 opciones, antecedente 07/10 de Tarjetas comerciales y 5 propuestas; no equivale a implementación.',
12:'Modo propuesto: Registro y validación = origen capturado y validado; Automático con revisión = cálculo desde fuentes, con excepciones/decisión; Marcaciones y reglas = tardanza; Incidencia confirmada = requiere evidencia y decisión antes del descuento.',
14:'Responsabilidades: Cuadro N:U cruza la definición de Mapa legacy K:R por concepto; excepciones por rol se detallan en Cuadro. Roles conserva 8 cargos PDF y añade Administración como actor de gestión, sin sueldo inferido.',
15:'Acuerdo 02/11/2026: asistencia, uniforme e indisciplina a cargo de Jefe de Tienda del equipo y Administrador. Equipo/jefe con vigencia; casos del jefe, personal sin jefe y conflictos a Administración.',
16:'Registrar no equivale a aprobar ni descontar. Una incidencia enlaza hecho, evidencia, afectados, detector y decisiones; evitar duplicar cargos o premios por el mismo concepto/hecho. Beneficiario o implicado no autoaprueba.',
17:'Uniforme/indisciplina: el PDF condiciona el descuento a haber perdido el bono mensual. Separar pérdida del bono y descuento, sin multiplicar la pérdida; decidir orden temporal, primer hecho y excepciones remotas antes de automatizar.',
18:'Jerarquía laboral y auditoría son distintas: Facturación/Pagos pueden detectar errores fuera de su equipo sin convertirse en jefatura general. Marketing alerta al jefe; Administración representa Gerencia solo si está autorizado.',
19:'Fuentes: PDF transcrito en Cuadro A:F sin cambios; DOM 31/10 conserva solo cobertura observada; acuerdos de chat 02/11/2026 y documento docs/contexto-base-web-sin-compensaciones.md sustentan propuestas, no permisos ni backend certificados.',
20:'Pendientes no resueltos por inferencia: fuente Pancake; adjudicación y desempate; compatibilidad de premios; regla total/por subordinado de liderazgo; cuadre, cierres/vouchers; primer descuento y modalidad remota. Revisar Cuadro T y Mapa legacy Q.'}
for r,v in notes.items():put('Notas',f'A{r}',v)
put('Diferencias 12 vs 9','D4','Gerencia registra/revisa la omisión del jefe con evidencia; definir plazo. No aplicar automáticamente desde una queja sin confirmar.')
put('Diferencias 12 vs 9','D7','Evaluación del Asistente Virtual por Administración pendiente; no equiparar Sujeto a evaluación con cero ni aplicar uniforme remoto por inferencia.')

# Updated results of existing lookup formulas; untouched formulas retain native caches.
preview={s:{c.coordinate:c.value for row in old[s] for c in row if w[s][c.coordinate].data_type=='f'} for s in w.sheetnames}
for s,cells in caches.items():preview[s].update(cells)
plan={'source':source,'output':'outputs/esquema-responsabilidades-20261102/Esquema_Roles_Conceptos_responsabilidades.xlsx','values':values,'formulas':formulas,'caches':caches,'preview':preview,
      'extensions':{'Cuadro':{'old':13,'last':21,'lastrow':136,'template':'M'},'Mapa legacy':{'old':10,'last':18,'lastrow':41,'template':'J'},'Menú final':{'old':8,'last':11,'lastrow':27,'template':'H'},'Resumen por rol':{'old':7,'last':10,'lastrow':9,'template':'G'},'Roles':{'old':5,'last':8,'lastrow':10,'template':'D'}},
      'filters':{'Cuadro':'A1:U136','Mapa legacy':'A1:R41','Menú final':'A1:K27','Roles':'A1:H10'},
      'widths':{'Cuadro':{'N':34,'O':38,'P':40,'Q':56,'R':42,'S':42,'T':48,'U':42},'Mapa legacy':{'K':34,'L':38,'M':40,'N':56,'O':42,'P':42,'Q':48,'R':42},'Menú final':{'I':26,'J':48,'K':52},'Resumen por rol':{'H':48,'I':48,'J':18},'Roles':{'F':48,'G':48,'H':48}}}
root.joinpath('plan-responsabilidades.json').write_text(json.dumps(plan,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps({'textos':sum(map(len,values.values())),'formulas_nuevas_o_actualizadas':sum(map(len,formulas.values())),'conceptos':len(rules),'opciones_gestion':dict(menu_count),'source':source},ensure_ascii=False))
