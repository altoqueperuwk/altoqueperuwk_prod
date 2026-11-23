import fs from 'node:fs/promises';
import path from 'node:path';
import {FileBlob,SpreadsheetFile} from '@oai/artifact-tool';
const dir='tmp/esquema-roles-20261102';
const plan=JSON.parse(await fs.readFile(`${dir}/plan-dom.json`,'utf8'));
const previewOnly=process.argv.includes('--preview-final');
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load(previewOnly?plan.output:plan.source));
if(!previewOnly){
 for(const [sheet,cells] of Object.entries(plan.edits)){
  const ws=wb.worksheets.getItem(sheet);
  const rows=new Set();
  for(const [address,value] of Object.entries(cells)){
   ws.getRange(address).values=[[value]];
   rows.add(Number(address.match(/\d+/)[0]));
  }
  for(const row of rows){
   // Fit only edited rows; retain widths, font, filters and sheet structure.
   ws.getRange(`A${row}:${{'Menú final':'H','Mapa legacy':'J','Cuadro':'M','Resumen por rol':'G','Notas':'A','Diferencias 12 vs 9':'D'}[sheet]}${row}`).format.autofitRows();
  }
 }
 wb.recalculate();
 console.log((await wb.inspect({kind:'table',range:"'Menú final'!B8:H8",include:'values,formulas',tableMaxRows:1,tableMaxCols:7,maxChars:1800})).ndjson);
 // Native-preservation adapter will retain caches for unsupported existing formulas.
 console.log((await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#NUM!',options:{useRegex:true,maxResults:3},maxChars:700})).ndjson);
 await fs.mkdir(path.dirname(plan.output),{recursive:true});
 await (await SpreadsheetFile.exportXlsx(wb)).save(plan.output);
 console.log('Edición autorada con Artifact Tool; pendiente preservación y verificación nativa.');
}else{
 // Rendering-only copy: supported preview may recalculate unsupported MINIFS and
 // SUMPRODUCT/COUNTIFS. Use verified native results in memory, never re-export.
 for(const [sheet,cells] of Object.entries(plan.preview)){
  const ws=wb.worksheets.getItem(sheet);
  for(const [address,value] of Object.entries(cells))ws.getRange(address).values=[[value]];
 }
 const views=[['Menú final','B4:H9','dom-final-menu'],['Mapa legacy','F9:J15','dom-final-mapa'],['Notas','A11:A14','dom-final-notas'],['Cuadro','I1:M6','dom-final-cruce']];
 for(const [sheet,range,name] of views){
  const b=await wb.render({sheetName:sheet,range,scale:1,format:'png'});
  await fs.writeFile(`${dir}/${name}.png`,new Uint8Array(await b.arrayBuffer()));
 }
 console.log('Vistas del archivo final generadas sin reexportar.');
}
