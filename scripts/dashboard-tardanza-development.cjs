// Contrato propio y proyección de asistencia. Pruebas siempre revertidas; --apply instala SQL108.
const fs=require('node:fs');
const assert=require('node:assert/strict');
const path=require('node:path');
const {connection,artifactDir}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const client=connection(process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const base='backend/backend_implementacion/';
function definition(file) {
  const src=fs.readFileSync(base+file,'utf8');const start=src.indexOf('CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_datos(');
  const p=src.slice(start),m=p.match(/\bAS\s+(\$\w*\$)/i),a=m.index+m[0].length,b=p.indexOf(m[1]+';',a);
  return {sql:p.slice(0,b+m[1].length+1),body:p.slice(a,b).replace(/\r\n/g,'\n').trim()};
}
const newer=definition('108.compensaciones_dashboard_tardanza.sql');
const older=definition('107.compensaciones_periodo_automatico.sql');
async function run() {
  await client.connect();
  try {
    assert.equal((await client.query('SELECT system_identifier::text FROM pg_control_system()')).rows[0].system_identifier,'7666007964130682852');
    const installed=(await client.query("SELECT prosrc,pg_get_functiondef(oid) definition FROM pg_proc WHERE oid='public.f_private_compensacion_mis_bonos_datos(date,text)'::regprocedure")).rows[0];
    assert.ok([older.body,newer.body].includes(installed.prosrc.replace(/\r\n/g,'\n').trim()),'no sobrescribir una versión distinta de SQL107/108');
    const user=(await client.query(`SELECT c.id,u.auth_user_id FROM public.tb_compensacion_colaborador c
      JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE u.id_rol=4 AND u.auth_user_id IS NOT NULL
      AND ($1::text IS NULL OR c.numero_documento=$1) AND EXISTS(SELECT 1 FROM public.tb_asistencia_jornada a WHERE a.id_colaborador=c.id)
      ORDER BY c.id LIMIT 1`,[process.env.COMPENSACION_TEST_DOCUMENTO || null])).rows[0];
    assert.ok(user,'se necesita un ATC con asistencia propia');
    const checks=[];
    let report;
    await client.query('BEGIN');
    try {
      await client.query(newer.sql);
      const month=(await client.query("SELECT date_trunc('month',now() AT TIME ZONE 'America/Lima')::date::text mes")).rows[0].mes;
      const source=(await client.query(`SELECT id::text,fecha::text,entrada_programada,entrada_real FROM public.tb_asistencia_jornada
        WHERE id_colaborador=$1 AND fecha >= $2::date AND fecha < $2::date+interval '1 month'`,[user.id,month])).rows;
      const query=async(name,extra={})=>(await client.query(`SELECT public.${name}(p_mes=>$1::date,p_vista=>'SEGUIMIENTO',p_concepto=>'PENALIDAD_TARDANZA',p_pagina=>$2::integer,p_tamano=>100,p_desde=>$3::date,p_hasta=>$4::date,p_estado=>NULL::text,p_criterio=>NULL::text${name.endsWith('_detalle')?'':',p_tipo=>NULL::text'}) result`,
        [month,extra.page || 1,extra.day || null,extra.day || null])).rows[0].result;
      await client.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[user.auth_user_id,JSON.stringify({sub:user.auth_user_id,role:'authenticated'})]);
      await client.query('SET LOCAL ROLE authenticated');
      const summary=await query('f_get_compensacion_mis_bonos_descuentos');
      const detail=await query('f_get_compensacion_mis_bonos_descuentos_detalle');
      assert.ok(detail.total>0 && detail.total<=100,'fixture con tardanzas');
      const total=summary.items.find(x=>x.codigo==='PENALIDAD_TARDANZA');
      assert.equal(detail.items.reduce((n,x)=>n+Number(x.minutos_tardanza),0),Number(total.cantidad));
      assert.equal(detail.items.reduce((n,x)=>n+Math.round(Number(x.importe)*100),0),Math.round(Number(total.importe)*100));
      checks.push('minutos e importe del detalle concilian con el resumen');
      for(const r of detail.items) {
        const id=r.clave.split(':')[1],a=source.find(x=>x.id===id);
        assert.ok(a,'solo jornadas propias');
        assert.equal(r.fecha,a.fecha);
        assert.equal(r.fecha_filtro,a.fecha);
        assert.equal(new Date(r.entrada_programada).getTime(),a.entrada_programada?.getTime());
        assert.equal(new Date(r.entrada_real).getTime(),a.entrada_real?.getTime());
        assert.ok(Number.isFinite(r.tarifa));
        for(const key of ['datos_origen','simulacion','regla_snapshot','sueldo_mensual']) assert.ok(!(key in r));
      }
      checks.push('fecha y marcaciones reales por jornada, propias y en proyección limitada');
      const day=detail.items[0].fecha;
      const filtered=await query('f_get_compensacion_mis_bonos_descuentos_detalle',{day});
      const filteredSummary=await query('f_get_compensacion_mis_bonos_descuentos',{day});
      assert.ok(filtered.total>0);
      assert.ok(filtered.items.every(r=>r.fecha===day));
      assert.equal(filtered.items.reduce((n,r)=>n+Number(r.minutos_tardanza),0),Number(filteredSummary.items.find(r=>r.codigo==='PENALIDAD_TARDANZA').cantidad));
      checks.push('filtro diario idéntico en resumen y detalle, antes de paginar');
      const second=await query('f_get_compensacion_mis_bonos_descuentos_detalle',{page:2});
      assert.equal(second.total,detail.total);assert.equal(second.items.length,0);
      checks.push('paginación remota conserva total');
      await client.query('RESET ROLE');
      // Ejercita el bloque real con snapshot: nunca sustituye horas históricas por horas actuales.
      const a=source[0];
      const projection=newer.body.slice(newer.body.indexOf(' SELECT coalesce(jsonb_agg(r || CASE'),newer.body.indexOf(' -- Proyectar campos operativos'));
      const projected=async(view,id,origin)=>{
        const records=[{codigo:'PENALIDAD_TARDANZA',origen:'ASISTENCIA',clave:'fixture',cantidad:10,importe:5,fecha:'2025-12-01'}];
        const lines=[{clave_origen:'fixture',id_jornada:id,tarifa:0.5,datos_origen:origin}];
        await client.query(`CREATE OR REPLACE FUNCTION pg_temp.proyectar(registros jsonb,lineas jsonb,col bigint,p_vista text)
          RETURNS jsonb LANGUAGE plpgsql AS $fixture$ BEGIN ${projection} RETURN registros; END; $fixture$;`);
        return (await client.query('SELECT pg_temp.proyectar($1::jsonb,$2::jsonb,$3,$4) result',[JSON.stringify(records),JSON.stringify(lines),user.id,view])).rows[0].result[0];
      };
      await client.query('CREATE TEMP TABLE activar_schema_temporal (id int) ON COMMIT DROP');
      const frozen=await projected('LIQUIDADO',a.id,{fecha:'2025-12-03',entrada_programada:'2025-12-03T14:00:00Z',entrada_real:'2025-12-03T14:15:00Z'});
      assert.equal(frozen.fecha,'2025-12-03');assert.equal(frozen.entrada_real,'2025-12-03T14:15:00Z');assert.equal(frozen.importe,5);
      const absent=await projected('LIQUIDADO',a.id,{fecha:'2025-12-03'});
      assert.equal(absent.entrada_real,null);assert.equal(absent.entrada_programada,null);
      checks.push('liquidado respeta snapshot; horarios ausentes permanecen nulos');
      const foreign=(await client.query('SELECT id FROM public.tb_asistencia_jornada WHERE id_colaborador<>$1 LIMIT 1',[user.id])).rows[0];
      assert.ok(foreign);
      const hidden=await projected('SEGUIMIENTO',foreign.id,{});
      assert.equal(hidden.entrada_real,null);assert.equal(hidden.entrada_programada,null);
      checks.push('un ID de jornada ajena no revela sus marcaciones');
      report={checks:checks.length,results:checks,days:detail.total,minutes:Number(total.cantidad),amount:Number(total.importe),fixturesRolledBack:true};
    } finally { await client.query('ROLLBACK'); }
    if(process.argv.includes('--apply')) {
      const dir=artifactDir('dashboard-tardanza');
      fs.writeFileSync(path.join(dir,'funcion-previa.sql'),installed.definition);
      try {await client.query('BEGIN');await client.query(newer.sql);await client.query('COMMIT');}
      catch(error){await client.query('ROLLBACK');throw error;}
      report.installed='development';fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    }
    console.log(JSON.stringify(report,null,2));
  } finally {await client.end();}
}
run().catch(error=>{console.error(error.message);process.exitCode=1;});
