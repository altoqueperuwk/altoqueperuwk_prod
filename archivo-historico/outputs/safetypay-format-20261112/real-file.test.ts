import {it,expect} from 'vitest';
import {readFileSync} from 'node:fs';
import {readExcelRowsFromFile} from '../../src/features/operaciones/efectivizacion/shared/utils/excel-parser';
it('valida archivo SafetyPay real sin registrar operaciones', async()=>{
 const b=readFileSync('C:/Users/Lenovo/Downloads/safetypay-2026-11-12(1).xls');
 const rows=await readExcelRowsFromFile({name:'safetypay.xls',arrayBuffer:async()=>b.buffer.slice(b.byteOffset,b.byteOffset+b.byteLength)} as File,'safetypay');
 expect(rows).toHaveLength(891);
 const paid=rows.filter(r=>r.estado==='Pagado');expect(paid).toHaveLength(539);
 expect(rows.filter(r=>r.estado==='Pendiente')).toHaveLength(17);
 expect(rows.filter(r=>r.estado==='Expirado')).toHaveLength(335);
 expect(paid[0].fecha_pago).toBe('2026-11-12 16:10:00');
 expect(paid.every(r=>/^2026-11-(0[4-9]|1[0-2]) [0-2][0-9]:[0-5][0-9]:[0-5][0-9]$/.test(r.fecha_pago))).toBe(true);
 expect(paid.every(r=>/^\d+$/.test(r.codigo_operacion))).toBe(true);
 console.log(JSON.stringify({detected:rows.length,paid:paid.length,pending:17,expired:335,firstPaidDate:paid[0].fecha_pago}));
});

