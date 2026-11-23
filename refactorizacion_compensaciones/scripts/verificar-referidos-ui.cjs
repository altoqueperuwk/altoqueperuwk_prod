/** SQL128: prueba reversible por defecto. --apply y --revert requieren aprobación previa. */
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");

const args = process.argv.slice(2);
const moduleArg = args.find((arg) => arg.startsWith("--pg-module="));
if (!moduleArg || args.some((arg) => !["--apply", "--revert"].includes(arg) && !arg.startsWith("--pg-module="))) {
    throw new Error("Indica --pg-module=<ruta>; el modo predeterminado revierte la prueba.");
}
assert(!(args.includes("--apply") && args.includes("--revert")), "Elige un solo modo.");
const mode = args.includes("--apply") ? "apply" : args.includes("--revert") ? "revert" : "verify";
const extract = (source) => {
    const start = source.indexOf("CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_referido(");
    const end = source.indexOf("$function$;", start);
    assert(start >= 0 && end > start, "No se encontró la función completa.");
    return source.slice(start, end + "$function$;".length);
};
const normalize = (value) => value.replaceAll("\r\n", "\n").trim();
const oldDefinition = extract(
    fs.readFileSync(path.join(root, "backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql"), "utf8"),
);
const newDefinition = extract(
    fs.readFileSync(path.join(root, "backend/backend_implementacion/128.compensaciones_referidos_busqueda_documento_exacto.sql"), "utf8"),
);
const body = (definition) => normalize(definition.split("$function$")[1]);
let expected = body(oldDefinition);
for (const column of ["r.documento_referido_snapshot", "c.numero_documento"]) {
    const previous = `${column} ILIKE '%' || TRIM(p_busqueda) || '%'`;
    assert.equal(expected.split(previous).length, 2, "Predicado original ambiguo.");
    expected = expected.replace(previous, `${column} = btrim(p_busqueda)`);
}
assert.equal(body(newDefinition), expected, "SQL128 modifica algo distinto de los dos predicados autorizados.");

const metadata = async (client) => {
    const result = await client.query(`SELECT p.prosrc, p.prosecdef, p.provolatile, p.proconfig,
        p.proacl::text, p.proowner::text, p.proparallel, p.proisstrict, p.proleakproof,
        p.procost, p.prorows, p.prorettype::regtype::text,
        pg_get_function_arguments(p.oid) AS arguments
        FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
        WHERE n.nspname='public' AND p.proname='f_get_tb_compensacion_referido'`);
    assert.equal(result.rowCount, 1, "La firma de Referidos no es única.");
    return result.rows[0];
};
const contract = ({ prosrc, ...rest }) => rest;

