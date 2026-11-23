/** SQL148 (montos de referencia de Pagos): solo desarrollo; valida con ROLLBACK. --apply confirma tras validar. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const sql = fs
    .readFileSync(path.join(root, "backend/backend_implementacion/148.compensaciones_pagos_montos_referencia.sql"), "utf8")
    .replaceAll("\r\n", "\n")
    .split("\n")
    .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
    .join("\n");
async function como(c, uid) {
    const u = (await c.query("SELECT auth_user_id FROM public.tb_usuario WHERE id=$1", [uid])).rows[0];
    await c.query("SAVEPOINT actor");
    try {
        await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [
            JSON.stringify({ sub: u.auth_user_id, role: "authenticated" }),
            u.auth_user_id,
        ]);
        await c.query("SET LOCAL ROLE authenticated");
        return (await c.query("SELECT public.f_get_compensacion_montos_referencia() r")).rows[0].r;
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
        await c.query(sql);
        const operador = await como(c, 11),
            jefe = await como(c, 10),
            marketing = await como(c, 91);
        console.log("Operador:", JSON.stringify(operador));
        console.log("Jefe Superior:", JSON.stringify(jefe));
        console.log("Marketing:", JSON.stringify(marketing));
        assert.equal(Number(operador.PAG_UNIFORME), 30);
        assert.equal(Number(operador.PAG_CIERRE_INCOMPLETO), 100);
        assert.equal(Number(operador.PAG_RETRASO_VOUCHER), 35);
        assert.equal(Number(jefe.PAG_CIERRE_INCOMPLETO), 150);
        assert.equal(Number(jefe.PAG_RETRASO_VOUCHER), 50);
        assert(!("PAG_ERROR_CUADRO" in operador), "El descuento porcentual no lleva monto");
        assert.deepEqual(marketing, {});
        if (args.includes("--apply")) {
            await c.query("COMMIT");
            console.log("SQL148 aplicado");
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
