import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
import { FileBlob, SpreadsheetFile } from '@oai/artifact-tool';

const dir='D:/empresa/altoqueperuwk_prod/tmp/spreadsheets/roles-esquema-20261031';
const target='D:/empresa/altoqueperuwk_prod/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx';
const backup=path.join(dir,'matriz-antes-de-dashboard.xlsx');
try{await fs.access(backup);}catch{await fs.copyFile(target,backup);}
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load(backup));
const s=wb.worksheets.getItem('Matriz por Rol');
const original=s.getRange('A9:K52').values;
const evidence=s.getRange('N9:O52').values;
const decisions=new Map();
const set=(index,destination,decision,capture,dashboard,reason)=>decisions.set(index,[destination,decision,capture,dashboard,reason]);
const DASH='Mi Dashboard',KEEP='Conservar Opción',REUSE='Reutilizar Módulo',GROUP='Unificar Capturas';
set(0,DASH,DASH,'Sin captura del usuario.','Sueldo base como dato de cabecera, separado de bonos y descuentos.','El sueldo no requiere una opción propia ni debe sumarse como bono.');
set(1,DASH,DASH,'Marcaciones y correcciones permanecen en Asistencia.','Bono mensual, avance, condición incumplida e importe. Detalle por jornada.','El cálculo se consulta en el dashboard; conservar Asistencia para sus acciones reales.');
set(2,DASH,DASH,'La evaluación se registra por el responsable autorizado.','Estado de evaluación, motivo y bono confirmado del perfil virtual.','El beneficiario consulta el resultado sin administrar su propia evaluación.');
set(3,DASH,DASH,'Sin captura del beneficiario.','Posición o resultado del criterio de atenciones y bono confirmado.','Compartir datos del mismo reconocimiento; evitar un menú personal para cada ranking.');
set(4,DASH,DASH,'Las respuestas se obtienen desde Calificaciones.','Resultado del criterio de estrellas y atención presencial.','Presentar cada criterio con su propio resultado y referencia, sin menús separados.');
set(5,'Propuestas de Innovación',KEEP,'Usuario, título, descripción y fecha de la propuesta.','Propuesta, estado de revisión e importe del bono cuando se confirme.','Conservar captura; su resultado económico también aparece en Mi Dashboard.');
set(6,'Propuestas de Innovación',REUSE,'Mismo formulario de propuestas, con reglas de jefatura.','Estado e importe del aporte operativo de jefatura.','Una sola opción de innovación para ambos nombres; no asumir doble pago.');
set(7,'Tarjetas Erróneas',KEEP,'Cliente, tarjeta y sustento de detección.','Reporte, estado de revisión y bono confirmado.','Existe un reporte que el usuario debe registrar; no eliminar esa captura.');
set(8,DASH,DASH,'Registrar código desde Operaciones > Interbank > SafetyPay.','Sede, meta, avance y bono personal. Detalle con los códigos y sus estados.','Eliminar la opción separada de seguimiento de meta, conservando el registro operativo.');
set(9,DASH,DASH,'Operaciones y solicitudes de revisión permanecen en su flujo de origen.','Meta de sede, avance, elegibilidad y resultado de una revisión.','No requiere una pantalla de bono; solicitar revisión desde su detalle cuando corresponda.');
set(10,'Clientes Nuevos',KEEP,'ATC/jefatura: validar documento y registrar cliente. Pagos: revisión en su módulo.','Cliente, operación, plazo, estado y comisión por registro elegible.','Mantener el alta real del cliente y llevar el seguimiento económico a Mi Dashboard.');
set(11,'Calificaciones',KEEP,'Compartir QR/enlace y vincular operaciones cuando corresponda.','Calificación, operación vinculada, elegibilidad y comisión confirmada.','No es solo lectura: hay acciones de QR y vinculación que deben conservarse.');
set(12,'Calificaciones / Atención',REUSE,'Usar la atención registrada en el sistema; validar alcance presencial en Pagos virtual.','Registro presencial, revisión y bono confirmado.','No abrir otra opción para el bono de registro presencial; reutilizar el flujo de atención.');
set(13,'Referidos',KEEP,'Registrar al referido y su vínculo con cliente u operación.','Referencia del referido, operación y comisión confirmada.','Existe una captura de origen que debe conservarse, con alcance por rol.');
set(14,'Llamadas',KEEP,'Registrar o confirmar el contacto, según integración con Pancake.','Contacto, validación y comisión confirmada.','Conservar el registro si aún necesita intervención; solo eliminarlo si la integración captura todo.');
set(15,'TikTok Live',KEEP,'ATC/jefatura: cliente y evidencia. Pagos/Marketing: su acción operativa, según función.','Registro, operación, plazo, estado y comisión.','Mantener captura de cliente/evidencia; los perfiles que solo consultan no necesitan otro menú TikTok.');
set(16,DASH,DASH,'El equipo se obtiene de las asignaciones laborales vigentes.','Equipo, colaboradores elegibles, causa de pérdida y bono provisional/confirmado.','Es seguimiento automático; no necesita un menú ni registro manual del bono.');
set(17,'Auditoría e Incidencias',GROUP,'Reportar hallazgo, responsable, operación y evidencia.','Hallazgo validado, responsable y comisión confirmada.','Un formulario por tipo de hallazgo dentro de una opción común, no un menú por incentivo.');
set(18,'Auditoría e Incidencias',GROUP,'Facturación registra el error de pago y su evidencia.','Hallazgo, revisión y bono confirmado.','Compartir el flujo de auditoría con tipos de reporte y permisos por rol.');
set(19,'Auditoría e Incidencias',GROUP,'Reportar la operación real faltante y su sustento.','Operación detectada, revisión e importe confirmado.','Consolidar reportes; conservar la captura del hallazgo.');
set(20,'Auditoría e Incidencias',GROUP,'Pagos reporta el abandono comercial con referencia y sustento.','Reporte, revisión y bono del detector.','Compartir módulo con los hallazgos, diferenciando bono al detector y descuento al responsable.');
set(21,'Auditoría e Incidencias',GROUP,'Pagos reporta/corrige los datos y documenta el hallazgo.','Hallazgo validado y bono del detector.','No hace falta una opción por clase de error.');
set(22,'Cierre Bancario',REUSE,'Registrar y validar el cierre en el módulo bancario existente.','Resultado del cuadre y bono por el periodo aplicable.','El cierre es operativo; el bono se consulta en Mi Dashboard sin otra opción.');
set(23,'Campañas y Contenido',KEEP,'Registrar video y evidencia de las métricas.','Métricas, revisión y bono confirmado.','Existe evidencia que debe registrarse; agrupar contenidos de Marketing en una opción.');
set(24,DASH,DASH,'Tomar campaña, cliente y operación de las fuentes existentes.','Cliente recuperado, campaña atribuida y bono confirmado.','Si falta atribución de campaña, mostrar Por revisar; no inventar el vínculo ni crear un menú solo de seguimiento.');
set(25,'Auditoría e Incidencias',GROUP,'Marketing reporta la alerta con referencia y evidencia.','Alerta, revisión y comisión confirmada.','Reutilizar el formulario común de alertas; conservar la captura del reporte.');
set(26,DASH,DASH,'Cálculo desde asistencia; correcciones en Asistencia.','Fecha, minutos, tarifa aplicable, importe y validación.','El afectado consulta sus tardanzas; no necesita un menú de descuentos por tardanza.');
const penaltyReasons=[
  'Incidencia registrada por el área autorizada; el afectado solo consulta su estado y sustento.',
  'Distinguir falta propia de responsabilidad solidaria del jefe.',
  'El tipo de incidencia identifica el protocolo incumplido, sin un menú adicional.',
  'Mostrar la incidencia con su referencia y resolución, no un formulario para autopenalizarse.',
  'Separar el descuento al responsable del bono que recibe quien detectó el error.',
  'Respetar importe, modalidad y pérdida previa del bono según la regla aplicable.',
  'La confirmación de la incidencia debe preceder al descuento económico.',
  'Vincular al error supervisado y al colaborador responsable.',
  'Mostrar motivo, resolución y descuento confirmado.',
  'Mostrar el nivel y base aprobados; no repetir el mismo descuento en varios registros.',
  'Mantener el resultado de revisión de Facturación.',
  'Distinguir el error crítico de otras incidencias.',
  'Validar la base del porcentaje y el mínimo del PDF antes de calcular el descuento.'
];
for(let i=27;i<=39;i++){
  set(i,DASH,DASH,'Alta y resolución en Auditoría e Incidencias por personal autorizado.',
    'Tipo de descuento, referencia, motivo, revisión e importe confirmado.',penaltyReasons[i-27]);
}
for(let i=40;i<=42;i++){
  set(i,'Cierre Bancario',REUSE,'Registrar o revisar el cierre, comprobantes y diferencias en su módulo.',
    'Incumplimiento del cierre, validación e importe del descuento.',
    'Conservar el trabajo operativo del cierre; mostrar su impacto económico en Mi Dashboard.');
}
set(43,DASH,DASH,'Detección y resolución por Auditoría/Gerencia.','Regla aplicada, resultado y comisiones afectadas.','No duplicar el descuento si la comisión ya fue anulada o ajustada.');
assert.equal(decisions.size,44);

