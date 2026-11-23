import { readFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { describe, expect, it } from "vitest";

// Opt-in: el helper rechaza destinos que no declaren development.
// Todas las funciones, permisos y fixtures de esta prueba se revierten.
describe.runIf(Boolean(process.env.ATENCIONES_TEST_PG))("SafetyPay automático en PostgreSQL de desarrollo", () => {
    it("enlaza pendiente, valida al pagar, conserva mes/asesor y respeta liberación y aislamiento", async () => {
        const require = createRequire(import.meta.url);
        const { connection } = require("../../../../refactorizacion_compensaciones/scripts/db-development.cjs");
        const client = connection(process.env.ATENCIONES_TEST_PG);
        const definitions = async () =>
            (
                await client.query(`
            SELECT p.oid::regprocedure::text AS firma, pg_get_functiondef(p.oid) AS definicion
            FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
            WHERE n.nspname='public' AND p.proname IN (
              'f_post_tb_operacion_proceso', 'f_patch_tb_operacion_proceso_pagado',
              'f_get_compensacion_atenciones', 'f_post_compensacion_atencion',
              'f_get_compensacion_atc_bono_seguimiento') ORDER BY firma
        `)
            ).rows;
        try {
            await client.connect();
            await client.query("BEGIN");
            await client.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
            const before = await definitions();
            expect(before.length).toBeGreaterThanOrEqual(5);
            const migration = await readFile("backend/backend_implementacion/47.compensaciones_atenciones_safetypay_auto.sql", "utf8");
            await client.query(migration);
            await client.query(migration); // Reinstalacion idempotente del trigger.
            await client.query(await readFile("backend/backend_pruebas/23.validar_atenciones_safetypay_auto.sql", "utf8"));
            expect(await definitions()).toEqual(before);
        } finally {
            await client.query("ROLLBACK").catch(() => {});
            await client.end();
        }
    }, 60000);
});
