const fs = require('node:fs');
const path = require('node:path');
const dir = __dirname;
const roles = {
 A:['Atención al Cliente','#DBEAFE','#2563EB'], S:['Sistema automático','#EDE9FE','#7C3AED'],
 J:['Jefe de Tienda / Sede','#FEF3C7','#B45309'], D:['Administración / Gerencia','#CCFBF1','#0F766E'],
 P:['Área de Pagos','#FFE4E6','#BE123C'], C:['Cliente','#F1F5F9','#475569'],
 F:['Facturación','#FFEDD5','#C2410C'], M:['Marketing','#FAE8FF','#A21CAF'],
};
const pages=[];
const page=(name,route,pdf,actors,nodes,edges,notes)=>pages.push({name,route,pdf,actors,nodes,edges,notes});
// Nodos: id, actor responsable, texto, columna, fila, tipo opcional.
// Flechas discontinuas: fuente, consulta o contexto; las continuas muestran el recorrido.
page('01 · Centro de Trabajo','/compensaciones/resumen?vista=centro','Sin concepto económico propio: acceso a las opciones del PDF de ATC (p. 2).',['A','S','D'],[
 ['a','A','Ingresar a Centro de Trabajo',0,0,'start'],['b','S','Comprobar sesión, rol ATC y permisos asignados',1,0],
 ['c','S','¿Tiene acceso a la opción?',1,1,'decision'],['d','S','Ocultar / denegar la opción no autorizada',0,2,'end'],
 ['e','S','Mostrar cards con los mismos nombres y destinos del menú',2,2],['f','A','Elegir la opción que necesita',2,3],
 ['g','S','Abrir la página y volver a comprobar el permiso',2,4],['h','A','Trabajar en la opción de destino',2,5,'end'],
 ['i','D','Asignar o retirar accesos desde la gestión autorizada de permisos',3,0],
 ],[['a','b'],['b','c'],['c','d','No'],['c','e','Sí'],['e','f'],['f','g'],['g','h'],['i','b','Permisos','dashed']],
 ['Las cards no otorgan permisos adicionales ni registran bonos. Centro y menú conducen al mismo recurso.',
  'Jefatura, Pagos y Facturación interactúan con ATC dentro de las opciones de destino; no realizan su trabajo desde su Centro.']);

page('02 · Dashboard','/compensaciones/resumen','PDF p. 2: bonos, comisiones y penalidades de ATC; incluye Colaborador del Mes.',['A','S','J','D','P','F','M'],[
 ['a','A','Elegir período, vista, concepto y estado',0,0,'start'],['b','S','Consultar exclusivamente los resultados del ATC autenticado',1,0],
 ['c','S','¿Seguimiento o Liquidado?',2,0,'decision'],['d','D','Calcular, revisar con independencia y gestionar Sueldos / Cierre',3,1],
 ['j','J','Gestionar asistencia, uniforme e indisciplina del equipo',0,1],['f','F','Reportar errores de datos detectados',1,2],
 ['p','P','Reportar errores de código, registro o proceso al aire',2,2],['m','M','Canalizar alertas de chat a través de su jefe',0,3],
 ['k','J','Revisar hechos del equipo; escalar si está implicado',1,4],['q','A','Consultar su caso y aportar descargo permitido',2,4],
 ['r','D','Resolver casos escalados / conflictos y adjudicación mensual autorizada',3,4],
 ['s','S','Evaluar fuentes y consecuencias confirmadas; no duplicar un mismo hecho',2,5],
 ['t','S','Separar provisional, pendiente y liquidado; importes según reglas vigentes',1,6],
 ['u','A','Ver detalle del concepto y su origen',0,6,'end'],
 ],[['a','b'],['b','c'],['c','t','Seguimiento','dashed'],['c','d','Liquidado','dashed'],['j','k'],['f','k','Reporte'],['p','r','Reporte'],['m','k','Alerta'],['k','r','Si hay conflicto','dashed'],['q','r','Descargo','dashed'],['k','s','Decisión válida','dashed'],['r','s'],['s','t'],['d','t','Snapshot aprobado','dashed'],['t','u']],
 ['Uniforme / indisciplina: primer hecho pierde el bono; solo hechos posteriores elegibles generan descuento. Un reporte pendiente no es sanción confirmada.',
  'Pancake auténtico aún no disponible: no presentar su ranking como importación ni adjudicación automática terminada. Liquidado no significa pagado.']);

