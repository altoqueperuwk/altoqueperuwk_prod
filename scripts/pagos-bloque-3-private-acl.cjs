const path=require('node:path'),os=require('node:os');
const {connection}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
 if(!(c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'))throw Error('Solo desarrollo');
 await c.query('REVOKE ALL ON FUNCTION public.f_private_compensacion_pagos_descuento_incidente(bigint) FROM PUBLIC,anon,authenticated; REVOKE ALL ON FUNCTION public.f_private_compensacion_pagos_cuadro(bigint,bigint,numeric) FROM PUBLIC,anon,authenticated');
 console.log('Helpers privados: acceso directo revocado');
}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});
