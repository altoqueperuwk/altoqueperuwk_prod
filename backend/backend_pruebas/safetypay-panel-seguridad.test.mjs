// PostgreSQL embebido en memoria. No importa clientes remotos ni credenciales.
// node --test backend/backend_pruebas/safetypay-panel-seguridad.test.mjs
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { after, before, test } from 'node:test';

const runtime = process.env.PGLITE_MODULE || resolve(tmpdir(), 'codex-facturacion-auditoria-test/node_modules/@electric-sql/pglite/dist/index.js');
const { PGlite } = await import(pathToFileURL(runtime).href);
const db = new PGlite();
const source = name => readFile(new URL(`../backend_implementacion/${name}`, import.meta.url), 'utf8');
const sql = await source('53.compensaciones_safetypay_panel_sede.sql');
const fn = (text, name) => {
    const match = text.match(new RegExp(`CREATE OR REPLACE FUNCTION public\\.${name}\\([\\s\\S]*?\\$\\$;`));
    assert.ok(match, name);
    return match[0];
};
const val = async (query, args = []) => (await db.query(query, args)).rows[0]?.v;
const actor = id => db.query("SELECT set_config('test.actor',$1,false)", [id == null ? '' : String(id)]);
const panel = (search = '', page = 1, size = 20, bank = '', code = '', risk = false, from = null, to = null) => val(
    'SELECT public.f_get_compensacion_atc_safetypay_panel($1::date,$2,$3,$4,$5,$6,$7,$8::date,$9::date) v',
    ['2026-10-01', search, bank, code, risk, page, size, from, to],
);

