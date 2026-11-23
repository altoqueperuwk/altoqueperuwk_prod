import { createRequire } from "node:module";
import { describe, expect, it } from "vitest";

describe.runIf(Boolean(process.env.COMPENSACIONES_TEST_PG))("Motor de sueldo: fixtures financieros con rollback", () => {
    it("concilia simulación, sueldo, aprobación maker-checker, pago y reversa en fixtures aislados", async () => {
        const require = createRequire(import.meta.url);
        const { connection } = require("../../../../refactorizacion_compensaciones/scripts/db-development.cjs");
        const c = connection(process.env.COMPENSACIONES_TEST_PG);
        try {
            await c.connect();
            await c.query("BEGIN");
            await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
            await c.query("SET LOCAL jit=off");
            const ctx = (
                await c.query(`SELECT
              (SELECT id FROM tb_usuario u WHERE NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador c WHERE c.id_usuario=u.id) ORDER BY id LIMIT 1) actor,
              (SELECT id FROM tb_estado WHERE upper(nombre)='ACTIVO' LIMIT 1) estado,
              (SELECT id FROM tb_sucursal ORDER BY id LIMIT 1) sede,
              (SELECT id FROM tb_compensacion_cargo WHERE codigo='ATENCION_CLIENTE') cargo,
              (SELECT id FROM tb_compensacion_jornada WHERE codigo='GENERAL_LUN_SAB_09_18') jornada,
              (SELECT id FROM tb_compensacion_concepto WHERE codigo='SUELDO_BASE') sueldo`)
            ).rows[0];
            expect(Object.values(ctx).every((v) => v != null)).toBe(true);
            await c.query(
                "INSERT INTO tb_compensacion_plan(id,codigo,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-93001,'QA_ATC_SALARIO','Plan aislado QA',$1,$2)",
                [ctx.estado, ctx.actor],
            );
            await c.query(
                "INSERT INTO tb_compensacion_plan_version(id,id_plan,numero_version,fecha_inicio,fecha_fin,estado_version,fecha_publicacion,id_usuario_publica,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-93002,-93001,1,'2027-02-01','2027-02-28','PUBLICADA',now(),$1,$1)",
                [ctx.actor],
            );
            await c.query(
                "INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-93003,$1,'QA_ATC_ROLLBACK','QA ATC','QA ATC rollback','2027-02-01',$2,$1)",
                [ctx.actor, ctx.estado],
            );
            await c.query(
                "INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-93004,-93003,$1,$2,$3,-93001,'2027-02-01','2027-02-28',$4,$5)",
                [ctx.cargo, ctx.sede, ctx.jornada, ctx.estado, ctx.actor],
            );
            await c.query(
                "INSERT INTO tb_compensacion_periodo(id,periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre) OVERRIDING SYSTEM VALUE VALUES(-93005,'2027-02-01','QA periodo rollback','2027-02-01','2027-02-28',$1)",
                [ctx.actor],
            );
            await c.query(
                `INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,monto,configuracion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-93006,-93002,$1,'FIJO',1250,'{"metodo_prorrateo":"DIAS_LABORABLES"}',$2,$3)`,
                [ctx.sueldo, ctx.estado, ctx.actor],
            );
            await c.query(
                `INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,fecha,entrada_programada,salida_programada,entrada_real,salida_real,estado_dia,fuente,id_usuario) OVERRIDING SYSTEM VALUE
              SELECT -93100-row_number() OVER(ORDER BY d),-93003,-93004,d::date,(d::date+time '09:00') AT TIME ZONE 'America/Lima',(d::date+time '18:00') AT TIME ZONE 'America/Lima',(d::date+time '09:00') AT TIME ZONE 'America/Lima',(d::date+time '18:00') AT TIME ZONE 'America/Lima','COMPLETO','MANUAL',$1
              FROM generate_series('2027-02-01'::timestamp,'2027-02-28'::timestamp,interval '1 day') d WHERE extract(isodow FROM d)<7`,
                [ctx.actor],
            );
            const simulate = async () => (await c.query("SELECT f_private_compensacion_liquidacion_simular(-93005,-93003) v")).rows[0].v;
            const baseline = await simulate();
            expect(baseline.puede_calcular).toBe(true);
            expect(baseline.total_sueldo).toBe(1250);
            await c.query("UPDATE tb_asistencia_jornada SET estado_dia='AUSENTE' WHERE id_colaborador=-93003 AND fecha='2027-02-02'");
            expect((await simulate()).total_sueldo).toBe(1197.92);
            await c.query("UPDATE tb_asistencia_jornada SET estado_dia='COMPLETO' WHERE id_colaborador=-93003 AND fecha='2027-02-02'");
            const admin = (await c.query("SELECT auth_user_id FROM tb_usuario WHERE id=20")).rows[0];
            await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [admin.auth_user_id]);
            await c.query("SET LOCAL ROLE authenticated");
            await c.query("SELECT f_post_tb_compensacion_liquidacion_calcular(-93005,-93003,'QA rollback aislado')");
            const result = (await c.query("SELECT f_get_tb_compensacion_liquidacion(p_id_periodo=>-93005,p_id_colaborador=>-93003) v")).rows[0].v.items[0];
            expect(Number(result.total_pagar)).toBe(1250);
            expect(Number(result.total_pagado)).toBe(0);
            const details = result.detalles.reduce(
                (sum: number, d: { naturaleza_snapshot: string; importe: number }) =>
                    sum + (d.naturaleza_snapshot === "DESCUENTO" ? -1 : 1) * Math.round(Number(d.importe) * 100),
                0,
            );
            expect(details).toBe(125000);

            await c.query("SAVEPOINT self_approval");
            let selfApprovalError: unknown;
            try {
                await c.query("SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'QA: no permitir autoaprobación')", [result.id]);
            } catch (error) {
                selfApprovalError = error;
            }
            await c.query("ROLLBACK TO SAVEPOINT self_approval");
            expect(selfApprovalError).toBeTruthy();
            expect(String(selfApprovalError)).toMatch(/calculo|decidir/i);

            await c.query("RESET ROLE");
            const approver = (await c.query("SELECT auth_user_id FROM tb_usuario WHERE id=1 AND id_rol=1 AND auth_user_id IS NOT NULL")).rows[0];
            expect(approver?.auth_user_id).toBeTruthy();
            await c.query("RESET ROLE");
            await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [approver.auth_user_id]);
            await c.query("SET LOCAL ROLE authenticated");
            const approval = (await c.query("SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'QA: aprobación maker-checker') v", [result.id])).rows[0].v;
            expect(approval.estado_liquidacion).toBe("APROBADA");

            await c.query("RESET ROLE");
            await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [admin.auth_user_id]);
            await c.query("SET LOCAL ROLE authenticated");
            const payment = (
                await c.query(
                    `SELECT f_post_tb_compensacion_pago(
              $1,'TOTAL',$2,now(),$3,'TRANSFERENCIA',NULL,'QA: pago ficticio sujeto a rollback') v`,
                    [result.id, Number(result.total_pagar), `QA_SUELDO_ROLLBACK_${result.id}`],
                )
            ).rows[0].v;
            expect(Number(payment.resumen.pagado_acumulado)).toBe(1250);
            const reverse = (
                await c.query(
                    `SELECT f_post_tb_compensacion_pago_reversar(
              $1,$2,$3) v`,
                    [payment.id_pago, `QA_REVERSA_ROLLBACK_${result.id}`, "QA: reversa ficticia sujeta a rollback"],
                )
            ).rows[0].v;
            expect(reverse.id_pago_origen).toBe(payment.id_pago);
            const paymentInfo = (await c.query("SELECT f_get_tb_compensacion_pago($1) v", [result.id])).rows[0].v;
            expect(Number(paymentInfo.resumen.pagado_acumulado)).toBe(0);
            expect(Number(paymentInfo.resumen.saldo_total)).toBe(1250);
            expect(paymentInfo.movimientos).toHaveLength(2);
            expect(Number(paymentInfo.movimientos.find((movement: { tipo_movimiento: string }) => movement.tipo_movimiento === "REVERSA").id_pago_origen)).toBe(
                Number(payment.id_pago),
            );

            await c.query("SAVEPOINT duplicate_reversal");
            let duplicateReversalError: unknown;
            try {
                await c.query("SELECT f_post_tb_compensacion_pago_reversar($1,$2,$3)", [
                    payment.id_pago,
                    `QA_REVERSA_DUPLICADA_${result.id}`,
                    "QA reversa duplicada",
                ]);
            } catch (error) {
                duplicateReversalError = error;
            }
            await c.query("ROLLBACK TO SAVEPOINT duplicate_reversal");
            expect(duplicateReversalError).toBeTruthy();
            expect(String(duplicateReversalError)).toMatch(/reversado/i);
        } finally {
            await c.query("ROLLBACK").catch(() => {});
            await c.end();
        }
    }, 120000);
});