async function verifyQuery(client) {
    // Analiza el SELECT real contra el esquema instalado, sin leer filas ni invocar un usuario.
    const source = body(newDefinition);
    const start = source.indexOf("WITH base AS (");
    const end = source.indexOf("RETURN jsonb_build_object", start);
    let query = source.slice(start, end).trim().replace(/;$/, "");
    const into = "INTO v_total, v_resumen, v_items";
    assert.equal(query.split(into).length, 2);
    query = query.replace(into, "");
    const variables = {
        v_contexto: "'{}'::jsonb",
        v_alcance: "'GLOBAL'::varchar",
        v_id_colaborador_actor: "NULL::bigint",
        v_id_sucursal_alcance: "NULL::bigint",
        v_tamano: "20",
        v_pagina: "1",
        p_id: "NULL::bigint",
        p_id_colaborador_referente: "NULL::bigint",
        p_id_sucursal: "NULL::bigint",
        p_estado_referido: "NULL::varchar",
        p_fecha_desde: "NULL::date",
        p_fecha_hasta: "NULL::date",
        p_busqueda: "'VERIFICACION_UI'::varchar",
    };
    for (const [name, value] of Object.entries(variables)) query = query.replace(new RegExp(`\\b${name}\\b`, "g"), value);
    await client.query(`PREPARE ui_referidos_schema AS ${query}`);
    await client.query("DEALLOCATE ui_referidos_schema");

    // Ejecuta el predicado extraído de SQL128 con datos exclusivamente sintéticos.
    const predicateStart = source.indexOf("p_busqueda IS NULL");
    const predicateEnd = source.indexOf("\n      )", predicateStart);
    assert(predicateStart >= 0 && predicateEnd > predicateStart);
    const predicate = source.slice(predicateStart, predicateEnd).replaceAll("p_busqueda", "$1::varchar");
    const cases = [
        ["documento_cliente", "00000001", true],
        ["documento_colaborador", "00000002", true],
        ["prefijo_documento", "0000000", false],
        ["fragmento_documento", "0000", false],
        ["nombre_cliente_parcial", "cliente fict", true],
        ["nombre_colaborador_parcial", "equipo ui", true],
        ["documento_con_espacios", " 00000002 ", true],
        ["sin_busqueda", null, true],
        ["sin_coincidencia", "SIN_COINCIDENCIA_UI", false],
    ];
    for (const [label, search, matches] of cases) {
        const result = await client.query(
            `WITH r AS (SELECT 'Cliente Ficticio UI'::text AS nombre_referido_snapshot,
            '00000001'::text AS documento_referido_snapshot),
            c AS (SELECT 'Equipo UI'::text AS nombre_completo, '00000002'::text AS numero_documento)
            SELECT EXISTS(SELECT 1 FROM r CROSS JOIN c WHERE ${predicate}) AS matches`,
            [search],
        );
        assert.equal(result.rows[0].matches, matches, label);
    }
    return cases.length;
}

(async () => {
    const client = connection(moduleArg.slice("--pg-module=".length));
    let transaction = false;
    try {
        await client.connect();
        const initial = await metadata(client);
        const oldBody = body(oldDefinition),
            newBody = body(newDefinition),
            initialBody = normalize(initial.prosrc);
        assert(initialBody === oldBody || initialBody === newBody, "La función instalada cambió; revisa su nueva versión antes de continuar.");
        await client.query("BEGIN");
        transaction = true;
        await client.query(newDefinition);
        const installed = await metadata(client);
        assert.equal(normalize(installed.prosrc), newBody);
        assert.deepEqual(contract(installed), contract(initial), "Cambió la firma, propietario, ACL o configuración.");
        const cases = await verifyQuery(client);
        const target = mode === "apply" ? newDefinition : mode === "revert" ? oldDefinition : null;
        if (target) {
            await client.query(target);
            assert.deepEqual(contract(await metadata(client)), contract(initial));
            await client.query("COMMIT");
        } else {
            // Comprueba también la reversa antes de devolver la base a su estado inicial.
            await client.query(oldDefinition);
            assert.equal(normalize((await metadata(client)).prosrc), oldBody);
            await client.query("ROLLBACK");
        }
        transaction = false;
        const final = await metadata(client);
        assert.equal(normalize(final.prosrc), mode === "apply" ? newBody : mode === "revert" ? oldBody : initialBody);
        assert.deepEqual(contract(final), contract(initial));
        console.log(
            JSON.stringify({
                environment: "development",
                mode,
                predicateCases: cases,
                queryAnalyzed: true,
                contractPreserved: true,
                rollbackVerified: mode === "verify",
                persistentFunctionChange: mode !== "verify" && normalize(final.prosrc) !== initialBody,
                businessRowsWritten: false,
            }),
        );
    } catch (error) {
        if (transaction) await client.query("ROLLBACK").catch(() => {});
        // No imprime respuestas del servidor, datos de conexión ni filas de usuarios.
        console.error(JSON.stringify({ failed: true, mode, code: error.code ?? "VERIFICATION_FAILED" }));
        process.exitCode = 1;
    } finally {
        await client.end().catch(() => {});
    }
})();
