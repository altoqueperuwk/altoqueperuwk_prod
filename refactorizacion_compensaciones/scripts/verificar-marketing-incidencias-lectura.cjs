/** SQL144 + SQL145 + SQL146 (Marketing, rol 6): solo desarrollo; valida con ROLLBACK. --apply confirma tras validar.
 *  El conjunto representativo (campana, video, recuperacion, alertas, incidencias propias) se crea SIEMPRE dentro de un SAVEPOINT
 *  que se descarta; no persiste nada. --conjunto imprime los ids del conjunto. No toca tablas de operaciones. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x === "--conjunto" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply"),
    verbose = args.includes("--conjunto");
const leer = (f) =>
    fs
        .readFileSync(path.join(root, "backend/backend_implementacion", f), "utf8")
        .replaceAll("\r\n", "\n")
        .split("\n")
        .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
        .join("\n");
const sqls = [leer("144.compensaciones_marketing_rutas_incidencias_puntualidad.sql"), leer("145.compensaciones_incidencias_lectura_marketing.sql"), leer("146.compensaciones_marketing_alerta_vinculo_lectura.sql")];
const MKT = 91; // marketing (hidasor258@macsnipe.com), colaborador 51
const MES = "date_trunc('month',(now() AT TIME ZONE 'America/Lima'))::date";
const azar = () => Math.random().toString(36).slice(2);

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
const one = (c, uid, q, p = []) => asUser(c, uid, async () => (await c.query(q, p)).rows[0].r);
const lista = (c, uid, bandeja = "TODOS") => one(c, uid, "SELECT public.f_get_tb_compensacion_incidencia(p_bandeja=>$1,p_pagina=>1,p_tamano_pagina=>50) r", [bandeja]);
const personal = (c, uid, concepto) =>
    one(c, uid, "SELECT public.f_get_tb_compensacion_incidencia_personal(p_bandeja=>'TODOS',p_pagina=>1,p_tamano_pagina=>50,p_concepto=>$1) r", [concepto]);
const catalogo = (c, uid) => one(c, uid, "SELECT public.f_get_tb_compensacion_incidencia_catalogo(NULL,NULL) r");
const mkt = (c, uid, tipo) => one(c, uid, `SELECT public.f_get_compensacion_marketing($1,${MES},'','',1,20) r`, [tipo]);
async function rechaza(c, uid, q, re) {
    let msg = null;
    await asUser(c, uid, async () => {
        await c.query("SAVEPOINT bad");
        try {
            await c.query(q);
        } catch (e) {
            msg = e.message;
            await c.query("ROLLBACK TO SAVEPOINT bad");
        }
    });
    assert(msg && re.test(msg), `esperaba ${re} y fue: ${msg}`);
}
const huella = async (c) =>
    (await c.query("SELECT md5(string_agg(p.oid::regprocedure::text||md5(p.prosrc),',' ORDER BY p.oid::regprocedure::text)) h, count(*)::int n FROM pg_proc p WHERE p.proname LIKE 'f\\_post\\_%compensacion%' OR p.proname LIKE 'f\\_put\\_%compensacion%' OR p.proname='f_private_compensacion_contexto'")).rows[0];

/** Conjunto representativo de Marketing (solo dentro de un SAVEPOINT). Devuelve los ids creados. */
async function crearConjunto(c) {
    const cols = (await c.query("SELECT column_name FROM information_schema.columns WHERE table_schema='public' AND table_name='tb_compensacion_evento' AND is_generated='NEVER' AND is_identity='NO' ORDER BY ordinal_position")).rows.map((r) => r.column_name);
    const tipos = Object.fromEntries((await c.query("SELECT codigo,id FROM public.tb_compensacion_evento_tipo WHERE codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA','AUDITORIA_ACTIVA')")).rows.map((r) => [r.codigo, Number(r.id)]));
    const pen = Object.fromEntries((await c.query("SELECT codigo,id FROM public.tb_compensacion_penalidad_tipo WHERE codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA','ATC_ERROR_DATOS')")).rows.map((r) => [r.codigo, Number(r.id)]));
    const base = (await c.query("SELECT id FROM public.tb_compensacion_evento ORDER BY id LIMIT 1")).rows[0];
    assert(base, "se requiere al menos un evento base en desarrollo");
    const camp = Number(
        (await c.query("INSERT INTO public.tb_compensacion_marketing_campana(id_colaborador,id_usuario,clave,nombre,descripcion,canal,fecha_inicio) VALUES(51,$1,gen_random_uuid(),'PRUEBA-MARKETING campana','Conjunto representativo descartable','TIKTOK',(now() AT TIME ZONE 'America/Lima')::date) RETURNING id", [MKT])).rows[0].id
    );
    const clon = async (o) => {
        const vals = cols.filter((k) => k in o).map((k) => o[k]);
        let i = 1;
        const exprs = cols.map((k) => (k in o ? `$${++i}` : k));
        const r = await c.query(`INSERT INTO public.tb_compensacion_evento(${cols.join(",")}) SELECT ${exprs.join(",")} FROM public.tb_compensacion_evento WHERE id=$1 RETURNING id`, [base.id, ...vals]);
        return Number(r.rows[0].id);
    };
    const ahora = (await c.query("SELECT now() n")).rows[0].n;
    const periodo = (await c.query(`SELECT ${MES} p`)).rows[0].p;
    const comun = {
        id_colaborador_beneficiario: 51,
        id_colaborador_responsable: null,
        id_penalidad_tipo: null,
        id_usuario_registra: MKT,
        fecha_evento: ahora,
        periodo_imputacion: periodo,
        evidencia: JSON.stringify([{ url: "https://ejemplo.invalid/evidencia.png", nombre: "evidencia" }]),
        importe_aprobado: null,
        id_sucursal_origen: null,
        id_sucursal_responsable: null,
    };
    const cap = (extra) => JSON.stringify({ flujo: "MARKETING_CAPTURA_V1", captura: { campana_id: camp, ...extra } });
    const ids = { campana: camp };
    const nuevo = (tipo, estado, extra, o = {}) => clon({ ...comun, id_tipo_evento: tipos[tipo], estado_evento: estado, datos: cap(extra), clave_origen: `PRUEBA-MARKETING-${tipo}-${estado}-${azar()}`, ...o });
    ids.video_pendiente = await nuevo("VIDEO_VIRAL", "PENDIENTE", { publicacion: "https://tiktok.invalid/v/1", vistas: 100000, likes: 5000, comentarios: 300 });
    ids.video_aprobado = await nuevo("VIDEO_VIRAL", "APROBADO", { publicacion: "https://tiktok.invalid/v/2", vistas: 100000, likes: 5000, comentarios: 300 }, { importe_aprobado: 50 });
    ids.video_rechazado = await nuevo("VIDEO_VIRAL", "RECHAZADO", { publicacion: "https://tiktok.invalid/v/3", vistas: 10, likes: 1, comentarios: 0 });
    ids.recuperacion_pendiente = await nuevo("RECUPERACION_CLIENTE", "PENDIENTE", { dni: "00000000", operacion_id: 0 });
    const sede = { id_colaborador_responsable: 15, id_sucursal_origen: 1, id_sucursal_responsable: 1 };
    ids.alerta_pendiente = await nuevo("ALERTA_TEMPRANA", "PENDIENTE", { conversacion: "PRUEBA-CONV-1", motivo_tipo: "ERROR_DATOS" }, sede);
    ids.alerta_aprobada = await nuevo("ALERTA_TEMPRANA", "APROBADO", { conversacion: "PRUEBA-CONV-2", motivo_tipo: "ERROR_DATOS" }, { ...sede, importe_aprobado: 0.5 });
    await c.query("UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('revision_marketing',jsonb_build_object('codigo_penalidad','ATC_ERROR_DATOS','id_penalidad_tipo',$2::bigint)) WHERE id=$1", [ids.alerta_aprobada, pen.ATC_ERROR_DATOS ?? null]);
    // incidencias de Marketing (penalidades MKT_*) clonando una auditoria existente
    const inc = (codigo, estado, resp) =>
        clon({ id_tipo_evento: tipos.AUDITORIA_ACTIVA, id_penalidad_tipo: pen[codigo], id_colaborador_responsable: resp, id_colaborador_beneficiario: 7, estado_evento: estado, importe_aprobado: estado === "APROBADO" ? 10 : null, clave_origen: `PRUEBA-MARKETING-${codigo}-${estado}-${azar()}` });
    ids.incidencia_uniforme = await inc("MKT_UNIFORME", "APROBADO", 51);
    ids.incidencia_indisciplina = await inc("MKT_INDISCIPLINA", "PENDIENTE", 51);
    ids.incidencia_ajena = await inc("MKT_UNIFORME", "PENDIENTE", 15);
    return ids;
}

