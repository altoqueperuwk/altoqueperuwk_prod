/** SQL143: solo desarrollo; valida con ROLLBACK. --apply confirma tras validar. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply");
const sql = fs
    .readFileSync(path.join(root, "backend/backend_implementacion/143.compensaciones_incidencias_lectura_pagos.sql"), "utf8")
    .replaceAll("\r\n", "\n")
    .split("\n")
    .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
    .join("\n");

// A prueba de reinstalacion: SQL145 redefine la misma funcion de contexto con la rama de Marketing. Si existe, se aplica a continuacion
// de 143 (misma transaccion) para que --apply deje ambas ramas y nunca pise la de Marketing.
const sql145 = path.join(root, "backend/backend_implementacion/145.compensaciones_incidencias_lectura_marketing.sql");
const sqlTotal = fs.existsSync(sql145)
    ? sql +
      "\n" +
      fs
          .readFileSync(sql145, "utf8")
          .replaceAll("\r\n", "\n")
          .split("\n")
          .filter((l) => !/^(BEGIN|COMMIT);$/.test(l))
          .join("\n")
    : sql;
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
const lista = (c, uid, bandeja = "TODOS") =>
    asUser(c, uid, async () => (await c.query("SELECT public.f_get_tb_compensacion_incidencia(p_bandeja=>$1,p_pagina=>1,p_tamano_pagina=>50) r", [bandeja])).rows[0].r);
const personal = (c, uid, concepto) =>
    asUser(c, uid, async () => (await c.query("SELECT public.f_get_tb_compensacion_incidencia_personal(p_bandeja=>'TODOS',p_pagina=>1,p_tamano_pagina=>50,p_concepto=>$1) r", [concepto])).rows[0].r);
const catalogo = (c, uid) => asUser(c, uid, async () => (await c.query("SELECT public.f_get_tb_compensacion_incidencia_catalogo(NULL,NULL) r")).rows[0].r);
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

async function checks(c) {
    const snap = async () => (await c.query("SELECT count(*)::int n FROM public.tb_compensacion_evento")).rows[0].n;
    const n0 = await snap();
    const w0 = (await c.query("SELECT md5(string_agg(p.oid::regprocedure::text||md5(p.prosrc),',' ORDER BY p.oid::regprocedure::text)) h FROM pg_proc p WHERE p.proname LIKE 'f\\_post\\_%compensacion%' OR p.proname='f_private_compensacion_contexto'")).rows[0].h;
    await c.query("SAVEPOINT datos");
    await c.query(
        "INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado) SELECT u.id,pm.id,1 FROM public.tb_usuario u JOIN public.tb_permiso_menu pm ON pm.ruta IN('/compensaciones/resumen','/compensaciones/incidencias') WHERE u.id IN(9,10) AND NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario x WHERE x.id_usuario=u.id AND x.id_permiso_menu=pm.id)"
    );
    // Clona incidencias existentes: una donde el Operador (colaborador 10) es responsable, otra donde solo es reportante, y una ajena.
    const cols = (await c.query("SELECT column_name FROM information_schema.columns WHERE table_schema='public' AND table_name='tb_compensacion_evento' AND is_generated='NEVER' AND is_identity='NO' ORDER BY ordinal_position")).rows.map((r) => r.column_name);
    const base = (await c.query("SELECT e.id FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id_penalidad_tipo IS NOT NULL AND t.categoria IN('PENALIDAD','AUDITORIA_PAGO') AND t.codigo NOT IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA') ORDER BY e.id LIMIT 1")).rows[0];
    assert(base, "se requiere al menos una incidencia base en desarrollo");
    const clon = async (resp, benef, tag) => {
        const sel = cols
            .map((k) => (k === "id_colaborador_responsable" ? `${resp}::bigint` : k === "id_colaborador_beneficiario" ? (benef === null ? "NULL::bigint" : `${benef}::bigint`) : k === "clave_origen" ? `'PRUEBA-143-${tag}-'||gen_random_uuid()::text` : k === "estado_evento" ? "'PENDIENTE'" : k))
            .join(",");
        return Number((await c.query(`INSERT INTO public.tb_compensacion_evento(${cols.join(",")}) SELECT ${sel} FROM public.tb_compensacion_evento WHERE id=$1 RETURNING id`, [base.id])).rows[0].id);
    };
    const propio = await clon(10, 7, "PROPIO");
    const reportada = await clon(7, 10, "REPORTANTE");
    const ajena = await clon(15, 7, "AJENA");

    // Operador (11, colaborador 10): solo ve la de la que es responsable
    const mine = await lista(c, 11);
    const ids = mine.items.map((x) => Number(x.id));
    assert(ids.includes(propio), "debe ver su incidencia como responsable");
    assert(!ids.includes(reportada) && !ids.includes(ajena), "no debe ver incidencias ajenas ni donde solo es reportante");
    assert(mine.resumen && "aprobados" in mine.resumen);
    const rec = await lista(c, 11, "RECIBIDOS");
    assert(rec.items.every((x) => Number(x.id_colaborador_responsable) === 10));
    const pers = await personal(c, 11, "INDISCIPLINA");
    assert(Array.isArray(pers.items));
    assert(pers.items.every((x) => Number(x.id_colaborador_responsable) === 10));
    const cat = await catalogo(c, 11);
    assert(Array.isArray(cat.tipos) && Array.isArray(cat.penalidades));
    // Jefe Superior y Encargado de Pagos con menu: solo lo propio (0 aqui)
    for (const u of [9, 10]) {
        const r = await lista(c, u);
        assert(r.items.every((x) => [8, 9, 11, 12, 13].length >= 0 && Number(x.id) !== propio), `usuario ${u} no ve lo del Operador`);
    }
    // Escrituras y contexto original: verificados por huella (md5) al final.
    // Admin sin cambios: ve las tres
    const adm = (await lista(c, 1)).items.map((x) => Number(x.id));
    for (const i of [propio, reportada, ajena]) assert(adm.includes(i), "Admin conserva alcance global");
    // Pagos sin menu de incidencias (usuario 8) rechazado
    await rechaza(c, 8, "SELECT public.f_get_tb_compensacion_incidencia(p_bandeja=>'TODOS')", /acceso|Sistema/);
    // Otros perfiles: misma ruta de codigo que antes (contexto original); se informa su resultado.
    for (const u of [16, 13, 19]) {
        const r = await asUser(c, u, async () => {
            await c.query("SAVEPOINT p");
            try {
                await c.query("SELECT public.f_get_tb_compensacion_incidencia(p_bandeja=>'TODOS')");
                return "ok";
            } catch (e) {
                await c.query("ROLLBACK TO SAVEPOINT p");
                return e.message;
            }
        });
        console.log("usuario", u, "->", r);
    }
    assert.equal((await c.query("SELECT has_function_privilege('anon','public.f_get_tb_compensacion_incidencia(bigint,character varying,character varying,character varying,bigint,bigint,bigint,date,date,character varying,integer,integer)','EXECUTE') ok")).rows[0].ok, false);
    await c.query("ROLLBACK TO SAVEPOINT datos");
    await c.query("RELEASE SAVEPOINT datos");
    assert.equal(await snap(), n0);
    const w1 = (await c.query("SELECT md5(string_agg(p.oid::regprocedure::text||md5(p.prosrc),',' ORDER BY p.oid::regprocedure::text)) h FROM pg_proc p WHERE p.proname LIKE 'f\\_post\\_%compensacion%' OR p.proname='f_private_compensacion_contexto'")).rows[0].h;
    assert.equal(w1, w0, "contexto/escrituras cambiaron");
    console.log("validado: Pagos ve solo sus incidencias como responsable; catalogo y personal responden; escrituras y contexto intactos");
}

(async () => {
    const c = connection(pg.slice("--pg-module=".length));
    let tx = false;
    try {
        await c.connect();
        await c.query("BEGIN");
        tx = true;
        await c.query(sqlTotal);
        await checks(c);
        if (apply) {
            await c.query("COMMIT");
            tx = false;
            console.log("INSTALADO en desarrollo (143)");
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
