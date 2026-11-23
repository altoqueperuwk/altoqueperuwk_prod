/** SQL131: compila/prueba/revierte por defecto; --apply/--revert requieren confirmación. */
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2);
const moduleArg = args.find((arg) => arg.startsWith("--pg-module="));
assert(moduleArg && args.every((arg) => ["--apply", "--revert"].includes(arg) || arg.startsWith("--pg-module=")), "Indica --pg-module=<ruta>.");
assert(!(args.includes("--apply") && args.includes("--revert")), "Elige un solo modo.");
const mode = args.includes("--apply") ? "apply" : args.includes("--revert") ? "revert" : "verify";
const name = "f_get_compensacion_equipo_incidencias";
const normalize = (value) => value.replaceAll("\r\n", "\n").trim();
const extract = (file) => {
    const source = fs.readFileSync(path.join(root, "backend/backend_implementacion", file), "utf8");
    const start = source.indexOf("CREATE OR REPLACE FUNCTION public." + name + "("),
        end = source.indexOf("$function$;", start);
    assert(start >= 0 && end > start, "Función incompleta.");
    return source.slice(start, end + "$function$;".length);
};
const oldDefinition = extract("125.compensaciones_incidencias_equipo_filtros.sql");
const newDefinition = extract("131.compensaciones_incidencias_equipo_documento_exacto.sql");
const body = (definition) => normalize(definition.split("$function$")[1]);
let expected = body(oldDefinition);
for (const [column, param] of [
    ["responsable_documento", "p_dni"],
    ["coalesce(r->>'identificador_externo',r->'datos_snapshot'->>'documento')", "p_dni"],
    ["responsable_documento", "p_busqueda"],
]) {
    const old = column + " ILIKE '%'||btrim(" + param + ")||'%'";
    assert.equal(expected.split(old).length, 2, "Predicado ambiguo.");
    expected = expected.replace(old, column + " = btrim(" + param + ")");
}
assert(body(newDefinition) === expected, "SQL131 difiere fuera de los tres predicados de documento.");