before(async () => {
    await db.exec(`
      CREATE ROLE anon; CREATE ROLE authenticated; CREATE SCHEMA auth;
      CREATE TABLE tb_estado(id bigint PRIMARY KEY,nombre text);
      CREATE TABLE tb_usuario(id bigint PRIMARY KEY,id_estado bigint,id_rol bigint,id_sucursal bigint,auth_user_id uuid,flag_super_admin boolean DEFAULT false);
      CREATE TABLE tb_compensacion_colaborador(id bigint PRIMARY KEY,id_usuario bigint,id_estado bigint,nombre_completo text);
      CREATE TABLE tb_compensacion_cargo(id bigint PRIMARY KEY,codigo text);
      CREATE TABLE tb_compensacion_asignacion(id bigint PRIMARY KEY,id_colaborador bigint,id_cargo bigint,id_sucursal bigint,id_plan bigint,id_estado bigint,fecha_inicio date,fecha_fin date);
      CREATE TABLE tb_sucursal(id bigint PRIMARY KEY,nombre text);
      CREATE TABLE tb_permiso_menu(id bigint PRIMARY KEY,ruta text,id_estado bigint);
      CREATE TABLE tb_permiso_usuario(id_usuario bigint,id_permiso_menu bigint,id_estado bigint);
      CREATE TABLE tb_compensacion_evento_tipo(id bigint PRIMARY KEY,codigo text,categoria text,id_estado bigint);
      CREATE TABLE tb_compensacion_evento(id bigint,id_tipo_evento bigint,id_colaborador_beneficiario bigint,periodo_imputacion date,estado_evento text,criterios_validacion_snapshot jsonb);
      CREATE TABLE tb_operacion_proceso(id bigint PRIMARY KEY,id_usuario bigint,id_cliente bigint,id_comunidad bigint,id_operacion_padre bigint,
        nombre_cliente text,dni_cliente text,numero_tarjeta text,nombre_banco_cliente text,nombre_comunidad text,monto_deposito_cliente numeric,
        codigo_operacion_deposito_cliente text,nombre_usuario text,fecha_deposito_cliente timestamptz,fecha_registro timestamptz,nombre_estado text,
        ruta_origen text,ruta_destino text,tipo_servicio text,fecha_pagado timestamptz);
      CREATE TABLE tb_compensacion_atencion(id bigint,id_operacion_raiz bigint,id_usuario_asesor bigint,estado text,operacion_snapshot jsonb);
      CREATE TABLE tb_operacion_proceso_eliminada(id_operacion_proceso bigint);
      CREATE TABLE tb_operacion_caja(id_operacion_proceso bigint,id_caja_cierre bigint,tipo_movimiento text);
      CREATE TABLE tb_cliente(id bigint PRIMARY KEY,tipo_documento bigint);
      CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$
        SELECT CASE WHEN nullif(current_setting('test.actor',true),'') IS NOT NULL
          THEN ('00000000-0000-0000-0000-'||lpad(current_setting('test.actor'),12,'0'))::uuid END
      $$;
      INSERT INTO tb_estado VALUES(1,'ACTIVO'),(2,'INACTIVO');
      INSERT INTO tb_sucursal VALUES(1,'Lince'),(2,'Surco');
      INSERT INTO tb_usuario(id,id_rol,id_sucursal,id_estado)
        VALUES(1,1,NULL,1),(11,4,1,1),(12,4,1,1),(13,4,2,1),(21,3,1,1),(22,3,2,1),
              (31,5,1,1),(32,6,1,1),(40,4,1,2),(41,4,1,1),(42,4,1,1),(43,4,1,1),(44,3,1,1),(45,4,1,1);
      UPDATE tb_usuario SET auth_user_id=('00000000-0000-0000-0000-'||lpad(id::text,12,'0'))::uuid;
      INSERT INTO tb_compensacion_colaborador SELECT id,id,CASE WHEN id=42 THEN 2 ELSE 1 END,
        CASE id WHEN 12 THEN 'OTRA ASESORA PRIVADA' WHEN 13 THEN 'OTRA SEDE PRIVADA' ELSE 'Asesor '||id END
        FROM tb_usuario WHERE id NOT IN(1,43);
      INSERT INTO tb_compensacion_cargo VALUES(1,'ATENCION_CLIENTE'),(3,'JEFE_TIENDA');
      INSERT INTO tb_compensacion_asignacion SELECT u.id,u.id,CASE WHEN u.id IN(21,22) THEN 3 ELSE 1 END,
        u.id_sucursal,1,1,'2020-01-01',NULL FROM tb_usuario u WHERE u.id NOT IN(1,43,45);
      INSERT INTO tb_permiso_menu VALUES(1,'/compensaciones/otros-bonos/meta_sede_safetypay',1);
      INSERT INTO tb_permiso_usuario SELECT id,1,1 FROM tb_usuario WHERE id<>41;
      INSERT INTO tb_compensacion_evento_tipo VALUES(1,'META_SEDE_SAFETYPAY','OTRO',1);
      INSERT INTO tb_cliente VALUES(1,1);
      INSERT INTO tb_operacion_proceso SELECT id,owner,1,1,NULL,'Cliente '||owner,
        CASE owner WHEN 11 THEN '11111111' WHEN 12 THEN '22222222' ELSE '33333333' END,
        CASE WHEN owner=11 THEN '4111 1111 1111 0007' ELSE '5555555555559876' END,
        CASE WHEN owner=11 THEN 'CMR' ELSE 'IBK' END,
        CASE WHEN owner=11 THEN 'ATK1' ELSE 'SECRETO' END,100,'OP-'||id,'Usuario '||owner,
        '2026-10-10 15:00Z','2026-10-10 15:00Z',CASE WHEN id=101 THEN 'PENDIENTE' ELSE 'PAGADO' END,
        'safetypay','safetypay','EFECTIVIZACION',CASE WHEN id=101 THEN NULL ELSE '2026-10-10 15:00Z'::timestamptz END
        FROM (SELECT n AS id,11 AS owner FROM generate_series(101,125) n
          UNION ALL SELECT n,12 FROM generate_series(201,225) n
          UNION ALL SELECT n,13 FROM generate_series(301,305) n) fixtures;
      INSERT INTO tb_compensacion_atencion SELECT id,id,id_usuario,'VIGENTE',
        jsonb_build_object('safetypay',jsonb_build_object('codigo_cliente','001234','banco',nombre_banco_cliente))
        FROM tb_operacion_proceso;
      -- Frontera del evaluador economico existente: solo esta dependencia es fixture.
      -- Incluye una clave privada para probar la proyeccion allowlist del panel.
      CREATE FUNCTION f_private_compensacion_meta_evaluar(bigint,bigint,date) RETURNS jsonb LANGUAGE sql STABLE AS $$
        SELECT jsonb_build_object('valor_meta',10000,'acumulado',sum(op.monto_deposito_cliente),
          'porcentaje',sum(op.monto_deposito_cliente)/100,'operaciones',count(*),'meta_heredada',false,
          'periodo_origen',$3,'miembros_privados','OTRA ASESORA PRIVADA')
        FROM tb_operacion_proceso op JOIN tb_compensacion_asignacion a ON a.id_colaborador=op.id_usuario
        WHERE a.id_sucursal=$2 AND op.fecha_pagado IS NOT NULL
      $$;
      CREATE FUNCTION f_private_compensacion_meta_sede_chats(bigint,date) RETURNS jsonb LANGUAGE sql STABLE AS $$
        SELECT '{"pendientes":0,"confirmados":0}'::jsonb
      $$;
    `);
    // Autorizacion real, incluidos usuario/menu activos y restriccion de Jefatura.
    for (const [file, name] of [
        ['01.core_catalogos_permisos.sql', 'f_private_compensacion_atc_ruta_permitida'],
        ['63.compensaciones_jefatura.sql', 'f_private_compensacion_jefatura_ruta_permitida'],
        ['66.compensaciones_facturacion.sql', 'f_private_compensacion_facturacion_ruta_permitida'],
        ['20.compensaciones_seguridad_personal_funciones.sql', 'f_private_compensacion_contexto'],
        ['48.compensaciones_safetypay_registro_atc.sql', 'f_private_compensacion_safetypay_usuario'],
    ]) await db.exec(fn(await source(file), name));
    await db.exec(sql);
});
after(() => db.close());