page('03 · Asistencia','/compensaciones/asistencia','PDF p. 2: Bono Puntualidad y Disciplina; Tardanza.',['A','S','J','D'],[
 ['a','J','Jefatura / Administración carga o gestiona las marcaciones autorizadas',0,0,'start'],['b','S','Identificar jornadas del ATC y aplicar horario / tolerancia vigentes',1,0],
 ['c','A','Consultar entradas, salidas, tardanzas y estado del día',2,0],['d','A','¿Hay una marcación incorrecta?',2,1,'decision'],
 ['e','A','Continuar consultando; no crear solicitud',3,2,'end'],['f','A','Proponer corrección y escribir motivo',1,2],
 ['g','S','Guardar solicitud pendiente sin modificar la jornada',1,3],['h','J','Revisar solicitud del equipo sin autoaprobación',2,3],
 ['i','J','¿Está implicado o requiere escalamiento?',2,4,'decision'],['j','D','Revisar de forma independiente el caso escalado',3,5],
 ['k','S','Aplicar corrección solo si se aprueba; conservar decisión e historial',1,6],['l','A','Consultar resultado y efecto en Dashboard',0,6,'end'],
 ],[['a','b'],['b','c'],['c','d'],['d','e','No'],['d','f','Sí'],['f','g'],['g','h'],['h','i'],['i','j','Sí'],['i','k','No: decide','dashed'],['j','k','Aprueba / rechaza'],['k','l']],
 ['ATC no importa marcaciones ni aprueba sus propias correcciones. Jefatura se limita a su equipo autorizado; Administración atiende conflictos.',
  'Puntualidad, tardanza y el efecto de uniforme/indisciplina son conceptos distintos; el sistema evalúa las condiciones mensuales antes de calcular.']);

const registration=(live)=>{
 page(live?'05 · TikTok Live':'04 · Registro de Clientes',live?'/compensaciones/otros-bonos/tiktok_live':'/compensaciones/atenciones',live?'PDF p. 2: TIKTOK LIVE; registro, soporte y operación dentro de siete días.':'PDF p. 2: Registro Nuevo y Efectivización; cliente nuevo y operación dentro de siete días.',['A','S','P','D'],[
 ['a','A',live?'Ingresar documento del cliente captado en LIVE':'Ingresar tipo y número de documento',0,0,'start'],['b','S','Validar automáticamente contra el maestro de clientes',1,0],
 ['c','S','¿Cliente apto para alta nueva?',1,1,'decision'],['d','A','Ver aviso de existente / no apto; no guardar otra alta',0,2,'end'],
 ['e','A',live?'Completar datos y adjuntar captura obligatoria de LIVE':'Completar Nombre, Whatsapp y Comunidad; Guardar',2,2],
 ['f','S','Registrar cliente y atribución ATC; iniciar plazo de 168 horas',2,3],['g','P','Procesar y pagar una operación del mismo cliente',3,3],
 ['h','S','Buscar automáticamente la primera operación final válida en el plazo',2,4],['i','S','¿Hay pago válido dentro del plazo?',2,5,'decision'],
 ['j','S','Habilitar una sola comisión del cliente elegible',1,6],['k','S','Seguir esperando si hay plazo; bloquear al vencer sin pago válido',3,6],
 ['l','A','Consultar operación, estado, vencimiento y comisión',1,7,'end'],['m','D','Atender incidencias / correcciones autorizadas, sin habilitación manual alternativa',0,4],
 ],[['a','b'],['b','c'],['c','d','No'],['c','e','Sí'],['e','f'],['f','h'],['g','h','Fuente pagada'],['h','i'],['i','j','Sí'],['i','k','No'],['j','l'],['k','l','Consultar','dashed'],['m','h','Fuente corregida','dashed']],
 ['Efectivización, POS, Link Pago y Pago Deuda se contrastan según elegibilidad. Pago Deuda cumple al finalizar y cobrar la comisión, no por un paso intermedio.',
  live?'Guardar en LIVE exige captura. No duplicar la misma captación en Registro de Clientes. Una reversa obliga a reevaluar la fuente.':'La edición se permite solo dentro del plazo, sin operación enlazada ni bono habilitado. Una segunda operación no duplica la comisión; reversas se reevalúan.',
  'No hay aprobación manual de Jefatura para sustituir este motor. Comisión habilitada no equivale a desembolso de Sueldos.']);
}; registration(false); registration(true);

