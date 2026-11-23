import fs from 'node:fs/promises';
import {FileBlob,SpreadsheetFile} from '@oai/artifact-tool';
const dir='tmp/esquema-roles-20261102';
const source='outputs/esquema-roles-safetypay-20261102/Esquema_Roles_Conceptos_corregido.xlsx';
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load(source));
for(const [sheet,range,name] of [['Mapa legacy','F6:J12','dom-antes-mapa'],['Menú final','B4:H9','dom-antes-menu']]) {
 const b=await wb.render({sheetName:sheet,range,scale:1,format:'png'});
 await fs.writeFile(`${dir}/${name}.png`,new Uint8Array(await b.arrayBuffer()));
}
console.log('Vistas previas de referencia guardadas.');
