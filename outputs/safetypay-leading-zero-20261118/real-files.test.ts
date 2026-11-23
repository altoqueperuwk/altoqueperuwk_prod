import {it,expect} from 'vitest';
import {readFileSync} from 'node:fs';
import {readExcelRowsFromFile} from '../../src/features/operaciones/efectivizacion/shared/utils/excel-parser';
it('conserva códigos originales en ambos archivos reales',async()=>{
 const load=async(p:string)=>{const b=readFileSync(p);return readExcelRowsFromFile({name:p,arrayBuffer:async()=>b.buffer.slice(b.byteOffset,b.byteOffset+b.byteLength)} as File,'safetypay')};
 const X=await import('xlsx');const w=X.readFile('C:/Users/Lenovo/Downloads/ReporteTransaccionesMP - 2026-11-17T182147.492.xlsx');const a=X.utils.sheet_to_json<any>(w.Sheets[w.SheetNames[0]],{range:11}).map(r=>({codigo_operacion:String(r['Id. de operación'])})).filter(r=>/^0[0-9]+$/.test(r.codigo_operacion));
 const b=await load('C:/Users/Lenovo/Downloads/safetypay-2026-11-18.xls');
 expect(a[0].codigo_operacion).toBe('0126321177805405');expect(b[0].codigo_operacion).toBe(a[0].codigo_operacion);
 const keys=new Set(b.map(r=>r.codigo_operacion));expect(a.filter(r=>keys.has(r.codigo_operacion))).toHaveLength(51);
},20000);