page('06 · Calificaciones','/compensaciones/calificaciones','PDF p. 2: Atención Presencial Calificada; fuente de estrellas para Colaborador del Mes.',['A','C','S','P','J','D'],[
 ['a','A','Compartir enlace o QR desde Calificaciones',0,0,'start'],['b','C','Responder estrellas y comentario',1,0],
 ['c','S','Registrar la respuesta como pendiente y atribuirla al asesor',2,0],['d','P','Completar pago elegible del mismo DNI',3,1],
 ['e','A','En Operaciones: Agregar, seleccionar y Guardar vínculos',1,2],['f','S','Ofrecer Efectivización pagada o Pago Deuda final (paso 4)',2,2],
 ['g','S','Comprobar identidad, estrellas y condiciones de comisión',2,3],['h','J','Revisar la atención y sus fuentes; no aprobar beneficio propio',1,4],
 ['i','J','¿Puede resolver sin conflicto?',1,5,'decision'],['j','D','Resolver revisión independiente cuando corresponda',3,5],
 ['k','S','Guardar decisión: aprobado / rechazado, con motivo y trazabilidad',2,6],['l','A','Ver operaciones con Visualizar y resultado económico propio',1,7,'end'],
 ],[['a','b'],['b','c'],['c','f'],['d','f','Fuente pagada'],['f','e','Opciones elegibles'],['e','g'],['g','h'],['h','i'],['i','j','No / escalado'],['i','k','Sí: decide'],['j','k'],['k','l']],
 ['Elegibilidad: cuatro o cinco estrellas y comisión general del 1% / 2% o Pago Deuda, según configuración; no preferenciales / comunidades.',
  'Vincular operaciones no aprueba la respuesta. Cliente califica; ATC vincula; el revisor autorizado decide. No hay campo obligatorio de conversación de Pancake.',
  'El premio mensual por estrellas requiere adjudicación independiente; no confundirlo con cada atención calificada ni con el pago del sueldo.']);

page('07 · SafetyPay','/compensaciones/otros-bonos/meta_sede_safetypay','PDF p. 2: Meta de Área. ATC consulta la meta de su sede y registra códigos.',['A','S','P','J','D'],[
 ['a','A','Consultar mes y avance de su propia sede',0,0,'start'],['b','A','Completar código, documento, cliente, tarjeta, banco, monto, comunidad y fecha',0,1],
 ['c','S','Guardar en el flujo operativo Interbank → SafetyPay',1,1],['d','S','¿Operación pendiente y autorizada?',1,2,'decision'],
 ['e','A','Editar todos los campos o eliminar mientras se permita',0,3],['f','P','Procesar y pagar la operación en el flujo operativo',2,3],
 ['g','S','Agregar operaciones pagadas al avance; detectar duplicados de riesgo',2,4],['h','J','Gestionar / revisar incidencias de la sede con permiso y sin conflicto',3,4],
 ['i','S','Evaluar umbral y bono aplicables al rol; mostrar seguimiento, no pago',2,5],
 ['j','A','Consultar códigos, gráficos, filtros y resultado propio en Dashboard',1,6,'end'],
 ['k','D','Mantener metas / reglas y resolver casos escalados o consolidados',3,6],
 ],[['a','b'],['b','c'],['c','d'],['d','e','Sí'],['e','c','Guardar cambios','dashed'],['d','f','Continuar procesamiento'],['f','g'],['g','i'],['h','i','Hechos confirmados','dashed'],['i','j'],['k','i','Reglas / decisiones','dashed']],
 ['ATC: PDF indica 80% y fondo de S/ 300 repartido en la sede, no S/ 300 por persona. Usar reglas y elegibilidad vigentes; no trasladar la regla de jefatura al ATC.',
  'Jefatura tiene su regla distinta (100% + revisión de descuido de chats). Solicitar revisión / Resultado de Revisión de ese bono son del flujo de Jefatura, no una tarea ATC.',
  'Editar / eliminar solo pendiente; el riesgo no anula por sí solo. Operación pagada, bono elegible y sueldo pagado son estados separados.']);

