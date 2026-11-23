/** SQL149 · Pagos Asistente Virtual (usuario 12, sin cuenta de Supabase). Solo desarrollo.
 *  (usa la asignación 9 convertida a ASISTENTE_VIRTUAL_PAGOS solo dentro de la transacción)
 *  1) Valida SQL149 con ROLLBACK: simula la sesión del Asistente tomando prestado el auth_user_id del usuario 9 (solo dentro de la
 *     transacción), le concede Resumen, y comprueba que el Dashboard no ofrezca Tardanza ni tenga filas de Tardanza; el Operador (11)
 *     conserva Tardanza. 2) --apply instala SQL149 en una transacción aparte (sin la simulación). */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const sql = fs
    .readFileSync(path.join(root, "backend/backend_implementacion/149.compensaciones_pagos_asistente_sin_tardanza.sql"), "utf8")
    .replaceAll("\r\n", "\n")
    .split("\n")
    .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
    .join("\n");
const MES = "2026-11-01";
async function como(c, auth, fn) {
    await c.query("SAVEPOINT actor");
    try {
        await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [
            JSON.stringify({ sub: auth, role: "authenticated" }),
            auth,
        ]);
        await c.query("SET LOCAL ROLE authenticated");
        return await fn();
    } finally {
        await c.query("ROLLBACK TO SAVEPOINT actor");
        await c.query("RELEASE SAVEPOINT actor");
    }
}
const dashboard = async (c) => (await c.query("SELECT public.f_get_compensacion_mis_dashboard($1::date) r", [MES])).rows[0].r;
(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    await c.connect();
    try {
        await c.query("BEGIN");
        await c.query(sql);
        const operadorAuth = (await c.query("SELECT auth_user_id FROM public.tb_usuario WHERE id=11")).rows[0].auth_user_id;
        const operador = await como(c, operadorAuth, () => dashboard(c));
        assert(
            operador.conceptos.some((x) => x.codigo === "PENALIDAD_TARDANZA"),
            "El Operador conserva Tardanza en el filtro",
        );
        const auth = (await c.query("SELECT auth_user_id FROM public.tb_usuario WHERE id=9")).rows[0].auth_user_id;
        await c.query("UPDATE public.tb_usuario SET auth_user_id=NULL WHERE id=9");
        await c.query("UPDATE public.tb_usuario SET auth_user_id=$1 WHERE id=12", [auth]);
        // En desarrollo no hay Asistente Virtual: la asignación 9 se vuelve Asistente solo dentro de esta transacción.
        await c.query(
            "UPDATE public.tb_compensacion_asignacion SET id_cargo=(SELECT id FROM public.tb_compensacion_cargo WHERE codigo='ASISTENTE_VIRTUAL_PAGOS') WHERE id=9 AND id_colaborador=9",
        );
        await c.query(
            "INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado) SELECT 12,pm.id,1 FROM public.tb_permiso_menu pm WHERE pm.ruta IN('/compensaciones/resumen','/compensaciones/asistencia') AND NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario x WHERE x.id_usuario=12 AND x.id_permiso_menu=pm.id)",
        );
        const asistente = await como(c, auth, () => dashboard(c));
        const montos = await como(c, auth, async () => (await c.query("SELECT public.f_get_compensacion_montos_referencia() r")).rows[0].r);
        console.log("Conceptos del Asistente:", asistente.conceptos.map((x) => x.codigo).join(","));
        console.log("Montos de referencia del Asistente:", JSON.stringify(montos));
        assert(!asistente.conceptos.some((x) => x.codigo === "PENALIDAD_TARDANZA"), "El Asistente no debe ver Tardanza en el filtro");
        assert(!asistente.items.some((i) => i.concepto_codigo === "PENALIDAD_TARDANZA"), "El Asistente no debe tener filas de Tardanza");
        assert.equal(Number(montos.PAG_UNIFORME), 30);
        await c.query("ROLLBACK");
        console.log("Validación OK (ROLLBACK)");
        if (args.includes("--apply")) {
            await c.query("BEGIN");
            await c.query(sql);
            await c.query("COMMIT");
            console.log("SQL149 aplicado");
        }
    } catch (e) {
        await c.query("ROLLBACK").catch(() => {});
        console.error("FALLO:", e.message);
        process.exitCode = 1;
    } finally {
        await c.end();
    }
})();