const oldTables=s.tables.items.map(t=>t.name);
assert.deepEqual(oldTables,['ConceptosPorRol']);
s.tables.items[0].delete();
s.getRange('A2').values=[['Propuesta de Menú y Mi Dashboard']];
s.getRange('A5').values=[['Propuesta: centralizar consultas y seguimientos en Mi Dashboard; conservar los formularios operativos y unificar los reportes de auditoría.']];
s.getRange('A7').values=[['Dashboard: una fila por bono, comisión o descuento y su referencia. Modelo de columnas y criterios debajo de la matriz, desde la fila 56.']];
s.getRange('A7:R7').format.rowHeight=24;
s.getRange('A7:R7').format.font={name:'Arial',size:10,color:'#53657B'};
s.getRange('L8').values=[['Destino Propuesto']];
s.getRange('M8').values=[['Decisión de Menú']];
s.getRange('P8:R8').values=[['Captura / Interacción Necesaria','Contenido en Mi Dashboard','Motivo de la Decisión']];
for(let i=0;i<44;i++){
  const [destination,decision,capture,dashboard,reason]=decisions.get(i);
  s.getRange(`L${i+9}:M${i+9}`).values=[[destination,decision]];
  s.getRange(`P${i+9}:R${i+9}`).values=[[capture,dashboard,reason]];
}
s.getRange('P:P').format.columnWidth=47;
s.getRange('Q:Q').format.columnWidth=47;
s.getRange('R:R').format.columnWidth=53;
s.getRange('P8:R52').format.font={name:'Arial',size:10,color:'#243247'};
s.getRange('P8:R52').format.verticalAlignment='center';
s.getRange('P8:R52').format.wrapText=true;
s.getRange('P8:R8').copyFrom(s.getRange('L8:N8'),'all');
s.getRange('P8:R8').values=[['Captura / Interacción Necesaria','Contenido en Mi Dashboard','Motivo de la Decisión']];
s.getRange('P8:R8').format.horizontalAlignment='center';
const main=s.tables.add('A8:R52',true,'ConceptosPorRol');
main.style='TableStyleLight9';
main.showFilterButton=true;
s.getRange('M9:M52').conditionalFormats.deleteAll();
for(const [text,fill,color] of [[DASH,'#E3F2EB','#17634A'],[KEEP,'#EAE7F6','#514283'],[REUSE,'#E8EFF8','#275284'],[GROUP,'#FFF1D9','#815A20']]){
  s.getRange('M9:M52').conditionalFormats.add('containsText',{text,format:{fill,font:{bold:true,color}}});
}
for(let r=9;r<=52;r++){
  s.getRange(`A${r}:R${r}`).format.rowHeight=58;
  if((r-9)%2===1)s.getRange(`P${r}:R${r}`).format.fill='#F3F6FA';
}

