/** SQL134: solo desarrollo; valida con ROLLBACK. --apply requiere confirmación. */
const fs = require("node:fs"),
    path = require("node:path"),
    assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply");
const source = fs.readFileSync(path.join(root, "backend/backend_implementacion/134.compensaciones_tarjetas_filtros_separados.sql"), "utf8");
const oldSource = fs.readFileSync(path.join(root, "backend/backend_implementacion/130.compensaciones_tarjetas_busqueda_documento_exacto.sql"), "utf8");
const definition = source.slice(source.indexOf("CREATE OR REPLACE FUNCTION"), source.indexOf("$$;") + 3);
const body = definition.split("$$")[1],
    oldBody = oldSource.split("$$")[1];
const norm = (x) => x.replaceAll("\r\n", "\n").trim();
const sig =
    "public.f_get_compensacion_tarjetas_filtradas(bigint,character varying,character varying,bigint,bigint,bigint,date,date,character varying,integer,integer,text,text,text)";
const oldSig =
    "public.f_get_tb_compensacion_evento(bigint,character varying,character varying,bigint,bigint,bigint,date,date,character varying,integer,integer)";
const extra = body.slice(body.indexOf("      AND (NULLIF(btrim(p_documento_cliente)"), body.indexOf("      AND (\n        v_alcance"));
const guard =
    "  IF coalesce(p_categoria,'TARJETA_TERCERO') <> 'TARJETA_TERCERO' THEN RAISE EXCEPTION 'Esta consulta corresponde a Tarjetas Erróneas'; END IF;\n  p_categoria := 'TARJETA_TERCERO';\n  v_contexto := public.f_private_compensacion_contexto('TARJETAS','CONSULTAR');\n";
assert.equal(norm(body.replace(extra, "").replace(guard, "")), norm(oldBody), "Cambio ajeno a filtros/compuerta");
const metadata = async (c, signature) =>
    (
        await c.query(
            "SELECT prosrc,proacl::text,proowner,proconfig,prosecdef,pg_get_function_arguments(oid) arguments FROM pg_proc WHERE oid=$1::regprocedure",
            [signature],
        )
    ).rows[0];