test('ATC: solo propias en filas, detalle de fila, resumen, graficos y todas las paginas exportables', async () => {
    await actor(11);
    const first = await panel();
    assert.equal(first.alcance, 'PROPIO');
    assert.equal(first.total, 25);
    assert.equal(first.resumen.codigos, 25);
    assert.equal(first.meta.acumulado, 4900, 'La meta conserva las operaciones pagadas de toda la sede');
    const rows = [...first.items, ...(await panel('', 2)).items];
    assert.equal(rows.length, 25);
    assert.equal(new Set(rows.map(row => row.id)).size, 25);
    assert.ok(rows.every(row => row.id >= 101 && row.id <= 125));
    assert.equal((await panel('', 3)).items.length, 0);
    assert.equal((await panel('', 1, 100)).items.length, 25);
    const detail = (await db.query("SELECT * FROM f_private_compensacion_atc_safetypay_filas('2026-10-01') WHERE id=201")).rows;
    assert.equal(detail.length, 0);
    assert.doesNotMatch(JSON.stringify(first), /OTRA ASESORA|OTRA SEDE|22222222|33333333|SECRETO|miembros_privados/);
    assert.ok(rows.find(row => row.id===101).puede_modificar);
    assert.ok(rows.filter(row => row.id!==101).every(row => !row.puede_modificar));
});

test('ATC: filtros no revelan operaciones, bancos ni codigos de otro usuario de la misma sede', async () => {
    await actor(11);
    for (const term of ['22222222','Cliente 12','OTRA ASESORA PRIVADA','OP-201','9876']) {
        const value = await panel(term);
        assert.equal(value.total, 0, term);
        assert.deepEqual(value.items, []);
    }
    assert.equal((await panel('',1,20,'IBK')).total,0);
    assert.equal((await panel('',1,20,'','SECRETO')).total,0);
    assert.equal((await panel('',1,20,'','',false,'2026-10-11','2026-10-20')).total,0);
    assert.equal((await panel('OP-101')).items[0].id,101);
});

