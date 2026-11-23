import fs from 'node:fs/promises';
import {FileBlob,SpreadsheetFile} from '@oai/artifact-tool';
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load('D:/empresa/altoqueperuwk_prod/outputs/esquema-roles-safetypay-20261102/Esquema_Roles_Conceptos_corregido.xlsx'));
// Preview only: the renderer cannot calculate this book's SUMPRODUCT/COUNTIFS.
// Use independently checked saved results in memory; never export this preview.
const cached=JSON.parse(await fs.readFile('tmp/esquema-roles-20261102/cached-preview.json','utf8'));
wb.worksheets.getItem('Resumen por rol').getRange('B2:F4').values=cached.summary;
for(const [sheet,range,name] of [['Menú final','A7:H9','menu-final'],['Resumen por rol','A1:G4','resumen-final']]) {
 const preview=await wb.render({sheetName:sheet,range,scale:1,format:'png'});
 await fs.writeFile('tmp/esquema-roles-20261102/'+name+'.png',new Uint8Array(await preview.arrayBuffer()));
}
console.log('Vistas finales generadas; XLSX preservado sin reexportar.');
