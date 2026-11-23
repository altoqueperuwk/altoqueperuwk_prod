/** SQL135: filtros separados de Atención Calificada; destino solo desarrollo. */
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");

const args = process.argv.slice(2);
const pg = args.find((value) => value.startsWith("--pg-module="));
assert(pg && args.every((value) => value === "--apply" || value.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply");
const sqlPath = path.join(root, "backend/backend_implementacion/135.compensaciones_calificaciones_filtros_separados.sql");
const currentPath = path.join(root, "backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql");
const sql = fs.readFileSync(sqlPath, "utf8");
const currentSql = fs.readFileSync(currentPath, "utf8");
const functionStart = sql.indexOf("CREATE FUNCTION public.f_get_compensacion_calificaciones_filtradas(");
const functionEnd = sql.indexOf("$function$;", functionStart) + "$function$;".length;
const definition = sql.slice(functionStart, functionEnd);
const body = definition.split("$function$")[1];
const normalize = (value) => value.replaceAll("\r\n", "\n").trim();
const signature =
    "public.f_get_compensacion_calificaciones_filtradas(character varying,bigint,integer,character varying,date,date,integer,integer,text,text,text,text)";
const oldSignature = "public.f_get_compensacion_calificaciones(character varying,bigint,integer,character varying,date,date,integer,integer)";
const currentStart = currentSql.indexOf("CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificaciones(");
const currentEnd = currentSql.indexOf("$function$;", currentStart) + "$function$;".length;
const currentDefinition = currentSql.slice(currentStart, currentEnd);
const currentBody = currentDefinition.split("$function$")[1];
assert(functionStart >= 0 && functionEnd > functionStart, "No se encontró la nueva función en SQL135");

const extra = body.slice(body.indexOf("      AND (NULLIF(btrim(p_documento_cliente)"), body.indexOf("      AND (p_estado IS NULL"));
assert(extra.includes("p_documento_cliente") && extra.includes("p_comentario"), "Filtros independientes incompletos");
const predicate = extra
    .trim()
    .replace(/^AND /, "")
    .replaceAll("p_documento_cliente", "$1::text")
    .replaceAll("p_nombre_cliente", "$2::text")
    .replaceAll("p_colaborador", "$3::text")
    .replaceAll("p_comentario", "$4::text");
const cases = [
    [null, null, null, null, true],
    ["00000001", null, null, null, true],
    ["0000000", null, null, null, false],
    [" 00000001 ", null, null, null, true],
    [null, "cliente fict", null, null, true],
    [null, "sin coincidencia", null, null, false],
    [null, null, "equipo ui", null, true],
    [null, null, "00000002", null, true],
    [null, null, "0000000", null, false],
    [null, null, null, "atención cálida", true],
    [null, null, null, "sin coincidencia", false],
    ["00000001", "ficticio", "00000002", "cálida", true],
    ["00000001", "ficticio", "00000002", "sin coincidencia", false],
    ["00000003", "ficticio", "00000002", "cálida", false],
    ["", "", "", "", true],
];

const readMetadata = async (client, sig) =>
    (
        await client.query(
            "SELECT prosrc, proacl::text AS acl, proowner::regrole::text AS owner, proconfig, prosecdef FROM pg_proc WHERE oid=$1::regprocedure",
            [sig],
        )
    ).rows[0];

async function main() {
    const modulePath = pg.slice("--pg-module=".length);
    const client = connection(modulePath);
    let transaction = false;
    try {
        await client.connect();
        const oldBefore = await readMetadata(client, oldSignature);
        assert.equal(normalize(oldBefore.prosrc), normalize(currentBody), "La función vigente no coincide con la fuente SQL89 revisada");
        const existing = await client.query("SELECT to_regprocedure($1)::text AS signature", [signature]);
        assert.equal(existing.rows[0].signature, null, "La función nueva ya existe; revisar antes de continuar");

        await client.query("BEGIN");
        transaction = true;
        await client.query(definition);
        await client.query(`REVOKE ALL ON FUNCTION ${signature} FROM PUBLIC,anon`);
        await client.query(`GRANT EXECUTE ON FUNCTION ${signature} TO authenticated`);

        const created = await readMetadata(client, signature);
        assert.equal(normalize(created.prosrc), normalize(body));
        assert(created.prosecdef, "La función debe ser SECURITY DEFINER");
        assert(created.proconfig.includes("search_path=pg_catalog, public"), "search_path no coincide con la regla de seguridad");
        const access = await client.query(
            "SELECT has_function_privilege('anon',$1,'EXECUTE') AS anon, has_function_privilege('authenticated',$1,'EXECUTE') AS authenticated, has_function_privilege('service_role',$1,'EXECUTE') AS service_role",
            [signature],
        );
        assert.equal(access.rows[0].anon, false);
        assert.equal(access.rows[0].authenticated, true);
        assert.equal(access.rows[0].service_role, true);

        const samplePredicate = `WITH source_row AS (
            SELECT jsonb_build_object('cliente_documento','00000001','cliente_nombre','Cliente Ficticio UI') AS datos,
                'Equipo UI'::text AS beneficiario_nombre, '00000002'::text AS beneficiario_documento,
                'La atención cálida y clara'::text AS descripcion, 'Comentario de cliente'::text AS titulo
        ) SELECT EXISTS(SELECT 1 FROM source_row WHERE ${predicate}) AS matches`;
        for (const [index, [document, name, collaborator, comment, expected]] of cases.entries()) {
            const result = await client.query(samplePredicate, [document, name, collaborator, comment]);
            assert.equal(result.rows[0].matches, expected, `No coincide el caso ${index + 1}`);
        }

        const actors = await client.query(
            "SELECT DISTINCT ON (id_rol) id_rol,auth_user_id FROM public.tb_usuario WHERE id_rol IN (1,3,4) AND auth_user_id IS NOT NULL ORDER BY id_rol,id",
        );
        const profiles = [];
        for (const actor of actors.rows) {
            await client.query("SAVEPOINT profile_read");
            try {
                await client.query("SELECT set_config('request.jwt.claims',$1,true),set_config('request.jwt.claim.sub',$2,true)", [
                    JSON.stringify({ sub: actor.auth_user_id, role: "authenticated" }),
                    actor.auth_user_id,
                ]);
                await client.query("SET LOCAL ROLE authenticated");
                const parity = await client.query(
                    "SELECT public.f_get_compensacion_calificaciones() = public.f_get_compensacion_calificaciones_filtradas() AS identical",
                );
                assert.equal(parity.rows[0].identical, true, "La salida sin filtros debe conservar paridad por perfil");
                const first = await client.query(
                    "SELECT public.f_get_compensacion_calificaciones_filtradas(p_pagina=>1,p_tamano=>1)->'resumen' AS resumen, public.f_get_compensacion_calificaciones_filtradas(p_pagina=>1,p_tamano=>1)->'total' AS total, public.f_get_compensacion_calificaciones_filtradas(p_pagina=>1,p_tamano=>1)->'total_paginas' AS paginas",
                );
                const second = await client.query(
                    "SELECT public.f_get_compensacion_calificaciones_filtradas(p_pagina=>2,p_tamano=>1)->'resumen' AS resumen, public.f_get_compensacion_calificaciones_filtradas(p_pagina=>2,p_tamano=>1)->'total' AS total, public.f_get_compensacion_calificaciones_filtradas(p_pagina=>2,p_tamano=>1)->'total_paginas' AS paginas",
                );
                assert.deepEqual(first.rows[0], second.rows[0], "Los KPI deben cubrir el conjunto filtrado, independientemente de página");
                profiles.push({ role: Number(actor.id_rol), parity: true, kpiPaginationIndependent: true });
                await client.query("RESET ROLE");
            } catch (error) {
                await client.query("ROLLBACK TO SAVEPOINT profile_read");
                if (!error.code) throw error;
                profiles.push({ role: Number(actor.id_rol), parity: false, code: error.code });
            }
            await client.query("RELEASE SAVEPOINT profile_read");
        }
        assert.deepEqual(
            profiles.map((profile) => profile.role),
            [1, 3, 4],
            "Falta un perfil ATC/Jefe/Admin de desarrollo",
        );
        assert(
            profiles.every((profile) => profile.parity && profile.kpiPaginationIndependent),
            "Falló la verificación por perfil",
        );

        await client.query("SAVEPOINT anon_read");
        let anonDenied = false;
        try {
            await client.query("SET LOCAL ROLE anon");
            await client.query(`SELECT public.f_get_compensacion_calificaciones_filtradas()`);
        } catch (error) {
            anonDenied = error.code === "42501";
            await client.query("ROLLBACK TO SAVEPOINT anon_read");
        }
        assert(anonDenied, "El rol anónimo debe quedar denegado por ACL");
        await client.query("RELEASE SAVEPOINT anon_read");
        assert.deepEqual(await readMetadata(client, oldSignature), oldBefore, "La función de lectura anterior debe permanecer intacta");

        if (apply) {
            await client.query("NOTIFY pgrst, 'reload schema'");
            await client.query("COMMIT");
        } else {
            await client.query("ROLLBACK");
        }
        transaction = false;
        const after = await client.query("SELECT to_regprocedure($1)::text AS signature", [signature]);
        assert.equal(Boolean(after.rows[0].signature), apply, "El resultado persistente no coincide con el modo solicitado");
        assert.deepEqual(await readMetadata(client, oldSignature), oldBefore);
        console.log(
            JSON.stringify({
                environment: "development",
                mode: apply ? "apply" : "rollback",
                syntheticFilterCases: cases.length,
                profiles,
                anonDenied,
                oldFunctionPreserved: true,
                businessRowsWritten: false,
            }),
        );
    } catch (error) {
        if (transaction) await client.query("ROLLBACK").catch(() => {});
        console.error(JSON.stringify({ failed: true, code: error.code || "VERIFICATION_FAILED", message: error.code ? undefined : error.message }));
        process.exitCode = 1;
    } finally {
        await client.end().catch(() => {});
    }
}

main();
