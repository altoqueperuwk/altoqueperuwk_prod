// Ejecutar: node --test backend/backend_pruebas/73.atc-contexto-live.test.mjs
// PGlite exclusivamente en memoria, sin red ni credenciales. NO aplica SQL73.
// Instala las definiciones reales de politica/contexto, sin mocks de autorizacion.
// El fixture solo sustituye auth.uid y las tablas requeridas por esos helpers.
// No ejecuta captura de evidencia, RPC55/58 ni la migracion de permisos.
import { readFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { dirname, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { after, before, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';

const runtime = process.env.PGLITE_MODULE || resolve(
    tmpdir(), 'codex-facturacion-auditoria-test/node_modules/@electric-sql/pglite/dist/index.js',
);
const { PGlite } = await import(pathToFileURL(runtime));
const db = new PGlite();
const root = resolve(dirname(fileURLToPath(import.meta.url)), '../backend_implementacion');
const source = (name) => readFile(resolve(root, name), 'utf8');
const sql73 = await source('73.compensaciones_atc_navegacion_consolidada.sql');
const definition = (sql, name) => {
    const match = sql.match(new RegExp(`CREATE OR REPLACE FUNCTION public\\.${name}\\([\\s\\S]*?\\n\\$\\$;`));
    assert.ok(match, `Falta definicion real de ${name}`);
    return match[0];
};
const policy = definition(sql73, 'f_private_compensacion_atc_ruta_permitida');
const canonical = [...policy.match(/ANY\(ARRAY\[([\s\S]*?)\]/)[1].matchAll(/'([^']+)'/g)].map((m) => m[1]);
const uid = '00000000-0000-0000-0000-000000000001';
const context = async (resource = 'BONO:TIKTOK_LIVE', action = 'REGISTRAR') => (
    await db.query('select public.f_private_compensacion_contexto($1::varchar,$2::varchar) ctx', [resource, action])
).rows[0].ctx;
const grant = (user, route) => db.query(`
    insert into tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado)
    select $1,id,1 from tb_permiso_menu where ruta=$2
    on conflict(id_usuario,id_permiso_menu) do update set id_estado=1
`, [user, route]);
const own = (ctx, action) => {
    assert.equal(ctx.id_usuario, 1);
    assert.equal(ctx.id_colaborador, 101);
    assert.equal(ctx.alcance, 'PROPIO');
    assert.equal(ctx.es_super_admin, false);
    assert.equal(ctx.id_sucursal_alcance, null);
    assert.equal(ctx.accion, action);
};

before(async () => {
    await db.exec(`
        create schema auth;
        create function auth.uid() returns uuid language sql stable as $$
            select nullif(current_setting('test.sub',true),'')::uuid
        $$;
        create table tb_estado(id bigint primary key,nombre text not null);
        create table tb_usuario(
            id bigint primary key,auth_user_id uuid unique,id_rol bigint,
            id_estado bigint,id_sucursal bigint,flag_super_admin boolean default false
        );
        create table tb_compensacion_colaborador(
            id bigint primary key,id_usuario bigint unique,id_estado bigint,
            fecha_ingreso date,fecha_cese date
        );
        create table tb_compensacion_cargo(id bigint primary key,codigo text,id_estado bigint);
        create table tb_compensacion_asignacion(
            id bigint primary key,id_colaborador bigint,id_cargo bigint,
            id_estado bigint,fecha_inicio date,fecha_fin date
        );
        create table tb_compensacion_evento_tipo(codigo text primary key,categoria text,id_estado bigint);
        create table tb_permiso_menu(id bigint generated always as identity primary key,ruta text unique,id_estado bigint);
        create table tb_permiso_usuario(
            id_usuario bigint,id_permiso_menu bigint,id_estado bigint,
            unique(id_usuario,id_permiso_menu)
        );
        insert into tb_estado values(1,'ACTIVO'),(2,'INACTIVO');
        insert into tb_usuario values
            (1,'${uid}',4,1,10,false),
            (2,'00000000-0000-0000-0000-000000000002',4,1,20,false);
        insert into tb_compensacion_colaborador values(101,1,1,'2020-01-01',null);
        insert into tb_compensacion_cargo values(1,'ATENCION_CLIENTE',1);
        insert into tb_compensacion_asignacion values(1001,101,1,1,'2020-01-01',null);
        insert into tb_compensacion_evento_tipo values('TIKTOK_LIVE','OTRO',1),('BONO_PUNTUALIDAD','OTRO',1);
    `);
    for (const route of [...canonical, '/compensaciones/otros-bonos/tiktok_live',
        '/compensaciones/colaboradores', '/compensaciones/mis-bonos-descuentos',
        '/compensaciones/otros-bonos/bono_puntualidad']) {
        await db.query('insert into tb_permiso_menu(ruta,id_estado) values($1,1)', [route]);
    }
    // Dependencias reales: PostgreSQL resuelve estas llamadas incluso en ramas
    // para otros roles. No instalar stubs permisivos ni reemplazar el contexto.
    for (const [file, name] of [
        ['63.compensaciones_jefatura.sql', 'f_private_compensacion_jefatura_ruta_permitida'],
        ['66.compensaciones_facturacion.sql', 'f_private_compensacion_facturacion_ruta_permitida'],
    ]) await db.exec(definition(await source(file), name));
    await db.exec(policy);
    await db.exec(definition(sql73, 'f_private_compensacion_contexto'));
});

beforeEach(async () => {
    await db.exec(`
        truncate tb_permiso_usuario;
        update tb_permiso_menu set id_estado=1;
        update tb_usuario set id_estado=1;
        update tb_compensacion_colaborador set id_estado=1;
        update tb_compensacion_asignacion set id_estado=1,fecha_fin=null;
    `);
    await db.query("select set_config('test.sub',$1,false)", [uid]);
    await grant(1, '/compensaciones/atenciones');
});
after(() => db.close());

test('politica vigente: nueve destinos canonicos unicos; LIVE y Colaboradores no son entradas', async () => {
    assert.equal(canonical.length, 9);
    assert.equal(new Set(canonical).size, 9);
    const { rows } = await db.query(`select ruta,public.f_private_compensacion_atc_ruta_permitida(ruta) permitido
        from tb_permiso_menu`);
    assert.deepEqual(rows.filter((r) => r.permitido).map((r) => r.ruta).sort(), [...canonical].sort());
});

test('LIVE con solo Atenciones: CONSULTAR, REGISTRAR y EDITAR propios funcionan', async () => {
    for (const action of ['CONSULTAR', 'REGISTRAR', 'EDITAR']) {
        const ctx = await context('BONO:TIKTOK_LIVE', action);
        own(ctx, action);
        assert.equal(ctx.recurso, 'BONO:TIKTOK_LIVE');
        assert.equal(ctx.puede_consultar, true);
        assert.equal(ctx.puede_registrar, true);
        assert.equal(ctx.puede_editar, true);
        for (const capability of ['revisar', 'aprobar', 'pagar', 'cerrar', 'configurar']) {
            assert.equal(ctx[`puede_${capability}`], false);
        }
    }
});

test('LIVE con Atenciones: APROBAR y demas acciones administrativas denegadas', async () => {
    for (const action of ['APROBAR', 'REVISAR', 'PAGAR', 'CERRAR', 'CONFIGURAR']) {
        await assert.rejects(context('BONO:TIKTOK_LIVE', action), /No tiene permiso para la accion/);
    }
});

test('LIVE sin Atenciones: permiso legacy activo no autoriza lectura ni captura/edicion', async () => {
    await db.exec('truncate tb_permiso_usuario');
    await grant(1, '/compensaciones/otros-bonos/tiktok_live');
    for (const action of ['CONSULTAR', 'REGISTRAR', 'EDITAR']) {
        await assert.rejects(context('BONO:TIKTOK_LIVE', action), /No tiene acceso a la opción de Sistema: \/compensaciones\/atenciones/);
    }
});

test('LIVE: ni otro usuario ni Resumen sustituyen el permiso Atenciones propio', async () => {
    await db.exec('truncate tb_permiso_usuario');
    await grant(2, '/compensaciones/atenciones');
    await grant(1, '/compensaciones/resumen');
    await assert.rejects(context(), /No tiene acceso a la opción de Sistema/);
});

test('LIVE: asignacion de permiso inactiva o menu Atenciones inactivo deniegan captura', async () => {
    await db.exec('update tb_permiso_usuario set id_estado=2');
    await assert.rejects(context(), /No tiene acceso a la opción de Sistema/);
    await db.exec('update tb_permiso_usuario set id_estado=1');
    await db.query('update tb_permiso_menu set id_estado=2 where ruta=$1', ['/compensaciones/atenciones']);
    await assert.rejects(context(), /No tiene acceso a la opción de Sistema/);
});

test('Colaboradores denegado aun con Atenciones y permiso Colaboradores activo', async () => {
    await grant(1, '/compensaciones/colaboradores');
    for (const action of ['CONSULTAR', 'REGISTRAR', 'EDITAR']) {
        await assert.rejects(context('COLABORADORES', action), /no corresponde al perfil Atencion al Cliente/);
    }
});

test('Mis Bonos/Puntualidad siguen como lectura propia con Resumen; LIVE conserva escritura', async () => {
    await grant(1, '/compensaciones/resumen');
    for (const resource of ['MIS_BONOS', 'BONO:BONO_PUNTUALIDAD']) {
        const ctx = await context(resource, 'CONSULTAR');
        own(ctx, 'CONSULTAR');
        assert.equal(ctx.puede_registrar, false);
        assert.equal(ctx.puede_editar, false);
        for (const action of ['REGISTRAR', 'EDITAR', 'APROBAR']) {
            await assert.rejects(context(resource, action), /Alias ATC exclusivo de lectura propia/);
        }
    }
    own(await context(), 'REGISTRAR');
});

test('Mis Bonos/Puntualidad: permisos legacy sin Resumen no autorizan lectura', async () => {
    await grant(1, '/compensaciones/mis-bonos-descuentos');
    await grant(1, '/compensaciones/otros-bonos/bono_puntualidad');
    for (const resource of ['MIS_BONOS', 'BONO:BONO_PUNTUALIDAD']) {
        await assert.rejects(context(resource, 'CONSULTAR'), /No tiene acceso a la opción de Sistema: \/compensaciones\/resumen/);
    }
});

test('LIVE: perfil incompleto/asignacion vencida y usuario inactivo no obtienen acceso', async () => {
    await db.exec('update tb_compensacion_asignacion set id_estado=2');
    await assert.rejects(context(), /colaborador y asignacion vigentes/);
    await db.exec("update tb_compensacion_asignacion set id_estado=1,fecha_fin=current_date-2");
    await assert.rejects(context(), /colaborador y asignacion vigentes/);
    await db.exec('update tb_compensacion_asignacion set fecha_fin=null; update tb_compensacion_colaborador set id_estado=2');
    await assert.rejects(context(), /colaborador y asignacion vigentes/);
    await db.exec('update tb_compensacion_colaborador set id_estado=1; update tb_usuario set id_estado=2 where id=1');
    await assert.rejects(context(), /perfil operativo activo/);
});

test('LIVE sin sesion autenticada denegado', async () => {
    await db.query("select set_config('test.sub','',false)");
    await assert.rejects(context(), /Se requiere una sesion autenticada/);
});
