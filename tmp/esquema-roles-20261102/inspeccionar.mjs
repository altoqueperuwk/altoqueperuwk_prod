import fs from 'node:fs/promises';
import {FileBlob,SpreadsheetFile} from '@oai/artifact-tool';
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load('C:/Users/Lenovo/Downloads/Esquema_Roles_Conceptos.xlsx'));
console.log((await wb.inspect({kind:'sheet',include:'id,name',maxChars:1500})).ndjson);
console.log((await wb.inspect({kind:'table',range:"'Menú final'!A1:H5",include:'values,formulas',tableMaxRows:5,tableMaxCols:8,maxChars:2200})).ndjson);
const preview=await wb.render({sheetName:'Menú final',range:'A1:H9',scale:1,format:'png'});
await fs.writeFile('tmp/esquema-roles-20261102/menu-final-preview.png',new Uint8Array(await preview.arrayBuffer()));
console.log('Vista de lectura guardada; no se exportó ni modificó el archivo original.');
