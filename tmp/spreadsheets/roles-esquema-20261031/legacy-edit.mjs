import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
import {SpreadsheetFile,FileBlob} from '@oai/artifact-tool';

const dir='D:/empresa/altoqueperuwk_prod/tmp/spreadsheets/roles-esquema-20261031';
const target='D:/empresa/altoqueperuwk_prod/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx';
const backup=path.join(dir,'matriz-antes-de-legacy.xlsx');
try{await fs.access(backup);}catch{await fs.copyFile(target,backup);}
const w=await SpreadsheetFile.importXlsx(await FileBlob.load(backup));
const s=w.worksheets.getItemAt(0);
const original=s.getRange('A9:E132').values;
const norm=x=>String(x).replace(/\s+/g,' ').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();
const plain=x=>String(x).replace(/\s+/g,' ').trim();
const direct='Directa',partial='Parcial',missing='Sin específica visible';
const result=(status,legacy,dom,proposal,review=false)=>({status,legacy,dom,proposal,review});
function map(row){
  const role=norm(row[0]),c=norm(row[1]);
  const atc=role==='atencion al cliente',head=role==='jefe de tienda',fact=role==='facturacion';
  const top=role==='jefe superior de pagos',middle=role==='encargada de cartera media';
  const virtual=role==='asistente virtual de pagos',marketing=role==='diseno y marketing';
  const absent=(dom,proposal)=>result(missing,'',dom,proposal,true);
  if(c==='meta de area')return result(direct,'Operaciones > Safetypay\nPersonal > Sueldos','La bolsa de S/300 incluye ATC y jefe; se observó reparto en cinco partes iguales.','SafetyPay común; mostrar avance de sede y cuota personal, sin dar S/300 a cada usuario',true);
  if(c==='bono por meta de sede (safetypay)')return result(direct,'Operaciones > Safetypay\nPersonal > Sueldos','S/200 personales al 100% y, además, cuota de la bolsa compartida; calidad no verificada.','Misma vista SafetyPay; resolver reparto y candado antes de homologar el cálculo',true);
  if(c==='bono puntualidad y disciplina'){
    if(middle)return result(partial,'Personal > Asistencia / Sueldos\nSistema > Administracion','Encargado de Pagos tiene S/100 por defecto; el PDF indica S/75. La equivalencia de nivel es inferida.','Mi Dashboard; resolver importe del nivel y usar Asistencia como origen',true);
    if(marketing)return result(partial,'Personal > Asistencia / Sueldos\nSistema > Administracion','Marketing tiene bono por defecto S/0; el PDF indica S/50.','Mi Dashboard; resolver diferencia sin sustituir el importe del PDF',true);
    return result(direct,'Personal > Asistencia / Sueldos\nSistema > Administracion','Se muestran bono puntualidad, estado y tarifa por cargo; puede retirarse manualmente.','Mi Dashboard; reutilizar seguimiento de Asistencia y disciplina');
  }
  if(c==='bono por cumplimiento general y disciplina')return absent('No se identificó un cargo Asistente Virtual ni este bono en el catálogo de cargos.','Mi Dashboard; definir la evaluación y equivalencia de cargo, sin inventar importe');
  if(c==='tardanza'){
    if(virtual)return result(partial,'Personal > Asistencia / Sueldos','Existe descuento por minuto, pero no se identificó la excepción del perfil virtual.','Mi Dashboard; conservar la exención del PDF para el perfil virtual',true);
    if(top)return result(partial,'Personal > Asistencia / Sueldos\nSistema > Administracion','Jefe de Pagos: S/1 por minuto en legacy; PDF Jefe Superior: S/1.50. Equivalencia inferida.','Mi Dashboard; confirmar nivel y tarifa antes de reutilizar el cálculo',true);
    return result(direct,'Personal > Asistencia / Sueldos','Se muestran minutos tarde y descuento; parámetros por cargo.','Mi Dashboard; sin opción independiente de Tardanza');
  }
  if(c.startsWith('falta de uniforme')){
    return result(atc?direct:partial,'Control > Reportes de penalidad\nSistema > Administracion','El catálogo visible de ATC incluye uniforme a S/10; no acredita tarifas ni reglas de todos los roles.','Incidencias como tipo de falta; afectado consulta en Mi Dashboard',!atc);
  }
  if(c==='indisciplina recurrente activa')return result(partial,'Personal > Sueldos\nDetalle de sueldo','Se ve pérdida del bono por Indisciplina; no se confirmó descuento recurrente S/15 o S/40.','Un tipo en Incidencias y resultado en Mi Dashboard',true);
  if(c==='bono colaborador del mes')return result(partial,'General > Estadisticas\nSistema > Reportes','Hay productividad, registros y calificaciones por colaborador; no se confirmó adjudicación de S/100.','Mi Dashboard: reconocimiento por criterio; evaluación administrativa, sin menú personal extra',true);
  if(c.includes('innovacion')){
    if(atc||head)return result(direct,'Personal > Sueldos\nAjustes de bonos > Editar bonos',head?'Aporte e innovación operativa S/50, ajuste manual; no hay página independiente.':'Propuesta de innovación S/50, ajuste manual; no hay página independiente.','Innovación: captura y evaluación transversal; importe en Mi Dashboard');
    return absent(fact||marketing?'El formulario de bonos indica que este cargo no tiene bonos manuales configurables.':'No se confirmó innovación para este cargo; el Subjefe observado solo muestra bono de cuadre.','Extender el mismo flujo de Innovación a los roles del PDF; no crear un menú por cargo');
  }
  if(c==='registro nuevo y efectivizacion'){
    if(head)return result(partial,'Operaciones > Todos los Registros\nPersonal > Sueldos','Registros propios del jefe se pagan a S/0.70; S/0.30 figura por validar operaciones, distinto del PDF.','Registro de Clientes común; separar captación propia de validación y resolver tarifa',true);
    return result(atc?direct:partial,'Operaciones > Todos los Registros\nControl > Alertas','Reportes define operación dentro de siete días; hay pendientes/expirados. No se verificó enlace automático a pago bancario.','Registro de Clientes: captura común y seguimiento automático en Mi Dashboard');
  }
  if(c.startsWith('auditar los nuevos registros'))return result(partial,'Operaciones > Todos los Registros\nPersonal > Sueldos','Existe validar/rechazar en el editor; no se confirmó auditoría a S/0.30 para Jefe Superior de Pagos.','Compartir información de Clientes Nuevos, con permiso de auditoría y tarifa separados',true);
  if(c==='atencion presencial calificada')return result(direct,'Personal > Calificaciones\nSistema > Administracion','Se ven cuatro/cinco estrellas, aprobación y tarifa S/2; no se comprobó el cruce bancario completo.','Calificaciones compartidas; resultado personal en Mi Dashboard');
  if(c==='atencion/registro presencial')return result(partial,head?'Personal > Sueldos\nComisión por calificaciones aprobadas':'Operaciones > Todos los Registros\nPersonal > Calificaciones',head?'S/0.30 al jefe por aprobar calificaciones; no demuestra que sea su propia atención presencial.':'Se observa modalidad Presencial; no se confirmó el incentivo S/0.30 para este nivel de Pagos.','Reutilizar Atención/Calificaciones, distinguiendo atender de aprobar',true);
  if(c==='referido')return result(direct,'Operaciones > Referidos\nPersonal > Sueldos','Captura, monto efectivizado y comisión; solo administradores/Jhonatan aprueban o rechazan.','Referidos común; captura propia y comisión en Mi Dashboard');
  if(c==='llamada / contacto')return result(direct,'Operaciones > Llamadas\nPersonal > Sueldos','Captura DNI/cliente; el jefe aprueba y suma S/0.20.','Llamadas común; captura y estado, comisión en Mi Dashboard');
  if(c==='tiktok live')return absent('Sin menú TikTok; el editor de Registros solo ofrece Virtual/Presencial y Web/Drive.','Registro de Clientes con canal TikTok y evidencia; seguimiento de siete días en Mi Dashboard');
  if(c==='seguridad tarjeta')return result(direct,'Operaciones > Tarjetas erroneas\nPersonal > Sueldos','Tarjeta de terceros con cliente, fecha y notas; aprobación del jefe suma S/10.','Tarjetas Erróneas: captura común; resultado en Mi Dashboard');
  if(c==='bono liderazgo')return result(direct,'Personal > Sueldos\nSistema > Grupos por DNI','Sueldos calcula S/30 por subordinado puntual y también ofrece ajuste manual; disciplina completa no verificada.','Mi Dashboard automático por equipo; evitar duplicar el cálculo con ajuste manual',true);
  if(c==='comision de auditoria activa (caza-errores)')return result(partial,'Control > Auditoría de pagos\nPersonal > Sueldos','Parámetro de jefatura: S/1 por penalidad aprobada; no acredita detección propia antes del escalamiento.','Auditoría e Incidencias común, con tipo y beneficiario definidos',true);
  if(c==='deteccion error pago')return absent('Auditoría de pagos trata errores del asesor; no se confirmó el premio S/20 a Facturación por error bancario.','Añadir tipo de hallazgo a Auditoría; resultado en Mi Dashboard');
  if(c==='operacion extra')return result(partial,'Operaciones > Todos los Registros\nSistema > Reportes','Hay operaciones y validaciones, pero no se confirmó hallazgo de operación omitida ni premio S/0.20.','Auditoría: hallazgo de operación extra; no duplicar Clientes Nuevos',true);
  if(c==='bono por reporte de abandono comercial'||c==='deteccion de error en datos manuales / codigos')return result(partial,'Control > Auditoría de pagos\nControl > Reportes de penalidad','Auditoría muestra S/1 al reportante y S/2 al asesor; el catálogo incluye abandono y errores manuales. Validar cruce por tipo.','Un reporte con beneficiario y responsable; resultados separados en Mi Dashboard',true);
  if(c==='bono co-fiscalizacion / alerta temprana')return absent('No se confirmó alerta remunerada de Marketing a S/0.50; no equiparar al reporte de Pagos a S/1.','Reutilizar Auditoría con tipo de alerta y tarifa de Marketing');
  if(c==='cuadre perfecto')return result(virtual?partial:direct,'Personal > Sueldos\nAjustes de bonos > Editar bonos','Bono de cuadre manual; parámetros de Pagos S/100, S/75 y S/50. No se confirmó validación diaria automática.','Cierre Diario de Pagos como origen; incentivo en Mi Dashboard',true);
  if(c==='penalidad por cierre diario incompleto')return absent('Cierre mensual congela sueldos y comisiones; no equivale a cierre bancario diario por operador.','Crear/usar Cierre Diario de Pagos; afectación en Mi Dashboard');
  if(c==='retraso vouchers')return absent('No se observó control específico de retraso de vouchers ni tarifa por nivel de Pagos.','Un control de Cierre Diario de Pagos; resultado en Mi Dashboard');
  if(c==='descuadre')return absent('No se confirmó cuadre bancario diario ni penalidad de S/5. Cierre mensual no sustituye ese control.','Reutilizar Cierre Diario de Pagos y registrar diferencias verificadas');
  if(c==='bono por video viral')return absent('Sin menú de contenido viral; Marketing no tiene bonos manuales configurables en el formulario observado.','Marketing: captura y evidencia del contenido; bono en Mi Dashboard');
  if(c==='recuperacion')return absent('Sin flujo visible que atribuya regreso tras sesenta días a una campaña.','Marketing: atribución de campaña y operación; resultado en Mi Dashboard');
  if(['error de datos','abandono chat','mal flujo cmr / safety','dejar conversacion / proceso al aire','error en registro manual o codigo'].includes(c))return result(direct,'Control > Reportes de penalidad\nSistema > Administracion','Tipo exacto en catálogo ATC, S/2. Misma sede aprueba directo; otra sede requiere decisión de su jefe.','Incidencias: tipos de un mismo formulario; usuario consulta en Mi Dashboard');
  if(c==='abandono chat (solidario)')return result(partial,'Control > Reportes de penalidad','Existe abandono del asesor a S/2; no se confirmó la responsabilidad solidaria del jefe como segundo cargo.','Mismo hecho de Incidencias, con responsabilidades explícitas y sin duplicidad indebida',true);
  if(c==='error supervision')return result(partial,'Control > Reportes de penalidad\nControl > Auditoría de pagos','Se reporta error del asesor; no se confirmó descuento S/2 adicional al jefe por fallar su filtro.','Incidencias: conservar origen del error y responsabilidad de supervisión',true);
  if(c==='queja tardia / omision de reporte')return absent('No se observó tipo específico para omisión del jefe ni descuento de S/50.','Un tipo de Incidencias, no una página por penalidad');
  if(c==='error en cuadro de comisiones')return absent('No se observaron niveles de 30%, 60% y 90% ni su base de cálculo en un formulario.','Incidencias: un tipo con niveles y aprobación; resultado en Mi Dashboard');
  if(c==='error con solucion'||c==='error sin solucion')return absent('No se observaron tipos de error de Facturación a S/100 o S/200; Auditoría de pagos muestra otro flujo.','Incidencias/Auditoría: tipo y gravedad por rol, consulta en Mi Dashboard');
  if(c==='error de pago critico')return absent('No se confirmó descuento del 100% con mínimo S/40; no equiparar al descuento ATC de S/2.','Auditoría de Pagos: tipo crítico, base definida y revisión; resultado en Mi Dashboard');
  throw new Error('Concepto sin clasificar: '+row[1]);
}

