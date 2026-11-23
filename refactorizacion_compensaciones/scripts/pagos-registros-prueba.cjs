/** Registros de prueba de Pagos (solo DESARROLLO): Auditoría (error manual), Abandono Comercial e Incidencia de Uniforme del Operador (usuario 11, colaborador 10).
 *  Marca: texto 'PRUEBA-PAGOS-REGISTROS' en detalle/motivo/título. Usa las funciones reales (captura como usuario 11, revisión como Administración).
 *  Prepara las operaciones de prueba 807 y 808 (Pendiente) con el cliente de la operación 543 para que entren en la cartera; --limpiar las devuelve a NULL.
 *  node pagos-registros-prueba.cjs --pg-module=... --simular | --apply | --limpiar */
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const { connection } = require("./db-development.cjs");
const MARCA = "PRUEBA-PAGOS-REGISTROS";
const PAG = 11,
    ADMIN = 1,
    COL_PAGOS = 10,
    OPS = [807, 808],
    OP_CLIENTE = 543;
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
const modo = ["--apply", "--limpiar", "--simular"].filter((m) => args.includes(m));
assert(
    pg && modo.length === 1 && args.every((x) => x.startsWith("--pg-module=") || modo.includes(x)),
    "Uso: --pg-module=... y uno de --simular | --apply | --limpiar",
);
const uuid = () => crypto.randomUUID();
const evid = (n) => `https://evidencia.prueba.altoque.test/${MARCA.toLowerCase()}/${n}`;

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
const rpc = (c, uid, sql, p = []) => como(c, uid, async () => (await c.query(sql, p)).rows[0].r);

async function limpiar(c) {
    const ev = (
        await c.query("SELECT id FROM public.tb_compensacion_evento WHERE titulo LIKE $1 OR datos#>>'{captura,motivo}' LIKE $1 OR descripcion LIKE $1", [
            MARCA + "%",
        ])
    ).rows.map((r) => Number(r.id));
    const fks = (
        await c.query(
            `SELECT conrelid::regclass::text t, a.attname col FROM pg_constraint k JOIN pg_attribute a ON a.attrelid=k.conrelid AND a.attnum=k.conkey[1]
         WHERE k.contype='f' AND k.confrelid=$1::regclass AND array_length(k.conkey,1)=1`,
            ["public.tb_compensacion_evento"],
        )
    ).rows;
    const borrado = {};
    if (ev.length) {
        for (const f of fks) {
            const r = await c.query(`DELETE FROM ${f.t} WHERE ${f.col}=ANY($1::bigint[])`, [ev]);
            if (r.rowCount) borrado[f.t] = r.rowCount;
        }
        borrado.tb_compensacion_evento = (await c.query("DELETE FROM public.tb_compensacion_evento WHERE id=ANY($1::bigint[])", [ev])).rowCount;
    }
    borrado.operaciones_restablecidas = (
        await c.query(
            "UPDATE public.tb_operacion_proceso SET id_cliente=NULL,dni_cliente=NULL,nombre_cliente=NULL,ruta_destino=NULL,monto_deposito_cliente=NULL WHERE id=ANY($1) AND observacion_tiempo='PRUEBA-PAGOS-ACTIVIDAD'",
            [OPS],
        )
    ).rowCount;
    return { eventos: ev, borrado };
}

