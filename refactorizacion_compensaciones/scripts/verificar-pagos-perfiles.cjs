/** Pagos: lo que ve cada cargo (Operador 11, Jefe Superior 10, Encargados 8 y 9) con los datos de prueba. Solo lectura (cada llamada se revierte). */
const assert = require("node:assert/strict");
const { connection } = require("./db-development.cjs");
const pg = process.argv.slice(2).find((x) => x.startsWith("--pg-module="));
assert(pg, "Falta --pg-module");
const MES = "2026-11-01";
const USUARIOS = { operador: 11, jefe_superior: 10, encargado_8: 8, encargado_9: 9 };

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
const intenta = (c, uid, sql, p = []) =>
    asUser(c, uid, async () => {
        await c.query("SAVEPOINT x");
        try {
            return { ok: true, r: (await c.query(sql, p)).rows[0].r };
        } catch (e) {
            await c.query("ROLLBACK TO SAVEPOINT x");
            return { ok: false, msg: e.message };
        }
    });

(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    await c.connect();
    try {
        await c.query("BEGIN");
        for (const [nombre, uid] of Object.entries(USUARIOS)) {
            const out = { perfil: nombre };
            const nav = await intenta(c, uid, "SELECT public.f_get_tb_navegacion_x_usuario($1) r", [uid]);
            out.rutas = nav.ok
                ? (nav.r.rutas_permitidas ?? []).filter((r) => r.startsWith("/compensaciones")).map((r) => r.replace("/compensaciones/", ""))
                : nav.msg;
            const dash = await intenta(c, uid, "SELECT public.f_get_compensacion_mis_dashboard($1::date) r", [MES]);
            out.dashboard = dash.ok
                ? { items: dash.r.items.length, codigos: [...new Set(dash.r.items.map((i) => i.codigo))].join(","), kpis: dash.r.kpis }
                : dash.msg;
            const act = await intenta(c, uid, "SELECT public.f_get_compensacion_pagos_actividad($1::date,NULL) r", [MES]);
            out.actividad = act.ok
                ? act.r.colaboradores.map(
                      (x) => `${x.nombre ?? x.id_colaborador}: pag ${x.operaciones_pagadas} rec ${x.recibidas} tarde ${x.dias_cierre_tardio}`,
                  )
                : act.msg;
            const ctl = await intenta(c, uid, "SELECT public.f_get_compensacion_pagos_control($1::date,NULL) r", [MES]);
            out.control = ctl.ok ? { colaboradores: ctl.r.colaboradores?.length ?? Object.keys(ctl.r).join("|") } : ctl.msg;
            const inc = await intenta(c, uid, "SELECT public.f_get_tb_compensacion_incidencia(p_bandeja=>'TODOS',p_pagina=>1,p_tamano_pagina=>50) r");
            out.incidencias = inc.ok ? inc.r.items.length : inc.msg;
            const asis = await intenta(
                c,
                uid,
                "SELECT count(*)::int r FROM public.tb_asistencia_jornada j JOIN public.tb_compensacion_colaborador k ON k.id=j.id_colaborador WHERE k.id_usuario=$1",
                [uid],
            );
            out.jornadas = asis.ok ? asis.r : asis.msg;
            console.log(JSON.stringify(out));
        }
        const deteccion = await intenta(c, 11, "SELECT public.f_get_tb_compensacion_evento_tipo(NULL,NULL,NULL,NULL) r");
        console.log("tipos de evento visibles (operador):", deteccion.ok ? (Array.isArray(deteccion.r) ? deteccion.r.length : "ok") : deteccion.msg);
    } finally {
        await c.query("ROLLBACK");
        await c.end();
    }
})().catch((e) => {
    console.error("ERROR", e.message);
    process.exit(1);
});
