import { createRequire } from "node:module";
import { describe, expect, it } from "vitest";
import * as XLSX from "xlsx";
import { parseAsistenciaExcel } from "../asistencia/asistencia-excel-parser";

describe.runIf(Boolean(process.env.ASISTENCIA_TEST_PG))("Puntualidad automática después de importar Excel (desarrollo y rollback)", () => {
    it("09:05 conserva y 09:06 retira el bono sin crear evidencias manuales", async () => {
        const require = createRequire(import.meta.url);
        const { connection } = require("../../../../refactorizacion_compensaciones/scripts/db-development.cjs");
        const c = connection(process.env.ASISTENCIA_TEST_PG);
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
            const person = (
                await c.query(
                    "SELECT co.id,co.numero_documento,a.id asignacion FROM tb_compensacion_colaborador co JOIN tb_usuario u ON u.id=co.id_usuario JOIN tb_compensacion_asignacion a ON a.id_colaborador=co.id WHERE u.username='bcp_uno' AND a.fecha_fin IS NULL ORDER BY a.fecha_inicio DESC LIMIT 1",
                )
            ).rows[0];
            expect(person).toBeTruthy();
            const day = (
                await c.query(
                    `SELECT d::date::text fecha FROM generate_series((now() AT TIME ZONE 'America/Lima')::date,
                (date_trunc('month',now() AT TIME ZONE 'America/Lima')+interval '1 month - 1 day')::date,interval '1 day') d
                WHERE extract(isodow FROM d)<7 AND NOT EXISTS(SELECT 1 FROM tb_asistencia_jornada WHERE fecha=d::date)
                AND NOT EXISTS(SELECT 1 FROM tb_compensacion_periodo WHERE estado_periodo='CERRADO' AND d::date BETWEEN fecha_inicio AND fecha_fin)
                AND NOT(d::date=ANY(f_private_compensacion_calendario_asignacion($1,d::date))) ORDER BY d LIMIT 1`,
                    [person.asignacion],
                )
            ).rows[0]?.fecha;
            expect(day).toBeTruthy();
            for (const minutes of [5, 6]) {
                await c.query("SAVEPOINT caso");
                const baseline = (await c.query("SELECT f_private_compensacion_puntualidad_mes($1::date,$2) v", [day, person.id])).rows[0].v;
                expect(baseline.estado).toBe("CONSERVA");
                const book = XLSX.utils.book_new();
                XLSX.utils.book_append_sheet(
                    book,
                    XLSX.utils.aoa_to_sheet([
                        ["DNI", "Fecha", "Hora", "Tipo"],
                        [person.numero_documento, day, `09:0${minutes}`, "Entrada"],
                        [person.numero_documento, day, "18:00", "Salida"],
                    ]),
                    "Total Punches",
                );
                const parsed = await parseAsistenciaExcel(new File([XLSX.write(book, { type: "array", bookType: "xlsx" })], "QA puntualidad.xlsx"));
                expect(parsed.rows).toHaveLength(2);
                await c.query("SET LOCAL ROLE authenticated");
                const load = (
                    await c.query(
                        "SELECT f_post_tb_asistencia_carga(p_nombre_archivo:='QA rollback puntualidad.xlsx',p_ruta_archivo:='local-import://qa',p_hash_archivo:=$1,p_nombre_hoja:='Total Punches') v",
                        [parsed.hash],
                    )
                ).rows[0].v.id;
                const valid = (await c.query("SELECT f_post_tb_asistencia_carga_validar($1,$2::jsonb) v", [load, JSON.stringify(parsed.rows)])).rows[0].v;
                expect(Number(valid.total_validas)).toBe(2);
                const confirmed = (await c.query("SELECT f_post_tb_asistencia_carga_confirmar($1) v", [load])).rows[0].v;
                expect(confirmed.confirmada).toBe(true);
                await c.query("RESET ROLE");
                const bonus = (await c.query("SELECT f_private_compensacion_puntualidad_mes($1::date,$2) v", [day, person.id])).rows[0].v;
                expect(bonus.tardanzas).toBe(minutes === 5 ? 0 : 1);
                expect(bonus.estado).toBe(minutes === 5 ? "CONSERVA" : "PERDIDO");
                expect(Number(bonus.importe)).toBe(minutes === 5 ? Number(bonus.bono_referencia) : 0);
                await c.query("ROLLBACK TO SAVEPOINT caso");
            }
        } finally {
            await c.query("ROLLBACK");
            await c.end();
        }
    }, 60000);
});
