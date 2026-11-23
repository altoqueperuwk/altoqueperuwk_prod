/** Datos de prueba de Pagos (solo DESARROLLO). Marca: observacion_tiempo = 'PRUEBA-PAGOS-ACTIVIDAD'.
 *  node pagos-datos-prueba.cjs --pg-module=... --simular   inserta, informa efectos de triggers y hace ROLLBACK
 *  node pagos-datos-prueba.cjs --pg-module=... --apply     inserta de forma persistente (falla si ya existen)
 *  node pagos-datos-prueba.cjs --pg-module=... --limpiar   borra solo las filas marcadas
 *  No inserta cierres de caja: reutiliza el cierre mas reciente y fija las fechas relativas a su fecha_cierre. */
const assert = require("node:assert/strict");
const { connection } = require("./db-development.cjs");
const MARCA = "PRUEBA-PAGOS-ACTIVIDAD";
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
const modo = ["--apply", "--limpiar", "--simular"].filter((m) => args.includes(m));
assert(
    pg && modo.length === 1 && args.every((x) => x.startsWith("--pg-module=") || modo.includes(x)),
    "Uso: --pg-module=... y uno de --simular | --apply | --limpiar",
);

async function efectos(c) {
    const t = (
        await c.query(
            "SELECT table_name FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE' AND (table_name LIKE 'tb\\_compensacion\\_%' OR table_name LIKE 'tb\\_ruta\\_operacion%' OR table_name='tb_operacion_caja') ORDER BY 1",
        )
    ).rows.map((r) => r.table_name);
    const out = {};
    for (const n of t) out[n] = Number((await c.query(`SELECT count(*) n FROM public.${n}`)).rows[0].n);
    return out;
}
const diff = (a, b) =>
    Object.fromEntries(
        Object.keys(b)
            .filter((k) => a[k] !== b[k])
            .map((k) => [k, `${a[k]} -> ${b[k]}`]),
    );

async function insertar(c) {
    assert.equal(
        Number((await c.query("SELECT count(*) n FROM public.tb_operacion_proceso WHERE observacion_tiempo=$1", [MARCA])).rows[0].n),
        0,
        "Ya hay datos de prueba; use --limpiar primero",
    );
    const cierre = (await c.query("SELECT id,fecha_cierre FROM public.tb_caja_operativa_cierre ORDER BY id DESC LIMIT 1")).rows[0];
    assert(cierre, "Se requiere al menos un cierre de caja en desarrollo");
    const F = cierre.fecha_cierre;
    const ids = {};
    const ins = async (key, u, horas, banco, monto, conCierre, extra = {}) => {
        const deriva = !!extra.deriva;
        const r = await c.query(
            `INSERT INTO public.tb_operacion_proceso(tipo_servicio,nombre_estado,id_usuario,id_usuario_gestor,fecha_pagado,nombre_banco_empresa_cuenta_salida,
               monto_transferencia_cliente,id_caja_cierre_salida,flag_derivado,id_usuario_deriva,fecha_derivacion,observacion_tiempo)
             VALUES('Efectivizacion',$1::varchar,$2::bigint,$3::bigint,
               CASE WHEN $1::varchar='Pagado' THEN $4::timestamptz-($5::text||' hours')::interval END,$6,$7,$8::bigint,$9::boolean,$10::bigint,
               CASE WHEN $9::boolean THEN $4::timestamptz-($5::text||' hours')::interval END,$11) RETURNING id`,
            [extra.estado ?? "Pagado", u, extra.gestor ?? u, F, String(horas), banco, monto, conCierre ? cierre.id : null, deriva, extra.deriva ?? null, MARCA],
        );
        ids[key] = Number(r.rows[0].id);
    };
    await ins("operador_pagada_a_tiempo_1", 11, 10, "BBVA", 100, true);
    await ins("operador_pagada_a_tiempo_2", 11, 12, "BCP", 250.5, true);
    await ins("operador_pagada_cierre_tardio", 11, 60, "BBVA", 400, true);
    await ins("operador_pagada_sin_cierre_vencido", 11, 100, "Interbank", 80, false);
    await ins("recibida_de_jefe_superior", 10, 30, "BBVA", 70, false, { estado: "Pendiente", gestor: 11, deriva: 10 });
    await ins("recibida_de_encargado", 9, 28, "BCP", 90, false, { estado: "Pendiente", gestor: 11, deriva: 9 });
    await ins("jefe_pagada_a_tiempo", 10, 5, "BBVA", 300, true);
    await ins("encargado_pagada_sin_cierre_vencido", 9, 70, "Scotiabank", 150, false);
    return { ids, cierre: cierre.id };
}

(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    try {
        await c.connect();
        await c.query("BEGIN");
        if (modo[0] === "--limpiar") {
            const r = await c.query("DELETE FROM public.tb_operacion_proceso WHERE observacion_tiempo=$1 RETURNING id", [MARCA]);
            await c.query("COMMIT");
            console.log("Borradas", r.rowCount, "operaciones de prueba:", r.rows.map((x) => x.id).join(","));
            return;
        }
        const antes = await efectos(c);
        const { ids, cierre } = await insertar(c);
        const despues = await efectos(c);
        console.log("cierre de caja reutilizado:", cierre);
        console.log("ids:", JSON.stringify(ids));
        console.log("efectos en otras tablas (conteos):", JSON.stringify(diff(antes, despues)));
        const mes = (
            await c.query("SELECT date_trunc('month',fecha_cierre AT TIME ZONE 'America/Lima')::date m FROM public.tb_caja_operativa_cierre WHERE id=$1", [
                cierre,
            ])
        ).rows[0].m;
        // lectura como Operador (usuario 11) para verificar totales
        const u = (await c.query("SELECT auth_user_id FROM public.tb_usuario WHERE id=11")).rows[0];
        await c.query("SAVEPOINT lectura");
        await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [
            JSON.stringify({ sub: u.auth_user_id, role: "authenticated" }),
            u.auth_user_id,
        ]);
        await c.query("SET LOCAL ROLE authenticated");
        const r = (await c.query("SELECT public.f_get_compensacion_pagos_actividad($1::date,NULL) r", [mes])).rows[0].r;
        await c.query("ROLLBACK TO SAVEPOINT lectura");
        const me = r.colaboradores[0];
        console.log(
            "RPC Operador:",
            JSON.stringify({
                pagadas: me.operaciones_pagadas,
                monto: me.monto_pagado,
                recibidas: me.recibidas,
                dias: [me.dias_cierre_a_tiempo, me.dias_cierre_tardio],
            }),
        );
        assert.equal(me.operaciones_pagadas, 4);
        assert.equal(Number(me.monto_pagado), 830.5);
        assert.equal(me.recibidas, 2);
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