async function main() {
    const c = connection(pg.slice("--pg-module=".length));
    let tx = false;
    try {
        await c.connect();
        const previous = await metadata(c, oldSig);
        assert.equal(norm(previous.prosrc), norm(oldBody), "RPC instalada cambió");
        const exists = await c.query("SELECT to_regprocedure($1)::text sig", [sig]);
        assert.equal(exists.rows[0].sig, null, "RPC nueva ya existe");
        await c.query("BEGIN");
        tx = true;
        await c.query(definition);
        await c.query("REVOKE ALL ON FUNCTION " + sig + " FROM PUBLIC,anon");
        await c.query("GRANT EXECUTE ON FUNCTION " + sig + " TO authenticated");
        const meta = await metadata(c, sig);
        assert.equal(norm(meta.prosrc), norm(body));
        assert(meta.prosecdef);
        assert(meta.proconfig.includes("search_path=pg_catalog, public"));
        const acl = await c.query(
            "SELECT has_function_privilege('anon',$1,'EXECUTE') anon,has_function_privilege('authenticated',$1,'EXECUTE') authenticated",
            [sig],
        );
        assert.equal(acl.rows[0].anon, false);
        assert.equal(acl.rows[0].authenticated, true);
        let query = body
            .slice(body.indexOf("WITH base AS ("), body.indexOf("RETURN jsonb_build_object"))
            .trim()
            .replace(/;$/, "")
            .replace("INTO v_total, v_resumen, v_items", "");
        const vars = {
            v_contexto: "'{}'::jsonb",
            v_alcance: "'GLOBAL'::varchar",
            v_id_colaborador_actor: "NULL::bigint",
            v_id_sucursal_alcance: "NULL::bigint",
            v_tamano: "20",
            v_pagina: "1",
            p_id: "NULL::bigint",
            p_id_tipo_evento: "NULL::bigint",
            p_id_colaborador: "NULL::bigint",
            p_id_sucursal: "NULL::bigint",
            p_categoria: "'TARJETA_TERCERO'::varchar",
            p_estado_evento: "NULL::varchar",
            p_fecha_desde: "NULL::date",
            p_fecha_hasta: "NULL::date",
            p_busqueda: "NULL::varchar",
            p_documento_cliente: "NULL::text",
            p_nombre_cliente: "NULL::text",
            p_colaborador: "NULL::text",
        };
        for (const [name, value] of Object.entries(vars)) query = query.replace(new RegExp("\\b" + name + "\\b", "g"), value);
        await c.query("PREPARE verify_tarjetas_filtros AS " + query);
        await c.query("DEALLOCATE verify_tarjetas_filtros");
        const pred = extra
            .trim()
            .replace(/^AND /, "")
            .replaceAll("p_documento_cliente", "$1::text")
            .replaceAll("p_nombre_cliente", "$2::text")
            .replaceAll("p_colaborador", "$3::text");
        const cases = [
            [null, null, null, true],
            ["00000001", null, null, true],
            ["0000000", null, null, false],
            ["0000", null, null, false],
            [" 00000001 ", null, null, true],
            [null, "cliente fict", null, true],
            [null, "inexistente", null, false],
            [null, null, "equipo ui", true],
            [null, null, "00000002", true],
            [null, null, "0000000", false],
            ["00000001", "ficticio", "00000002", true],
            ["00000001", "ficticio", "otro", false],
            ["00000003", "ficticio", "equipo", false],
            ["", "", "", true],
        ];
        for (const [dni, name, collab, expected] of cases) {
            const r = await c.query(
                "WITH ev AS (SELECT jsonb_build_object('cliente_documento','00000001','cliente_nombre','Cliente Ficticio UI') datos),cb AS (SELECT '00000002'::text numero_documento,'Equipo UI'::text nombre_completo) SELECT EXISTS(SELECT 1 FROM ev CROSS JOIN cb WHERE " +
                    pred +
                    ") matches",
                [dni, name, collab],
            );
            assert.equal(r.rows[0].matches, expected);
        }
        assert.deepEqual(await metadata(c, oldSig), previous);
        const actors = await c.query(
                "SELECT DISTINCT ON(id_rol) id_rol,auth_user_id FROM public.tb_usuario WHERE id_rol IN(1,3,4) AND auth_user_id IS NOT NULL ORDER BY id_rol,id",
            ),
            profiles = [];
        for (const actor of actors.rows) {
            await c.query("SAVEPOINT profile_read");
            try {
                await c.query("SELECT set_config('request.jwt.claims',$1,true),set_config('request.jwt.claim.sub',$2,true)", [
                    JSON.stringify({ sub: actor.auth_user_id, role: "authenticated" }),
                    actor.auth_user_id,
                ]);
                await c.query("SET LOCAL ROLE authenticated");
                const r = await c.query(
                    "SELECT public.f_get_tb_compensacion_evento(p_categoria=>'TARJETA_TERCERO')=public.f_get_compensacion_tarjetas_filtradas() identical",
                );
                assert.equal(r.rows[0].identical, true);
                profiles.push({ role: actor.id_rol, parity: true });
                await c.query("RESET ROLE");
            } catch (e) {
                await c.query("ROLLBACK TO SAVEPOINT profile_read");
                if (!e.code) throw e;
                profiles.push({ role: actor.id_rol, parity: false, denied: Number(actor.id_rol) === 3 && e.code === "P0001", code: e.code });
            }
            await c.query("RELEASE SAVEPOINT profile_read");
        }
        assert.deepEqual(
            profiles.map((x) => Number(x.role)),
            [1, 3, 4],
        );
        assert(
            profiles.filter((x) => Number(x.role) !== 3).every((x) => x.parity),
            "Perfil autorizado sin paridad",
        );
        assert(profiles.find((x) => Number(x.role) === 3)?.denied, "Jefatura no fue denegada: " + JSON.stringify(profiles));
        await c.query("SAVEPOINT wrong_category");
        let categoryDenied = false;
        try {
            await c.query("SELECT public.f_get_compensacion_tarjetas_filtradas(p_categoria=>'LLAMADA')");
        } catch (e) {
            categoryDenied = e.code === "P0001";
            await c.query("ROLLBACK TO SAVEPOINT wrong_category");
        }
        assert(categoryDenied);
        await c.query("RELEASE SAVEPOINT wrong_category");
        await c.query("SAVEPOINT anon_read");
        let anonDenied = false;
        try {
            await c.query("SET LOCAL ROLE anon");
            await c.query("SELECT public.f_get_compensacion_tarjetas_filtradas()");
        } catch (e) {
            anonDenied = e.code === "42501";
            await c.query("ROLLBACK TO SAVEPOINT anon_read");
        }
        assert(anonDenied);
        await c.query("RELEASE SAVEPOINT anon_read");
        if (apply) {
            await c.query("NOTIFY pgrst,'reload schema'");
            await c.query("COMMIT");
        } else await c.query("ROLLBACK");
        tx = false;
        const after = await c.query("SELECT to_regprocedure($1)::text sig", [sig]);
        assert.equal(!!after.rows[0].sig, apply);
        assert.deepEqual(await metadata(c, oldSig), previous);
        console.log(
            JSON.stringify({
                environment: "development",
                mode: apply ? "apply" : "rollback",
                predicateCases: cases.length,
                queryAnalyzed: true,
                oldRpcPreserved: true,
                aclVerified: true,
                profiles,
                categoryDenied,
                anonDenied,
                businessRowsWritten: false,
                persistentChange: apply,
            }),
        );
    } catch (e) {
        if (tx) await c.query("ROLLBACK").catch(() => {});
        console.error(JSON.stringify({ failed: true, code: e.code || "VERIFICATION_FAILED", message: e.code === "ERR_ASSERTION" ? e.message : undefined }));
        process.exitCode = 1;
    } finally {
        await c.end().catch(() => {});
    }
}
main();
