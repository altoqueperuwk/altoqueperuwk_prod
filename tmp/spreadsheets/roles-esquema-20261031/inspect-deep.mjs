import fs from 'node:fs/promises';
import path from 'node:path';
import {FileBlob, SpreadsheetFile} from '@oai/artifact-tool';
const dir='D:/empresa/altoqueperuwk_prod/tmp/spreadsheets/roles-esquema-20261031';
const target='D:/empresa/altoqueperuwk_prod/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx';
try {
 const w=await SpreadsheetFile.importXlsx(await FileBlob.load(target));
 const s=w.worksheets.getItemAt(0);
 const rows=s.getRange('A9:G132').values;
 const notes=(await w.inspect({select:'$.sheets[*].notes[*]'})).records;
 const selected=rows.map((r,i)=>({fila:i+9,rol:r[0],concepto:r[1],observacion:r[4],legacy:r[5],sistema:r[6]})).filter(r=>/liderazgo|meta de|colaborador del mes|tiktok|innovaci|indisciplina/i.test(r.concepto));
 console.log(JSON.stringify({sheets:w.worksheets.items.length,tables:s.tables.items.map(t=>({name:t.name,range:t.range?.address})),notes:notes.length,top:s.getRange('A1:G8').values,selected,sourceNote:notes.find(n=>n.range==='F9')},null,2));
 for(const [name,range] of [['antes-profunda-inicio','A1:G12'],['antes-profunda-catalogo','A134:G143']]) {
  const image=await w.render({sheetName:s.name,range,scale:1,format:'png'});
  await fs.writeFile(path.join(dir,name+'.png'),new Uint8Array(await image.arrayBuffer()));
 }
} catch(e) {console.error(e.message);process.exitCode=1;}