page('08 · Referidos','/compensaciones/referidos','PDF p. 2: Referido; comisión sobre efectivización elegible.',['A','S','P','J','D'],[
 ['a','A','Identificar al cliente referido ya registrado',0,0,'start'],['b','S','¿Existe el cliente y puede registrar este referido?',1,0,'decision'],
 ['c','A','Si no existe, registrarlo primero en Registro de Clientes',0,1],['d','A','Declarar referido, monto / banco y notas; Guardar',2,1],
 ['e','S','Conservar caso propio pendiente; controlar duplicados y reintentos',2,2],['f','P','Completar una efectivización elegible del cliente',3,2],
 ['g','S','Relacionar fuente, monto válido y sustento de conversación',2,3],['h','J','Revisar origen y operación sin ser beneficiario / autor',1,4],
 ['i','J','¿Hay conflicto o escalamiento?',1,5,'decision'],['j','D','Resolver con revisión independiente',3,5],
 ['k','S','Reconocer comisión por regla vigente o registrar rechazo / motivo',2,6],['l','A','Consultar vínculos, decisión y comisión en su Dashboard',1,7,'end'],
 ],[['a','b'],['b','c','No'],['c','a','Después de registrar','dashed'],['b','d','Sí'],['d','e'],['e','g'],['f','g','Pago elegible'],['g','h'],['h','i'],['i','j','Sí'],['i','k','No: decide'],['j','k'],['k','l']],
 ['Referencia PDF: 0.40%, sujeto a la efectivización con comisión del 1%. El servidor determina base e importe; el monto declarado no basta.',
  'No toda operación del DNI califica. Guardar no aprueba; una reversa invalida / corrige la fuente conforme al estado financiero.',
  'Un enlace de conversación es evidencia manual, no integración real de Pancake. No repetir el mismo concepto para cobrar dos veces.']);

page('09 · Llamadas','/compensaciones/llamadas','PDF p. 2: Llamada / Contacto; llamada entrante contestada vía Pancake.',['A','C','S','J','D'],[
 ['a','C','Realizar una llamada entrante',0,0,'start'],['b','A','Contestar y atender al cliente',1,0],
 ['c','A','Registrar documento, nombre y evidencia HTTPS del contacto',1,1],['d','S','Validar evidencia, titular y duplicados; guardar pendiente',2,1],
 ['e','J','Revisar la llamada y el sustento sin autoaprobación',2,2],['f','J','¿Hay conflicto de interés?',2,3,'decision'],
 ['g','D','Revisar de forma independiente el caso escalado',3,4],['h','S','Guardar aprobación o rechazo y su fundamento',1,5],
 ['i','S','Aplicar tarifa configurada solo al resultado válido',1,6],['j','A','Consultar estado y comisión; revisar detalle de evidencia',0,6,'end'],
 ],[['a','b'],['b','c'],['c','d'],['d','e'],['e','f'],['f','g','Sí'],['f','h','No: decide'],['g','h'],['h','i'],['i','j']],
 ['Referencia PDF: S/ 0.20 por llamada entrante contestada. No exige inventar una efectivización: el hecho remunerado es la llamada válida.',
  'Sin fuente real de Pancake configurada: captura y enlace son sustento revisable; no afirmar importación o validación automática de llamadas.',
  'Pendiente no representa comisión aprobada. ATC registra y consulta; no decide su propio beneficio.']);

page('10 · Tarjetas Erróneas','/compensaciones/tarjetas-erroneas','PDF p. 2: Seguridad Tarjeta; detección de tarjeta de terceros.',['A','S','P','J','D'],[
 ['a','A','Detectar una tarjeta de terceros durante la atención',0,0,'start'],['b','A','Registrar documento, cliente, fecha, notas y evidencia HTTPS',0,1],
 ['c','S','¿Existe operación identificable?',1,1,'decision'],['d','S','Vincular el código exacto y verificar el cliente de la operación',2,2],
 ['e','A','Aportar evidencia del intento bloqueado, aunque no haya operación pagada',0,3],['f','P','Aportar trazabilidad / estado de la operación si existe',3,2],
 ['g','S','Guardar detección pendiente y caso único',1,4],['h','J','Revisar tercero, sustento y detección; sin conflicto de interés',2,4],
 ['i','J','¿Requiere otro revisor?',2,5,'decision'],['j','D','Resolver el caso escalado de forma independiente',3,6],
 ['k','S','Guardar resultado y bono válido según configuración',1,7],['l','A','Consultar decisión / motivo y resultado en Dashboard',0,7,'end'],
 ],[['a','b'],['b','c'],['c','d','Sí'],['c','e','No'],['f','d','Fuente','dashed'],['d','g'],['e','g'],['g','h'],['h','i'],['i','j','Sí'],['i','k','No: decide'],['j','k'],['k','l']],
 ['Referencia PDF: S/ 10 por detección válida de últimos cuatro dígitos de tarjeta de terceros. No confundir con todo registro de tarjeta.',
  'La captura actual usa notas y evidencia para contextualizar los cuatro dígitos; no inventar un input que la pantalla no tiene. Nunca incluir tarjeta completa / CVV.',
  'Un intento bloqueado sustentado puede revisarse sin pago. Notas solas no sustituyen evidencia ni ATC aprueba su propia detección.']);