test('PAN: solo last4 con ceros, sin busqueda por PAN/prefijo ni filtracion en JSON/helper para ningun alcance', async () => {
    for (const id of [11,21,1]) {
        await actor(id);
        const value = await panel('',1,100);
        assert.doesNotMatch(JSON.stringify(value), /4111|555555555555|1111 1111/);
        assert.equal((await panel('4111111111110007')).total,0);
        assert.equal((await panel('4111')).total,0);
        assert.equal((await panel('0007')).total,25);
        assert.ok(value.items.every(row => /^\d{4}$/.test(row.tarjeta)));
        const rows = (await db.query("SELECT tarjeta FROM f_private_compensacion_atc_safetypay_filas('2026-10-01')")).rows;
        assert.ok(rows.every(row => ['0007','9876'].includes(row.tarjeta)));
    }
});

test('Jefatura: sede explicita, no otras sedes; administracion: global aun sin colaborador/asignacion', async () => {
    await actor(21);
    const jefe = await panel('',1,100);
    assert.equal(jefe.alcance,'SEDE'); assert.equal(jefe.total,50);
    assert.ok(jefe.items.every(row => row.id<300));
    assert.ok(jefe.items.every(row => !row.puede_modificar));
    await actor(22);
    assert.equal((await panel()).total,5);
    await actor(1);
    const admin = await panel('',1,100);
    assert.equal(admin.alcance,'GLOBAL'); assert.equal(admin.total,55);
    assert.equal(admin.estado,'OK'); assert.equal(admin.sede,'Todas las Sedes');
    assert.equal(admin.meta.objetivo,null, 'No inventa una meta economica global');
});

test('cambiar de ATC no reutiliza datos de la sesion anterior', async () => {
    await actor(11);
    assert.ok((await panel()).items.every(row => row.id<200));
    await actor(12);
    const second = await panel();
    assert.equal(second.total,25);
    assert.ok(second.items.every(row => row.id>=201 && row.id<=225));
    assert.doesNotMatch(JSON.stringify(second), /11111111|Asesor 11|OP-10[1-9]/);
    assert.equal(second.meta.acumulado,4900);
});

test('orden/paginacion no dependen de los digitos ocultos; null y ceros se preservan sin PAN', async () => {
    await actor(11);
    const before = await panel();
    await db.exec('BEGIN');
    try {
        await db.exec("UPDATE tb_operacion_proceso SET numero_tarjeta='9999 9999 9999 0007' WHERE id_usuario=11;");
        const after = await panel();
        assert.deepEqual(after.items.map(row => row.id),before.items.map(row => row.id));
        assert.equal(after.total,before.total);
        assert.equal((await panel('9999')).total,0);
        assert.equal((await panel('0007')).total,25);
        await db.exec("UPDATE tb_operacion_proceso SET numero_tarjeta=NULL WHERE id=125; UPDATE tb_operacion_proceso SET numero_tarjeta='0000' WHERE id=124;");
        const result = await panel();
        assert.equal(result.items.find(row => row.id===125).tarjeta,null);
        assert.equal(result.items.find(row => row.id===124).tarjeta,'0000');
    } finally { await db.exec('ROLLBACK'); }
});

test('duplicados de otra persona no cambian el indicador de riesgo propio', async () => {
    await actor(11);
    await db.exec('BEGIN');
    try {
        await db.exec("UPDATE tb_compensacion_atencion SET operacion_snapshot=jsonb_set(operacion_snapshot,'{safetypay,codigo_cliente}',to_jsonb(lpad(id::text,6,'0'))); UPDATE tb_compensacion_atencion SET operacion_snapshot=jsonb_set(operacion_snapshot,'{safetypay,codigo_cliente}','\"000101\"') WHERE id=201; UPDATE tb_operacion_proceso SET nombre_banco_cliente='CMR' WHERE id=201; UPDATE tb_compensacion_atencion SET operacion_snapshot=jsonb_set(operacion_snapshot,'{safetypay,banco}','\"CMR\"') WHERE id=201;");
        assert.equal((await panel('',1,20,'','',true)).total,0);
        assert.equal((await panel()).resumen.duplicados,0);
    } finally { await db.exec('ROLLBACK'); }
});

test('deniega sesion ausente, perfil inactivo, otro rol, falta de menu/colaborador activo y jefe sin cargo', async () => {
    for (const id of [null,31,32,40,41,42,43,44]) {
        await actor(id);
        await assert.rejects(panel(), /sesion|activo|acceso|autorizad|perfil|responsabilidades/i, String(id));
    }
    await actor(45);
    const empty = await panel();
    assert.equal(empty.estado,'SIN_ASIGNACION'); assert.equal(empty.total,0);
    assert.deepEqual(empty.items,[]); assert.deepEqual(empty.ranking,[]);
});

