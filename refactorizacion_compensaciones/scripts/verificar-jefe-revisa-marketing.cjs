/** SQL147 (Jefe de Tienda revisa Alerta Temprana y Recuperacion): solo desarrollo; valida con ROLLBACK. --apply confirma tras validar.
 *  Usa los casos PRUEBA-MARKETING ya cargados (alertas 361-362, recuperaciones 359-360); cada decision se revierte con SAVEPOINT. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply");
const sql = fs
    .readFileSync(path.join(root, "backend/backend_implementacion/147.compensaciones_jefe_revisa_alerta_recuperacion.sql"), "utf8")
    .replaceAll("\r\n", "\n")
    .split("\n")
    .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
    .join("\n");
const JEFE = 15,
    MKT = 91;
const MES = "date_trunc('month',(now() AT TIME ZONE 'America/Lima'))::date";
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
const lista = (c, uid, tipo) =>
    asUser(c, uid, async () => (await c.query(`SELECT public.f_get_compensacion_marketing($1,${MES},'','',1,20) r`, [tipo])).rows[0].r);
async function intenta(c, uid, q, p) {
    return asUser(c, uid, async () => {
        await c.query("SAVEPOINT x");
        try {
            const r = (await c.query(q, p)).rows[0];
            return { ok: true, r };
        } catch (e) {
            await c.query("ROLLBACK TO SAVEPOINT x");
            return { ok: false, msg: e.message };
        }
    });
}
(async () => {
    const c = connection(pg.slice(12));
    await c.connect();
    try {
        await c.query("BEGIN");
        await c.query(sql);
        // Desarrollo: el Jefe de pruebas (usuario 15) tenía estas dos opciones inactivas; se reactivan (en producción las asigna Administración).
        await c.query(
            "UPDATE public.tb_permiso_usuario SET id_estado=(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1) WHERE id IN(747,752) AND id_usuario=$1",
            [JEFE],
        );
        for (const tipo of ["ALERTA_TEMPRANA", "RECUPERACION_CLIENTE"]) {
            const r = await lista(c, JEFE, tipo);
            const pend = r.items.filter((i) => i.estado === "PENDIENTE");
            console.log(
                tipo,
                "Jefe sede Lince: es_revisor",
                r.es_revisor,
                "items",
                r.items.length,
                "pendientes revisables",
                pend.filter((i) => i.puede_revisar).length,
            );
            assert(r.es_revisor === true && r.items.length > 0, `Jefe no ve ${tipo}`);
            assert(pend.length > 0 && pend.every((i) => i.puede_revisar), `Jefe no puede revisar ${tipo}`);
            const d = await intenta(c, JEFE, "SELECT public.f_post_compensacion_marketing_revision($1,'RECHAZADO','Prueba SQL147 rechazo') r", [pend[0].id]);
            console.log(" Jefe rechaza", pend[0].id, d.ok ? "OK" : d.msg);
            assert(d.ok, "El Jefe no pudo rechazar");
            // Jefe de otra sede: el mismo usuario movido temporalmente a Sede Norte (se revierte con el savepoint).
            await c.query("SAVEPOINT otra");
            await c.query("UPDATE public.tb_usuario SET id_sucursal=2 WHERE id=$1", [JEFE]);
            const o = await lista(c, JEFE, tipo).catch((e) => ({ error: e.message }));
            console.log(" Jefe otra sede:", o.error ?? `items ${o.items.length}`);
            const ajeno = await intenta(c, JEFE, "SELECT public.f_post_compensacion_marketing_revision($1,'RECHAZADO','x') r", [pend[0].id]);
            console.log(" Jefe otra sede rechaza:", ajeno.ok ? "PERMITIDO (error)" : ajeno.msg);
            await c.query("ROLLBACK TO SAVEPOINT otra");
            assert(o.error || o.items.length === 0, "Jefe de otra sede ve casos ajenos");
            assert(!ajeno.ok, "Jefe de otra sede pudo revisar");
            const m = await intenta(c, MKT, "SELECT public.f_post_compensacion_marketing_revision($1,'APROBADO','x') r", [pend[0].id]);
            assert(!m.ok, "Marketing pudo revisar su propio caso");
        }
        const vv = await asUser(c, JEFE, async () => {
            await c.query("SAVEPOINT v");
            try {
                await c.query(`SELECT public.f_get_compensacion_marketing('VIDEO_VIRAL',${MES},'','',1,20)`);
                return "visible";
            } catch (e) {
                await c.query("ROLLBACK TO SAVEPOINT v");
                return e.message;
            }
        });
        console.log("Video Viral para Jefe:", vv);
        if (apply) {
            await c.query("COMMIT");
            console.log("SQL147 aplicado");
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
