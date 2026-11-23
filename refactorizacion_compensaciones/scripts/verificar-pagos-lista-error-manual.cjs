/** SQL150 (lista de Error en datos manuales de Pagos): solo desarrollo; valida con ROLLBACK. --apply confirma tras validar.
 *  Operador (11) ve sus registros de DETECCION_ERROR_MANUAL; Abandono no cambia; Facturación (sin el concepto) sigue rechazada. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const sql = fs
    .readFileSync(path.join(root, "backend/backend_implementacion/150.compensaciones_pagos_lista_error_manual.sql"), "utf8")
    .replaceAll("\r\n", "\n")
    .split("\n")
    .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
    .join("\n");
async function lista(c, uid, tipo) {
    const u = (await c.query("SELECT auth_user_id FROM public.tb_usuario WHERE id=$1", [uid])).rows[0];
    await c.query("SAVEPOINT actor");
    try {
        await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [
            JSON.stringify({ sub: u.auth_user_id, role: "authenticated" }),
            u.auth_user_id,
        ]);
        await c.query("SET LOCAL ROLE authenticated");
        return (
            await c.query(
                "SELECT public.f_get_tb_compensacion_evento(p_id_tipo_evento=>$1,p_fecha_desde=>'2026-11-01',p_fecha_hasta=>'2026-11-30',p_pagina=>1,p_tamano_pagina=>20) r",
                [tipo],
            )
        ).rows[0].r;
    } catch (e) {
        return { error: e.message };
    } finally {
        await c.query("ROLLBACK TO SAVEPOINT actor");
        await c.query("RELEASE SAVEPOINT actor");
    }
}
(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    await c.connect();
    try {
        await c.query("BEGIN");
        const tipo = Number((await c.query("SELECT id FROM public.tb_compensacion_evento_tipo WHERE codigo='DETECCION_ERROR_MANUAL'")).rows[0].id);
        const abandono = Number((await c.query("SELECT id FROM public.tb_compensacion_evento_tipo WHERE codigo='REPORTE_ABANDONO'")).rows[0].id);
        const antesAb = await lista(c, 11, abandono);
        await c.query(sql);
        const op = await lista(c, 11, tipo);
        const ab = await lista(c, 11, abandono);
        const atc = await lista(c, 15, tipo);
        console.log("Operador · Error manual:", op.total, JSON.stringify(op.resumen));
        console.log("Operador · Abandono:", ab.total, "(antes", antesAb.total + ")");
        console.log("ATC · Error manual:", atc.error ?? atc.total);
        assert(op.total >= 2 && op.resumen.aprobados >= 1 && op.resumen.pendientes >= 1, "El Operador ve sus registros de Error manual");
        assert.equal(ab.total, antesAb.total, "Abandono sin cambios");
        assert(atc.error || atc.total === 0, "ATC no ve registros de Pagos");
        if (args.includes("--apply")) {
            await c.query("COMMIT");
            console.log("SQL150 aplicado");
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