// La misma hoja conserva la evidencia y añade un esquema concreto del dashboard.
const section=(cell,text)=>{s.getRange(cell).values=[[text]];s.getRange(cell).format.font={name:'Arial',size:14,bold:true,color:'#163B65'};};
section('A56','Qué Integrar en Mi Dashboard');
const notes=[
  'Bonos automáticos, metas, liderazgo, reconocimientos y resultados de revisión.',
  'Todos los descuentos propios; el alta o resolución permanece en el área autorizada.',
  'También mostrar resultados de registros comerciales, propuestas y cierres, sin volver a registrarlos.',
  'Cada referencia distingue un cliente, una operación, una incidencia o un cálculo mensual.',
  'El sueldo base se muestra en la cabecera, separado de los movimientos de bonos y descuentos.',
  'El dashboard toma los datos originales; no crea copias que vuelvan a generar un pago o descuento.',
];
for(let i=0;i<notes.length;i++)s.getRange(`A${58+i}`).values=[[notes[i]]];
section('A66','Criterio para Conservar una Opción Propia');
const rules=[
  'Conservar si el usuario registra, vincula operaciones, aporta evidencia o realiza una revisión.',
  'Si solo consulta avance, elegibilidad, importe o motivo, integrarlo en Mi Dashboard.',
  'Unificar Auditoría e Incidencias mediante tipos de reporte y permisos según el rol.',
  'Usar Detalle para ver jornadas, equipo, códigos o evidencia sin añadir otra opción al menú.',
  'Filtros del dashboard: Periodo, Tipo, Concepto y Estado; fechas cuando corresponda.',
  'Separar importes provisionales, confirmados y pagados. Un bono habilitado aún no equivale a pagado.',
  'El usuario normal consulta lo propio; el alcance de sede o global requiere el permiso correspondiente.',
];
for(let i=0;i<rules.length;i++)s.getRange(`A${68+i}`).values=[[rules[i]]];
section('L56','Mi Dashboard: Columnas Propuestas');
const fields=[
  ['Periodo','Mes','Siempre','Mes al que corresponde el beneficio o descuento.'],
  ['Fecha','Fecha','Si existe','Registro o hecho de origen. No inventar una fecha para un cálculo mensual.'],
  ['Tipo','Lista','Siempre','Bono, Comisión o Descuento. El sueldo base queda en la cabecera.'],
  ['Concepto','Texto','Siempre','Puntualidad, Liderazgo, Referido, Tardanza u otro concepto aplicable.'],
  ['Referencia','Texto','Según origen','Cliente/DNI, operación, incidencia, propuesta, campaña, sede o cálculo mensual.'],
  ['Estado de Seguimiento','Estado','Siempre','En seguimiento, Por revisar, Habilitado, Aprobado, No cumple o Vencido, según el flujo.'],
  ['Condición / Meta','Texto','Si aplica','Condición para habilitar el bono o causa del descuento. No equivale a una captura nueva.'],
  ['Avance','Valor/texto','Si aplica','Porcentaje de meta, integrantes elegibles o avance del plazo. Sin avance: No aplica.'],
  ['Importe Provisional','Moneda','Si existe','Estimación vigente. No sumarla al importe confirmado como si fueran dos ingresos.'],
  ['Importe Confirmado','Moneda','Tras validar','Importe validado del bono, comisión o descuento. Antes de confirmar: Pendiente.'],
  ['Estado de Pago','Estado','Si existe','Estado del beneficio en Sueldos: pendiente, parcial o pagado. Separado del estado de la operación.'],
  ['Detalle','Acción','Siempre','Abrir detalle de solo lectura y enlazar al módulo de origen para las acciones permitidas.'],
];
s.getRange('L58:O58').values=[['Columna','Formato','Aplica','Definición']];
s.getRange('L59:O70').values=fields;
const schema=s.tables.add('L58:O70',true,'ColumnasDashboard');
schema.style='TableStyleLight9';
schema.showFilterButton=false;
s.getRange('L58:O70').format.font={name:'Arial',size:10,color:'#243247'};
s.getRange('L58:O70').format.wrapText=true;
s.getRange('L58:O70').format.verticalAlignment='center';
s.getRange('L58:O70').format.rowHeight=58;
s.getRange('L58:O58').format={fill:'#163B65',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},wrapText:true,horizontalAlignment:'center',verticalAlignment:'center'};
s.getRange('L59:L70').format.font.bold=true;
s.getRange('A56:K74').format.font={name:'Arial',size:10,color:'#243247'};
section('A56','Qué Integrar en Mi Dashboard');
section('A66','Criterio para Conservar una Opción Propia');
s.getRange('A56:R56').format.rowHeight=28;
s.getRange('A66:K66').format.rowHeight=28;
s.getRange('A57:K74').format.rowHeight=24;
s.getRange('A58:K63').format.wrapText=false;
s.getRange('A68:K74').format.wrapText=false;
s.getRange('L59:O70').format.rowHeight=36;
s.freezePanes.freezeRows(8);
s.freezePanes.freezeColumns(2);
wb.recalculate();
assert.deepEqual(s.getRange('A9:K52').values,original,'No modificar conceptos, roles ni sus recuentos');
assert.deepEqual(s.getRange('N9:O52').values,evidence,'Conservar evidencia del PDF');
const summary={};
for(const value of decisions.values())summary[value[1]]=(summary[value[1]]||0)+1;
assert.equal(s.getRange('M25').values[0][0],DASH,'Liderazgo solo necesita consulta en dashboard');
assert.equal(s.getRange('M35').values[0][0],DASH,'Tardanza solo necesita consulta en dashboard');
assert.equal(s.getRange('M14').values[0][0],KEEP,'Innovación conserva su captura');
const errors=await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#NUM!',options:{useRegex:true,maxResults:20},maxChars:1000});
await fs.writeFile(path.join(dir,'dashboard-verificacion.json'),JSON.stringify({summary,errors},null,2));
for(const [name,range] of [['dashboard-decisiones','L8:R16'],['dashboard-modelo','L56:O70'],['dashboard-criterios','A56:K74']]){
  const preview=await wb.render({sheetName:s.name,range,scale:1.3,format:'png'});
  await fs.writeFile(path.join(dir,name+'.png'),new Uint8Array(await preview.arrayBuffer()));
}
await (await SpreadsheetFile.exportXlsx(wb)).save(target);
console.log(JSON.stringify({target,summary,conceptos:44,roles:8,hojas:1}));