async function crear(c) {
    const yaHay = Number(
        (await c.query("SELECT count(*) n FROM public.tb_compensacion_evento WHERE titulo LIKE $1 OR datos#>>'{captura,motivo}' LIKE $1", [MARCA + "%"]))
            .rows[0].n,
    );
    assert.equal(yaHay, 0, "Ya hay registros de prueba; use --limpiar primero");
    const cli = (await c.query("SELECT id_cliente,dni_cliente,nombre_cliente FROM public.tb_operacion_proceso WHERE id=$1", [OP_CLIENTE])).rows[0];
    assert(cli && cli.id_cliente, "Falta la operacion de referencia 543");
    const ops = await c.query(
        "UPDATE public.tb_operacion_proceso SET id_cliente=$1,dni_cliente=$2,nombre_cliente=$3,ruta_destino='bcp',monto_deposito_cliente=monto_transferencia_cliente WHERE id=ANY($4) AND observacion_tiempo='PRUEBA-PAGOS-ACTIVIDAD' AND nombre_estado='Pendiente'",
        [cli.id_cliente, cli.dni_cliente, cli.nombre_cliente, OPS],
    );
    assert.equal(ops.rowCount, 2, "Operaciones de prueba 807/808 no encontradas (cargar pagos-datos-prueba.cjs --apply)");
    const ids = {};
    const det = async (tipo, op, datos, ev) =>
        (await rpc(c, PAG, "SELECT public.f_post_compensacion_pagos_deteccion($1,$2,$3::jsonb,$4,$5::uuid) r", [tipo, op, JSON.stringify(datos), ev, uuid()]))
            .id;
    const hace = async (h) => (await c.query("SELECT (now()-($1||' hours')::interval)::text t", [String(h)])).rows[0].t;
    const resolver = (id, dec, com) =>
        rpc(c, ADMIN, "SELECT public.f_post_tb_compensacion_evento_resolver($1::bigint,$2,$3,NULL,NULL) r", [id, dec, `${MARCA}: ${com}`]);

    ids.error_manual_aprobado = Number(
        await det(
            "DETECCION_ERROR_MANUAL",
            OPS[0],
            { motivo: `${MARCA}: monto digitado con un cero de mas`, original: "S/ 1,000.00", corregido: "S/ 100.00" },
            evid("error-manual-1"),
        ),
    );
    ids.error_manual_pendiente = Number(
        await det(
            "DETECCION_ERROR_MANUAL",
            OPS[1],
            { motivo: `${MARCA}: titular escrito con otro apellido`, original: "Tello Campo", corregido: "Tello Campos" },
            evid("error-manual-2"),
        ),
    );
    ids.abandono_aprobado = Number(
        await det(
            "REPORTE_ABANDONO",
            OP_CLIENTE,
            {
                motivo: `${MARCA}: chat sin respuesta, atencion asumida por Pagos`,
                chat: `${MARCA} chat 1`,
                sin_respuesta_desde: await hace(5),
                atencion_asumida: await hace(4),
            },
            evid("abandono-1"),
        ),
    );
    ids.abandono_pendiente = Number(
        await det(
            "REPORTE_ABANDONO",
            OP_CLIENTE,
            {
                motivo: `${MARCA}: segundo chat abandonado reportado`,
                chat: `${MARCA} chat 2`,
                sin_respuesta_desde: await hace(3),
                atencion_asumida: await hace(2),
            },
            evid("abandono-2"),
        ),
    );
    await resolver(ids.error_manual_aprobado, "APROBADO", "error confirmado antes del pago");
    await resolver(ids.abandono_aprobado, "APROBADO", "abandono confirmado");

    const pen = (await c.query("SELECT id FROM public.tb_compensacion_penalidad_tipo WHERE codigo='PAG_OPERADOR_ALTA_DEMANDA_UNIFORME'")).rows[0].id;
    const tipoInc = (await c.query("SELECT id FROM public.tb_compensacion_evento_tipo WHERE codigo='REPORTE_PENALIDAD'")).rows[0].id;
    const inc = await rpc(
        c,
        ADMIN,
        "SELECT public.f_post_tb_compensacion_incidencia($1::bigint,$2::bigint,$3::bigint,now(),$4,7::bigint,$5,$6::jsonb,'[]'::jsonb,$7,'MANUAL') r",
        [
            tipoInc,
            pen,
            COL_PAGOS,
            `${MARCA}: falta de uniforme completo registrada para QA`,
            `${MARCA} Incidencia Uniforme`,
            JSON.stringify([{ url: evid("uniforme") }]),
            `${MARCA}-UNIFORME-${uuid()}`,
        ],
    );
    ids.incidencia_uniforme = Number(inc.id ?? inc);
    await rpc(c, ADMIN, "SELECT public.f_post_tb_compensacion_incidencia_enviar($1,$2) r", [ids.incidencia_uniforme, `${MARCA}: enviada a revision`]);
    await rpc(c, PAG, "SELECT public.f_post_tb_compensacion_incidencia_descargo($1,$2,$3::jsonb) r", [
        ids.incidencia_uniforme,
        `${MARCA}: descargo del responsable para QA`,
        JSON.stringify([{ url: evid("descargo") }]),
    ]);
    await rpc(c, 20, "SELECT public.f_post_tb_compensacion_incidencia_resolver($1,'APROBADO',$2) r", [ids.incidencia_uniforme, `${MARCA}: aprobada para QA`]);
    return ids;
}

async function verificar(c, ids) {
    const inc = await rpc(c, PAG, "SELECT public.f_get_tb_compensacion_incidencia(p_bandeja=>'TODOS',p_pagina=>1,p_tamano_pagina=>50) r");
    const mi = inc.items.find((x) => Number(x.id) === ids.incidencia_uniforme);
    assert(mi && mi.estado_evento === "APROBADO", "Incidencias devuelve la de Uniforme aprobada");
    const est = (await c.query("SELECT id,estado_evento FROM public.tb_compensacion_evento WHERE id=ANY($1)", [Object.values(ids)])).rows;
    return Object.fromEntries(est.map((e) => [e.id, e.estado_evento]));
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
        const ids = await crear(c);
        console.log("ids:", JSON.stringify(ids));
        console.log("estados:", JSON.stringify(await verificar(c, ids)));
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
