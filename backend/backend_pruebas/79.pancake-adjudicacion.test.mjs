import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { tmpdir } from 'node:os';
import { pathToFileURL } from 'node:url';
import { before, after, test } from 'node:test';
import assert from 'node:assert/strict';
const { PGlite } = await import(pathToFileURL(process.env.PGLITE_MODULE || resolve(tmpdir(),'codex-facturacion-auditoria-test/node_modules/@electric-sql/pglite/dist/index.js')));
const db=new PGlite();
const q=async(sql,args=[]) => (await db.query(sql,args)).rows[0]?.v;
const sql=await readFile('backend/backend_implementacion/79.compensaciones_pancake_adjudicacion.sql','utf8');
const map={conversacion:'id',usuario:'agent',fecha:'completed',efectiva:'status',valor_efectiva:'done'};
const actor=id=>q("SELECT set_config('test.actor',$1,false) v",[String(id)]);
const configure=mes=>q('SELECT f_post_compensacion_pancake_configurar($1,ARRAY[\'page\'],$2) v',[mes,JSON.stringify([2,3,4].map(id=>({pagina:'page',usuario_externo:`u${id}`,id_colaborador:id})))]);
const original=(id,mes='2025-01-01',agent='u2',status='done')=>JSON.stringify([{id,agent,status,completed:mes+'T10:00:00-05:00'}]);
const imp=(raw,mes='2025-01-01',m=map)=>q("SELECT f_post_compensacion_pancake_importar($1,'page','real-export.json',$2,$3,'Exportación revisada por administrador') v",[mes,raw,JSON.stringify(m)]);
const cert=mes=>q("SELECT f_post_compensacion_pancake_certificar($1,'Cobertura total y ausencia de páginas o conversaciones omitidas verificada') v",[mes]);
const rank=(mes='2025-01-01',criterion='ATENCIONES')=>q('SELECT f_get_compensacion_mes_ranking($1,$2) v',[mes,criterion]);
const award=(r)=>q("SELECT f_post_compensacion_mes_adjudicar($1,$2,$3,'Validación mensual independiente') v",[r.periodo,r.criterio,r.version]);
before(async()=>{
 await db.exec(`CREATE ROLE anon; CREATE ROLE authenticated; CREATE SCHEMA auth;
 CREATE TABLE tb_usuario(id bigint PRIMARY KEY,id_rol bigint); INSERT INTO tb_usuario VALUES(1,1),(2,4),(3,4),(4,4),(5,3);
 CREATE TABLE tb_estado(id bigint,nombre text); INSERT INTO tb_estado VALUES(1,'ACTIVO');
 CREATE TABLE tb_compensacion_colaborador(id bigint PRIMARY KEY,id_usuario bigint,nombre_completo text,id_estado bigint,fecha_ingreso date,fecha_cese date);
 INSERT INTO tb_compensacion_colaborador SELECT i,i,'ATC '||i,1,'2020-01-01',NULL FROM generate_series(2,4) i;
 CREATE TABLE tb_compensacion_cargo(id bigint,codigo text); INSERT INTO tb_compensacion_cargo VALUES(1,'ATENCION_CLIENTE');
 CREATE TABLE tb_compensacion_asignacion(id bigint,id_colaborador bigint,id_sucursal bigint,id_cargo bigint,id_estado bigint,fecha_inicio date,fecha_fin date);
 INSERT INTO tb_compensacion_asignacion SELECT i,i,i,1,1,'2020-01-01',NULL FROM generate_series(2,4) i;
 CREATE TABLE tb_compensacion_periodo(id bigint,periodo date,estado_periodo text);
 INSERT INTO tb_compensacion_periodo SELECT i,('2025-01-01'::date+(i-1)*interval '1 month')::date,'ABIERTO' FROM generate_series(1,12) i;
 CREATE TABLE tb_compensacion_liquidacion(id_periodo bigint,estado_liquidacion text);
 CREATE TABLE tb_asistencia_jornada(id bigint);
 CREATE TABLE eligibility(id bigint PRIMARY KEY,estado text); INSERT INTO eligibility VALUES(2,'CONSERVA'),(3,'CONSERVA'),(4,'CONSERVA');
 CREATE FUNCTION f_private_compensacion_contexto(text,text) RETURNS jsonb LANGUAGE sql AS $$ SELECT jsonb_build_object('id_usuario',current_setting('test.actor'),'es_super_admin',false) $$;
 CREATE FUNCTION f_private_compensacion_puntualidad_mes(date,bigint) RETURNS jsonb LANGUAGE sql AS $$ SELECT jsonb_build_object('estado',estado) FROM eligibility WHERE id=$2 $$;
 CREATE TABLE tb_compensacion_concepto(id bigint,codigo text); INSERT INTO tb_compensacion_concepto VALUES(1,'BONO_COLABORADOR_ATENCIONES'),(2,'BONO_COLABORADOR_CALIFICACIONES');
 CREATE TABLE tb_compensacion_evento_tipo(id bigint,codigo text,id_concepto bigint); INSERT INTO tb_compensacion_evento_tipo VALUES(1,'COLABORADOR_MES_ATENCIONES',1),(2,'COLABORADOR_MES_CALIFICACIONES',2),(3,'CALIFICACION_PRESENCIAL',NULL),(4,'OTRO',NULL);
 CREATE TABLE tb_compensacion_evento(id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,id_tipo_evento bigint,id_colaborador_beneficiario bigint,id_sucursal_origen bigint,fecha_evento timestamptz,periodo_imputacion date,fuente text,clave_origen text,titulo text,descripcion text,datos jsonb DEFAULT '{}',evidencia jsonb,criterios_validacion_snapshot jsonb DEFAULT '{}',estado_evento text,base_calculo numeric,cantidad numeric,tarifa_aplicada numeric,importe_aprobado numeric,id_usuario_registra bigint);
 CREATE TABLE tb_compensacion_evento_revision(id_evento bigint,numero_paso int,etapa text,decision text,comentario text,id_usuario_revisor bigint,datos_decision jsonb);
 CREATE TABLE tb_compensacion_evento_referencia(id_evento bigint,id_operacion bigint,tipo_referencia text);
 CREATE TABLE paid(id bigint PRIMARY KEY,pagada boolean);
 CREATE FUNCTION f_private_compensacion_calificacion_operacion(bigint) RETURNS jsonb LANGUAGE sql AS $$ SELECT jsonb_build_object('raiz',id,'pagada',pagada) FROM paid WHERE id=$1 AND pagada $$;
 CREATE FUNCTION f_private_compensacion_calificacion_valida(jsonb,text,bigint,jsonb) RETURNS boolean LANGUAGE sql AS $$ SELECT coalesce($1->>'estrellas' IN('4','5'),false) $$;
 `);
 await db.exec(sql);
 await actor(1);
});
after(()=>db.close());
test('ACL: ATC y jefe no importan/rankean; tablas sin acceso directo',async()=>{
 for(const id of [2,5]) {await actor(id); await assert.rejects(rank(),/Solo Administración/); await assert.rejects(configure('2025-01-01'),/Solo Administración/);}
 await actor(1);
 assert.equal(await q("SELECT has_table_privilege('authenticated','tb_compensacion_pancake_importacion','SELECT') v"),false);
});
test('fuente ausente no elige ganador',async()=>{assert.equal((await rank()).estado,'SIN_FUENTE');});
test('ATC consulta solo estado de fuente, sin ranking ni datos de otros usuarios',async()=>{
 await actor(2);
 assert.equal((await q("SELECT f_get_compensacion_pancake_estado('2025-01-01') v")).estado,'SIN_FUENTE');
 assert.equal(await q("SELECT has_function_privilege('anon','f_get_compensacion_pancake_estado(date)','EXECUTE') v"),false);
 await actor(1);
});
test('importación: originales, identidad, zona y periodo obligatorios',async()=>{
 await configure('2025-01-01');
 await assert.rejects(imp(original('bad','2025-01-01','unknown')),/no vinculada/);
 await assert.rejects(imp(original('bad').replace('-05:00','')),/zona/);
 await assert.rejects(imp(original('bad','2025-02-01')),/fuera del mes/);
 await assert.rejects(imp(original('bad'),'2025-01-01',{...map,valor_efectiva:''}),/mapeo/);
 assert.equal(await q('SELECT count(*)::int v FROM tb_compensacion_pancake_importacion'),0);
});
test('dedup exacto; reasignación o cambio de estado se rechaza atómicamente',async()=>{
 const raw=original('conv1'); await imp(raw);
 assert.equal((await imp(raw)).idempotente,true);
 assert.equal((await imp(JSON.stringify(JSON.parse(raw)), '2025-01-01')).idempotente,true);
 await assert.rejects(imp(original('conv1','2025-01-01','u3')),/datos distintos/);
 await assert.rejects(imp(original('conv1','2025-01-01','u2','open')),/datos distintos/);
 assert.equal(await q('SELECT count(*)::int v FROM tb_compensacion_pancake_conversacion'),1);
});
test('CSV original: BOM, CRLF, comillas, ceros iniciales y cabecera real',async()=>{
 const csv='\ufeffID;Asesor;Fecha;Estado;Nota\r\n0007;u2;2025-04-02T09:00:00-05:00;efectiva;"Cliente; dijo ""sí""\r\nsegunda línea"\r\n';
 const parsed=await q("SELECT f_private_compensacion_pancake_csv($1,';') v",[csv]);
 assert.equal(parsed[0].ID,'0007'); assert.equal(parsed[0].Nota,'Cliente; dijo "sí"\r\nsegunda línea');
 await configure('2025-04-01');
 await imp(csv,'2025-04-01',{formato:'CSV',separador:';',conversacion:'ID',usuario:'Asesor',fecha:'Fecha',efectiva:'Estado',valor_efectiva:'efectiva'});
 assert.equal((await q("SELECT jsonb_build_object('original',original) v FROM tb_compensacion_pancake_importacion WHERE periodo='2025-04-01'")).original,csv);
 await assert.rejects(q("SELECT f_private_compensacion_pancake_csv('a,a\n1,2',',') v"),/repetidas/);
 await assert.rejects(q("SELECT f_private_compensacion_pancake_csv('a,b\n\"unfinished',',') v"),/sin cerrar/);
});
test('solo efectivas; tres empates reparten 33.34/33.33/33.33; no premio manual',async()=>{
 await imp(original('conv2','2025-01-01','u3')); await imp(original('conv3','2025-01-01','u4'));
 await imp(original('ignored','2025-01-01','u2','open')); await cert('2025-01-01');
 const r=await rank(); assert.equal(r.estado,'LISTO'); assert.deepEqual(r.candidatos.map(x=>x.atenciones),[1,1,1]);
 await assert.rejects(db.exec("INSERT INTO tb_compensacion_evento(id_tipo_evento,periodo_imputacion) VALUES(1,'2025-01-01')"),/no premio manual/);
 const result=await award(r); assert.equal(result.total_centimos,10000);
 assert.deepEqual((await db.query('SELECT centimos FROM tb_compensacion_mes_premio ORDER BY id_colaborador')).rows.map(x=>x.centimos),[3334,3333,3333]);
 assert.equal((await award(r)).idempotente,true);
 await assert.rejects(imp(original('late')),/congelada/);
 await assert.rejects(db.exec('UPDATE tb_compensacion_evento SET importe_aprobado=100 WHERE id_tipo_evento=1'),/certificada/);
 await assert.rejects(db.exec('UPDATE tb_compensacion_evento SET id_tipo_evento=4 WHERE id_tipo_evento=1'),/No se cambia/);
});
test('dos bolsas independientes, estrellas válidas y desempate presencial único',async()=>{
 await db.exec(`INSERT INTO paid VALUES(10,true),(11,true),(12,false);
 INSERT INTO tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,periodo_imputacion,estado_evento,datos) VALUES
 (3,2,'2025-01-01','APROBADO','{"estrellas":5}'),(3,3,'2025-01-01','APROBADO','{"estrellas":4}'),(3,4,'2025-01-01','APROBADO','{"estrellas":5}');
 INSERT INTO tb_compensacion_evento_referencia SELECT id,CASE id_colaborador_beneficiario WHEN 2 THEN 10 WHEN 3 THEN 11 ELSE 12 END,'OPERACION' FROM tb_compensacion_evento WHERE id_tipo_evento=3;
 INSERT INTO tb_compensacion_evento_referencia SELECT id,11,'OPERACION' FROM tb_compensacion_evento WHERE id_tipo_evento=3 AND id_colaborador_beneficiario=2;`);
 const r=await rank('2025-01-01','CALIFICACIONES'); assert.equal(r.candidatos[0].presenciales,2);
 assert.equal(r.candidatos[2].calificaciones,0); await award(r);
 assert.equal(await q('SELECT sum(centimos)::int v FROM tb_compensacion_mes_premio'),20000);
});
test('versionado evita adjudicar un ranking viejo; disciplina pendiente no es cero',async()=>{
 await configure('2025-02-01'); await imp(original('feb','2025-02-01'),'2025-02-01'); await cert('2025-02-01');
 const r=await rank('2025-02-01');
 await db.exec("UPDATE eligibility SET estado='REVISAR' WHERE id=3");
 assert.equal((await rank('2025-02-01')).estado,'EN_REVISION'); await assert.rejects(award(r),/Fuentes pendientes/);
 await db.exec("UPDATE eligibility SET estado='PERDIDO' WHERE id=3");
 const next=await rank('2025-02-01'); assert.equal(next.estado,'LISTO'); await assert.rejects(award(r),/versión cambió/);
 await db.exec("UPDATE eligibility SET estado='CONSERVA' WHERE id=3");
});
test('cierre y nómina aprobada impiden importar/certificar/adjudicar',async()=>{
 await db.exec("UPDATE tb_compensacion_periodo SET estado_periodo='CERRADO' WHERE periodo='2025-02-01'");
 await assert.rejects(cert('2025-02-01'),/cerrado/);
 await assert.rejects(award(await rank('2025-02-01')),/cerrado/);
 await db.exec("INSERT INTO tb_compensacion_liquidacion VALUES(3,'APROBADA')");
 await assert.rejects(configure('2025-03-01'),/liquidación aprobada/);
});
test('una conversación nunca vuelve a premiarse por cambiar de mes o por duplicar archivo',async()=>{
 await configure('2025-05-01');
 await assert.rejects(imp(original('conv1','2025-05-01'),'2025-05-01'),/datos distintos/);
 assert.equal(await q("SELECT count(*)::int v FROM tb_compensacion_pancake_importacion WHERE periodo='2025-05-01'"),0);
});
test('reimportar limpia certificación; mes en curso nunca se adjudica',async()=>{
 const mes=new Intl.DateTimeFormat('sv-SE',{timeZone:'America/Lima'}).format(new Date()).slice(0,7)+'-01';
 await db.query("INSERT INTO tb_compensacion_periodo VALUES(99,$1,'ABIERTO')",[mes]);
 await configure(mes);
 await assert.rejects(cert(mes),/fin del mes/);
 await configure('2025-06-01'); await imp(original('jun','2025-06-01'),'2025-06-01'); await cert('2025-06-01');
 assert.equal((await rank('2025-06-01')).certificada,true);
 await imp(original('jun2','2025-06-01'),'2025-06-01'); assert.equal((await rank('2025-06-01')).certificada,false);
});

test('Calificaciones usa fuente propia sin inventar ni exigir conversaciones Pancake',async()=>{
 const r=await rank('2025-07-01','CALIFICACIONES');
 assert.equal(r.estado,'SIN_CANDIDATOS');
 assert.equal((await rank('2025-07-01','ATENCIONES')).estado,'SIN_FUENTE');
});
