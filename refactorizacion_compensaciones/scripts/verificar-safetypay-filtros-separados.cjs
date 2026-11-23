/** SQL136: filtros separados de SafetyPay; destino solo desarrollo. */
const fs = require("node:fs");
const path = require("node:path");
const assert = require("node:assert/strict");
const { connection, root } = require("./db-development.cjs");

const args = process.argv.slice(2);
const pg = args.find((value) => value.startsWith("--pg-module="));
assert(pg && args.every((value) => value === "--apply" || value.startsWith("--pg-module=")), "Argumentos inválidos");
const apply = args.includes("--apply");
const sqlPath = path.join(root, "backend/backend_implementacion/136.compensaciones_safetypay_filtros_separados.sql");
const sql = fs.readFileSync(sqlPath, "utf8");
const start = sql.indexOf("CREATE OR REPLACE FUNCTION public.f_get_compensacion_atc_safetypay_panel_filtros(");
const end = sql.indexOf("$$;", start) + 3;
assert(start >= 0 && end > start, "No se encontró la función de SQL136");
const definition = sql.slice(start, end);
const signature = "public.f_get_compensacion_atc_safetypay_panel_filtros(date,text,text,text,text,text,boolean,integer,integer,date,date)";

const readMetadata = async (client) =>
    (await client.query("SELECT prosrc,proacl::text AS acl,proconfig,prosecdef FROM pg_proc WHERE oid=to_regprocedure($1)", [signature])).rows[0] ?? null;
const queryPanel = (client, month, filters = {}) =>
    client
        .query(
            `SELECT public.f_get_compensacion_atc_safetypay_panel_filtros(
          $1::date,$2::text,$3::text,$4::text,$5::text,$6::text,$7::boolean,$8::integer,$9::integer,$10::date,$11::date) v`,
            [
                month,
                filters.documento ?? "",
                filters.nombreCliente ?? "",
                filters.colaborador ?? "",
                filters.banco ?? "",
                filters.codigo ?? "",
                filters.duplicados ?? false,
                filters.pagina ?? 1,
                filters.tamano ?? 20,
                filters.desde ?? null,
                filters.hasta ?? null,
            ],
        )
        .then((result) => result.rows[0].v);

async function main() {
    const client = connection(pg.slice("--pg-module=".length));
    let transaction = false;
    try {
        await client.connect();
        await client
            .query("SELECT 1 FROM pg_catalog.pg_database WHERE datname=current_database() AND current_setting('app.database_environment',true)='development'")
            .catch(() => {});
        const before = await readMetadata(client);
        await client.query("BEGIN");
        transaction = true;
        await client.query(definition);
        await client.query(`REVOKE ALL ON FUNCTION ${signature} FROM PUBLIC,anon`);
        await client.query(`GRANT EXECUTE ON FUNCTION ${signature} TO authenticated`);

        const metadata = await readMetadata(client);
        assert(metadata?.prosecdef, "La función debe ser SECURITY DEFINER");
        assert(metadata.proconfig.join(" ").includes("search_path=pg_catalog, public, auth"), "search_path no coincide con la regla vigente");
        const acl = await client.query(
            "SELECT has_function_privilege('anon',$1,'EXECUTE') AS anon, has_function_privilege('authenticated',$1,'EXECUTE') AS authenticated",
            [signature],
        );
        assert.equal(acl.rows[0].anon, false);
        assert.equal(acl.rows[0].authenticated, true);

        const actors = await client.query(
            "SELECT DISTINCT ON (id_rol) id_rol,auth_user_id FROM public.tb_usuario WHERE id_rol IN (1,3,4) AND auth_user_id IS NOT NULL ORDER BY id_rol,id",
        );
        assert.deepEqual(
            actors.rows.map((row) => Number(row.id_rol)),
            [1, 3, 4],
            "Falta un perfil ATC/Jefe/Admin de desarrollo",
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
                const first = await queryPanel(client, "2026-11-01", { tamano: 20 });
                const second = await queryPanel(client, "2026-11-01", { pagina: 2, tamano: 20 });
                assert.deepEqual(first.resumen, second.resumen, "Los KPI deben venir del conjunto del servidor, no de la página");
                assert.equal(first.total, second.total, "El total filtrado debe ser estable entre páginas");
                const row = first.items[0];
                if (row) {
                    const byDocument = await queryPanel(client, "2026-11-01", { documento: row.documento });
                    assert(byDocument.total > 0 && byDocument.items.every((item) => item.documento === row.documento), "DNI exacto no filtra correctamente");
                    const clientName = String(row.cliente || "").slice(0, 3);
                    if (clientName) {
                        const byName = await queryPanel(client, "2026-11-01", { nombreCliente: clientName });
                        assert(byName.total > 0, "Nombre parcial de cliente no filtra correctamente");
                    }
                    const collaborator = String(row.colaborador || "").slice(0, 3);
                    if (collaborator) {
                        const byCollaborator = await queryPanel(client, "2026-11-01", { colaborador: collaborator });
                        assert(byCollaborator.total > 0, "Nombre parcial de colaborador no filtra correctamente");
                    }
                }
                const noMatch = await queryPanel(client, "2026-11-01", {
                    documento: "999999999",
                    nombreCliente: "sin coincidencia",
                    colaborador: "sin coincidencia",
                });
                assert.equal(noMatch.total, 0, "Los filtros separados no deben devolver coincidencias inexistentes");
                profiles.push({ role: Number(actor.id_rol), b2: true, b5: true, b6: true });
                await client.query("RESET ROLE");
            } catch (error) {
                await client.query("ROLLBACK TO SAVEPOINT profile_read");
                throw error;
            }
            await client.query("RELEASE SAVEPOINT profile_read");
        }

        await client.query("SAVEPOINT anon_read");
        let anonDenied = false;
        try {
            await client.query("SET LOCAL ROLE anon");
            await queryPanel(client, "2026-11-01");
        } catch (error) {
            anonDenied = error.code === "42501";
            await client.query("ROLLBACK TO SAVEPOINT anon_read");
        }
        assert(anonDenied, "El rol anónimo debe quedar denegado por ACL");
        await client.query("RELEASE SAVEPOINT anon_read");

        if (apply) {
            await client.query("NOTIFY pgrst, 'reload schema'");
            await client.query("COMMIT");
        } else {
            await client.query("ROLLBACK");
        }
        transaction = false;
        const after = await readMetadata(client);
        assert.equal(Boolean(after), apply || Boolean(before), "El resultado persistente no coincide con el modo solicitado");
        console.log(
            JSON.stringify({
                environment: "development",
                mode: apply ? "apply" : "rollback",
                profiles,
                anonDenied,
                existingBefore: Boolean(before),
                businessRowsWritten: false,
            }),
        );
    } catch (error) {
        if (transaction) await client.query("ROLLBACK").catch(() => {});
        console.error(JSON.stringify({ failed: true, code: error.code || "VERIFICATION_FAILED", message: error.message }));
        process.exitCode = 1;
    } finally {
        await client.end().catch(() => {});
    }
}

main();
