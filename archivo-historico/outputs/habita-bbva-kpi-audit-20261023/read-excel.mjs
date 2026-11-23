import fs from 'node:fs/promises';
import { FileBlob, SpreadsheetFile } from '@oai/artifact-tool';
const file='C:/Users/Lenovo/Downloads/habita_express_s_a_bbva_22102026.xlsx';
const wb=await SpreadsheetFile.importXlsx(await FileBlob.load(file));
console.log((await wb.inspect({kind:'sheet',include:'id,name',maxChars:2500})).ndjson);
const sheet=wb.worksheets.getItemAt(0);
const values=sheet.getUsedRange().values;
const headerIndex=values.findIndex(r=>r.some(v=>String(v??'').trim().toLowerCase()==='ganancia'));
if(headerIndex<0)throw Error('No gain header; inspect labels');
const headers=values[headerIndex];
console.log(JSON.stringify({sheet:sheet.name,rows:values.length,headerRow:headerIndex+1,headers},null,2));
const cols=Object.fromEntries(['Cod. Op.','Deposito','S/ Comision','Gastos','Ganancia','Transferencia','Estado','Fecha'].map(k=>[k,headers.findIndex(v=>v===k)]));
const endIndex=values.findIndex((r,i)=>i>headerIndex&&r[0]==='Totales');
if(endIndex<0)throw Error('No section total boundary');
const selected=values.slice(headerIndex+1,endIndex).filter(r=>r[cols['Cod. Op.']]!=null).map((r,i)=>({excelRow:headerIndex+2+i,...Object.fromEntries(Object.entries(cols).map(([k,j])=>[k,r[j]??null]))}));
await fs.writeFile(new URL('./excel-rows.json',import.meta.url),JSON.stringify({file,sheet:sheet.name,headers,rows:selected},null,2));
const sum=k=>selected.reduce((a,r)=>a+(typeof r[k]==='number'?r[k]:Number(String(r[k]??'').replace(/[^0-9.-]/g,''))||0),0);
const dates={};for(const r of selected){const d=String(r.Fecha);dates[d.slice(0,10)]=(dates[d.slice(0,10)]||0)+1;}
const byDate={};for(const r of selected){const g=byDate[r.Fecha]??={count:0,gain:0};g.count++;g.gain+=Number(r.Ganancia)||0;}
for(const g of Object.values(byDate))g.gain=Math.round(g.gain*100)/100;
const sections=[];for(let i=0;i<values.length;i++){const r=values[i];if(r.includes('Ganancia')){const g=r.indexOf('Ganancia');const end=values.findIndex((x,j)=>j>i&&x[0]==='Totales');sections.push({headerRow:i+1,title:values[i-1]?.[0],endRow:end+1,gainTotal:values[end]?.[g]});}}
console.log(JSON.stringify({dataRows:selected.length,sums:Object.fromEntries(['Deposito','S/ Comision','Gastos','Ganancia','Transferencia'].map(k=>[k,Math.round(sum(k)*100)/100])),byDate,sections},null,2));
