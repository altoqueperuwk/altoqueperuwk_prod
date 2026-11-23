/** SQL139: solo desarrollo; valida con ROLLBACK. --apply confirma la transacción (instala) tras validar. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply");
const file = path.join(root, "backend/backend_implementacion/139.compensaciones_dashboard_estado_grupos.sql");
const sql = fs
    .readFileSync(file, "utf8")
    .replaceAll("\r\n", "\n")
    .split("\n")
    .filter((line) => !/^(BEGIN|COMMIT);$/.test(line))
    .join("\n")
    .split("\nSELECT 'DROP")[0];
const month = "date_trunc('month', now() AT TIME ZONE 'America/Lima')::date";
const sigFiltrar = "public.f_private_compensacion_dashboard_filtrar(jsonb,date,text,date,date,text)";

async function checks(c) {
    for (const [estado, grupo] of [
        ["PAGADA", "APROBADO"],
        ["PAGO_PARCIAL", "APROBADO"],
        ["HABILITADO", "APROBADO"],
        ["ESPERANDO_OPERACION", "PENDIENTE"],
        ["EN_REVISION", "PENDIENTE"],
        ["PROVISIONAL", "PENDIENTE"],
        ["NO_ELEGIBLE", "RECHAZADO"],
        ["ANULADO", "RECHAZADO"],
    ])
        assert.equal((await c.query("SELECT public.f_private_compensacion_estado_grupo($1) g", [estado])).rows[0].g, grupo, estado);
    const g2 = async (e, p) => (await c.query("SELECT public.f_private_compensacion_estado_grupo($1,$2::boolean) g", [e, p])).rows[0].g;
    assert.equal(await g2("PROVISIONAL", false), "APROBADO");
    assert.equal(await g2("PROVISIONAL", true), "PENDIENTE");
    assert.equal(await g2("EN_IMPLEMENTACION", false), "APROBADO");
    for (const who of ["anon", "authenticated"])
        assert.equal((await c.query("SELECT has_function_privilege($1,$2,'EXECUTE') ok", [who, sigFiltrar])).rows[0].ok, false, `${who} no debe ejecutar el filtro`);
    const actors = (await c.query("SELECT DISTINCT ON (id_rol) id_rol, auth_user_id FROM public.tb_usuario WHERE auth_user_id IS NOT NULL ORDER BY id_rol, id")).rows;
    const report = [];
    for (const actor of actors) {
        await c.query("SAVEPOINT actor");
        try {
            await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [
                JSON.stringify({ sub: actor.auth_user_id, role: "authenticated" }),
                actor.auth_user_id,
            ]);
            await c.query("SET LOCAL ROLE authenticated");
            const call = async (estado) =>
                (await c.query(`SELECT public.f_get_compensacion_mis_dashboard(${month}, 'SEGUIMIENTO', NULL, NULL, 1, 100, $1) r`, [estado])).rows[0].r;
            const all = await call(null);
            const g = { P: await call("GRUPO_PENDIENTE"), A: await call("GRUPO_APROBADO"), R: await call("GRUPO_RECHAZADO") };
            assert.equal(Number(g.P.total) + Number(g.A.total) + Number(g.R.total), Number(all.total), `rol ${actor.id_rol}: los tres grupos no suman el total`);
            const keys = new Set(all.items.map((x) => x.id));
            for (const grupo of Object.values(g)) for (const item of grupo.items) assert(keys.has(item.id), "registro fuera del total");
            const exact = await call("PENDIENTE");
            assert(Number(exact.total) <= Number(g.P.total), "la clave exacta no debe superar su grupo");
            await c.query("SAVEPOINT bad");
            let rejected = false;
            try {
                await call("GRUPO_OTRO");
            } catch (e) {
                rejected = e.code === "P0001";
                await c.query("ROLLBACK TO SAVEPOINT bad");
            }
            assert(rejected, "grupo inválido debe rechazarse");
            report.push({ role: actor.id_rol, total: Number(all.total), P: Number(g.P.total), A: Number(g.A.total), R: Number(g.R.total) });
            await c.query("RESET ROLE");
        } catch (e) {
            await c.query("ROLLBACK TO SAVEPOINT actor");
            if (e.code === "P0001" || e.code === "42501") report.push({ role: actor.id_rol, nota: "no aplica", code: e.code, message: e.message });
            else throw e;
        }
        await c.query("RELEASE SAVEPOINT actor");
    }
    assert(report.some((x) => x.total !== undefined), "ningún perfil verificable");
    console.log("validado en transacción", JSON.stringify(report));
}

(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    let tx = false;
    try {
        await c.connect();
        await c.query("BEGIN");
        tx = true;
        await c.query(sql);
        await checks(c);
        if (apply) {
            await c.query("COMMIT");
            tx = false;
            console.log("INSTALADO en desarrollo");
        } else {
            await c.query("ROLLBACK");
            tx = false;
            const left = (await c.query("SELECT to_regprocedure('public.f_private_compensacion_estado_grupo(text,boolean)')::text s")).rows[0].s;
            assert.equal(left, null, "ROLLBACK no dejó la base limpia");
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
