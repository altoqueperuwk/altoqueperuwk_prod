/** Datos de prueba de Marketing (solo DESARROLLO). Marca: titulo / nombre que empieza por 'PRUEBA-MARKETING'.
 *  node marketing-datos-prueba.cjs --pg-module=... --simular   crea, verifica con las RPC y hace ROLLBACK
 *  node marketing-datos-prueba.cjs --pg-module=... --apply     crea de forma persistente (falla si ya existen)
 *  node marketing-datos-prueba.cjs --pg-module=... --limpiar   borra solo lo marcado (y sus dependientes por clave foranea)
 *  Usa las funciones reales (captura como usuario 91, revision como Administracion, incidencia). No escribe en tablas de operaciones:
 *  Recuperacion solo LEE operaciones pagadas existentes. Sin credenciales en este archivo (la conexion la resuelve db-development.cjs). */
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const { connection } = require("./db-development.cjs");
const MARCA = "PRUEBA-MARKETING";
const MKT = 91,
    ADMIN = 1,
    ASESOR = 15;
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
const modo = ["--apply", "--limpiar", "--simular"].filter((m) => args.includes(m));
assert(pg && modo.length === 1 && args.every((x) => x.startsWith("--pg-module=") || modo.includes(x)), "Uso: --pg-module=... y uno de --simular | --apply | --limpiar");
const uuid = () => crypto.randomUUID();

async function efectos(c) {
    const t = (await c.query("SELECT table_name FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE' AND (table_name LIKE 'tb\\_compensacion\\_%' OR table_name LIKE 'tb\\_operacion%') ORDER BY 1")).rows.map((r) => r.table_name);
    const out = {};
    for (const n of t) out[n] = Number((await c.query(`SELECT count(*) n FROM public.${n}`)).rows[0].n);
    return out;
}
const diff = (a, b) => Object.fromEntries(Object.keys(b).filter((k) => a[k] !== b[k]).map((k) => [k, `${a[k]} -> ${b[k]}`]));