page('11 · Propuesta de Innovación','/compensaciones/otros-bonos/propuesta_innovacion','PDF p. 2: Bono por Propuesta de Innovación (Toda Área).',['A','S','D'],[
 ['a','A','Completar Usuario propio, Título, Descripción y Fecha',0,0,'start'],['b','A','¿Guardar borrador o enviar?',1,0,'decision'],
 ['c','S','Conservar borrador sin efecto económico',0,2],['d','S','Guardar y enviar propuesta pendiente con clave única',2,2],
 ['e','D','Evaluar y aprobar o rechazar la idea; dejar fundamento',2,3],['f','D','¿Propuesta aprobada?',2,4,'decision'],
 ['g','S','Conservar rechazo y motivo para consulta del proponente',3,5,'end'],['h','D','Comprobar implementación real y registrar su sustento',1,5],
 ['i','S','¿Implementación comprobada y regla válida?',1,6,'decision'],['j','S','Mantener pendiente, sin acreditar el premio',0,7,'end'],
 ['k','S','Habilitar bono según configuración; incorporar al flujo salarial',2,7],['l','A','Consultar estado, decisión e implementación',2,8,'end'],
 ],[['a','b'],['b','c','Borrador'],['c','b','Enviar después','dashed'],['b','d','Guardar / enviar'],['d','e'],['e','f'],['f','g','No'],['f','h','Sí'],['h','i'],['i','j','No'],['i','k','Sí'],['k','l']],
 ['Referencia PDF: S/ 50; exige aprobación e implementación de Gerencia. Estar aprobado no basta para ganar el bono.',
  'Sin enlace de evidencia en el formulario ATC; título y descripción obligatorios. El sustento de implementación pertenece a la gestión autorizada.',
  'Jefatura no sustituye la decisión de Administración / Gerencia ni el ATC puede registrar otro beneficiario o aprobar su propio premio.']);

const rootDir=path.resolve(dir,'../../..');
const policy=fs.readFileSync(path.join(rootDir,'src/features/compensaciones/shared/atc-route-policy.ts'),'utf8');
const policyArray=policy.match(/advisorRoutes = \[([\s\S]*?)\]\.map/)[1];
const allowed=[...policyArray.matchAll(/"([^"]+)"/g)].map(m=>'/compensaciones/'+m[1]);
const documented=[...new Set(pages.map(p=>p.route.split('?')[0]))];
if(JSON.stringify(allowed.sort())!==JSON.stringify(documented.sort()))throw Error('Las páginas no coinciden con la política ATC vigente');
const render=require('../render-flujos.cjs');
const filename='Flujos_ATC_Compensaciones_v2.drawio';
const result=render({dir,pages,roles,filename,profile:'Atención al Cliente',pagePrefix:'atc'});
fs.writeFileSync(path.join(dir,'mapa-y-fuentes.json'),JSON.stringify({date:'2026-11-04',scope:'Opciones habilitables de ATC, sujetas a permisos individuales. Centro es una vista adicional de Dashboard.',pages:pages.map(p=>({page:p.name,route:p.route,pdf:p.pdf,roles:p.actors.map(r=>roles[r][0]),nodes:p.nodes.length,edges:p.edges.length})),sources:['src/features/compensaciones/shared/atc-route-policy.ts','src/features/compensaciones/shared/compensaciones-navigation.ts','output/manuales/atc/completo/contenido-manual.json','refactorizacion_compensaciones/avances/atc-orquestacion-3-20261102.md','backend/backend_implementacion/70.compensaciones_meta_sede_chats.sql','backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql','backend/backend_implementacion/80.compensaciones_atc_tiktok_opcion.sql','backend/backend_implementacion/81.compensaciones_atc_innovacion_registro.sql','backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql','backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql','backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql'],limits:['Lectura de código y manuales existentes; no se afirma una nueva inspección DOM con sesión ATC.','PDF ATC página 2: referencia conceptual; importes operativos proceden de configuración vigente.','Sin integración auténtica de Pancake.','Mis Bonos y Descuentos y Puntualidad no crean páginas duplicadas: sus alias conducen al Dashboard.']},null,2));
console.log(JSON.stringify({pages:pages.length,nodes:pages.reduce((n,p)=>n+p.nodes.length,0),edges:pages.reduce((n,p)=>n+p.edges.length,0),actorConnections:result.actorConnections,file:path.join(dir,filename)}));
