/** SQL151 (Puntualidad para Pagos y Marketing): solo desarrollo; valida con ROLLBACK. --apply confirma tras validar.
 *  Pagos (11) y Marketing (91) consultan su Puntualidad (solo su fila); no pueden registrar; Facturación y ATC sin cambios. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const sql = fs
    .readFileSync(path.join(root, "backend/backend_implementacion/151.compensaciones_puntualidad_pagos_marketing_contexto.sql"), "utf8")
    .replaceAll("\r\n", "\n")
    .split("\n")
    .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
    .join("\n");
async function como(c, uid, q) {
    const u = (await c.query("SELECT auth_user_id FROM public.tb_usuario WHERE id=$1", [uid])).rows[0];
    await c.query("SAVEPOINT actor");
    try {
        await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [
            JSON.stringify({ sub: u.auth_user_id, role: "authenticated" }),
            u.auth_user_id,
        ]);
        await c.query("SET LOCAL ROLE authenticated");
        return { r: (await c.query(q)).rows[0].r };
    } catch (e) {
        return { error: e.message };
    } finally {
        await c.query("ROLLBACK TO SAVEPOINT actor");
        await c.query("RELEASE SAVEPOINT actor");
    }
}
const PUNT = "SELECT public.f_get_compensacion_puntualidad(p_periodo=>'2026-11-01'::date) r";
const REG = "SELECT public.f_private_compensacion_contexto('BONO:BONO_PUNTUALIDAD','REGISTRAR') r";
(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    await c.connect();
    try {
        await c.query("BEGIN");
        const fac = (await c.query("SELECT id FROM public.tb_usuario WHERE id_rol=5 AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1")).rows[0]?.id;
        const antesFac = fac ? await como(c, fac, PUNT) : null;
        await c.query(sql);
        for (const [nombre, uid] of [
            ["Pagos", 11],
            ["Marketing", 91],
        ]) {
            const p = await como(c, uid, PUNT);
            console.log(nombre, p.error ?? `${p.r.items.length} fila(s): ${p.r.items.map((x) => `${x.nombre} ${x.estado}`).join("; ")}`);
            assert(!p.error && p.r.items.length === 1, `${nombre} consulta solo su Puntualidad`);
            const reg = await como(c, uid, REG);
            assert(reg.error, `${nombre} no puede registrar Puntualidad`);
        }
        if (fac) {
            const despues = await como(c, fac, PUNT);
            assert.equal(JSON.stringify(despues), JSON.stringify(antesFac), "Facturación sin cambios");
            console.log("Facturación sin cambios");
        }
        if (args.includes("--apply")) {
            await c.query("COMMIT");
            console.log("SQL151 aplicado");
        } else {
            await c.query("ROLLBACK");
            console.log("ROLLBACK: nada persistió");
        }
    } catch (e) {
        await c.query("ROLLBACK").catch(() => {});
        console.error("FALLO:", e.message);
        process.exitCode = 1;
    } finally {
        await c.end();
    }
})();