async function como(c, uid, fn) {
    const u = (await c.query("SELECT auth_user_id FROM public.tb_usuario WHERE id=$1", [uid])).rows[0];
    await c.query("SAVEPOINT actor");
    try {
        await c.query("SELECT set_config('request.jwt.claims',$1,true), set_config('request.jwt.claim.sub',$2,true)", [JSON.stringify({ sub: u.auth_user_id, role: "authenticated" }), u.auth_user_id]);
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
    const ev = (await c.query("SELECT id FROM public.tb_compensacion_evento WHERE titulo LIKE $1", [MARCA + "%"])).rows.map((r) => Number(r.id));
    const camp = (await c.query("SELECT id FROM public.tb_compensacion_marketing_campana WHERE nombre LIKE $1", [MARCA + "%"])).rows.map((r) => Number(r.id));
    const fks = (await c.query(
        `SELECT conrelid::regclass::text t, a.attname col FROM pg_constraint k JOIN pg_attribute a ON a.attrelid=k.conrelid AND a.attnum=k.conkey[1]
         WHERE k.contype='f' AND k.confrelid=$1::regclass AND array_length(k.conkey,1)=1`, ["public.tb_compensacion_evento"])).rows;
    const borrado = {};
    if (ev.length) {
        // seguimiento y demas colas se vacian por clave foranea; los disparadores de borrado pueden reencolar invalidaciones.
        for (const f of fks) {
            const r = await c.query(`DELETE FROM ${f.t} WHERE ${f.col}=ANY($1::bigint[])`, [ev]);
            if (r.rowCount) borrado[f.t] = r.rowCount;
        }
        borrado.tb_compensacion_evento = (await c.query("DELETE FROM public.tb_compensacion_evento WHERE id=ANY($1::bigint[])", [ev])).rowCount;
    }
    if (camp.length) borrado.tb_compensacion_marketing_campana = (await c.query("DELETE FROM public.tb_compensacion_marketing_campana WHERE id=ANY($1::bigint[])", [camp])).rowCount;
    return { eventos: ev, campanas: camp, borrado };
}

async function crear(c) {
    const yaHay = Number((await c.query("SELECT count(*) n FROM public.tb_compensacion_evento WHERE titulo LIKE $1", [MARCA + "%"])).rows[0].n);
    assert.equal(yaHay, 0, "Ya hay datos de prueba; use --limpiar primero");
    const hoy = (await c.query("SELECT (now() AT TIME ZONE 'America/Lima')::date::text d")).rows[0].d;
    const mes = hoy.slice(0, 7) + "-01";
    const ids = {};
    const evid = (n) => `https://ejemplo.invalid/${MARCA.toLowerCase()}/${n}.png`;
    const captura = async (tipo, valores) => {
        const r = await rpc(c, MKT, "SELECT public.f_post_compensacion_marketing_captura($1,$2::jsonb,$3::uuid,true,NULL) r", [tipo, JSON.stringify(valores), uuid()]);
        assert.equal(r.estado, "PENDIENTE");
        return Number(r.id);
    };
    const revisar = async (id, decision, motivo) => rpc(c, ADMIN, "SELECT public.f_post_compensacion_marketing_revision($1,$2,$3) r", [id, decision, motivo]);

    // Campana (funcion real, como Marketing)
    const camp = await rpc(c, MKT, "SELECT public.f_post_compensacion_marketing_campana($1::jsonb,$2::uuid) r", [JSON.stringify({ nombre: `${MARCA} Campana de noviembre`, descripcion: "Campana de prueba para QA de Marketing", canal: "TIKTOK", fecha_inicio: mes, evidencia: evid("campana") }), uuid()]);
    ids.campana = Number(camp.id);
    const base = { fecha: hoy, campana_id: ids.campana };

    // Videos: pendiente, aprobado (con monto), rechazado (con respuesta)
    const video = (n, vistas, likes, comentarios) => ({ ...base, titulo: `${MARCA} Video ${n}`, descripcion: `Video de prueba ${n}`, publicacion: `https://tiktok.invalid/${MARCA.toLowerCase()}/${n}`, vistas, likes, comentarios, evidencia: evid("video-" + n) });
    ids.video_pendiente = await captura("VIDEO_VIRAL", video("pendiente", 1000000, 50000, 3000));
    ids.video_aprobado = await captura("VIDEO_VIRAL", video("aprobado", 1000000, 50000, 3000));
    ids.video_rechazado = await captura("VIDEO_VIRAL", video("rechazado", 1000000, 50000, 3000));
    await revisar(ids.video_aprobado, "APROBADO", `${MARCA}: metricas verificadas con la evidencia adjunta`);
    await revisar(ids.video_rechazado, "RECHAZADO", `${MARCA}: la evidencia no muestra las metricas declaradas`);

    // Recuperacion: solo LECTURA de operaciones pagadas existentes (no se escribe en operaciones)
    const ops = (await c.query(`SELECT o.id,o.dni_cliente FROM public.tb_operacion_proceso o JOIN public.tb_cliente cl ON cl.id=o.id_cliente
        CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) d WHERE d->>'es_final'='true' AND d->>'pagada'='true' AND o.dni_cliente ~ '^[0-9]{8}$'
        AND o.dni_cliente=cl.numero_documento AND o.observacion_tiempo IS NULL AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id)
        AND date_trunc('month',(d->>'fecha_pago')::timestamptz AT TIME ZONE 'America/Lima')=$1::date ORDER BY o.id DESC`, [mes])).rows;
    const distintas = [];
    for (const o of ops) if (!distintas.find((x) => x.dni_cliente === o.dni_cliente)) distintas.push(o);
    assert(distintas.length >= 2, "Se requieren dos clientes con operacion final pagada en el mes");
    const recu = (o, n) => ({ ...base, titulo: `${MARCA} Recuperacion ${n}`, descripcion: `Cliente de prueba ${n}`, dni: o.dni_cliente, operacion_id: Number(o.id), evidencia: evid("recuperacion-" + n) });
    ids.recuperacion_pendiente = await captura("RECUPERACION_CLIENTE", recu(distintas[0], "pendiente"));
    ids.recuperacion_aprobada = await captura("RECUPERACION_CLIENTE", recu(distintas[1], "aprobada"));
    ids.operaciones_leidas = [Number(distintas[0].id), Number(distintas[1].id)];
    // El validador real exige >60 dias sin operar; en desarrollo ningun cliente lo cumple. Se intenta el flujo real y, si lo rechaza,
    // se deja APROBADA directamente (misma forma que escribe la revision) con la limitacion documentada.
    try {
        await c.query("SAVEPOINT rec");
        await revisar(ids.recuperacion_aprobada, "APROBADO", `${MARCA}: recuperacion verificada`);
        await c.query("RELEASE SAVEPOINT rec");
        ids.recuperacion_aprobacion = "flujo real";
    } catch (e) {
        await c.query("ROLLBACK TO SAVEPOINT rec");
        ids.recuperacion_aprobacion = "FORZADA (" + e.message + ")";
        const imp = (await c.query("SELECT coalesce((criterios_validacion_snapshot#>>'{regla_registro,importe}')::numeric,(criterios_validacion_snapshot->>'importe')::numeric,0) i FROM public.tb_compensacion_evento WHERE id=$1", [ids.recuperacion_aprobada])).rows[0].i;
        await c.query("UPDATE public.tb_compensacion_evento SET estado_evento='APROBADO',importe_aprobado=$2,fecha_actualizacion=clock_timestamp() WHERE id=$1", [ids.recuperacion_aprobada, Number(imp) || 1]);
        await c.query(
            "INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision) SELECT $1,coalesce(max(numero_paso),0)+1,'REVISION','APROBADO',$2,$3,'{\"prueba\":true}' FROM public.tb_compensacion_evento_revision WHERE id_evento=$1",
            [ids.recuperacion_aprobada, `${MARCA}: aprobada por datos de prueba (el cliente no cumple los 60 dias; solo ilustra el estado)`, ADMIN]
        );
    }

    // Alertas Temprana (hoy, asesor ATC 15): pendiente y aprobada con la penalidad ligada por el flujo real
    const alerta = (n) => ({ fecha: hoy, titulo: `${MARCA} Alerta ${n}`, descripcion: `Alerta de prueba ${n}`, responsable_id: ASESOR, motivo_tipo: "ERROR_DATOS", conversacion: `${MARCA}-CONV-${n}`, evidencia: evid("alerta-" + n) });
    ids.alerta_pendiente = await captura("ALERTA_TEMPRANA", alerta("pendiente"));
    ids.alerta_aprobada = await captura("ALERTA_TEMPRANA", alerta("aprobada"));
    await revisar(ids.alerta_aprobada, "APROBADO", `${MARCA}: error de datos confirmado en la conversacion`);

    // Incidencia de Uniforme aprobada para Marketing (usuario 91, colaborador 51): registra y resuelve Administracion (flujo real)
    const pen = (await c.query("SELECT id FROM public.tb_compensacion_penalidad_tipo WHERE codigo='MKT_UNIFORME'")).rows[0].id;
    const tipoInc = (await c.query("SELECT id FROM public.tb_compensacion_evento_tipo WHERE codigo='REPORTE_PENALIDAD'")).rows[0].id;
    const inc = await rpc(
        c,
        ADMIN,
        "SELECT public.f_post_tb_compensacion_incidencia($1::bigint,$2::bigint,51::bigint,now(),$3,7::bigint,$4,$5::jsonb,'[]'::jsonb,$6,'MANUAL') r",
        [tipoInc, pen, `${MARCA}: falta de uniforme completo registrada para QA`, `${MARCA} Incidencia Uniforme`, JSON.stringify([{ url: evid("uniforme") }]), `${MARCA}-UNIFORME-${uuid()}`]
    );
    ids.incidencia_uniforme = Number(inc.id ?? inc);
    await rpc(c, ADMIN, "SELECT public.f_post_tb_compensacion_incidencia_enviar($1,$2) r", [ids.incidencia_uniforme, `${MARCA}: enviada a revision`]);
    await rpc(c, MKT, "SELECT public.f_post_tb_compensacion_incidencia_descargo($1,$2,$3::jsonb) r", [ids.incidencia_uniforme, `${MARCA}: descargo del responsable para QA`, JSON.stringify([{ url: evid("descargo") }])]);
    await rpc(c, 20, "SELECT public.f_post_tb_compensacion_incidencia_resolver($1,'APROBADO',$2) r", [ids.incidencia_uniforme, `${MARCA}: aprobada para QA`]);
    return { ids, hoy, mes };
}

async function verificar(c, { ids, mes }) {
    const mkt = (t) => rpc(c, MKT, "SELECT public.f_get_compensacion_marketing($1,$2::date,'','',1,100) r", [t, mes]);
    const vv = await mkt("VIDEO_VIRAL");
    const est = Object.fromEntries(vv.items.map((x) => [Number(x.id), x]));
    assert.equal(est[ids.video_pendiente].estado, "PENDIENTE");
    assert.equal(est[ids.video_aprobado].estado, "APROBADO");
    assert(Number(est[ids.video_aprobado].importe) > 0, "video aprobado con monto");
    assert.equal(est[ids.video_rechazado].estado, "RECHAZADO");
    assert(est[ids.video_rechazado].resultado, "rechazado con respuesta");
    const rc = Object.fromEntries((await mkt("RECUPERACION_CLIENTE")).items.map((x) => [Number(x.id), x]));
    assert.equal(rc[ids.recuperacion_pendiente].estado, "PENDIENTE");
    assert.equal(rc[ids.recuperacion_aprobada].estado, "APROBADO");
    const al = Object.fromEntries((await mkt("ALERTA_TEMPRANA")).items.map((x) => [Number(x.id), x]));
    assert.equal(al[ids.alerta_pendiente].estado, "PENDIENTE");
    const ap = al[ids.alerta_aprobada];
    assert.equal(ap.estado, "APROBADO");
    assert(ap.vinculo_penalidad && ap.vinculo_penalidad.codigo_penalidad && Number(ap.vinculo_penalidad.importe_bono) > 0, "vinculo_penalidad de la alerta aprobada");
    const inc = await rpc(c, MKT, "SELECT public.f_get_tb_compensacion_incidencia(p_bandeja=>'TODOS',p_pagina=>1,p_tamano_pagina=>50) r");
    const mi = inc.items.find((x) => Number(x.id) === ids.incidencia_uniforme);
    assert(mi && mi.estado_evento === "APROBADO", "Incidencias devuelve la incidencia de Uniforme aprobada");
    const dash = await rpc(c, MKT, "SELECT public.f_get_compensacion_mis_dashboard($1::date) r", [mes]).catch((e) => ({ error: e.message }));
    assert(Array.isArray(dash.items) && dash.items.length >= 5 && dash.items.every((x) => x.origen), "Dashboard lista las filas con Origen");
    assert(dash.items.some((x) => String(x.id).endsWith(":" + ids.alerta_aprobada)) && dash.items.some((x) => String(x.id).endsWith(":" + ids.video_aprobado)), "Dashboard incluye bonos aprobados");
    return { video: vv.kpis, vinculo: ap.vinculo_penalidad, estado_calculo: { recuperacion_aprobada: rc[ids.recuperacion_aprobada].estado_calculo, alerta_aprobada: ap.estado_calculo }, dashboard: { kpis: dash.kpis, items: (dash.items || []).map((x) => `${x.id}|${x.codigo}|${x.estado}|${x.origen}|${x.importe}`) } };
}

(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    try {
        await c.connect();
        await c.query("BEGIN");
        if (modo[0] === "--limpiar") {
            const antes = await efectos(c);
            const r = await limpiar(c);
            await c.query("COMMIT");
            console.log("Limpieza:", JSON.stringify(r));
            console.log("efectos:", JSON.stringify(diff(antes, await efectos(c))));
            return;
        }
        const antes = await efectos(c);
        const op0 = (await c.query("SELECT count(*)::int n, coalesce(sum(id),0)::bigint s FROM public.tb_operacion_proceso")).rows[0];
        const r = await crear(c);
        console.log("ids:", JSON.stringify(r.ids));
        console.log("efectos de triggers/funciones (conteos):", JSON.stringify(diff(antes, await efectos(c))));
        assert.deepEqual((await c.query("SELECT count(*)::int n, coalesce(sum(id),0)::bigint s FROM public.tb_operacion_proceso")).rows[0], op0, "tb_operacion_proceso no debe cambiar");
        const v = await verificar(c, r);
        console.log("verificacion RPC como usuario 91:", JSON.stringify(v));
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