const mappings=original.map(map);
for(let i=0;i<mappings.length;i++){
  if(norm(original[i][0])==='asistente virtual de pagos'){
    if(mappings[i].status===direct)mappings[i].status=partial;
    mappings[i].dom+=' Cargo virtual no identificado en legacy.';
    mappings[i].review=true;
  }
}
const oldTable=s.tables.items[0];
assert.equal(s.tables.items.length,1);
oldTable.delete();
s.getRange('F8:F132').copyFrom(s.getRange('E8:E132'),'all');
s.getRange('F8').values=[['Opción Legacy']];
s.getRange('A2').values=[['Conceptos y Menús Compartidos por Rol · Legacy']];
s.getRange('A3').values=[['Fuentes: ESQUEMA 12.pdf, pp. 2–7, y DOM administrador de registros-atk.vercel.app. Revisión: 31/10/2026.']];
s.getRange('A4').values=[['Directa: concepto visible. Parcial: relación incompleta. Sin específica visible: flujo no confirmado en esta sesión.']];
s.getRange('A5').values=[['Montos del PDF; permisos por rol no verificados. Evidencia DOM en notas de las celdas de Opción Legacy.']];
s.getRange('A6').values=[['SafetyPay legacy: jefe participa en bolsa compartida y recibe S/200 personales. Diferencias señaladas en Observación.']];
for(const [col,width] of [['A',18],['B',25],['C',11],['D',11],['E',39],['F',26]])s.getRange(col+':'+col).format.columnWidth=width;
function wrap(text,width){
  return String(text).split('\n').map(par=>{
    let line='',out=[];for(const word of par.split(/\s+/)){
      if(line&&(line+' '+word).length>width){out.push(line);line=word;}else line+=(line?' ':'')+word;
    }if(line)out.push(line);return out.join('\n');
  }).join('\n');
}
const updated=[];
w.comments.setSelf({displayName:'Codex'});
function compactProposal(text){
  const n=norm(text);
  if(n.startsWith('mi dashboard'))return 'Mi Dashboard: seguimiento personal.';
  if(n.startsWith('safetypay')||n.startsWith('misma vista safetypay'))return 'SafetyPay común con beneficio según rol.';
  if(n.startsWith('registro de clientes'))return n.includes('tiktok')?'Clientes Nuevos: canal TikTok y evidencia; siete días.':'Registro de Clientes común; resultado en Mi Dashboard.';
  if(n.startsWith('innovacion')||n.startsWith('extender el mismo flujo de innovacion'))return 'Innovación: captura transversal; saldo en Mi Dashboard.';
  if(n.startsWith('referidos'))return 'Referidos: captura común; comisión en Mi Dashboard.';
  if(n.startsWith('llamadas'))return 'Llamadas: captura común; comisión en Mi Dashboard.';
  if(n.startsWith('calificaciones')||n.startsWith('reutilizar atencion'))return 'Calificaciones compartidas; distinguir atender de aprobar.';
  if(n.startsWith('cierre diario')||n.includes('cierre diario de pagos'))return 'Cierre Diario de Pagos; resultado en Mi Dashboard.';
  if(n.startsWith('incidencias')||n.startsWith('un tipo de incidencias')||n.startsWith('mismo hecho de incidencias'))return 'Incidencias: un tipo por falta; consulta en Mi Dashboard.';
  if(n.startsWith('marketing'))return 'Marketing: captura de evidencia; saldo en Mi Dashboard.';
  if(n.includes('auditoria')||n.startsWith('un reporte'))return 'Auditoría común por tipo; resultado en Mi Dashboard.';
  if(n.startsWith('compartir informacion'))return 'Clientes Nuevos: mismo origen, auditoría según rol.';
  return text+'.';
}
for(let i=0;i<original.length;i++){
  const base=original[i],m=mappings[i],r=9+i;
  const source=base[4].split('\nPropuesta:')[0];
  const page=base[4].match(/\(p\.\s*(\d+)\)/)?.[1];
  assert.ok(page,'Falta página PDF en fila '+r);
  const c=norm(base[1]),role=norm(base[0]);
  const critical=c==='meta de area'||c.includes('meta de sede')||c==='bono liderazgo'||
    (c==='tardanza'&&role==='jefe superior de pagos')||
    (c==='bono puntualidad y disciplina'&&['encargada de cartera media','diseno y marketing'].includes(role))||
    (c==='registro nuevo y efectivizacion'&&role==='jefe de tienda')||
    (c==='atencion/registro presencial'&&role==='jefe de tienda');
  const observation=source+' (p. '+page+').'+(critical?'\nLegacy: '+m.dom:'')+'\nPropuesta: '+compactProposal(m.proposal);
  const legacy=m.status+(m.legacy?'\n'+m.legacy:'');
  const data=[wrap(plain(base[0]),18),wrap(plain(base[1]),25),wrap(plain(base[2]),11),base[3],wrap(observation,43),wrap(legacy,26)];
  updated.push(data);
  const height=Math.max(...[0,1,2,4,5].map(k=>data[k].split('\n').length))*12+14;
  s.getRange('A'+r+':F'+r).format.rowHeight=Math.max(60,height);
  const f=s.getRange('F'+r);
  f.format.fill=m.status===direct?'#E5F1E9':m.status===partial?'#FFF0D9':'#EDF0F4';
  f.format.font={name:'Arial',size:10,color:m.status===direct?'#17634A':m.status===partial?'#895A15':'#526273'};
  if(critical)s.getRange('E'+r).format.font.color='#725226';
  else s.getRange('E'+r).format.font.color='#243247';
  w.notes.add({
    id:s.name+':F'+r,
    target:{cell:{sheetName:s.name,sheetId:s.sheetId,address:'F'+r}},
    authorId:'',createdAt:'',
    body:{plainText:'Fuente: https://registros-atk.vercel.app/\nRevisión: 31/10/2026, sesión Admin General.\nConcepto: '+plain(base[1])+'\nRol PDF: '+plain(base[0])+'\nClasificación: '+m.status+'\nOpción: '+(m.legacy||'Sin opción específica confirmada')+'\nDOM observado (resumen): '+m.dom+'\nInferencia de reutilización: '+m.proposal+'.\nAlcance: no confirma permisos del rol ni lógica interna completa. Sin específica visible no acredita inexistencia absoluta.'}
  });
}
s.getRange('A9:F132').values=updated;
s.getRange('A9:F132').format.wrapText=true;
s.getRange('A8:F8').format={fill:'#163B65',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},rowHeight:30,horizontalAlignment:'center',verticalAlignment:'center',wrapText:true};
s.getRange('F9:F132').format.verticalAlignment='center';
const table=s.tables.add('A8:F132',true,'ConceptosPorRol');
table.style='TableStyleLight9';table.showFilterButton=true;
s.freezePanes.freezeRows(8);
w.recalculate();
assert.deepEqual(s.getRange('D9:D132').values,original.map(x=>[x[3]]),'Se alteró un importe del PDF');
assert.equal(updated.length,124);
const counts={};for(const m of mappings)counts[m.status]=(counts[m.status]||0)+1;
await fs.writeFile(path.join(dir,'legacy-mapping-review.json'),JSON.stringify({sourceUrl:'https://registros-atk.vercel.app/',session:'Administrador',menuOptionsReviewed:20,columns:6,rows:124,statuses:counts,rowsRequiringReview:mappings.filter(x=>x.review).length,mappings:updated.map((x,i)=>({row:9+i,role:plain(x[0]),concept:plain(x[1]),status:mappings[i].status,legacy:mappings[i].legacy}))},null,2));
console.log((await w.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#NUM!',options:{useRegex:true,maxResults:10},maxChars:700})).ndjson);
for(const [name,range] of [['legacy-inicio','A1:F12'],['legacy-ejemplo-faltantes','A67:F70'],['legacy-cierre','A96:F101']]){
  const p=await w.render({sheetName:s.name,range,scale:1,format:'png'});
  await fs.writeFile(path.join(dir,name+'.png'),new Uint8Array(await p.arrayBuffer()));
}
await(await SpreadsheetFile.exportXlsx(w)).save(target);
console.log(JSON.stringify({target,rows:124,columns:6,menuOptions:20,statuses:counts}));
