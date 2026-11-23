import { readFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { describe, expect, it } from "vitest";
import { parseAsistenciaExcel } from "./asistencia-excel-parser";

const enabled = Boolean(process.env.ASISTENCIA_HUELLERO_SAMPLE && process.env.ASISTENCIA_TEST_PG);
describe.runIf(enabled)("Huellero: RPC de desarrollo con rollback", () => {
    it("valida el archivo y comprueba enlace por DNI sin importar jornadas reales", async () => {
        const require = createRequire(import.meta.url);
        const { connection } = require("../../../../refactorizacion_compensaciones/scripts/db-development.cjs");
        const c = connection(process.env.ASISTENCIA_TEST_PG);
        const parsed = await parseAsistenciaExcel(new File([await readFile(process.env.ASISTENCIA_HUELLERO_SAMPLE!)], "huellero.xlsx"));
        try {
            await c.connect();
            await c.query("BEGIN");
            const actor = (
                await c.query("SELECT auth_user_id FROM tb_usuario WHERE (id_rol=1 OR flag_super_admin) AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1")
            ).rows[0];
            await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [
                actor.auth_user_id,
                JSON.stringify({ sub: actor.auth_user_id, role: "authenticated" }),
            ]);
            const fixture = (
                await c.query(`SELECT co.id,co.numero_documento,(now() AT TIME ZONE 'America/Lima')::date::text hoy
                FROM tb_compensacion_colaborador co JOIN tb_compensacion_asignacion a ON a.id_colaborador=co.id
                WHERE a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date AND a.fecha_fin IS NULL ORDER BY co.id LIMIT 1`)
            ).rows[0];
            const register = async (suffix: string) => {
                await c.query("SET LOCAL ROLE authenticated");
                const hash = parsed.hash.slice(0, 62) + suffix;
                return (
                    await c.query(
                        `SELECT f_post_tb_asistencia_carga(p_nombre_archivo:='QA rollback huellero.xlsx',p_ruta_archivo:='local-import://qa',p_hash_archivo:=$1,p_nombre_hoja:='Total Punches') v`,
                        [hash],
                    )
                ).rows[0].v.id;
            };
            const load = await register("a1");
            const result = (await c.query("SELECT f_post_tb_asistencia_carga_validar($1,$2::jsonb) v", [load, JSON.stringify(parsed.rows)])).rows[0].v;
            expect(result.total_filas).toBe(47);
            expect(Number(result.total_validas) + Number(result.total_invalidas) + Number(result.total_duplicadas)).toBe(47);
            const linkedLoad = await register("a2");
            const synthetic = parsed.rows
                .slice(0, 2)
                .map((row) => ({ ...row, documento: fixture.numero_documento, fecha_hora: fixture.hoy + row.fecha_hora.slice(10) }));
            const linked = (await c.query("SELECT f_post_tb_asistencia_carga_validar($1,$2::jsonb) v", [linkedLoad, JSON.stringify(synthetic)])).rows[0].v;
            expect(linked.total_validas).toBe(2);
            await c.query("RESET ROLE");
            const marks = (
                await c.query("SELECT id_colaborador,datos_origen FROM tb_asistencia_marcacion WHERE id_carga=$1 ORDER BY numero_fila", [linkedLoad])
            ).rows;
            expect(marks).toHaveLength(2);
            expect(marks.every((row: { id_colaborador: unknown }) => String(row.id_colaborador) === String(fixture.id))).toBe(true);
            expect(marks[0].datos_origen.fila_excel).toBe(3);
            console.info("Huellero desarrollo: 47 marcaciones validadas; enlace por DNI probado con 2 marcaciones sintéticas; todo revertido.");
        } finally {
            await c.query("ROLLBACK");
            await c.end();
        }
    }, 30000);
});