async function checks(c) {
    const w0 = await huella(c);
    const cuenta = async () => (await c.query("SELECT (SELECT count(*) FROM public.tb_compensacion_evento)::int e,(SELECT count(*) FROM public.tb_operacion_proceso)::int o")).rows[0];
    const n0 = await cuenta();
    // (a) lista blanca de rutas
    const nav = await one(c, MKT, "SELECT public.f_get_tb_navegacion_x_usuario(91) r");
    for (const r of ["/compensaciones/incidencias", "/compensaciones/otros-bonos/bono_puntualidad", "/compensaciones/resumen", "/compensaciones/otros-bonos/video_viral", "/compensaciones/otros-bonos/recuperacion_cliente", "/compensaciones/otros-bonos/alerta_temprana"])
        assert(nav.rutas_permitidas.includes(r), `rutas_permitidas debe incluir ${r}`);
    for (const r of ["/compensaciones/liquidaciones", "/compensaciones/colaboradores", "/compensaciones/configuracion"]) assert(!nav.rutas_permitidas.includes(r), `Marketing no debe ver ${r}`);
    // (c) seguimiento MKT_*
    for (const k of ["MKT_UNIFORME", "MKT_INDISCIPLINA"]) {
        const r = await one(c, MKT, `SELECT public.f_get_compensacion_mis_bonos_descuentos_detalle(${MES},'SEGUIMIENTO',$1,1,20) r`, [k]);
        assert.equal(r.codigo, k);
    }
    await rechaza(c, MKT, `SELECT public.f_get_compensacion_mis_bonos_descuentos_detalle(${MES},'SEGUIMIENTO','MKT_OTRO',1,20)`, /Concepto invalido/);
    // conjunto representativo (descartable)
    await c.query("SAVEPOINT conjunto");
    const ids = await crearConjunto(c);
    if (verbose) console.log("conjunto (se descarta):", JSON.stringify(ids));
    // (b) Incidencias en lectura propia
    const mine = await lista(c, MKT);
    const vis = mine.items.map((x) => Number(x.id));
    assert(vis.includes(ids.incidencia_uniforme) && vis.includes(ids.incidencia_indisciplina), "Marketing ve sus incidencias como responsable");
    assert(!vis.includes(ids.incidencia_ajena), "Marketing no ve incidencias ajenas");
    assert(mine.items.every((x) => Number(x.id_colaborador_responsable) === 51));
    assert(mine.resumen && "aprobados" in mine.resumen);
    const pu = await personal(c, MKT, "UNIFORME");
    assert(pu.items.some((x) => Number(x.id) === ids.incidencia_uniforme), "personal UNIFORME lista la propia");
    assert(pu.items.every((x) => Number(x.id_colaborador_responsable) === 51));
    const pi = await personal(c, MKT, "INDISCIPLINA");
    assert(pi.items.some((x) => Number(x.id) === ids.incidencia_indisciplina));
    const cat = await catalogo(c, MKT);
    assert(Array.isArray(cat.tipos) && Array.isArray(cat.penalidades));
    // Marketing no puede revisar incidencias
    await rechaza(c, MKT, `SELECT public.f_post_tb_compensacion_incidencia_resolver(${ids.incidencia_indisciplina},'APROBADO','prueba de rechazo de revision')`, /./);
    // Admin conserva alcance global
    const adm = (await lista(c, 1)).items.map((x) => Number(x.id));
    for (const i of [ids.incidencia_uniforme, ids.incidencia_ajena]) assert(adm.includes(i), "Admin conserva alcance global");
    // Pagos (rol 2) sin cambios: el usuario 8 sin menu sigue rechazado
    await rechaza(c, 8, "SELECT public.f_get_tb_compensacion_incidencia(p_bandeja=>'TODOS')", /acceso|Sistema/);
    // Marketing ve sus capturas en las tres pantallas
    const vv = await mkt(c, MKT, "VIDEO_VIRAL");
    assert.equal(vv.items.length, 3, "Video Viral: pendiente, aprobado y rechazado");
    assert.deepEqual(vv.kpis, { pendientes: 1, aprobados: 1, rechazados: 1 });
    assert.equal((await mkt(c, MKT, "RECUPERACION_CLIENTE")).items.length, 1);
    const al = await mkt(c, MKT, "ALERTA_TEMPRANA");
    assert.equal(al.items.length, 2);
    assert(al.items.every((x) => x.puede_revisar === false), "Marketing no revisa sus propias alertas");
    // SQL146: vinculo bono-penalidad en Alerta Temprana (solo lectura)
    const apr = al.items.find((x) => Number(x.id) === ids.alerta_aprobada),
        pend = al.items.find((x) => Number(x.id) === ids.alerta_pendiente);
    assert.equal(apr.vinculo_penalidad.codigo_penalidad, "ATC_ERROR_DATOS");
    assert(Number(apr.vinculo_penalidad.id_penalidad_tipo) > 0 && Number(apr.vinculo_penalidad.importe_bono) === 0.5);
    assert.equal(Number(apr.id_colaborador_responsable), 15);
    assert(apr.vinculo_penalidad.asesor_responsable, "nombre del asesor responsable");
    assert.equal(pend.vinculo_penalidad.codigo_penalidad, null, "pendiente: aun sin penalidad");
    assert(vv.items.every((x) => x.vinculo_penalidad === null || x.vinculo_penalidad === undefined), "solo Alerta Temprana lleva vinculo");
    // D2 (informativo): quien revisa. Jefe de Tienda de la sede 1 (usuario 15) y Administracion.
    await c.query("INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado) SELECT 15,pm.id,1 FROM public.tb_permiso_menu pm WHERE pm.ruta IN('/compensaciones/resumen','/compensaciones/otros-bonos/alerta_temprana','/compensaciones/otros-bonos/recuperacion_cliente','/compensaciones/otros-bonos/video_viral') AND NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario x WHERE x.id_usuario=15 AND x.id_permiso_menu=pm.id)");
    const informe = {};
    for (const t of ["ALERTA_TEMPRANA", "RECUPERACION_CLIENTE", "VIDEO_VIRAL"]) {
        informe[t] = {};
        for (const [nombre, uid] of [["jefe_tienda_15", 15], ["admin", 1]]) {
            try {
                const r = await mkt(c, uid, t);
                informe[t][nombre] = { es_revisor: r.es_revisor, items_visibles: r.items.length, puede_revisar: r.items.filter((x) => x.puede_revisar).length };
            } catch (e) {
                informe[t][nombre] = { error: e.message };
            }
        }
    }
    console.log("D2 quien revisa (informativo):", JSON.stringify(informe));
    await c.query("ROLLBACK TO SAVEPOINT conjunto");
    await c.query("RELEASE SAVEPOINT conjunto");
    // Anon sin EXECUTE; escrituras y contexto intactos; sin residuos
    assert.equal((await c.query("SELECT has_function_privilege('anon','public.f_private_compensacion_incidencias_contexto_lectura()','EXECUTE') ok")).rows[0].ok, false);
    assert.deepEqual(await huella(c), w0, "contexto/escrituras cambiaron");
    assert.deepEqual(await cuenta(), n0, "el conjunto no se descarto");
    console.log("validado: rutas, Incidencias lectura propia, seguimiento MKT_*; huella escrituras", w0.h, `(${w0.n} funciones) intacta`);
}

(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    let tx = false;
    try {
        await c.connect();
        await c.query("BEGIN");
        tx = true;
        const antes = await huella(c);
        console.log("huella escrituras antes:", antes.h, antes.n);
        for (const s of sqls) await c.query(s);
        await checks(c);
        if (apply) {
            await c.query("COMMIT");
            tx = false;
            console.log("INSTALADO en desarrollo (144, 145 y 146)");
        } else {
            await c.query("ROLLBACK");
            tx = false;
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
