import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
import {FileBlob,SpreadsheetFile,Workbook} from '@oai/artifact-tool';
const dir='D:/empresa/altoqueperuwk_prod/tmp/spreadsheets/roles-esquema-20261031';
const target='D:/empresa/altoqueperuwk_prod/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx';
const backup=path.join(dir,'matriz-antes-de-auditoria-profunda.xlsx');
const plain=x=>String(x??'').replace(/\s+/g,' ').trim();
const norm=x=>plain(x).normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
function wrap(value,width=43){
 return String(value).split('\n').map(p=>{const out=[];let line='';for(const word of p.split(/\s+/)){if(line&&(line+' '+word).length>width){out.push(line);line=word;}else line+=(line?' ':'')+word;}if(line)out.push(line);return out.join('\n');}).join('\n');
}
function pdfPart(value){return plain(value).split(/\sLegacy:|\sPropuesta:/)[0].trim();}
function legacyPart(value){return plain(value).match(/\bLegacy:\s*(.*?)(?=\sPropuesta:|$)/)?.[1];}
function proposalPart(value){return plain(value).split(/\bPropuesta:\s*/)[1];}
try {
 try{await fs.access(backup);}catch{await fs.copyFile(target,backup);}
 const facts=JSON.parse(await fs.readFile(path.join(dir,'legacy-deep-audit.json'),'utf8'));
 const prior=JSON.parse(await fs.readFile(path.join(dir,'directriz-corregida-audit.json'),'utf8'));
 const source=await SpreadsheetFile.importXlsx(await FileBlob.load(backup));
 const ss=source.worksheets.getItemAt(0);
 const w=Workbook.create(),s=w.worksheets.add(ss.name);
 s.getRange('A1:G162').copyFrom(ss.getRange('A1:G162'),'all');
 for(const col of 'ABCDEFG')s.getRange(col+':'+col).format.columnWidth=ss.getRange(col+':'+col).format.columnWidth;
 for(let r=1;r<=162;r++){const h=ss.getRange('A'+r+':G'+r).format.rowHeight;if(Number.isFinite(h))s.getRange('A'+r+':G'+r).format.rowHeight=h;}
 s.showGridLines=false;s.tabColor='#163B65';s.freezePanes.freezeRows(8);
 const base=ss.getRange('A9:G132').values;
 const catalog=ss.getRange('A138:G160').values;
 assert.equal(facts.audited.length,20);
 assert.deepEqual(new Set(facts.audited.map(x=>x.legacy)),new Set(catalog.slice(0,20).map(x=>plain(x[5]))));
 const changes=[];
 for(let i=0;i<base.length;i++){
  const row=base[i],r=i+9,c=norm(row[1]),role=norm(row[0]);
  const pdf=pdfPart(row[4]);
  assert.ok(pdf.startsWith('PDF:')&&/\(p\.\s*[2-7]\)\./.test(pdf),'Falta fuente PDF en '+r);
  let legacy=legacyPart(row[4]),proposal=proposalPart(row[4]),reference=row[5];
  if(c==='meta de area')legacy='80% configurado; bolsa S/300 repartida entre ATC y Jefe de Sede. No prueba pago bancario.';
  else if(c==='bono por meta de sede (safetypay)')legacy='Bono personal S/200 al 100%, además de la bolsa compartida. Calidad no comprobada.';
  else if(c==='bono colaborador del mes'){
   legacy='Rankings en Estadísticas, Calificaciones y Reportes; sin premio automático ni Pancake comprobados.';
   proposal='Definir evaluación y adjudicación en Estadísticas; resultado validado en Sueldos.';
   if(r===43)reference='Parcial\nGeneral > Estadisticas\nPersonal > Calificaciones\nSistema > Reportes';
  } else if(c.includes('innovacion')){
   legacy=(role==='atencion al cliente'||role==='jefe de tienda')?'Solo ajuste manual del bono en Sueldos; sin formulario de propuesta.':'Sin formulario de propuestas; se comprobó ajuste del bono para ATC y Jefatura.';
   proposal='Ampliar captura y evaluación en Propuesta de Innovación; aprobado a Sueldos.';
   if(r===44||r===45)reference='Parcial\nPersonal > Sueldos\nAjustes de bonos > Editar\nbonos';
  } else if(c==='tiktok live'){
   legacy='No se vio canal TikTok. Registro/Operación y plazo de siete días son un flujo afín.';
   proposal='Ampliar Todos los Registros con canal y evidencia TikTok, validando comisión por rol.';
   reference='Sin específica visible\nFlujo afín: Todos los\nRegistros';
  } else if(c==='indisciplina recurrente activa'){
   legacy='Sin este tipo en las seis penalidades ATC visibles. Quitar el bono mensual no acredita este descuento.';
  } else if(c==='bono liderazgo'){
   legacy='Cálculo por subordinado y ajuste manual de S/30; candado completo de disciplina no verificado.';
  } else if(c==='registro nuevo y efectivizacion'||c==='auditar los nuevos registros y efectivizacion.'){
   legacy='Distingue Registro/Operación, aprobación y plazo de siete días; pago bancario enlazado no comprobado.';
  }
  const observation=pdf+(legacy?'\nLegacy: '+legacy:'')+'\nPropuesta: '+proposal;
  s.getRange('E'+r).values=[[wrap(observation)]];
  s.getRange('F'+r).values=[[reference]];
  const lines=Math.max(...[row[0],row[1],wrap(observation),reference,wrap(row[6],24)].map(x=>String(x).split('\n').length));
  s.getRange('A'+r+':G'+r).format.rowHeight=Math.max(60,lines*12+14);
  if(r===44||r===45)s.getRange('F'+r).format={fill:'#FFF4DE',font:{name:'Arial',size:10,color:'#8A5912'},wrapText:true};
  if(plain(row[4])!==plain(observation)||reference!==row[5])changes.push({row:r,concept:plain(row[1]),legacyChanged:reference!==row[5]});
 }
 const bySystem=new Map(facts.audited.map(a=>[a.system,a]));
 const extensions={
  'Propuesta de Innovación':{
   description:'Ampliación de captura/evaluación: el legacy solo ajusta el bono de ATC y Jefatura en Sueldos. Conservar Sueldos para remuneración y pago.',
   note:'No existe opción independiente en las veinte visibles. Se abrieron los ajustes de bonos de ATC y Jefatura: ambos permiten unidades de innovación S/50, máximo 8. Esto no es un formulario de propuesta con título y descripción. La opción Sistema es una propuesta de reutilización/ampliación, no funcionalidad comprobada del legacy.'
  },
  'Cierre Diario de Pagos':{
   description:'Ampliación para cuadre, cierre diario y vouchers. Los bonos manuales de cuadre no equivalen a un cierre diario; convive con Cierre Mensual.',
   note:'No existe opción independiente entre las veinte visibles. Sueldos y valores por cargo muestran antecedentes de bonos de cuadre, mientras Cierre Mensual congela remuneraciones. No se comprobó un flujo diario bancario de cierre y vouchers. No confundir la nueva opción propuesta con el cierre mensual existente.'
  },
  'Marketing':{
   description:'Ampliación para evidencia de video viral y recuperación por campaña. El cargo Marketing en Colaboradores no acredita estos flujos; resultado a Sueldos.',
   note:'No existe opción independiente entre las veinte visibles. Marketing figura como cargo/área de Colaboradores, Sueldos y parámetros; eso no acredita gestión de campañas, atribución de recuperaciones ni premios por video. La opción especializada permanece propuesta.'
  }
 };
 for(let i=0;i<catalog.length;i++){
  const r=138+i,name=plain(catalog[i][6]),entry=bySystem.get(name);
  const description=entry?.description||extensions[name]?.description;
  assert.ok(description,'Sin revisión de '+name);
  s.getRange('E'+r).values=[[wrap(description)]];
  const lines=Math.max(...[catalog[i][0],catalog[i][1],wrap(description),catalog[i][5],wrap(name,24)].map(x=>String(x).split('\n').length));
  s.getRange('A'+r+':G'+r).format.rowHeight=Math.max(60,lines*12+14);
 }
 s.getRange('A2').values=[['Mapeo de Roles, Conceptos y Menú · Revisión Detallada']];
 s.getRange('A3').values=[['Fuentes: ESQUEMA 12.pdf, pp. 2–7 · DOM administrador: 20 opciones, pestañas, formularios y scroll · 31/10/2026.']];
 s.getRange('A4').values=[['Rol = beneficiario PDF; Sistema = gestión propuesta. Accesos de otros roles no verificados. Montos originales conservados.']];
 s.getRange('A5').values=[['Sueldos y funciones administrativas se conservan. Las notas de Opción Legacy detallan lo abierto y sus límites.']];
 s.getRange('A6').values=[['Catálogo al pie: 20 conservadas + 3 ampliaciones propuestas. Solo lectura: sin registros, pagos, cierres ni cargas.']];
 s.getRange('A135').values=[['20 conservadas y 3 ampliaciones. En Opción Legacy, las notas detallan vistas/formularios abiertos y evidencia.']];
 s.getRange('A136').values=[['Catálogo global, no menú para todos. Permisos propuestos; listas vacías y acciones no probadas quedan indicadas.']];
 const t1=s.tables.add('A8:G132',true,'ConceptosPorRol');
 const t2=s.tables.add('A137:G160',true,'CatalogoMenuCompleto');
 for(const t of [t1,t2]){t.style='TableStyleLight9';t.showFilterButton=true;}
 const oldNotes=(await source.inspect({select:'$.sheets[*].notes[*]'})).records;
 const noteAddresses=new Set();
 function addNote(id,address,text){
  assert.ok(!noteAddresses.has(address),'Nota duplicada: '+address);
  noteAddresses.add(address);
  w.notes.add({id,target:{cell:{sheetName:s.name,sheetId:s.sheetId,address}},authorId:'',createdAt:'',body:{plainText:text}});
 }
 function menusFor(reference,system){
  const f=norm(reference);
  let entries=facts.audited.filter(a=>f.includes(norm(a.legacy))&&(a.system!=='Reportes'||f.includes('sistema > reportes')));
  if(!entries.length){
   if(system==='Propuesta de Innovación')entries=[bySystem.get('Sueldos')];
   else if(system==='Todos los Registros')entries=[bySystem.get('Todos los Registros'),bySystem.get('Reportes')];
   else if(system==='Cierre Diario de Pagos')entries=[bySystem.get('Sueldos'),bySystem.get('Cierre Mensual')];
   else if(system==='Marketing')entries=[bySystem.get('Colaboradores')];
   else if(bySystem.has(system))entries=[bySystem.get(system)];
  }
  return entries;
 }
 for(const n of oldNotes){
  let text=n.text;
  if(/^F(?:[9]|[1-9][0-9]|1[0-2][0-9]|13[0-2])$/.test(n.range)){
   const r=Number(n.range.slice(1));
   const f=s.getRange('F'+r).values[0][0],g=s.getRange('G'+r).values[0][0];
   if(r===44||r===45)text=text.replace('Clasificación: Directa','Clasificación: Parcial');
   const entries=menusFor(f,g);
   text+='\n\nREVISIÓN DETALLADA DOM · 31/10/2026 · Admin General\nReferencia actual: '+plain(f)+'.\n'+entries.map(a=>a.system+': '+a.description+'\nLímite: '+a.limits).join('\n');
   if(norm(base[r-9][1])==='tiktok live')text+='\nInferencia: reutilizar el flujo de registros no acredita que TikTok ya esté implementado.';
   if(r===9||r===10)text+='\nDiferencia a decidir: no se igualó el umbral legacy/PDF con reglas objetivo previamente propuestas; aquí se conserva la fuente y no se modifica el bono.';
   text+='\nEl acceso efectivo de este rol y la corrección integral del cálculo no se deducen de una sesión administrativa. No se ejecutaron acciones de modificación.';
  } else if(n.range==='G8'){
   text+='\n\nRevisión detallada: veinte opciones abiertas, con pestañas/desplegables y pie de página o panel sin desbordamiento. Directa identifica un concepto visible, no igualdad íntegra de reglas; Parcial identifica un antecedente o flujo incompleto; Sin específica visible no prueba inexistencia absoluta. Los ajustes de innovación de ATC/Jefatura son parciales respecto a registrar una propuesta.';
  } else if(n.range==='G137'){
   text+='\n\nRevisión detallada DOM: el catálogo incluye notas por cada una de las 23 filas. Las veinte conservadas detallan lo abierto, el desplazamiento y los límites; las tres ampliaciones explican el antecedente parcial. No son 23 opciones para cada usuario normal.';
  }
  addNote(n.id,n.range,text);
 }
 for(let i=0;i<catalog.length;i++){
  const r=138+i,name=plain(catalog[i][6]),a=bySystem.get(name);
  const content=a
   ?'Fuente: '+facts.source+'\nFecha: '+facts.date+' · Sesión: '+facts.session+'\nOpción legacy: '+a.legacy+'\nSistema: '+a.system+'\n\nABIERTO Y LEÍDO\n- '+a.opened.join('\n- ')+'\n\nDESPLAZAMIENTO\n'+a.scroll+'\n\nFUNCIONES\n'+a.description+'\n\nLÍMITES\n'+a.limits+'\n\nSolo lectura: no se ingresaron datos, guardaron registros ni ejecutaron decisiones o pagos. Permisos de otros roles no comprobados.'
   :'Fuentes: ESQUEMA 12.pdf y DOM administrativo de '+facts.source+' · 31/10/2026\nSistema propuesto: '+name+'\n\n'+extensions[name].note+'\nNo se presenta esta ampliación como opción ya existente ni se otorga acceso automáticamente a todos los roles.';
  addNote(s.name+':F'+r,'F'+r,content);
 }
 w.recalculate();
 assert.deepEqual(s.getRange('A9:D132').values,base.map(r=>r.slice(0,4)));
 assert.deepEqual(s.getRange('G9:G132').values,base.map(r=>[r[6]]));
 for(let i=0;i<124;i++)assert.equal(pdfPart(s.getRange('E'+(i+9)).values[0][0]),pdfPart(base[i][4]));
 assert.equal(s.tables.items.length,2);assert.equal(noteAddresses.size,149);
 const audit={...prior,review:'Lectura detallada DOM y scroll, sin modificaciones',source: facts.source,menuLegacyReviewed:20,notes:149,changedObservations:changes,readonly:true,coverage:facts.coverage,catalog:catalog.map((x,i)=>({group:plain(x[0]),accessProposed:plain(x[1]),type:x[2],scope:x[3],legacy:plain(x[5]),system:plain(x[6]),description:plain(s.getRange('E'+(138+i)).values[0][0])}))};
 await fs.writeFile(path.join(dir,'auditoria-profunda-resumen.json'),JSON.stringify(audit,null,2));
 for(const [name,range] of [['profunda-inicio','A1:G12'],['profunda-innovacion','A42:G46'],['profunda-tiktok','A75:G76'],['profunda-menu-personal','A134:G143'],['profunda-menu-control','A149:G157'],['profunda-ampliaciones','A158:G160']]){
  const p=await w.render({sheetName:s.name,range,scale:1,format:'png'});
  await fs.writeFile(path.join(dir,name+'.png'),new Uint8Array(await p.arrayBuffer()));
 }
 await(await SpreadsheetFile.exportXlsx(w)).save(target);
 console.log(JSON.stringify({target,sheets:1,tables:2,pdfRows:124,legacy:20,extensions:3,notes:noteAddresses.size,observationsRefined:changes.length}));
} catch(e){console.error(e.message);process.exitCode=1;}
