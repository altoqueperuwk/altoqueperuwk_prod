/** SQL138: solo desarrollo; valida con ROLLBACK. --apply confirma la transacción (instala) tras validar. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply");
const source = fs.readFileSync(path.join(root, "backend/backend_implementacion/138.compensaciones_mis_dashboard_una_consulta.sql"), "utf8").replaceAll("\r\n", "\n");
const definition = source.slice(source.indexOf("CREATE OR REPLACE FUNCTION"), source.indexOf("$function$;") + "$function$;".length);
const grants = source
    .split("\n")
    .filter((line) => /^(REVOKE|GRANT) /.test(line))
    .map((line) => line.replace(/;$/, ""));
const sig = "public.f_get_compensacion_mis_dashboard(date,text,text,text,integer,integer,text,date,date,text)";
const month = "date_trunc('month', now() AT TIME ZONE 'America/Lima')::date";

async function checks(c, label) {
    const meta = (await c.query("SELECT prosecdef, proconfig::text cfg, proacl::text acl FROM pg_proc WHERE oid=$1::regprocedure", [sig])).rows[0];
    assert(meta.prosecdef, "debe ser SECURITY DEFINER");
    assert(meta.cfg.includes("search_path=pg_catalog, public, auth"));
    const acl = (
        await c.query(
            "SELECT has_function_privilege('anon',$1,'EXECUTE') anon, has_function_privilege('authenticated',$1,'EXECUTE') authenticated, has_function_privilege('public',$1,'EXECUTE') pub",
            [sig],
        )
    ).rows[0];
    assert.equal(acl.anon, false);
    assert.equal(acl.authenticated, true);
    assert.equal(acl.pub, false);
    const actors = (
        await c.query("SELECT DISTINCT ON (id_rol) id_rol, auth_user_id FROM public.tb_usuario WHERE auth_user_id IS NOT NULL ORDER BY id_rol, id")
    ).rows;
    const report = [];
    for (const actor of actors) {
        await c.query("SAVEPOINT actor");
        try {
            await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [
                JSON.stringify({ sub: actor.auth_user_id, role: "authenticated" }),
                actor.auth_user_id,
            ]);
            await c.query("SET LOCAL ROLE authenticated");
            const list = (await c.query(`SELECT public.f_get_compensacion_mis_bonos_descuentos(${month}, 'SEGUIMIENTO', NULL, NULL, 1, 100) r`)).rows[0].r;
            let expected = 0;
            for (const item of list.items.filter((x) => Number(x.cantidad) > 0 || Number(x.pendientes) > 0)) {
                const d = (
                    await c.query(`SELECT public.f_get_compensacion_mis_bonos_descuentos_detalle(${month}, 'SEGUIMIENTO', $1, 1, 20) r`, [item.codigo])
                ).rows[0].r;
                expected += Number(d.total);
            }
            const flat = async (tipo) =>
                (await c.query(`SELECT public.f_get_compensacion_mis_dashboard(${month}, 'SEGUIMIENTO', $1, NULL, 1, 100) r`, [tipo])).rows[0].r;
            const all = await flat(null),
                bonos = await flat("BONO"),
                pen = await flat("PENALIDAD");
            assert.equal(Number(all.total), expected, `rol ${actor.id_rol}: total plano distinto de la suma de detalles`);
            assert.equal(Number(bonos.total) + Number(pen.total), Number(all.total), "BONO + PENALIDAD no suma el total");
            assert.deepEqual(all.kpis, list.kpis, "rol " + actor.id_rol + ": KPIs distintos del resumen vigente");
            assert.equal(all.aviso ?? null, list.aviso ?? null, "aviso distinto");
            assert.equal(all.disponible, list.disponible);
            const old = (await c.query(`SELECT public.f_get_compensacion_mis_registros(${month}, 'SEGUIMIENTO', NULL, NULL, 1, 100) r`)).rows[0].r;
            assert.deepEqual(all.items, old.items, "items distintos de f_get_compensacion_mis_registros");
            assert.equal(Number(all.total), Number(old.total));
            for (const item of all.items) assert(["BONO", "PENALIDAD"].includes(item.tipo) && item.concepto_nombre && item.id, "item sin tipo/concepto/id");
            for (const item of pen.items) assert.equal(item.tipo_servidor, "DESCUENTO");
            for (const item of bonos.items) assert(["BONO", "COMISION"].includes(item.tipo_servidor));
            let denied = false;
            await c.query("SAVEPOINT bad");
            try {
                await c.query(`SELECT public.f_get_compensacion_mis_dashboard(${month}, 'SEGUIMIENTO', 'OTRO', NULL, 1, 20)`);
            } catch (e) {
                denied = e.code === "P0001";
                await c.query("ROLLBACK TO SAVEPOINT bad");
            }
            assert(denied, "tipo inválido debe rechazarse");
            report.push({ role: actor.id_rol, total: Number(all.total), bonos: Number(bonos.total), penalidades: Number(pen.total), parity: true });
            await c.query("RESET ROLE");
        } catch (e) {
            await c.query("ROLLBACK TO SAVEPOINT actor");
            if (e.code === "P0001" || e.code === "42501") report.push({ role: actor.id_rol, parity: "no aplica", code: e.code, message: e.message });
            else throw e;
        }
        await c.query("RELEASE SAVEPOINT actor");
    }
    assert(report.some((x) => x.parity === true), "ningún perfil verificable");
    await c.query("SAVEPOINT anon");
    let anonDenied = false;
    try {
        await c.query("SET LOCAL ROLE anon");
        await c.query(`SELECT public.f_get_compensacion_mis_dashboard(${month})`);
    } catch (e) {
        anonDenied = e.code === "42501";
        await c.query("ROLLBACK TO SAVEPOINT anon");
    }
    assert(anonDenied, "anon no debe ejecutar");
    await c.query("RESET ROLE");
    console.log(label, JSON.stringify(report));
}

(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    let tx = false;
    try {
        await c.connect();
        await c.query("BEGIN");
        tx = true;
        await c.query(definition);
        for (const g of grants) await c.query(g);
        await checks(c, "validado en transacción");
        if (apply) {
            await c.query("COMMIT");
            tx = false;
            await c.query("BEGIN READ ONLY");
            const installed = (await c.query("SELECT prosrc FROM pg_proc WHERE oid=$1::regprocedure", [sig])).rows[0].prosrc;
            const body = definition.split("$function$")[1];
            assert.equal(installed.replaceAll("\r\n", "\n").trim(), body.trim(), "cuerpo instalado distinto al archivo");
            await c.query("ROLLBACK");
            console.log("INSTALADO en desarrollo; cuerpo y ACL verificados");
        } else {
            await c.query("ROLLBACK");
            tx = false;
            const left = (await c.query("SELECT to_regprocedure($1)::text sig", [sig])).rows[0].sig;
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