const metadata = async (client) => {
    const result = await client.query(
        `SELECT p.prosrc,p.prosecdef,p.provolatile,p.proconfig,p.proacl::text,p.proowner::text,
        p.proparallel,p.proisstrict,p.proleakproof,p.procost,p.prorows,p.prorettype::regtype::text,
        pg_get_function_arguments(p.oid) AS arguments
        FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=$1`,
        [name],
    );
    assert.equal(result.rowCount, 1, "Firma no única; revisa la versión instalada.");
    return result.rows[0];
};
const contract = ({ prosrc, ...rest }) => rest;
const replaceVariables = (query, variables) => {
    for (const [key, value] of Object.entries(variables)) query = query.replace(new RegExp("\\b" + key + "\\b", "g"), value);
    return query;
};
const verifyQuery = async (client) => {
    const source = body(newDefinition),
        start = source.indexOf("WITH todo AS ("),
        end = source.indexOf("INTO total,resumen,items;", start);
    assert(start >= 0 && end > start);
    const query = replaceVariables(source.slice(start, end).trim(), {
        ctx: "'{}'::jsonb",
        usuario: "NULL::bigint",
        colaborador: "NULL::bigint",
        dir: "NULL::text",
        pagina: "1",
        tamano: "20",
        p_estado: "NULL::text",
        p_fecha_desde: "NULL::date",
        p_fecha_hasta: "NULL::date",
        p_dni: "NULL::text",
        p_codigo: "NULL::text",
        p_busqueda: "NULL::text",
    });
    await client.query("PREPARE ui_equipo_schema AS " + query);
    await client.query("DEALLOCATE ui_equipo_schema");
    const marker = "SELECT * FROM todo WHERE ",
        begin = source.indexOf(marker),
        finish = source.indexOf("\n  ), pag AS", begin);
    assert(begin >= 0 && finish > begin);
    const predicate = replaceVariables(source.slice(begin + marker.length, finish), {
        dir: "NULL::text",
        p_estado: "NULL::text",
        p_dni: "$1::text",
        p_codigo: "$2::text",
        p_busqueda: "$3::text",
    });
    const cases = [
        ["sin_filtros", null, null, null, "00000022", true],
        ["documento_colaborador", "00000011", null, null, "00000022", true],
        ["prefijo_colaborador", "0000001", null, null, "00000022", false],
        ["fragmento", "0000", null, null, "00000022", false],
        ["documento_cliente", "00000022", null, null, "00000022", true],
        ["prefijo_cliente", "0000002", null, null, "00000022", false],
        ["documento_snapshot", "00000022", null, null, null, true],
        ["espacios_documento", " 00000011 ", null, null, "00000022", true],
        ["documento_ajeno", "00000033", null, null, "00000022", false],
        ["busqueda_documento", null, null, "00000011", "00000022", true],
        ["busqueda_fragmento_documento", null, null, "0000001", "00000022", false],
        ["nombre_colaborador", null, null, "Persona Prueba", "00000022", true],
        ["nombre_cliente", null, null, "Demostración", "00000022", true],
        ["motivo", null, null, "Motivo", "00000022", true],
        ["concepto", null, null, "Concepto", "00000022", true],
        ["titulo", null, null, "control", "00000022", true],
        ["busqueda_sin_coincidencia", null, null, "SIN_COINCIDENCIA_UI", "00000022", false],
        ["codigo_parcial", null, "UI-00", null, "00000022", true],
        ["codigo_sin_coincidencia", null, "OP-Z", null, "00000022", false],
        ["filtros_combinados", "00000011", "UI-00", "Persona", "00000022", true],
        ["combinacion_sin_coincidencia", "00000011", "UI-00", "NO_COINCIDE", "00000022", false],
    ];
    for (const [label, dni, code, search, external, matches] of cases) {
        const result = await client.query(
            `WITH todo AS (SELECT 'ENVIADAS'::text direccion,'PENDIENTE'::text estado_evento,
            '00000011'::text responsable_documento,'Persona Prueba UI'::text responsable_nombre,
            'Título control UI'::text titulo,'Motivo sintético'::text descripcion,'Concepto prueba'::text penalidad_nombre,
            jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE','identificador_externo',$4::text,
                'datos_snapshot',jsonb_build_object('nombre','Cliente Demostración UI','documento','00000022')),
                jsonb_build_object('tipo_referencia','OPERACION','datos_snapshot',jsonb_build_object('codigo','OP-UI-0001'))) referencias)
            SELECT EXISTS(SELECT 1 FROM todo WHERE ${predicate}) matches`,
            [dni, code, search, external],
        );
        assert.equal(result.rows[0].matches, matches, label);
    }
    return cases.length;
};

(async () => {
    const client = connection(moduleArg.slice("--pg-module=".length));
    let transaction = false;
    try {
        await client.connect();
        const initial = await metadata(client),
            initialBody = normalize(initial.prosrc),
            oldBody = body(oldDefinition),
            newBody = body(newDefinition);
        assert(initialBody === oldBody || initialBody === newBody, "La función instalada cambió; revisa su versión.");
        await client.query("BEGIN");
        transaction = true;
        await client.query(newDefinition);
        assert(normalize((await metadata(client)).prosrc) === newBody);
        assert.deepEqual(contract(await metadata(client)), contract(initial));
        const cases = await verifyQuery(client);
        const target = mode === "apply" ? newDefinition : mode === "revert" ? oldDefinition : null;
        if (target) {
            await client.query(target);
            assert.deepEqual(contract(await metadata(client)), contract(initial));
            await client.query("COMMIT");
        } else {
            await client.query(oldDefinition);
            assert(normalize((await metadata(client)).prosrc) === oldBody);
            await client.query("ROLLBACK");
        }
        transaction = false;
        const final = await metadata(client);
        assert(normalize(final.prosrc) === (mode === "apply" ? newBody : mode === "revert" ? oldBody : initialBody));
        assert.deepEqual(contract(final), contract(initial));
        console.log(
            JSON.stringify({
                environment: "development",
                mode,
                predicateCases: cases,
                queryAnalyzed: true,
                contractPreserved: true,
                rollbackVerified: mode === "verify",
                persistentFunctionChange: normalize(final.prosrc) !== initialBody,
                businessRowsWritten: false,
            }),
        );
    } catch (error) {
        if (transaction) await client.query("ROLLBACK").catch(() => {});
        console.error(JSON.stringify({ failed: true, mode, code: error.code ?? "VERIFICATION_FAILED" }));
        process.exitCode = 1;
    } finally {
        await client.end().catch(() => {});
    }
})();
