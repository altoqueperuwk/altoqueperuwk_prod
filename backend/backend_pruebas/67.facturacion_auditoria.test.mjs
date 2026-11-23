// PostgreSQL aislado en memoria. Nunca conecta a Supabase ni usa credenciales.
// npm install --prefix <directorio-temporal> @electric-sql/pglite
// node --test backend/backend_pruebas/67.facturacion_auditoria.test.mjs
// Override opcional: PGLITE_MODULE=<ruta absoluta a dist/index.js>.
import { access, readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { resolve, dirname } from 'node:path';
import { before, after, test } from 'node:test';
import assert from 'node:assert/strict';
// Runtime propio ya instalado: no requiere modificar package.json/package-lock.
const runtime = process.env.PGLITE_MODULE || resolve(tmpdir(), 'codex-facturacion-auditoria-test/node_modules/@electric-sql/pglite/dist/index.js');
try { await access(runtime); }
catch { throw new Error(`No se encuentra PGlite en ${runtime}. Ejecuta: npm install --prefix "${resolve(tmpdir(), 'codex-facturacion-auditoria-test')}" --no-audit --no-fund @electric-sql/pglite; o define PGLITE_MODULE con la ruta absoluta a dist/index.js.`); }
const { PGlite } = await import(pathToFileURL(runtime).href);
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..', 'backend_implementacion');
const source = async name => readFile(resolve(root, name), 'utf8');
const db = new PGlite();
const val = async (sql, args = []) => (await db.query(sql, args)).rows[0]?.v;
const actor = id => db.query("SELECT set_config('test.actor',$1,false)", [String(id)]);
const save = async ({ tipo = 'OPERACION_EXTRA', dni = '12345678', codigo = 'EXT-1', evidencia = 'voucher externo', descripcion = 'Hallazgo', error = null, op = null, id = null, key = '00000000-0000-4000-8000-000000000001' } = {}) =>
    val('SELECT f_post_compensacion_facturacion_auditoria_guardar($1::varchar,$2::varchar,$3::varchar,$4::varchar,$5::text,$6::varchar,$7::bigint,$8::bigint,$9::uuid) v', [tipo, dni, codigo, evidencia, descripcion, error, op, id, key]);
const review = (id, decision = 'APROBADO') => val('SELECT f_post_compensacion_facturacion_auditoria_resolver($1::bigint,$2::varchar,$3::text) v', [id, decision, 'Revision independiente']);
let extra;
before(async () => {
    await db.exec('CREATE ROLE anon; CREATE ROLE authenticated; CREATE SCHEMA auth;');
    // Usa las columnas reales de los archivos del proyecto, sin FKs ni semillas.
    // Las restricciones economicas/estado/referencias de 18 se conservan abajo.
    const files = await Promise.all(['17.compensaciones_personal_configuracion.sql', '18.compensaciones_asistencia_evidencias.sql', '19.compensaciones_liquidaciones_cierres_reportes.sql', '03.operacion_proceso_y_excel.sql'].map(source));
    for (const table of ['tb_compensacion_cargo', 'tb_compensacion_asignacion', 'tb_compensacion_colaborador', 'tb_compensacion_concepto', 'tb_compensacion_regla', 'tb_compensacion_evento_tipo', 'tb_compensacion_evento', 'tb_compensacion_evento_revision', 'tb_compensacion_evento_referencia', 'tb_compensacion_periodo', 'tb_operacion_proceso']) {
        const match = files.join('\n').match(new RegExp(`CREATE TABLE IF NOT EXISTS public\\.${table} \\(([\\s\\S]*?)\\n\\);`));
        assert.ok(match, table);
        const columns = match[1].split(/\s+CONSTRAINT /)[0].trim().replace(/,\s*$/, '').replaceAll(' NOT NULL', '');
        await db.exec(`CREATE TABLE public.${table} (${columns}, PRIMARY KEY(id));`);
    }
    await db.exec(`
      CREATE TABLE tb_usuario(id bigint PRIMARY KEY,id_rol bigint);
      CREATE TABLE tb_estado(id bigint PRIMARY KEY,nombre varchar);
      CREATE TABLE tb_permiso_menu(id bigint PRIMARY KEY,ruta varchar,id_estado bigint);
      CREATE TABLE tb_permiso_usuario(id_usuario bigint,id_permiso_menu bigint,id_estado bigint);
      CREATE TABLE tb_cliente(id bigint PRIMARY KEY,numero_documento varchar);
      CREATE TABLE tb_operacion_proceso_eliminada(id_operacion_proceso bigint);
      CREATE TABLE tb_operacion_caja(id_operacion_proceso bigint,tipo_origen varchar,tipo_movimiento varchar,monto_ingreso numeric,fecha_registro timestamptz);
      CREATE UNIQUE INDEX ON tb_compensacion_evento(fuente,clave_origen) WHERE clave_origen IS NOT NULL;
      CREATE UNIQUE INDEX ON tb_compensacion_evento_referencia(id_evento,id_operacion) WHERE id_operacion IS NOT NULL;
      CREATE UNIQUE INDEX ON tb_compensacion_evento_revision(id_evento,numero_paso);
      ALTER TABLE tb_compensacion_evento ADD CHECK(estado_evento NOT IN('APROBADO','LIQUIDADO') OR importe_aprobado IS NOT NULL);
      INSERT INTO tb_estado VALUES(1,'ACTIVO'); INSERT INTO tb_usuario VALUES(19,5),(1,1),(20,5),(3,3),(21,3);
      INSERT INTO tb_permiso_menu VALUES(1,'/operaciones/bcp',1),(2,'/operaciones/pos',1),(3,'/operaciones/pagodeuda',1);
      INSERT INTO tb_permiso_usuario SELECT u,m,1 FROM unnest(ARRAY[19,20]) u CROSS JOIN unnest(ARRAY[1,2,3]) m;
      INSERT INTO tb_cliente VALUES(7,'12345678'),(8,'87654321');
      INSERT INTO tb_compensacion_colaborador(id,id_usuario,nombre_completo) OVERRIDING SYSTEM VALUE VALUES(18,19,'Facturacion'),(20,20,'Otra Facturacion'),(1,1,'Admin');
      INSERT INTO tb_compensacion_cargo(id,codigo,id_estado) OVERRIDING SYSTEM VALUE VALUES(5,'FACTURACION',1);
      INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_plan,id_estado,fecha_inicio) OVERRIDING SYSTEM VALUE VALUES(1,18,5,9,1,1,'2020-01-01'),(2,20,5,9,1,1,'2020-01-01');
      INSERT INTO tb_compensacion_concepto(id,codigo,nombre,categoria,naturaleza) OVERRIDING SYSTEM VALUE VALUES(1,'BONO_DETECCION_ERROR_PAGO','Error','BONO','INGRESO'),(2,'BONO_OPERACION_EXTRA','Extra','BONO','INGRESO');
      INSERT INTO tb_compensacion_evento_tipo(id,codigo,nombre,categoria,id_concepto,id_estado) OVERRIDING SYSTEM VALUE VALUES(1,'DETECCION_ERROR_PAGO','Error','AUDITORIA_PAGO',1,1),(2,'OPERACION_EXTRA','Extra','AUDITORIA_PAGO',2,1);
      INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,id_cargo,tipo_calculo,monto,id_estado,prioridad) OVERRIDING SYSTEM VALUE VALUES(1,1,1,5,'POR_UNIDAD',20,1,1),(2,1,2,5,'POR_UNIDAD',0.20,1,1);
      INSERT INTO tb_compensacion_periodo(id,periodo,estado_periodo) OVERRIDING SYSTEM VALUE VALUES(1,date_trunc('month',now() AT TIME ZONE 'America/Lima')::date,'ABIERTO');
      INSERT INTO tb_operacion_proceso(id,id_cliente,dni_cliente,nombre_cliente,tipo_servicio,nombre_estado,monto_deposito_cliente,fecha_registro) OVERRIDING SYSTEM VALUE VALUES(100,7,'12345678','Cliente','EFECTIVIZACION','PAGADO',100,now()-interval '1 day'),(101,7,'12345678','Cliente','POS','PENDIENTE',200,now()-interval '1 day'),(102,7,'12345678','Cliente','PAGO DEUDA','PENDIENTE',100,now()-interval '1 day'),(103,7,'12345678','Cliente','PAGO DEUDA','PENDIENTE',100,now()-interval '1 day');
      UPDATE tb_operacion_proceso SET id_operacion_padre=102,tipo_flujo_pago_deuda='BANCO' WHERE id=103;
      UPDATE tb_operacion_proceso SET codigo_operacion_deposito_cliente=' EXISTE-1 ' WHERE id=100;
      UPDATE tb_operacion_proceso SET ruta_origen='bcp' WHERE tipo_servicio='EFECTIVIZACION';
      CREATE FUNCTION f_private_compensacion_contexto(varchar,varchar) RETURNS jsonb LANGUAGE plpgsql AS $$
      DECLARE u bigint:=current_setting('test.actor')::bigint; BEGIN
        IF u NOT IN(1,19,20,3,21) THEN RAISE EXCEPTION 'Usuario no permitido'; END IF;
        RETURN jsonb_build_object('id_usuario',u,'id_colaborador',CASE WHEN u=19 THEN 18 ELSE u END,'es_super_admin',u IN(1,21),'alcance',CASE WHEN u IN(1,21) THEN 'GLOBAL' ELSE 'PROPIO' END);
      END $$;
      CREATE FUNCTION f_private_compensacion_reglas_colaborador_fecha(bigint,date,bigint) RETURNS SETOF tb_compensacion_regla LANGUAGE sql AS $$ SELECT * FROM tb_compensacion_regla $$;
    `);
    const tariff = (await source('27.compensaciones_evidencias_funciones.sql')).match(/CREATE OR REPLACE FUNCTION public\.f_private_compensacion_evento_tarifa_registro\([\s\S]*?\$\$;/)[0];
    await db.exec(tariff);
    await db.exec((await source('57.compensaciones_cliente_nuevo_operacion_final.sql')).split('NOTIFY')[0]);
    await db.exec(await source('67.compensaciones_facturacion_auditoria.sql'));
});
after(() => db.close());
test('consulta y vinculacion respetan el permiso bancario; administracion conserva revision global', async () => {
    await actor(19);
    await db.exec('UPDATE tb_permiso_usuario SET id_estado=999 WHERE id_usuario=19 AND id_permiso_menu=1');
    assert.equal(await val("SELECT f_private_compensacion_facturacion_auditoria_operacion(100,'12345678') v"), null);
    const listado = await val("SELECT f_get_compensacion_facturacion_auditoria_operaciones('12345678') v");
    assert.ok(!listado.items.some(row => row.id===100));
    await assert.rejects(save({tipo:'DETECCION_ERROR_PAGO',error:'MONTO',op:100,key:'00000000-0000-4000-8000-000000000099'}), /Operacion inexistente/);
    await actor(1);
    assert.equal((await val("SELECT f_private_compensacion_facturacion_auditoria_operacion(100,'12345678') v")).id,100);
    await db.exec('UPDATE tb_permiso_usuario SET id_estado=1 WHERE id_usuario=19 AND id_permiso_menu=1');
});
test('rol 5 propio con asignacion, sin sede en usuario; rol 3 denegado', async () => {
    await actor(19);
    const ctx = await val('SELECT f_get_compensacion_facturacion_auditoria_contexto() v');
    assert.equal(ctx.id_colaborador,18); assert.equal(ctx.es_admin,false); assert.equal(ctx.id_asignacion,1);
    await actor(3); await assert.rejects(val('SELECT f_get_compensacion_facturacion_auditoria_contexto() v'), /Solo Facturacion/);
    await actor(21); assert.equal((await val('SELECT f_get_compensacion_facturacion_auditoria_contexto() v')).es_admin,true);
});
test('consulta DNI exacto, hojas reales y estados pagado/pendiente', async () => {
    await actor(19);
    await assert.rejects(val("SELECT f_get_compensacion_facturacion_auditoria_operaciones('') v"), /DNI/);
    const result = await val("SELECT f_get_compensacion_facturacion_auditoria_operaciones('12345678') v");
    assert.deepEqual(result.items.map(o => o.id).sort(), [100,101,103]);
    assert.equal(result.items.find(o => o.id===100).pagada,true);
    assert.equal(result.items.find(o => o.id===101).pagada,false);
    assert.equal(await val("SELECT f_private_compensacion_facturacion_auditoria_operacion(100,'87654321') v"),null);
});
test('excluye cuotas de planes y conserva ACL privada', async () => {
    await db.exec("INSERT INTO tb_operacion_proceso(id,id_cliente,dni_cliente,tipo_servicio,nombre_estado) OVERRIDING SYSTEM VALUE VALUES(104,7,'12345678','CUOTA PLAN PAGOS','PAGADO');");
    assert.equal(await val("SELECT f_private_compensacion_facturacion_auditoria_operacion(104,'12345678') v"),null);
    assert.equal(await val("SELECT has_function_privilege('authenticated','f_private_compensacion_facturacion_auditoria_detalles(bigint,bigint)','EXECUTE') v"),false);
    assert.equal(await val("SELECT has_function_privilege('anon','f_get_compensacion_facturacion_auditoria_contexto()','EXECUTE') v"),false);
    assert.equal(await val("SELECT has_function_privilege('authenticated','f_get_compensacion_facturacion_auditoria_contexto()','EXECUTE') v"),true);
});
test('extra sin operacion pendiente, evidencia inmutable e idempotencia de solicitud', async () => {
    await actor(19);
    await assert.rejects(save({codigo:'ex iste-1'}), /ya tiene una operacion real/);
    extra=await save(); assert.equal(extra.estado_evento,'PENDIENTE'); assert.equal(extra.id_sucursal_origen,9);
    assert.equal(extra.importe_aprobado,null); assert.equal((await save()).id,extra.id);
    await assert.rejects(save({ descripcion:'Solicitud cambiada' }), /clave/);
    await assert.rejects(save({ key:'00000000-0000-4000-8000-000000000002' }), /Comprobante ya/);
    await assert.rejects(save({id:extra.id,evidencia:'Cambio posterior'}), /inmutables/);
    await assert.rejects(review(extra.id), /Solo Facturacion/);
    await actor(20); await assert.rejects(save({ id:extra.id }), /Solo puedes editar/);
});
test('admin no aprueba sin vinculo ni puede vincular operacion anterior', async () => {
    await actor(1); await assert.rejects(review(extra.id), /Vincula/);
    await assert.rejects(save({ id:extra.id,op:100 }), /despues del reporte/);
    await db.exec("INSERT INTO tb_operacion_proceso(id,id_cliente,dni_cliente,nombre_cliente,tipo_servicio,nombre_estado,monto_deposito_cliente,fecha_registro) OVERRIDING SYSTEM VALUE VALUES(200,7,'12345678','Cliente','POS','PENDIENTE',100,statement_timestamp());");
    await db.exec("UPDATE tb_operacion_proceso SET codigo_operacion_deposito_cliente='OTRO' WHERE id=200;");
    await assert.rejects(save({id:extra.id,op:200}), /codigo.*coincidir/);
    await db.exec("UPDATE tb_operacion_proceso SET codigo_operacion_deposito_cliente='ext -1' WHERE id=200;");
    await save({id:extra.id,op:200});
    await db.exec("UPDATE tb_operacion_proceso SET codigo_operacion_deposito_cliente='CAMBIADO' WHERE id=200;");
    await assert.rejects(review(extra.id), /codigo.*coincidir/);
    await db.exec("UPDATE tb_operacion_proceso SET codigo_operacion_deposito_cliente='EXT-1' WHERE id=200;");
    // La matriz cambia despues del registro: se conserva S/ 0.20.
    await db.exec('UPDATE tb_compensacion_regla SET monto=99 WHERE id=2;');
    const approved=await review(extra.id); assert.equal(approved.importe_aprobado,0.2); assert.equal(approved.cantidad,1);
    await assert.rejects(review(extra.id), /pendientes/);
    const lines=(await db.query('SELECT f_private_compensacion_facturacion_auditoria_detalles(1,18) v')).rows.map(r=>r.v);
    assert.equal(lines.length,1); assert.equal(lines[0].importe,0.2); assert.equal(lines[0].id_evento,extra.id); assert.equal(lines[0].id_concepto,2);
});
test('deteccion monto/cuenta antes y despues de pago; solo admin remunera', async () => {
    for (const [op,error,moment] of [[100,'MONTO','DESPUES_PAGO'],[101,'CUENTA','ANTES_PAGO']]) {
        await actor(19);
        const report=await save({tipo:'DETECCION_ERROR_PAGO',codigo:null,error,op,key:`00000000-0000-4000-8000-${String(op).padStart(12,'0')}`});
        assert.equal(report.datos.momento_reporte,moment);
        await actor(1); const approved=await review(report.id); assert.equal(approved.importe_aprobado,20);
    }
    await actor(19);
    await assert.rejects(save({tipo:'DETECCION_ERROR_PAGO',codigo:null,error:'MONTO',op:100,key:'00000000-0000-4000-8000-000000000777'}),/ya reportada/);
});
test('bandeja propia vs admin global y bloqueo por cierre; no genera sanciones ni pagos', async () => {
    await actor(20);
    const own=await val("SELECT f_get_compensacion_facturacion_auditoria(current_date-31,current_date+1) v"); assert.equal(own.total,0);
    await actor(19); const pending=await save({codigo:'EXT-2',key:'00000000-0000-4000-8000-000000000003'});
    await actor(1); const global=await val("SELECT f_get_compensacion_facturacion_auditoria(current_date-31,current_date+1,'PENDIENTE') v"); assert.equal(global.total,1);
    await db.exec("UPDATE tb_compensacion_periodo SET estado_periodo='CERRADO';");
    await assert.rejects(review(pending.id,'RECHAZADO'), /cerrado/);
    const sql=await source('67.compensaciones_facturacion_auditoria.sql');
    assert.doesNotMatch(sql,/INSERT INTO public\.tb_(compensacion_incidencia|compensacion_pago|operacion_caja)/i);
});
