import fs from 'node:fs/promises';
import {FileBlob,SpreadsheetFile} from '@oai/artifact-tool';
const source='outputs/esquema-menu-marcado-20261102/Esquema_Roles_Conceptos_menu_marcado.xlsx';
const dir='tmp/esquema-roles-20261102';
const outputDir='outputs/esquema-menu-colaboradores-20261102';
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load(source));
const ws=wb.worksheets.getItem('Menú final');
const selected=new Set(['Estadísticas','Todos los Registros','Alertas','Archivo mensual','Historial de cambios','Grupos por DNI']);
const rows=[];
for(let r=2;r<=27;r++)if(selected.has(ws.getRange(`B${r}`).values[0][0]))rows.push(r);
if(rows.length!==6)throw new Error('No coinciden las seis opciones esperadas');
const before=await wb.render({sheetName:'Menú final',range:'A19:E27',scale:1,format:'png'});
await fs.writeFile(`${dir}/menu-rojo-antes.png`,new Uint8Array(await before.arrayBuffer()));
if(!process.argv.includes('--edit')){console.log('Referencia renderizada');process.exit(0);}
for(const row of rows)ws.getRange(`A${row}:H${row}`).format.fill='#FFC7CE';
ws.getRange('F6').values=[['Integrar equipo y jefatura: sede, jefe responsable y vigencia, sin duplicar roles. Añadir cartera bancaria vigente y modalidad remota.']];
ws.getRange('F25').values=[['Integrado en Colaboradores: sede, jefe responsable y vigencia. No se implementará como opción independiente.']];
ws.getRange('H25').values=[['Decisión: integrar en Colaboradores. Los roles definen permisos; jefe e integrantes definen el equipo. DOM 31/10: un DNI por grupo; agrupar no cambia roles, sueldo ni historial.']];
for(const r of [6,25])ws.getRange(`A${r}:H${r}`).format.autofitRows();
// The existing Origin conditional fills must not cover the red decision rows.
const origin=ws.getRange('C2:C27');
origin.conditionalFormats.deleteAll();
for(const [label,color] of [['Nueva','#DDEBF7'],['Legacy ampliado','#FFF2CC'],['Legacy','#E2F0D9']]){
 origin.conditionalFormats.addCustom(`AND($C2="${label}",NOT(OR(${rows.map(r=>`ROW()=${r}`).join(',')})))`,{fill:color});
}
wb.recalculate();
await fs.mkdir(outputDir,{recursive:true});
await (await SpreadsheetFile.exportXlsx(wb)).save(`${outputDir}/Esquema_Roles_Conceptos_menu_marcado.xlsx`);
const after=await wb.render({sheetName:'Menú final',range:'A19:E27',scale:1,format:'png'});
await fs.writeFile(`${dir}/menu-rojo-despues.png`,new Uint8Array(await after.arrayBuffer()));
console.log(JSON.stringify({rows,output:`${outputDir}/Esquema_Roles_Conceptos_menu_marcado.xlsx`}));
