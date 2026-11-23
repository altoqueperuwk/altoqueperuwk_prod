import { randomUUID } from "node:crypto";
import { writeFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { describe, expect, it } from "vitest";
import * as XLSX from "xlsx";
import { parseAsistenciaExcel } from "./asistencia-excel-parser";

const enabled = Boolean(process.env.ASISTENCIA_TEST_PG);
describe.runIf(enabled)("Asistencia integral: colaboradores existentes, solo desarrollo", () => {
    it("recorre importación, confirmación, panel y corrección con rollback", async () => {
        const require = createRequire(import.meta.url);
        const { connection, artifactDir } = require("../../../../refactorizacion_compensaciones/scripts/db-development.cjs");
        const c = connection(process.env.ASISTENCIA_TEST_PG);
        const dir = artifactDir("ASISTENCIA-INTEGRAL");
        const report: { checks: string[]; pending: string[]; status: string; rolledBack: boolean; date?: string; cases?: unknown; error?: string } = {
            checks: [],
            pending: [],
            status: "running",
            rolledBack: false,
        };
        const check = (label: string, ok: boolean) => {
            expect(ok, label).toBe(true);
            report.checks.push(label);
        };
        const rpc = async (sql: string, args: unknown[] = []) => {
            await c.query("SET LOCAL ROLE authenticated");
            const result = (await c.query(sql, args)).rows[0].v;
            await c.query("RESET ROLE");
            return result;
        };
        const rejected = async (label: string, sql: string, args: unknown[], expected?: string) => {
            await c.query("SAVEPOINT rejected");
            let message: string | undefined;
            try {
                await rpc(sql, args);
            } catch (error) {
                message = error instanceof Error ? error.message : String(error);
            }
            await c.query("ROLLBACK TO SAVEPOINT rejected");
            check(label, message !== undefined && (!expected || message.includes(expected)));
        };
        const session = async (uid: string) =>
            c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [
                uid,
                JSON.stringify({ sub: uid, role: "authenticated" }),
            ]);
        const workbookFile = (rows: unknown[][]) => {
            const book = XLSX.utils.book_new();
            XLSX.utils.book_append_sheet(book, XLSX.utils.aoa_to_sheet(rows), "Total Punches");
            return new File([XLSX.write(book, { type: "array", bookType: "xlsx" })], "QA asistencia integral.xlsx");
        };
        const hashes: string[] = [];
        try {
            await c.connect();
            await c.query("BEGIN");
            const actors = (
                await c.query("SELECT id,auth_user_id FROM tb_usuario WHERE (id_rol=1 OR flag_super_admin) AND auth_user_id IS NOT NULL ORDER BY id LIMIT 2")
            ).rows;
            const actor = actors[0];
            check("administrador_existente", Boolean(actor));
            await session(actor.auth_user_id);
            const people = (
                await c.query(
                    `SELECT co.id,co.numero_documento,u.username,u.auth_user_id,a.id_sucursal,a.id_jornada,a.id id_asignacion
                FROM tb_compensacion_colaborador co JOIN tb_usuario u ON u.id=co.id_usuario
                JOIN tb_compensacion_asignacion a ON a.id_colaborador=co.id
                WHERE co.id_usuario=ANY($1::bigint[]) AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date AND a.fecha_fin IS NULL`,
                    [[9, 15, 12, 11, 8, 10, 13, 30]],
                )
            ).rows;
            check("ocho_colaboradores_existentes", people.length === 8);
            const byUser = Object.fromEntries(people.map((p: { username: string }) => [p.username, p]));
            const day = (
                await c.query(
                    `SELECT d::date::text fecha FROM generate_series((now() AT TIME ZONE 'America/Lima')::date,
                (now() AT TIME ZONE 'America/Lima')::date+14,interval '1 day') d
                WHERE extract(isodow FROM d)<7 AND NOT EXISTS(SELECT 1 FROM tb_asistencia_jornada WHERE fecha=d::date)
                AND NOT EXISTS(SELECT 1 FROM tb_asistencia_marcacion WHERE (fecha_hora_marcacion AT TIME ZONE 'America/Lima')::date=d::date)
                AND NOT EXISTS(SELECT 1 FROM tb_compensacion_periodo WHERE estado_periodo='CERRADO' AND d::date BETWEEN fecha_inicio AND fecha_fin)
                AND NOT EXISTS(SELECT 1 FROM tb_compensacion_asignacion a WHERE a.id_colaborador=ANY($1::bigint[])
                    AND d::date=ANY(f_private_compensacion_calendario_asignacion(a.id,d::date)))
                ORDER BY d LIMIT 1`,
                    [people.map((p: { id: unknown }) => p.id)],
                )
            ).rows[0]?.fecha;
            check("fecha_sin_asistencia_preexistente", Boolean(day));
            report.date = day;
            const parsed = await parseAsistenciaExcel(
                workbookFile([
                    ["Total Punches"],
                    ["Person ID", "Person Name", "Date", "No. of Punch(s)", "Punch Records"],
                    ...[
                        ["bcp_dos", "09:00, 18:00"],
                        ["bcp_uno", "09:12, 18:00"],
                        ["interbank", "08:55, 09:02, 18:06, 18:06"],
                        ["bbva", "09:01"],
                        ["scotiabank", "18:02"],
                        ["atc_nicolle", "14:00, 18:00"],
                    ].map(([user, times]) => [byUser[user].numero_documento, "QA inferido", day, times.split(",").length, times]),
                ]),
            );
            const typed = await parseAsistenciaExcel(
                workbookFile([
                    ["DNI", "Fecha", "Hora", "Tipo"],
                    [byUser.jefe_sur.numero_documento, day, "09:00", "Entrada"],
                ]),
            );
            const rows = [
                ...parsed.rows,
                ...typed.rows,
                { ...typed.rows[0], documento: "QA-NO-EXISTE", codigo_huellero: null },
                { ...typed.rows[0], fecha_hora: "2026-99-99T09:00:00-05:00" },
                { ...typed.rows[0], codigo_huellero: byUser.bcp_dos.numero_documento },
            ].map((row, index) => ({ ...row, numero_fila: index + 1 }));
            const register = async (suffix: string) => {
                const hash = parsed.hash.slice(0, 32) + randomUUID().replaceAll("-", "");
                hashes.push(hash);
                return (
                    await rpc(
                        "SELECT f_post_tb_asistencia_carga(p_nombre_archivo:=$1,p_ruta_archivo:='local-import://qa-rollback',p_hash_archivo:=$2,p_nombre_hoja:='Total Punches') v",
                        [`QA integral ${suffix}.xlsx`, hash],
                    )
                ).id;
            };
            const load = await register("principal");
            const validation = await rpc("SELECT f_post_tb_asistencia_carga_validar($1,$2::jsonb) v", [load, JSON.stringify(rows)]);
            check("dieciseis_marcaciones_procesadas", Number(validation.total_filas) === 16);
            check("doce_validas", Number(validation.total_validas) === 12);
            check("una_duplicada", Number(validation.total_duplicadas) === 1);
            check("tres_invalidas_aisladas", Number(validation.total_invalidas) === 3);
            for (const code of ["COLABORADOR_NO_IDENTIFICADO", "FECHA_INVALIDA", "COLABORADOR_CONFLICTO"])
                check(
                    code,
                    validation.errores.some((e: { codigo_error: string }) => e.codigo_error === code),
                );
            await rejected("no_revalidar_carga", "SELECT f_post_tb_asistencia_carga_validar($1,$2::jsonb) v", [load, JSON.stringify(rows)]);
            const confirmed = await rpc("SELECT f_post_tb_asistencia_carga_confirmar($1) v", [load]);
            check("confirmacion_exitosa", confirmed.confirmada === true);
            // La importación consolida toda la sede; otros colaboradores pueden haberse agregado desde la fixture original.
            const journals = (
                await c.query(
                    "SELECT aj.*,u.username,to_char(entrada_real AT TIME ZONE 'America/Lima','HH24:MI') entrada,to_char(salida_real AT TIME ZONE 'America/Lima','HH24:MI') salida FROM tb_asistencia_jornada aj JOIN tb_compensacion_colaborador co ON co.id=aj.id_colaborador JOIN tb_usuario u ON u.id=co.id_usuario WHERE aj.fecha=$1 AND aj.id_colaborador=ANY($2::bigint[])",
                    [day, people.map((person: { id: unknown }) => person.id)],
                )
            ).rows;
            const j = Object.fromEntries(journals.map((r: { username: string }) => [r.username, r]));
            check("ocho_jornadas_consolidadas", journals.length === 8);
            check("franco_completo", j.bcp_dos.estado_dia === "COMPLETO" && j.bcp_dos.minutos_trabajados === 480);
            check("junior_tardanza_12_minutos", j.bcp_uno.minutos_tardanza === 12);
            const puntualidad = (await c.query("SELECT f_private_compensacion_puntualidad_mes($1::date,$2::bigint) v", [day, j.bcp_uno.id_colaborador])).rows[0]
                .v;
            check("bono_perdido_automaticamente_al_confirmar_excel", puntualidad.estado === "PERDIDO" && Number(puntualidad.importe) === 0);
            check("laura_primera_ultima_y_extra", j.interbank.entrada === "08:55" && j.interbank.salida === "18:06" && j.interbank.minutos_extra === 6);
            check("matias_una_marca_pendiente", j.bbva.estado_dia === "PENDIENTE" && j.bbva.entrada_real === null && j.bbva.salida_real === null);
            check("andrea_una_marca_pendiente", j.scotiabank.estado_dia === "PENDIENTE");
            check("danna_ausente_sin_marcas", j.jefe_lince.estado_dia === "AUSENTE");
            check("luz_falta_salida_tipificada", j.jefe_sur.estado_dia === "FALTA_SALIDA");
            check(
                "nicolle_horario_individual",
                j.atc_nicolle.estado_dia === "COMPLETO" &&
                    j.atc_nicolle.entrada === "14:00" &&
                    j.atc_nicolle.minutos_tardanza === 0 &&
                    j.atc_nicolle.minutos_trabajados === 180,
            );
            const repeat = await rpc("SELECT f_post_tb_asistencia_carga_confirmar($1) v", [load]);
            check("confirmacion_idempotente", repeat.confirmada === false);
            const panel = await rpc("SELECT f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1,p_tamano_pagina:=100) v", [day]);
            const totalJornadas = Number((await c.query("SELECT count(*) n FROM tb_asistencia_jornada WHERE fecha=$1", [day])).rows[0].n);
            check(
                "panel_coincide_con_jornadas_y_contiene_ocho_casos",
                Number(panel.total) === totalJornadas &&
                    panel.items.length === totalJornadas &&
                    people.every((person: { id: unknown }) =>
                        panel.items.some((row: { id_colaborador: unknown }) => String(row.id_colaborador) === String(person.id)),
                    ),
            );
            check("panel_archivo_vinculado", String(panel.cabecera.archivo.id) === String(load));
            check("panel_horarios_mixtos", panel.cabecera.horarios_mixtos === true);
            const south = await rpc("SELECT f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1,p_id_sucursal:=3,p_tamano_pagina:=100) v", [day]);
            check("filtro_sur_dos_personas", Number(south.total) === 2);
            const holiday = (
                await c.query("SELECT unnest(f_private_compensacion_calendario_asignacion($1,$2::date))::text fecha", [byUser.jefe_lince.id_asignacion, day])
            ).rows.find((r: { fecha: string }) => r.fecha === "2026-10-08")?.fecha;
            check("feriado_8_octubre_configurado", Boolean(holiday));
            const holidayLoad = await register("feriado");
            await rpc("SELECT f_post_tb_asistencia_carga_validar($1,$2::jsonb) v", [
                holidayLoad,
                JSON.stringify(rows.slice(0, 2).map((row) => ({ ...row, fecha_hora: holiday + row.fecha_hora.slice(10) }))),
            ]);
            await rpc("SELECT f_post_tb_asistencia_carga_confirmar($1) v", [holidayLoad]);
            check(
                "feriado_sin_marcas_es_descanso",
                (await c.query("SELECT estado_dia FROM tb_asistencia_jornada WHERE id_colaborador=$1 AND fecha=$2", [byUser.jefe_lince.id, holiday])).rows[0]
                    .estado_dia === "DESCANSO",
            );
            const duplicateLoad = await register("duplicados");
            const duplicates = await rpc("SELECT f_post_tb_asistencia_carga_validar($1,$2::jsonb) v", [duplicateLoad, JSON.stringify(rows.slice(0, 2))]);
            check("duplicados_entre_archivos", Number(duplicates.total_duplicadas) === 2 && Number(duplicates.total_validas) === 0);
            await rejected("no_confirmar_archivo_sin_validas", "SELECT f_post_tb_asistencia_carga_confirmar($1) v", [duplicateLoad]);
            await session(byUser.bbva.auth_user_id);
            await rejected(
                "usuario_pagos_sin_acceso_no_modifica_asistencia",
                "SELECT f_post_tb_asistencia_solicitud($1,$2::jsonb,'QA acceso') v",
                [j.bbva.id, JSON.stringify({ estado_dia: "COMPLETO" })],
                "No tiene acceso al recurso de compensaciones: ASISTENCIA",
            );
            await session(actor.auth_user_id);
            const request = await rpc("SELECT f_post_tb_asistencia_solicitud($1,$2::jsonb,'QA integral correccion con rollback') v", [
                j.bbva.id,
                JSON.stringify({ entrada_real: `${day}T09:01:00-05:00`, salida_real: `${day}T18:00:00-05:00`, estado_dia: "COMPLETO" }),
            ]);
            check("solicitud_correccion_creada", Boolean(request.id));
            await rejected(
                "no_autoaprobar_correccion",
                "SELECT f_post_tb_asistencia_solicitud_resolver($1,'APROBADA','QA') v",
                [request.id],
                "El solicitante no puede resolver su propia correccion",
            );
            const unchanged = (await c.query("SELECT estado_dia,version FROM tb_asistencia_jornada WHERE id=$1", [j.bbva.id])).rows[0];
            check("solicitud_pendiente_no_modifica_jornada", unchanged.version === j.bbva.version && unchanged.estado_dia === j.bbva.estado_dia);
            await session(byUser.jefe_lince.auth_user_id);
            const chiefRequest = await rpc("SELECT f_post_tb_asistencia_solicitud($1,$2::jsonb,'QA jefatura con rollback') v", [
                j.interbank.id,
                JSON.stringify({ salida_real: `${day}T18:00:00-05:00`, salida_justificada: true, ingreso_justificado: false, dia_justificado: false }),
            ]);
            check("jefatura_solicita_correccion_de_su_sede", Boolean(chiefRequest.id));
            await rejected("jefatura_no_aprueba", "SELECT f_post_tb_asistencia_solicitud_resolver($1,'APROBADA','QA') v", [chiefRequest.id]);
            await session(actor.auth_user_id);
            const review = await rpc("SELECT f_get_tb_asistencia_solicitud(p_fecha_desde:=$1,p_fecha_hasta:=$1) v", [day]);
            check(
                "administrador_puede_revisar_solicitud_de_jefatura",
                review.items.some(
                    (item: { id: unknown; puede_resolver: boolean }) => String(item.id) === String(chiefRequest.id) && item.puede_resolver === true,
                ),
            );
            await rpc("SELECT f_post_tb_asistencia_solicitud_resolver($1,'APROBADA','QA administrador con rollback') v", [chiefRequest.id]);
            const chiefFixed = (
                await c.query("SELECT salida_justificada,ingreso_justificado,dia_justificado,minutos_extra,version FROM tb_asistencia_jornada WHERE id=$1", [
                    j.interbank.id,
                ])
            ).rows[0];
            check(
                "aprobacion_guarda_justificaciones_y_recalcula_horas",
                chiefFixed.salida_justificada === true &&
                    chiefFixed.ingreso_justificado === false &&
                    chiefFixed.dia_justificado === false &&
                    chiefFixed.minutos_extra === 0 &&
                    chiefFixed.version > j.interbank.version,
            );
            if (actors.length > 1) {
                await session(actors[1].auth_user_id);
                await rpc("SELECT f_post_tb_asistencia_solicitud_resolver($1,'APROBADA','QA revision por administrador') v", [request.id]);
                const fixed = (await c.query("SELECT estado_dia,fuente,version FROM tb_asistencia_jornada WHERE id=$1", [j.bbva.id])).rows[0];
                check("correccion_aprobada_por_otro_actor", fixed.estado_dia === "COMPLETO" && fixed.version > j.bbva.version);
                await session(actor.auth_user_id);
                const newer = await register("posterior");
                await rpc("SELECT f_post_tb_asistencia_carga_validar($1,$2::jsonb) v", [
                    newer,
                    JSON.stringify([{ ...rows[0], documento: byUser.bbva.numero_documento, fecha_hora: `${day}T19:01:00-05:00` }]),
                ]);
                await rpc("SELECT f_post_tb_asistencia_carga_confirmar($1) v", [newer]);
                check(
                    "reimportacion_respeta_correccion",
                    (await c.query("SELECT version FROM tb_asistencia_jornada WHERE id=$1", [j.bbva.id])).rows[0].version === fixed.version,
                );
            } else {
                report.pending.push(
                    "Aprobación por otro actor y reimportación posterior: falta un segundo administrador habilitado; no se modificaron accesos ni identidades.",
                );
            }
            report.cases = journals.map((row: { username: string; estado_dia: string; minutos_tardanza: number; minutos_trabajados: number }) => ({
                usuario: row.username,
                estado: row.estado_dia,
                tardanza: row.minutos_tardanza,
                trabajados: row.minutos_trabajados,
            }));
            await c.query("ROLLBACK");
            report.rolledBack = true;
            check(
                "sin_cargas_de_prueba_persistidas",
                Number((await c.query("SELECT count(*) n FROM tb_asistencia_carga WHERE hash_archivo=ANY($1::text[])", [hashes])).rows[0].n) === 0,
            );
            check(
                "sin_jornadas_de_prueba_persistidas",
                Number((await c.query("SELECT count(*) n FROM tb_asistencia_jornada WHERE fecha=$1", [day])).rows[0].n) === 0,
            );
            report.status = "passed";
        } catch (error) {
            report.status = "failed";
            report.error = error instanceof Error ? error.message : String(error);
            throw error;
        } finally {
            try {
                await c.query("ROLLBACK");
                report.rolledBack = true;
            } finally {
                await c.end();
            }
            await writeFile(`${dir}/resultado.json`, JSON.stringify(report, null, 2));
            console.info(`Asistencia integral: ${report.checks.length} comprobaciones, ${report.status}, rollback=${report.rolledBack}. ${dir}`);
        }
    }, 60000);
});
