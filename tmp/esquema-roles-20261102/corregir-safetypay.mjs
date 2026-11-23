import fs from 'node:fs/promises';
import path from 'node:path';
import {FileBlob,SpreadsheetFile} from '@oai/artifact-tool';

const source='C:/Users/Lenovo/Downloads/Esquema_Roles_Conceptos.xlsx';
const output='D:/empresa/altoqueperuwk_prod/outputs/esquema-roles-safetypay-20261102/Esquema_Roles_Conceptos_corregido.xlsx';
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load(source));
const before=await wb.render({sheetName:'Resumen por rol',range:'A1:G4',scale:1,format:'png'});
await fs.writeFile('tmp/esquema-roles-20261102/resumen-antes.png',new Uint8Array(await before.arrayBuffer()));
const menu=wb.worksheets.getItem('Menú final');
if(menu.getRange('B8').values[0][0]!=='Safetypay')throw new Error('SafetyPay no coincide con la fila esperada');
menu.getRange('D8:F8').values=[[
 'Sí (códigos SafetyPay)',
 'Atención al Cliente y Jefe de Tienda',
 'Registro de códigos SafetyPay. Candado de calidad del jefe y reparto de la bolsa entre elegibles.'
]];
menu.getRange('H8').values=[['El registro de códigos es manual; el cálculo de la meta y del bono es automático.']];
menu.getRange('A8:H8').format.rowHeight=28;
const summary=wb.worksheets.getItem('Resumen por rol');
for(const cell of ['G2','G3']) {
 const current=summary.getRange(cell).values[0][0];
 if(typeof current!=='string'||current.includes('Safetypay'))throw new Error('Resumen inesperado: '+cell);
 const options=current.split(', '); options.push('Safetypay');
 options.sort((a,b)=>a.localeCompare(b,'es'));
 summary.getRange(cell).values=[[options.join(', ')]];
}
summary.getRange('A2:G3').format.autofitRows();
wb.recalculate();
console.log((await wb.inspect({kind:'table',range:"'Menú final'!A8:H8",include:'values,formulas',tableMaxRows:1,tableMaxCols:8,maxChars:2200})).ndjson);
console.log((await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#N/A|#NUM!|#NULL!|#SPILL!|#CALC!',options:{useRegex:true,maxResults:20},maxChars:1800,summary:'Errores tras la corrección puntual'})).ndjson);
for(const [sheet,range,name] of [['Menú final','A1:H9','menu-despues'],['Resumen por rol','A1:G4','resumen-despues']]) {
 const preview=await wb.render({sheetName:sheet,range,scale:1,format:'png'});
 await fs.writeFile('tmp/esquema-roles-20261102/'+name+'.png',new Uint8Array(await preview.arrayBuffer()));
}
await fs.mkdir(path.dirname(output),{recursive:true});
await (await SpreadsheetFile.exportXlsx(wb)).save(output);
console.log('Guardado: '+output);
