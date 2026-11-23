import fs from 'node:fs/promises';
import { Workbook, SpreadsheetFile } from '@oai/artifact-tool';

const dir = new URL('.', import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1');
const people = [
 ['75348462','FRANCO EDWIN SAN MIGUEL AYUDANTE','PAGOS LINCE','bcp_dos'],
 ['72508116','JUNIOR EUGENIO PINGO IPANAQUE','PAGOS LINCE','bcp_uno'],
 ['73774814','LAURA ESTRELLA CCOYLLO CUPI','PAGOS LINCE','interbank'],
 ['72221020','MATIAS JOSUE CRISANTO SEGOVIA','PAGOS LINCE','bbva'],
 ['74207015','ANDREA CELESTE HUAMAN SALGADO','PAGOS LINCE','scotiabank'],
 ['60698987','DANNA BELEN BARAZORDA SEGOVIA','JEFES DE SEDE LINCE','jefe_lince'],
 ['75615541','LUZ MERY VASQUEZ CABANILLAS','JEFES DE SEDE SUR','jefe_sur'],
 ['60895202','NICOLLE CONSTANCIO MANCO','ATENCION AL CLIENTE SUR','atc_nicolle'],
];
const cases = {
 bcp_dos: ['09:00, 18:00','Completo; 480 min trabajados con refrigerio actual.'],
 bcp_uno: ['09:12, 18:00','Completo; 12 min de tardanza con tolerancia actual.'],
 interbank: ['08:55, 09:02, 18:06, 18:06','Una marca duplicada; primera 08:55 y última 18:06.'],
 bbva: ['09:01','Pendiente: una marca sin tipo no determina entrada.'],
 scotiabank: ['18:02','Pendiente: no asumir salida por ser tarde.'],
 jefe_sur: ['09:00','Pendiente: Total Punches no informa tipo de marca.'],
 atc_nicolle: ['14:00, 18:00','Completo; 180 min por refrigerio actual de 60 min.'],
};
const rows = [];
for (const day of [9,10]) for (const p of people) {
 if (day === 10 && p[3] === 'jefe_lince') continue;
 const times = day === 9 ? (p[3] === 'atc_nicolle' ? '14:00, 18:00' : '09:00, 18:00') : cases[p[3]][0];
 rows.push([p[0],p[1],p[2],new Date(Date.UTC(2026,9,day)),day === 9 ? 'Fri' : 'Sat',times.split(',').length,times]);
}
const wb = Workbook.create();
const sheet = wb.worksheets.add('Total Punches');
sheet.mergeCells('A1:G1');
sheet.getRange('A1').values = [['Total Punches']];
sheet.getRange('A2:G2').values = [['Person ID','Person Name','Department','Date','Weekday','No. of Punch(s)','Punch Records']];
sheet.getRange(`A3:G${rows.length+2}`).values = rows;
sheet.getRange(`A1:G${rows.length+2}`).format.font = {name:'Arial',size:10,color:'#132D50'};
sheet.getRange('A1:G1').format.font = {name:'Arial',size:16,bold:true,color:'#111111'};
sheet.getRange('A1:G1').format.rowHeight = 30;
sheet.getRange('A1:G2').format.horizontalAlignment = 'center';
sheet.getRange('A2:G2').format = {fill:'#EDF2F8',font:{name:'Arial',size:10,bold:true,color:'#132D50'},wrapText:true,rowHeight:34};
sheet.getRange(`A3:G${rows.length+2}`).format.rowHeight = 36;
sheet.getRange(`A1:G${rows.length+2}`).format.verticalAlignment = 'center';
sheet.getRange(`B3:C${rows.length+2}`).format.wrapText = true;
for (const [col,width] of [['A',14],['B',39],['C',29],['D',14],['E',12],['F',18],['G',32]]) sheet.getRange(`${col}1:${col}${rows.length+2}`).format.columnWidth = width;
sheet.getRange(`A3:A${rows.length+2}`).setNumberFormat('@');
sheet.getRange(`D3:D${rows.length+2}`).setNumberFormat('yyyy-mm-dd');
sheet.getRange(`F3:F${rows.length+2}`).setNumberFormat('0');
sheet.getRange(`A2:G${rows.length+2}`).format.borders = {preset:'all',style:'thin',color:'#D9DDE3'};
sheet.showGridLines = false;
sheet.freezePanes.freezeRows(2);

const guide = wb.worksheets.add('Guia de pruebas');
const notes = [
 ['Guía de pruebas','Datos de prueba; no representan asistencia real.'],
 ['Formato','Primera hoja: mismas siete columnas de Total Punches.'],
 ['Origen','Formato: Excel del huellero aportado. Identidades: colaboradores existentes.'],
 ['Fechas','9 y 10 de octubre de 2026: posteriores al alta de las fichas de prueba.'],
 ['Importar','En desarrollo, subir este archivo y revisar la validación antes de confirmar.'],
 ['Conteo','15 filas de origen, 29 marcaciones; un duplicado intencional.'],
 ['Validación esperada','Sin marcas previas: 28 válidas, una duplicada y cero inválidas.'],
 ['9/10/2026','Ocho colaboradores con marcaciones completas y sin tardanza.'],
 ['10/10/2026','Casos de la tabla siguiente. Danna sin fila: ausencia esperada.'],
 ['Advertencia','Confirmar guarda datos ficticios. No subir a producción.'],
 ['Repetición','Si ya existen estas marcas, habrá más duplicados al validar.'],
 ['Reglas','Resultados sujetos a vigencia, horario y calendario configurados.'],
];
guide.getRange('A1:B12').values = notes;
guide.getRange('A14:C14').values = [['Usuario','DNI','Caso esperado del 10/10/2026']];
guide.getRange('A15:C22').values = people.map(p => [p[3],p[0],p[3] === 'jefe_lince' ? 'Ausente: no se incluye fila para este día laborable.' : cases[p[3]][1]]);
guide.getRange('A24:B25').values = [
 ['Part-time','Nicolle: 14:00–18:00 menos 60 min de refrigerio = 180 min. Revisar la regla.'],
 ['Marca única','Para probar Falta salida se necesita formato con tipo Entrada, no esta exportación.'],
];
guide.showGridLines = false;
guide.getRange('A1:C25').format.font = {name:'Arial',size:10,color:'#1F2937'};
guide.getRange('A1:C25').format.verticalAlignment = 'center';
guide.getRange('A1:A25').format.columnWidth = 22;
guide.getRange('B1:B25').format.columnWidth = 43;
guide.getRange('C1:C25').format.columnWidth = 68;
for (const r of [...Array(12)].map((_,i)=>i+1).concat([24,25])) {
 guide.mergeCells(`B${r}:C${r}`);
 guide.getRange(`B${r}:C${r}`).format.wrapText = true;
}
guide.getRange('A1:C25').format.rowHeight = 29;
guide.getRange('A14:C22').format.wrapText = true;
guide.getRange('A15:C22').format.rowHeight = 38;
guide.getRange('A1').format.font = {name:'Arial',size:14,bold:true};
guide.getRange('A14:C14').format = {fill:'#EDF2F8',font:{bold:true},rowHeight:32};
guide.getRange('A10:C10').format.fill = '#FFF3D6';
wb.recalculate();
console.log((await wb.inspect({kind:'table',range:'Total Punches!A1:G17',include:'values',tableMaxRows:17,tableMaxCols:7})).ndjson);
console.log((await wb.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#NUM!',options:{useRegex:true,maxResults:10},summary:'error scan'})).ndjson);
for (const [name,range,filename] of [['Total Punches','A1:G17','preview-huellero.png'],['Guia de pruebas','A1:C25','preview-guia.png']]) {
 const png = await wb.render({sheetName:name,range,scale:1.5,format:'png'});
 await fs.writeFile(`${dir}/${filename}`,new Uint8Array(await png.arrayBuffer()));
}
await (await SpreadsheetFile.exportXlsx(wb)).save(`${dir}/Total Punches PRUEBAS (20261009-20261010).xlsx`);
console.log(JSON.stringify({sourceRows:rows.length,marks:rows.reduce((n,r)=>n+r[5],0),collaborators:people.length}));
