/** SQL142 (pedido A-1): solo desarrollo; valida con ROLLBACK. --apply confirma tras validar. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply");
const sql = fs
    .readFileSync(path.join(root, "backend/backend_implementacion/142.compensaciones_pagos_control_jefe_superior.sql"), "utf8")
    .replaceAll("\r\n", "\n")
    .split("\n")
    .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
    .join("\n");
const MES = "2026-11-01";

async function asUser(c, userId, fn) {
    const u = (await c.query("SELECT auth_user_id FROM public.tb_usuario WHERE id=$1", [userId])).rows[0];
    await c.query("SAVEPOINT actor");
    try {
        await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [
            JSON.stringify({ sub: u.auth_user_id, role: "authenticated" }),
            u.auth_user_id,
        ]);
        await c.query("SET LOCAL ROLE authenticated");
        return await fn();
    } finally {
        await c.query("ROLLBACK TO SAVEPOINT actor");
        await c.query("RELEASE SAVEPOINT actor");
    }
}
const control = (c, userId, col = null) =>
    asUser(c, userId, async () => (await c.query("SELECT public.f_get_compensacion_pagos_control($1::date,$2::bigint) r", [MES, col])).rows[0].r);
async function rejects(c, userId, col, re) {
    let msg = null;
    await asUser(c, userId, async () => {
        await c.query("SAVEPOINT bad");
        try {
            await c.query("SELECT public.f_get_compensacion_pagos_control($1::date,$2::bigint)", [MES, col]);
        } catch (e) {
            msg = e.message;
            await c.query("ROLLBACK TO SAVEPOINT bad");
        }
    });
    assert(msg && re.test(msg), `esperaba ${re} y fue: ${msg}`);
}
const writers = async (c) =>
    (
        await c.query(
            "SELECT md5(string_agg(p.oid::regprocedure::text||md5(p.prosrc),',' ORDER BY p.oid::regprocedure::text)) h, count(*)::int n FROM pg_proc p WHERE p.proname LIKE 'f\\_post\\_compensacion\\_pagos%' OR p.proname LIKE 'f\\_put\\_compensacion\\_pagos%'",
        )
    ).rows[0];

async function checks(c) {
    const w0 = WRITERS;
    assert.deepEqual(await writers(c), w0, "las funciones de escritura cambiaron");
    // En desarrollo solo el usuario 11 tiene menus de Compensaciones: se concede Resumen a 8, 9 y 10 solo en este savepoint.
    await c.query("SAVEPOINT permisos");
    await c.query(
        "INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado) SELECT u.id,pm.id,1 FROM public.tb_usuario u JOIN public.tb_permiso_menu pm ON pm.ruta='/compensaciones/resumen' WHERE u.id IN(8,9,10) AND NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario x WHERE x.id_usuario=u.id AND x.id_permiso_menu=pm.id)",
    );
    const equipo = (
        await c.query(
            "SELECT c.id,c.id_usuario FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2 JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO' ORDER BY c.id",
        )
    ).rows;
    const colDe = (u) => Number(equipo.find((x) => Number(x.id_usuario) === u).id);
    // Jefe Superior (usuario 10)
    const jefeProp = await control(c, 10);
    assert.equal(jefeProp.es_jefe_superior, true);
    assert.equal(jefeProp.es_admin, false);
    assert.equal(Number(jefeProp.id_colaborador), colDe(10));
    assert.equal(jefeProp.colaboradores.length, equipo.length, "el Jefe ve a todo el equipo activo");
    const jefeOtro = await control(c, 10, colDe(11));
    assert.equal(Number(jefeOtro.id_colaborador), colDe(11));
    assert.equal(jefeOtro.es_jefe_superior, true);
    assert(
        jefeOtro.incidencias.every((i) => i.puede_descargo === false),
        "el Jefe no descarga incidencias ajenas",
    );
    await rejects(c, 10, 999999999, /Selecciona un colaborador de Pagos/);
    const noPagos = (
        await c.query(
            "SELECT c.id FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol<>2 AND u.id_rol<>1 LIMIT 1",
        )
    ).rows[0];
    if (noPagos) await rejects(c, 10, Number(noPagos.id), /Selecciona un colaborador de Pagos/);
    // Operador (11) y Encargado (9): solo a sí mismos
    const op = await control(c, 11);
    assert.equal(op.es_jefe_superior, false);
    assert.equal(op.colaboradores.length, 1);
    await rejects(c, 11, colDe(10), /Consulta exclusiva de tus controles/);
    await rejects(c, 9, colDe(11), /Consulta exclusiva de tus controles/);
    // Administrador sin cambios
    const adm = await control(c, 1);
    assert.equal(adm.es_admin, true);
    assert.equal(adm.es_jefe_superior, false);
    assert.equal(adm.colaboradores.length, equipo.length);
    // Perfil no Pagos sigue rechazado
    await rejects(c, 16, null, /./);
    assert.equal(
        (await c.query("SELECT has_function_privilege('anon','public.f_get_compensacion_pagos_control(date,bigint,integer,integer,integer)','EXECUTE') ok"))
            .rows[0].ok,
        false,
    );
    assert.deepEqual(await writers(c), w0, "las funciones de escritura cambiaron");
    await c.query("ROLLBACK TO SAVEPOINT permisos");
    await c.query("RELEASE SAVEPOINT permisos");
    console.log("validado: Jefe ve equipo de", equipo.length, "y consulta a otro; Operador/Encargado limitados; Admin sin cambios");
}

let WRITERS;
(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    let tx = false;
    try {
        await c.connect();
        await c.query("BEGIN");
        tx = true;
        WRITERS = await writers(c);
        await c.query(sql);
        await checks(c);
        if (apply) {
            await c.query("COMMIT");
            tx = false;
            console.log("INSTALADO en desarrollo (142)");
        } else {
            await c.query("ROLLBACK");
            tx = false;
            console.log("ROLLBACK correcto; nada instalado");
        }
    } catch (e) {
        if (tx) await c.query("ROLLBACK").catch(() => {});
        console.error("ERROR", e.message);
        process.exitCode = 1;
    } finally {
        await c.end();
    }
})();
