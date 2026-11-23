import { readFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { describe, it } from "vitest";

describe.runIf(Boolean(process.env.ATENCIONES_TEST_PG))("Registro SafetyPay desde Meta: PostgreSQL", () => {
    it("autoriza solo ATC con permiso de Meta, registra pendiente y revierte duplicados", async () => {
        const require = createRequire(import.meta.url);
        const { connection } = require("../../../../refactorizacion_compensaciones/scripts/db-development.cjs");
        const client = connection(process.env.ATENCIONES_TEST_PG);
        try {
            await client.connect();
            await client.query("BEGIN");
            await client.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
            await client.query(await readFile("backend/backend_implementacion/47.compensaciones_atenciones_safetypay_auto.sql", "utf8"));
            await client.query(await readFile("backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql", "utf8"));
            await client.query(await readFile("backend/backend_pruebas/24.validar_safetypay_registro_atc.sql", "utf8"));
        } finally {
            await client.query("ROLLBACK").catch(() => {});
            await client.end();
        }
    }, 60000);
});
