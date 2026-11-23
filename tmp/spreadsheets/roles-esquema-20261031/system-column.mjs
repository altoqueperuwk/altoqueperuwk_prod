import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
import {FileBlob,SpreadsheetFile} from '@oai/artifact-tool';

const dir='D:/empresa/altoqueperuwk_prod/tmp/spreadsheets/roles-esquema-20261031';
const target='D:/empresa/altoqueperuwk_prod/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx';
const backup=path.join(dir,'matriz-antes-de-sistema.xlsx');
try{await fs.access(backup);}catch{await fs.copyFile(target,backup);}
const w=await SpreadsheetFile.importXlsx(await FileBlob.load(backup));
const s=w.worksheets.getItemAt(0);
const old=s.getRange('A1:F132').values;
const rows=s.getRange('A9:F132').values;
const norm=x=>String(x).replace(/\s+/g,' ').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();
const plain=x=>String(x).replace(/\s+/g,' ').trim();
const incidents=new Set([
  'falta de uniforme completo','falta de uniforme (jefatura)','indisciplina recurrente activa',
  'comision de auditoria activa (caza-errores)','deteccion error pago','operacion extra',
  'bono por reporte de abandono comercial','deteccion de error en datos manuales / codigos',
  'bono co-fiscalizacion / alerta temprana','error de datos','abandono chat','abandono chat (solidario)',
  'mal flujo cmr / safety','dejar conversacion / proceso al aire','error en registro manual o codigo',
  'error supervision','queja tardia / omision de reporte','error en cuadro de comisiones',
  'error con solucion','error sin solucion','error de pago critico'
]);
function option(row){
  const c=norm(row[1]);
  if(['meta de area','bono por meta de sede (safetypay)'].includes(c))return 'SafetyPay';
  if(['bono puntualidad y disciplina','bono por cumplimiento general y disciplina','tardanza','bono colaborador del mes','bono liderazgo'].includes(c))return 'Mi Dashboard';
  if(c.includes('innovacion'))return 'Propuesta de Innovación';
  if(['registro nuevo y efectivizacion','auditar los nuevos registros y efectivizacion.','tiktok live'].includes(c))return 'Registro de Clientes';
  if(['atencion presencial calificada','atencion/registro presencial'].includes(c))return 'Calificaciones';
  if(c==='referido')return 'Referidos';
  if(c==='llamada / contacto')return 'Llamadas';
  if(c==='seguridad tarjeta')return 'Tarjetas Erróneas';
  if(['cuadre perfecto','penalidad por cierre diario incompleto','retraso vouchers','descuadre'].includes(c))return 'Cierre Diario de Pagos';
  if(['bono por video viral','recuperacion'].includes(c))return 'Marketing';
  if(incidents.has(c))return 'Incidencias';
  throw new Error('Sin opción canónica para '+row[1]);
}
const names=rows.map(option);
assert.equal(names.length,124);
assert.equal(new Set(names).size,11);
assert.equal(s.tables.items.length,1);
s.tables.items[0].delete();
s.getRange('G8:G132').copyFrom(s.getRange('F8:F132'),'all');
s.getRange('G8').values=[['Sistema']];
s.getRange('G9:G132').values=names.map(x=>[x]);
s.getRange('G:G').format.columnWidth=22;
s.getRange('G8').format={fill:'#163B65',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},horizontalAlignment:'center',verticalAlignment:'center',wrapText:true};
s.getRange('G9:G132').format={fill:'#E9F0F8',font:{name:'Arial',size:10,bold:true,color:'#163B65'},verticalAlignment:'center',wrapText:true};
const t=s.tables.add('A8:G132',true,'ConceptosPorRol');
t.style='TableStyleLight9';t.showFilterButton=true;
s.freezePanes.freezeRows(8);
w.notes.add({
  id:s.name+':G8',
  target:{cell:{sheetName:s.name,sheetId:s.sheetId,address:'G8'}},
  authorId:'',createdAt:'',
  body:{plainText:'Sistema = opción principal propuesta para la refactorización. Cada fila tiene un único nombre canónico, igual para todos los roles; filtrar esta columna permite comparar conceptos e importes.\nLos seguimientos sin captura propia se reúnen en Mi Dashboard. Los reportes, auditorías y penalidades se gestionan en Incidencias, según permisos; el afectado consulta el resultado en Mi Dashboard. TikTok se propone como canal dentro de Registro de Clientes.\nLa columna clasifica opciones funcionales y no concede acceso a todos los roles relacionados. Los nombres son propuesta de diseño, no confirmación de implementación.'}
});
assert.deepEqual(s.getRange('A1:F132').values,old,'Se alteraron columnas preexistentes');
w.recalculate();
const summary=[...new Set(names)].map(name=>({opcion:name,filas:names.filter(x=>x===name).length,roles:[...new Set(rows.filter((x,i)=>names[i]===name).map(x=>plain(x[0])))],conceptos:[...new Set(rows.filter((x,i)=>names[i]===name).map(x=>plain(x[1])))]}));
await fs.writeFile(path.join(dir,'sistema-clasificacion.json'),JSON.stringify(summary,null,2));
for(const [name,range] of [['sistema-inicio','A1:G12'],['sistema-incidencias','A28:G33'],['sistema-captura','A51:G55']]){
  const p=await w.render({sheetName:s.name,range,scale:1,format:'png'});
  await fs.writeFile(path.join(dir,name+'.png'),new Uint8Array(await p.arrayBuffer()));
}
console.log((await w.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#NUM!',options:{useRegex:true,maxResults:10},maxChars:300})).ndjson);
await(await SpreadsheetFile.exportXlsx(w)).save(target);
console.log(JSON.stringify({target,filas:124,columnas:7,opciones:summary.map(x=>({nombre:x.opcion,filas:x.filas,roles:x.roles.length}))}));
