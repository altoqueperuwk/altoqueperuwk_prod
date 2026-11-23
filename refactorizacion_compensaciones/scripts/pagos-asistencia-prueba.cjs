/** Asistencia de prueba de Pagos (solo DESARROLLO): carga de huellero real (carga → validar → confirmar) para Operador (col 10), Jefe Superior (col 12) y Encargados (col 11, 13).
 *  Marca: nombre de archivo 'PRUEBA-PAGOS-ASISTENCIA.xlsx'. Días lunes a sábado del mes en curso hasta ayer; el Operador llega tarde dos días.
 *  node pagos-asistencia-prueba.cjs --pg-module=... --simular | --apply | --limpiar */
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const { connection } = require("./db-development.cjs");
const NOMBRE = "PRUEBA-PAGOS-ASISTENCIA.xlsx";
const ADMIN = 20;
const PERSONAS = [
    { doc: "72508116", tarde: [4, 11] },
    { doc: "72221020", tarde: [] },
    { doc: "73774814", tarde: [9] },
    { doc: "74207015", tarde: [] },
];
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
const modo = ["--apply", "--limpiar", "--simular"].filter((m) => args.includes(m));
assert(
    pg && modo.length === 1 && args.every((x) => x.startsWith("--pg-module=") || modo.includes(x)),
    "Uso: --pg-module=... y uno de --simular | --apply | --limpiar",
);

async function como(c, uid, fn) {
    const u = (await c.query("SELECT auth_user_id FROM public.tb_usuario WHERE id=$1", [uid])).rows[0];
    await c.query("SAVEPOINT actor");
    try {
        await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [
            JSON.stringify({ sub: u.auth_user_id, role: "authenticated" }),
            u.auth_user_id,
        ]);
        await c.query("SET LOCAL ROLE authenticated");
        const r = await fn();
        await c.query("RESET ROLE");
        await c.query("RELEASE SAVEPOINT actor");
        return r;
    } catch (e) {
        await c.query("ROLLBACK TO SAVEPOINT actor");
        await c.query("RESET ROLE");
        await c.query("RELEASE SAVEPOINT actor");
        throw e;
    }
}
const rpc = (c, sql, p = []) => como(c, ADMIN, async () => (await c.query(sql, p)).rows[0].r);

async function limpiar(c) {
    const ids = (await c.query("SELECT id FROM public.tb_asistencia_carga WHERE nombre_archivo=$1", [NOMBRE])).rows.map((r) => Number(r.id));
    const out = {};
    if (ids.length) {
        out.jornadas = (await c.query("DELETE FROM public.tb_asistencia_jornada WHERE id_carga=ANY($1)", [ids])).rowCount;
        out.marcaciones = (await c.query("DELETE FROM public.tb_asistencia_marcacion WHERE id_carga=ANY($1)", [ids])).rowCount;
        out.cargas = (await c.query("DELETE FROM public.tb_asistencia_carga WHERE id=ANY($1)", [ids])).rowCount;
    }
    return out;
}

async function crear(c) {
    assert.equal(
        Number((await c.query("SELECT count(*) n FROM public.tb_asistencia_carga WHERE nombre_archivo=$1", [NOMBRE])).rows[0].n),
        0,
        "Ya hay asistencia de prueba; use --limpiar primero",
    );
    const hoy = (await c.query("SELECT (now() AT TIME ZONE 'America/Lima')::date::text d")).rows[0].d;
    const [y, m, d] = hoy.split("-").map(Number);
    const filas = [];
    let n = 0;
    for (let dia = 1; dia < d; dia++) {
        const dow = new Date(Date.UTC(y, m - 1, dia)).getUTCDay();
        if (dow === 0) continue;
        for (const p of PERSONAS) {
            const entrada = p.tarde.includes(dia) ? "09:14" : "08:55";
            const f = `${y}-${String(m).padStart(2, "0")}-${String(dia).padStart(2, "0")}`;
            filas.push({ numero_fila: ++n, documento: p.doc, nombre: "PRUEBA", fecha_hora: `${f}T${entrada}:00-05:00`, tipo_marcacion: "DESCONOCIDA" });
            filas.push({ numero_fila: ++n, documento: p.doc, nombre: "PRUEBA", fecha_hora: `${f}T18:05:00-05:00`, tipo_marcacion: "DESCONOCIDA" });
        }
    }
    assert(filas.length > 0, "No hay dias previos en el mes");
    // La consolidación recalcula el rango para TODOS los colaboradores (los demás quedarían AUSENTE en días nuevos); se conserva su estado previo.
    const docs = PERSONAS.map((p) => p.doc);
    const previas = (
        await c.query(
            "SELECT coalesce(jsonb_agg(to_jsonb(j)),'[]') x FROM public.tb_asistencia_jornada j WHERE j.id_colaborador<>ALL(SELECT id FROM public.tb_compensacion_colaborador WHERE numero_documento=ANY($1))",
            [docs],
        )
    ).rows[0].x;
    const hash = crypto
        .createHash("sha256")
        .update(NOMBRE + crypto.randomUUID())
        .digest("hex");
    const carga = await rpc(c, "SELECT public.f_post_tb_asistencia_carga($1,$2,$3,'XLSX',NULL,1,'HUELLERO-1','Total Punches','America/Lima') r", [
        NOMBRE,
        `local-import://${hash}/${NOMBRE}`,
        hash,
    ]);
    const id = Number(carga.id);
    const val = await rpc(c, "SELECT public.f_post_tb_asistencia_carga_validar($1,$2::jsonb) r", [id, JSON.stringify(filas)]);
    const conf = await rpc(c, "SELECT public.f_post_tb_asistencia_carga_confirmar($1) r", [id]);
    await c.query(
        "DELETE FROM public.tb_asistencia_jornada j WHERE j.id_colaborador<>ALL(SELECT id FROM public.tb_compensacion_colaborador WHERE numero_documento=ANY($1))",
        [docs],
    );
    await c.query(
        "INSERT INTO public.tb_asistencia_jornada OVERRIDING SYSTEM VALUE SELECT * FROM jsonb_populate_recordset(NULL::public.tb_asistencia_jornada,$1::jsonb)",
        [JSON.stringify(previas)],
    );
    const j = (
        await c.query(
            "SELECT c.numero_documento doc,count(*)::int dias,sum(coalesce(minutos_tardanza,0))::int tard FROM public.tb_asistencia_jornada j JOIN public.tb_compensacion_colaborador c ON c.id=j.id_colaborador WHERE j.id_carga=$1 GROUP BY 1 ORDER BY 1",
            [id],
        )
    ).rows;
    return { id, filas: filas.length, validacion: val.total_validas ?? val, confirmada: conf.confirmada, jornadas: j };
}

(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    try {
        await c.connect();
        await c.query("BEGIN");
        if (modo[0] === "--limpiar") {
            console.log("Limpieza:", JSON.stringify(await limpiar(c)));
            await c.query("COMMIT");
            return;
        }
        const r = await crear(c);
        console.log(JSON.stringify(r));
        assert(r.confirmada === true && r.jornadas.length === PERSONAS.length, "Carga confirmada con jornadas de las cuatro personas");
        if (modo[0] === "--apply") {
            await c.query("COMMIT");
            console.log("INSTALADO (persistente) en desarrollo");
        } else {
            await c.query("ROLLBACK");
            console.log("SIMULACION: ROLLBACK, nada persistido");
        }
    } catch (e) {
        await c.query("ROLLBACK").catch(() => {});
        console.error("ERROR", e.message);
        process.exitCode = 1;
    } finally {
        await c.end();
    }
})();
