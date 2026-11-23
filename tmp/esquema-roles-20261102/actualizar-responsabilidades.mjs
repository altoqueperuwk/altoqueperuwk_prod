import fs from 'node:fs/promises';
import path from 'node:path';
import {FileBlob,SpreadsheetFile} from '@oai/artifact-tool';
const dir='tmp/esquema-roles-20261102';
const p=JSON.parse(await fs.readFile(`${dir}/${process.argv[3]||'plan-responsabilidades.json'}`,'utf8'));
const mode=process.argv[2]||'before';
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load(mode==='preview'?p.output:p.source));
if(mode==='before'){
 const b=await wb.render({sheetName:p.navigation_update?'Menú final':'Cuadro',range:p.navigation_update?'I19:K27':'I17:M20',scale:1,format:'png'});
 await fs.writeFile(`${dir}/responsabilidades-antes.png`,new Uint8Array(await b.arrayBuffer()));
 console.log('Referencia anterior renderizada.');process.exit(0);
}
if(mode==='edit'){
 const col=(i)=>{let s='';while(i){i--;s=String.fromCharCode(65+i%26)+s;i=Math.floor(i/26);}return s;};
 if(!p.navigation_update){
  const roles=wb.worksheets.getItem('Roles');
  roles.getRange('A10:H10').copyFrom(roles.getRange('A9:H9'),'all');
  roles.getRange('A10:H10').clear({applyTo:'contents'});
 }
 if(p.new_menu_rows){
  const menu=wb.worksheets.getItem('Menú final');
  for(const row of p.new_menu_rows){
   menu.getRange(`A${row}:K${row}`).copyFrom(menu.getRange('A27:K27'),'all');
   menu.getRange(`A${row}:K${row}`).clear({applyTo:'contents'});
  }
 }
 for(const [sheet,e] of Object.entries(p.extensions)){
  const ws=wb.worksheets.getItem(sheet);
  for(let c=e.old+1;c<=e.last;c++)ws.getRange(`${col(c)}1:${col(c)}${e.lastrow}`).copyFrom(ws.getRange(`${e.template}1:${e.template}${e.lastrow}`),'all');
 }
 const notes=wb.worksheets.getItem('Notas');
 for(let r=p.navigation_update?21:15;r<=(p.navigation_update?25:20);r++)notes.getRange(`A${r}`).copyFrom(notes.getRange(p.navigation_update?'A20':'A14'),'all');
 for(const [sheet,cells] of Object.entries(p.values)){
  const ws=wb.worksheets.getItem(sheet);
  for(const [addr,value] of Object.entries(cells)){
   ws.getRange(addr).clear({applyTo:'contents'});
   ws.getRange(addr).values=[[value]];
  }
 }
 for(const [sheet,cells] of Object.entries(p.formulas)){
  const ws=wb.worksheets.getItem(sheet);
  for(const [addr,value] of Object.entries(cells))ws.getRange(addr).formulas=[[value]];
 }
 for(const [sheet,widths] of Object.entries(p.widths)){
  const ws=wb.worksheets.getItem(sheet);
  for(const [c,width] of Object.entries(widths))ws.getRange(`${c}1`).format.columnWidth=width;
 }
 for(const sheet of new Set([...Object.keys(p.values),...Object.keys(p.formulas)])){
  const ws=wb.worksheets.getItem(sheet);
  const rows=new Set([...Object.keys(p.values[sheet]||{}),...Object.keys(p.formulas[sheet]||{})].map(a=>Number(a.match(/\d+/)[0])));
  const end=p.extensions[sheet]?col(p.extensions[sheet].last):({'Notas':'A','Conceptos únicos':'P','Diferencias 12 vs 9':'D','Resumen por rol':'J','Roles':'H'}[sheet]);
  for(const r of rows)ws.getRange(`A${r}:${end}${r}`).format.autofitRows();
 }
 wb.recalculate();
 console.log((await wb.inspect({kind:'table',range:"'Mapa legacy'!K20:N21",include:'values,formulas',tableMaxRows:2,tableMaxCols:4,maxChars:1300})).ndjson);
 await fs.mkdir(path.dirname(p.output),{recursive:true});
 await (await SpreadsheetFile.exportXlsx(wb)).save(p.output);
 console.log('Autoría completa; pendiente de exportación nativa compatible.');
}else{
 // Preview only. Never save these in-memory substitutions for unsupported
 // existing MINIFS/SUMPRODUCT formulas; native formulas remain in the XLSX.
 for(const [sheet,cells] of Object.entries(p.preview)){
  const ws=wb.worksheets.getItem(sheet);
  for(const [addr,value] of Object.entries(cells))ws.getRange(addr).values=[[value]];
 }
 const views=p.navigation_update?[
  ['Menú final','B28:F33','cards-menu-opciones'],
  ['Menú final','L29:P32','cards-menu-accesos'],
  ['Mapa legacy','F29:F33','cards-casos-compartidos'],
  ['Cuadro','V17:X20','cards-cuadro'],
  ['Notas','A21:A25','cards-notas'],
  ['Menú final','I19:K27','cards-menu-conservado']
 ]:[
  ['Cuadro','N18:Q20','responsabilidades-cuadro'],
  ['Cuadro','N37:Q37','responsabilidades-jefe'],
  ['Mapa legacy','K20:N21','responsabilidades-mapa'],
  ['Menú final','I19:K26','responsabilidades-menu'],
  ['Resumen por rol','A1:F9','responsabilidades-resumen'],
  ['Roles','F1:H10','responsabilidades-roles'],
  ['Notas','A15:A20','responsabilidades-notas']];
 for(const [sheet,range,name] of views){
  const b=await wb.render({sheetName:sheet,range,scale:1,format:'png'});
  await fs.writeFile(`${dir}/${name}.png`,new Uint8Array(await b.arrayBuffer()));
 }
 console.log('Vistas finales generadas sin modificar el XLSX.');
}
