/** SQL130: prueba reversible por defecto. --apply y --revert requieren aprobación previa. */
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
    const start = source.indexOf("CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_evento(");
    const end = source.indexOf("$$;", start);
    assert(start >= 0 && end > start, "No se encontró la función completa.");
    return source.slice(start, end + "$$;".length);
};
const normalize = (value) => value.replaceAll("\r\n", "\n").trim();
const oldDefinition = extract(
    fs.readFileSync(path.join(root, "backend/backend_implementacion/129.compensaciones_llamadas_busqueda_documento_exacto.sql"), "utf8"),
);
const newDefinition = extract(
    fs.readFileSync(path.join(root, "backend/backend_implementacion/130.compensaciones_tarjetas_busqueda_documento_exacto.sql"), "utf8"),
);
const body = (definition) => normalize(definition.split("$$")[1]);
const previous = "te.categoria = 'LLAMADA' THEN";
assert.equal(body(oldDefinition).split(previous).length, 3, "Predicados originales ambiguos.");
const expected = body(oldDefinition).replaceAll(previous, "te.categoria IN ('LLAMADA', 'TARJETA_TERCERO') THEN");
assert.equal(body(newDefinition), expected, "SQL130 modifica algo distinto de los dos predicados de documento.");

const metadata = async (client) => {
    const result = await client.query(`SELECT p.prosrc, p.prosecdef, p.provolatile, p.proconfig,
        p.proacl::text, p.proowner::text, p.proparallel, p.proisstrict, p.proleakproof,
        p.procost, p.prorows, p.prorettype::regtype::text,
        pg_get_function_arguments(p.oid) AS arguments
        FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
        WHERE n.nspname='public' AND p.proname='f_get_tb_compensacion_evento'`);
    assert.equal(result.rowCount, 1, "La firma de Tarjetas no es única.");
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
        p_id_colaborador: "NULL::bigint",
        p_id_sucursal: "NULL::bigint",
        p_id_tipo_evento: "NULL::bigint",
        p_categoria: "'LLAMADA'::varchar",
        p_estado_evento: "NULL::varchar",
        p_fecha_desde: "NULL::date",
        p_fecha_hasta: "NULL::date",
        p_busqueda: "'VERIFICACION_UI'::varchar",
    };
    for (const [name, value] of Object.entries(variables)) query = query.replace(new RegExp(`\\b${name}\\b`, "g"), value);
    await client.query(`PREPARE ui_tarjetas_schema AS ${query}`);
    await client.query("DEALLOCATE ui_tarjetas_schema");

    // Ejecuta el predicado extraído de SQL130 con datos exclusivamente sintéticos.
    const predicateStart = source.indexOf("p_busqueda IS NULL");
    const predicateEnd = source.indexOf("\n      )", predicateStart);
    assert(predicateStart >= 0 && predicateEnd > predicateStart);
    const predicate = source.slice(predicateStart, predicateEnd).replaceAll("p_busqueda", "$1::varchar");
    const cases = [
        ["documento_cliente", "LLAMADA", "00000001", true],
        ["documento_colaborador", "LLAMADA", "00000002", true],
        ["prefijo", "LLAMADA", "0000000", false],
        ["fragmento", "LLAMADA", "0000", false],
        ["nombre_cliente", "LLAMADA", "cliente fict", true],
        ["nombre_colaborador", "LLAMADA", "equipo ui", true],
        ["registrante", "LLAMADA", "Registrante", true],
        ["username", "LLAMADA", "usuario_prueba", true],
        ["titulo", "LLAMADA", "Singular", true],
        ["descripcion", "LLAMADA", "exclusiva", true],
        ["actividad", "LLAMADA", "Actividad", true],
        ["documento_con_espacios", "LLAMADA", " 00000002 ", true],
        ["sin_busqueda", "LLAMADA", null, true],
        ["sin_coincidencia", "LLAMADA", "SIN_COINCIDENCIA_UI", false],
        ["tarjetas_prefijo", "TARJETA_TERCERO", "0000000", false],
        ["tarjetas_documento_cliente", "TARJETA_TERCERO", "00000001", true],
        ["tarjetas_documento_colaborador", "TARJETA_TERCERO", "00000002", true],
        ["tarjetas_fragmento", "TARJETA_TERCERO", "0000", false],
        ["tarjetas_nombre", "TARJETA_TERCERO", "cliente fict", true],
        ["tarjetas_colaborador", "TARJETA_TERCERO", "equipo ui", true],
        ["calificacion_sin_cambio", "CALIFICACION", "0000000", true],
        ["referido_sin_cambio", "REFERIDO", "0000000", true],
        ["otro_sin_cambio", "OTRO", "0000000", true],
        ["registrante_otra_categoria_sin_cambio", "TARJETA_TERCERO", "Registrante", false],
    ];
    for (const [label, category, search, matches] of cases) {
        const result = await client.query(
            "WITH te AS (SELECT $2::varchar AS categoria, 'Actividad UI'::text AS nombre), " +
                "ev AS (SELECT jsonb_build_object('cliente_documento','00000001','cliente_nombre','Cliente Ficticio UI') AS datos, " +
                "'Título Singular'::text AS titulo, 'Nota exclusiva'::text AS descripcion), " +
                "cb AS (SELECT 'Equipo UI'::text AS nombre_completo, '00000002'::text AS numero_documento), " +
                "ur AS (SELECT 'Registrante UI'::text AS nombre, 'usuario_prueba'::text AS username) " +
                "SELECT EXISTS(SELECT 1 FROM te CROSS JOIN ev CROSS JOIN cb CROSS JOIN ur WHERE " +
                predicate +
                ") AS matches",
            [search, category],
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