test('falla cerrado si el contexto devuelve alcance nulo/desconocido o intenta ampliar ATC a SEDE/GLOBAL', async () => {
    await actor(11);
    for (const alcance of [null,'DESCONOCIDO','SEDE','GLOBAL']) {
        await db.exec('BEGIN');
        try {
            const context = JSON.stringify({ id_usuario:11,id_colaborador:11,puede_consultar:true,es_super_admin:true,alcance,id_sucursal_alcance:1 });
            await db.exec(`CREATE OR REPLACE FUNCTION public.f_private_compensacion_contexto(p_recurso varchar,p_accion varchar)
              RETURNS jsonb LANGUAGE sql STABLE AS $$ SELECT '${context}'::jsonb $$;`);
            await assert.rejects(panel(),/no autorizad/i);
        } finally { await db.exec('ROLLBACK'); }
    }
});

test('ACL: authenticated solo llama al panel; anon y llamadas directas a helpers privados quedan denegados', async () => {
    await actor(11);
    for (const role of ['anon','authenticated']) {
        assert.equal(await val("SELECT has_function_privilege($1,'public.f_private_compensacion_atc_safetypay_filas(date)','EXECUTE') v",[role]),false);
        assert.equal(await val("SELECT has_function_privilege($1,'public.f_private_compensacion_safetypay_panel_contexto()','EXECUTE') v",[role]),false);
    }
    assert.equal(await val("SELECT has_function_privilege('anon','public.f_get_compensacion_atc_safetypay_panel(date,text,text,text,boolean,integer,integer,date,date)','EXECUTE') v"),false);
    await db.exec('SET ROLE authenticated');
    try {
        assert.equal((await panel()).total,25);
        await assert.rejects(val('SELECT f_private_compensacion_safetypay_panel_contexto() v'),/permission denied/i);
    } finally { await db.exec('RESET ROLE'); }
});

test('generador DROP enumera solo las tres funciones de consulta afectadas; sin ALTER ni cambio del registro', async () => {
    await actor(11);
    const generator = sql.slice(sql.indexOf('-- Generador informativo'));
    const names = (await db.query(generator)).rows.map(row => row.drop_statement.match(/public\.([^ (]+)/)[1]);
    assert.deepEqual(names.sort(),[
        'f_get_compensacion_atc_safetypay_panel','f_private_compensacion_atc_safetypay_filas','f_private_compensacion_safetypay_panel_contexto',
    ].sort());
    assert.doesNotMatch(sql,/ALTER TABLE|DROP COLUMN/);
    assert.equal((await panel('',1,20,'','',true)).total,25);
});

test('parche acotado documentado es reinstalable, conserva ACL y no redefine la funcion de registro', async () => {
    const doc = await readFile(new URL('../documentacion_funcional/safetypay-panel-seguridad-instalacion.md',import.meta.url),'utf8');
    const acl = doc.match(/\$safetyAcl = @'\r?\n([\s\S]*?)\r?\n'@/);
    assert.ok(acl,'ACL literal del procedimiento de instalacion');
    const queries = sql.slice(0,sql.indexOf('-- Mismo INSERT operativo'));
    const generator = sql.slice(sql.indexOf('-- Generador informativo'));
    const readPost = () => val("SELECT pg_get_functiondef('public.f_post_compensacion_atc_safetypay_codigo(text,text,bigint,numeric,bigint,date,text,text,text)'::regprocedure) v");
    const before = await readPost();
    await db.exec('BEGIN');
    try {
        await db.exec(queries+'\n'+acl[1]+'\n'+generator);
        assert.equal(await readPost(),before);
        assert.equal((await panel()).total,25);
        assert.equal(await val("SELECT has_function_privilege('authenticated','public.f_private_compensacion_safetypay_panel_contexto()','EXECUTE') v"),false);
    } finally { await db.exec('ROLLBACK'); }
});
