/** SQL140/141: solo desarrollo; valida con ROLLBACK. --apply confirma 140 y 141 tras validar.
 *  Los datos de prueba (operaciones pagadas, derivadas/recibidas, cierres a tiempo y tardios) se crean en un SAVEPOINT
 *  y se descartan siempre: nunca quedan filas nuevas en tb_operacion_proceso. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply");
const load = (name) =>
    fs
        .readFileSync(path.join(root, "backend/backend_implementacion", name), "utf8")
        .replaceAll("\r\n", "\n")
        .split("\n")
        .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
        .join("\n")
        .split("\nSELECT 'DROP")[0];
const sql140 = load("140.compensaciones_pagos_actividad.sql");
const sql141 = load("141.compensaciones_pagos_rutas_incidencias_puntualidad.sql");
const SIG = "public.f_get_compensacion_pagos_actividad(date,bigint,integer)";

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
async function rejects(c, userId, periodo, uid, re) {
    let msg = null;
    await asUser(c, userId, async () => {
        await c.query("SAVEPOINT bad");
        try {
            await c.query("SELECT public.f_get_compensacion_pagos_actividad($1::date,$2::bigint)", [periodo, uid]);
        } catch (e) {
            msg = e.message;
            await c.query("ROLLBACK TO SAVEPOINT bad");
        }
    });
    assert(msg && re.test(msg), `esperaba error ${re} y fue: ${msg}`);
}
const call = (c, userId, periodo, uid = null) =>
    asUser(c, userId, async () => (await c.query("SELECT public.f_get_compensacion_pagos_actividad($1::date,$2::bigint) r", [periodo, uid])).rows[0].r);

async function checks(c) {
    const snap = async () =>
        (
            await c.query(
                "SELECT count(*)::int n, coalesce(max(id),0)::bigint mx, md5(string_agg(id::text||coalesce(nombre_estado,''),',' ORDER BY id)) h FROM public.tb_operacion_proceso",
            )
        ).rows[0];
    const before = await snap();
    await c.query("SAVEPOINT fixtures");
    // Aisla el caso de los datos persistentes de pagos-datos-prueba.cjs (se descartan con el savepoint).
    await c.query("DELETE FROM public.tb_operacion_proceso WHERE observacion_tiempo='PRUEBA-PAGOS-ACTIVIDAD'");
    // En desarrollo solo el usuario 11 tiene menus de Compensaciones: se concede Resumen a 8, 9 y 10 solo dentro del savepoint.
    await c.query(
        "INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado) SELECT u.id,pm.id,1 FROM public.tb_usuario u JOIN public.tb_permiso_menu pm ON pm.ruta='/compensaciones/resumen' WHERE u.id IN(8,9,10) AND NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario x WHERE x.id_usuario=u.id AND x.id_permiso_menu=pm.id)",
    );
    assert.equal((await c.query("SELECT has_function_privilege('anon',$1,'EXECUTE') ok", [SIG])).rows[0].ok, false, "anon no debe ejecutar");
    assert.equal((await c.query("SELECT has_function_privilege('authenticated',$1,'EXECUTE') ok", [SIG])).rows[0].ok, true);
    for (const r of ["/compensaciones/incidencias", "/compensaciones/otros-bonos/bono_puntualidad"])
        assert.equal((await c.query("SELECT public.f_private_compensacion_pagos_ruta_permitida($1) ok", [r])).rows[0].ok, true, r);
    for (const r of ["/compensaciones/configuracion", "/compensaciones/liquidaciones", "/sistema/usuarios"])
        assert.equal((await c.query("SELECT public.f_private_compensacion_pagos_ruta_permitida($1) ok", [r])).rows[0].ok, false, r);

    const vacio = await call(c, 1, "2020-01-15");
    assert.equal(vacio.detalle.length, 0);
    assert(
        vacio.colaboradores.length >= 4 && vacio.colaboradores.every((x) => x.operaciones_pagadas === 0 && x.derivadas === 0 && x.carga_cartera.length === 0),
        "periodo vacío debe dar ceros",
    );

    const cierre = (await c.query("SELECT id,fecha_cierre FROM public.tb_caja_operativa_cierre ORDER BY id DESC LIMIT 1")).rows[0];
    assert(cierre, "se requiere al menos un cierre de caja en desarrollo");
    const F = cierre.fecha_cierre;
    const periodo = (await c.query("SELECT date_trunc('month',$1::timestamptz AT TIME ZONE 'America/Lima')::date p", [F])).rows[0].p;
    const ids = {};
    const ins = async (key, u, horas, banco, monto, conCierre, extra = {}) => {
        const deriva = !!extra.deriva;
        const r = await c.query(
            `INSERT INTO public.tb_operacion_proceso(tipo_servicio,nombre_estado,id_usuario,id_usuario_gestor,fecha_pagado,nombre_banco_empresa_cuenta_salida,
               monto_transferencia_cliente,id_caja_cierre_salida,flag_derivado,id_usuario_deriva,fecha_derivacion)
             VALUES('Efectivizacion',$1::varchar,$2::bigint,$3::bigint,
               CASE WHEN $1::varchar='Pagado' THEN $4::timestamptz-($5::text||' hours')::interval END,$6,$7,$8::bigint,$9::boolean,$10::bigint,
               CASE WHEN $9::boolean THEN $4::timestamptz-($5::text||' hours')::interval END) RETURNING id`,
            [extra.estado ?? "Pagado", u, extra.gestor ?? u, F, String(horas), banco, monto, conCierre ? cierre.id : null, deriva, extra.deriva ?? null],
        );
        ids[key] = Number(r.rows[0].id);
    };
    await ins("p1", 11, 10, "BBVA", 100, true);
    await ins("p2", 11, 12, "BCP", 250.5, true);
    await ins("p3", 11, 60, "BBVA", 400, true);
    await ins("p4", 11, 100, "Interbank", 80, false);
    await ins("d1", 10, 30, "BBVA", 70, false, { estado: "Pendiente", gestor: 11, deriva: 10 });
    await ins("d2", 9, 28, "BCP", 90, false, { estado: "Pendiente", gestor: 11, deriva: 9 });
    await ins("j1", 10, 5, "BBVA", 300, true);
    const meses = (
        await c.query(
            "SELECT count(DISTINCT date_trunc('month',(fecha_pagado AT TIME ZONE 'America/Lima'))) n FROM public.tb_operacion_proceso WHERE id=ANY($1)",
            [[ids.p1, ids.p3, ids.p4]],
        )
    ).rows[0].n;
    assert.equal(Number(meses), 1, "los datos de prueba deben caer en el mismo mes; reintente más tarde");

    const mine = await call(c, 11, periodo);
    assert.equal(mine.colaboradores.length, 1, "operador solo se ve a sí mismo");
    const me = mine.colaboradores[0];
    assert.equal(me.id_usuario, 11);
    assert.equal(me.operaciones_pagadas, 4);
    assert.equal(Number(me.monto_pagado), 830.5);
    assert.equal(me.derivadas, 0);
    assert.equal(me.recibidas, 2);
    assert.equal(me.dias_con_pagos, 3);
    assert.equal(me.dias_cierre_a_tiempo, 1);
    assert.equal(me.dias_cierre_tardio, 2);
    assert.equal(me.dias_cierre_pendiente, 0);
    assert.deepEqual(
        me.carga_cartera.map((x) => [x.banco, x.operaciones]),
        [
            ["BBVA", 2],
            ["BCP", 1],
            ["Interbank", 1],
        ],
    );
    const refs = new Set(mine.detalle.map((d) => `${d.tipo}:${d.id_operacion_ref}`));
    for (const k of ["p1", "p2", "p3", "p4"]) assert(refs.has(`PAGADA:${ids[k]}`), k);
    for (const k of ["d1", "d2"]) assert(refs.has(`RECIBIDA:${ids[k]}`), k);
    assert.equal(mine.detalle.find((d) => d.id_operacion_ref === ids.p1).cierre_estado, "A_TIEMPO");
    assert.equal(mine.detalle.find((d) => d.id_operacion_ref === ids.p3).cierre_estado, "TARDIO");
    assert.equal(mine.detalle.find((d) => d.id_operacion_ref === ids.p4).cierre_estado, "TARDIO");

    const otro = await call(c, 10, periodo, 11);
    assert.equal(otro.colaboradores.length, 1);
    assert.equal(otro.colaboradores[0].operaciones_pagadas, 4);
    const todos = await call(c, 10, periodo);
    const j = todos.colaboradores.find((x) => x.id_usuario === 10);
    assert.equal(j.operaciones_pagadas, 1);
    assert.equal(j.derivadas, 1);
    assert.equal(todos.colaboradores.find((x) => x.id_usuario === 9).derivadas, 1);
    assert(todos.colaboradores.length >= 4);
    const adm = await call(c, 1, periodo);
    assert.equal(adm.es_admin, true);
    assert.equal(adm.colaboradores.length, todos.colaboradores.length);
    await rejects(c, 11, periodo, 10, /exclusiva de tu actividad/);
    await rejects(c, 16, periodo, null, /./);
    await rejects(c, 1, periodo, 16, /colaborador de Pagos/);
    const lim = await asUser(c, 1, async () => (await c.query("SELECT public.f_get_compensacion_pagos_actividad($1::date,11,3) r", [periodo])).rows[0].r);
    assert.equal(lim.detalle.length, 3);
    assert.equal(lim.detalle_truncado, true);
    console.log("actividad usuario 11", JSON.stringify(me));
    await c.query("ROLLBACK TO SAVEPOINT fixtures");
    await c.query("RELEASE SAVEPOINT fixtures");
    const after = await snap();
    assert.deepEqual(after, before, "tb_operacion_proceso cambió");
    console.log("sin escritura en tb_operacion_proceso:", JSON.stringify(after));
}

(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    let tx = false;
    try {
        await c.connect();
        await c.query("BEGIN");
        tx = true;
        const existia = (await c.query("SELECT to_regprocedure('public.f_get_compensacion_pagos_actividad(date,bigint,integer)') IS NOT NULL e")).rows[0].e;
        await c.query(sql140);
        await c.query(sql141);
        await checks(c);
        if (apply) {
            await c.query("COMMIT");
            tx = false;
            console.log("INSTALADO en desarrollo (140 y 141)");
        } else {
            await c.query("ROLLBACK");
            tx = false;
            const left = (await c.query("SELECT to_regprocedure('public.f_get_compensacion_pagos_actividad(date,bigint,integer)')::text s")).rows[0].s;
            if (!existia) assert.equal(left, null, "ROLLBACK no dejó la base limpia");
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
