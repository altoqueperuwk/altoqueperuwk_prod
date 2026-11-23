const fs=require('node:fs'),path=require('node:path');
const {connection,artifactDir}=require('./db-development.cjs');
const c=connection(process.argv[2]);c.on('error',()=>{});
const dir=artifactDir('CONFIG-SIMPLE-10-CONCILIACION');
const report={environment:'development',readOnly:true,source:'datos_existentes_desarrollo',productionCompared:false,months:[],warnings:[]};
(async()=>{
 try{
  await c.connect();await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  report.inventory=(await c.query(`SELECT count(*) AS operaciones_existentes,
    count(*) FILTER(WHERE upper(btrim(coalesce(nombre_estado,'')))='PAGADO') AS pagadas,
    count(*) FILTER(WHERE upper(btrim(coalesce(nombre_estado,'')))='PAGADO' AND upper(btrim(coalesce(tipo_servicio,'')))='EFECTIVIZACION'
      AND lower(btrim(coalesce(nullif(btrim(ruta_destino),''),ruta_origen,'')))='safetypay') AS safetypay_pagadas
    FROM tb_operacion_proceso WHERE id>0`)).rows[0];
  const months=(await c.query("SELECT (date_trunc('month',now() AT TIME ZONE 'America/Lima')-make_interval(months=>n))::date::text AS mes FROM generate_series(1,3) n")).rows;
  for(const{mes}of months){
   const base=`WITH fuente AS (
    SELECT op.*, (coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) AT TIME ZONE 'America/Lima')::date AS dia,
      row_number() OVER(PARTITION BY coalesce(op.id_operacion_padre,op.id) ORDER BY (op.id_operacion_padre IS NOT NULL) DESC,coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) DESC,op.id DESC) AS posicion
    FROM tb_operacion_proceso op WHERE upper(btrim(coalesce(nombre_estado,'')))='PAGADO'
     AND upper(btrim(coalesce(tipo_servicio,'')))='EFECTIVIZACION'
     AND lower(btrim(coalesce(nullif(btrim(ruta_destino),''),ruta_origen,'')))='safetypay'
     AND (coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) AT TIME ZONE 'America/Lima')::date >= $1::date
     AND (coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) AT TIME ZONE 'America/Lima')::date < $1::date+interval '1 month'
     AND NOT EXISTS(SELECT 1 FROM tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)
   ), atribuidas AS (
    SELECT f.*,a.id_plan,a.id_sucursal,co.id AS colaborador,co.nombre_completo
    FROM fuente f LEFT JOIN tb_compensacion_colaborador co ON co.id_usuario=coalesce(f.id_usuario_gestor,f.id_usuario)
    LEFT JOIN LATERAL(SELECT a.id_plan,a.id_sucursal FROM tb_compensacion_asignacion a JOIN tb_estado e ON e.id=a.id_estado AND upper(e.nombre)='ACTIVO'
      WHERE a.id_colaborador=co.id AND a.fecha_inicio<=f.dia AND(a.fecha_fin IS NULL OR a.fecha_fin>=f.dia)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1) a ON true WHERE posicion=1
   )`;
   const summary=(await c.query(base+` SELECT
    (SELECT count(*) FROM fuente) AS operaciones_fuente,
    count(*) AS familias_directas,
    count(*) FILTER(WHERE id_plan IS NULL) AS sin_asignacion_historica,
    count(*) FILTER(WHERE nombre_completo ILIKE '[FICTICIO%') AS atribuidas_a_fixture,
    coalesce(sum(greatest(coalesce(monto_deposito_cliente,0),0)),0) AS monto_deduplicado,
    coalesce(sum(greatest(coalesce(monto_deposito_cliente,0),0)) FILTER(WHERE id_plan IS NULL),0) AS monto_sin_asignacion,
    (SELECT count(*) FROM fuente f JOIN tb_operacion_proceso padre ON padre.id=f.id_operacion_padre WHERE padre.id_operacion_padre IS NOT NULL) AS enlaces_multinivel
    FROM atribuidas`,[mes])).rows[0];
   const comparison=(await c.query(base+`, por_sede AS (
    SELECT id_plan,id_sucursal,count(*) AS n,sum(greatest(coalesce(monto_deposito_cliente,0),0)) AS monto
    FROM atribuidas WHERE id_plan IS NOT NULL GROUP BY id_plan,id_sucursal
   ), comparada AS(SELECT p.*,f_private_compensacion_meta_evaluar(id_plan,id_sucursal,$1::date) AS motor FROM por_sede p)
   SELECT id_plan,id_sucursal,n,monto,motor->>'operaciones' AS operaciones_motor,motor->>'acumulado' AS monto_motor,
     monto=(motor->>'acumulado')::numeric AND n=(motor->>'operaciones')::bigint AS coincide
   FROM comparada ORDER BY id_plan,id_sucursal`,[mes])).rows;
   report.months.push({month:mes,summary,comparison});
   if(Number(summary.sin_asignacion_historica)>0)report.warnings.push({month:mes,code:'OPERACIONES_SIN_ASIGNACION',count:summary.sin_asignacion_historica});
   if(Number(summary.atribuidas_a_fixture)>0)report.warnings.push({month:mes,code:'ATRIBUCION_A_COLABORADORES_FICTICIOS',count:summary.atribuidas_a_fixture});
   if(Number(summary.enlaces_multinivel)>0)report.warnings.push({month:mes,code:'FAMILIAS_MULTINIVEL_NO_CERTIFICADAS',count:summary.enlaces_multinivel});
   if(comparison.some(x=>!x.coincide))throw Error('Diferencias entre agregacion independiente y motor: '+mes);
  }
  await c.query('ROLLBACK');
  const sourceCount=report.months.reduce((n,x)=>n+Number(x.summary.operaciones_fuente),0);
  if(sourceCount===0){report.warnings.push({code:'SIN_MUESTRA_MONETARIA_ELEGIBLE',message:'Un conjunto vacio no acredita conciliacion monetaria real'});report.status='insufficient_data';}
  else report.status=report.warnings.length?'matched_with_warnings':'matched';
 }catch(e){await c.query('ROLLBACK').catch(()=>{});report.status='failed';report.error={message:e.message,code:e.code};process.exitCode=1;}
 finally{fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({status:report.status,months:report.months.map(x=>({month:x.month,operations:x.summary.operaciones_fuente,groups:x.comparison.length})),warnings:report.warnings,artifacts:dir,error:report.error}));await c.end().catch(()=>{});}
})();
