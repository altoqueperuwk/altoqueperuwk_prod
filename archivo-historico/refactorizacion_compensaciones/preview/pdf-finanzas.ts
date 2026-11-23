import { buildReporteFile } from "../../src/features/compensaciones/reportes/reportes-export";
import type { ReporteColumna } from "../../src/features/compensaciones/reportes/reportes.types";

const columns: ReporteColumna[] = [
    { key: "colaborador_nombre", label: "Colaborador" },
    { key: "colaborador_documento", label: "Documento" },
    { key: "sucursal_nombre", label: "Sede" },
    ...Object.entries({
        sueldo: "Sueldo",
        bonos: "Bonos",
        comisiones: "Comisiones",
        descuentos: "Descuentos",
        pagar: "Total",
        pagado: "Pagado",
        pendiente: "Pendiente",
    }).map(([key, label]) => ({ key: `total_${key}`, label, kind: "money" as const })),
];
const rows = [
    {
        colaborador_nombre: "[FICTICIO DOM] General Puntual",
        colaborador_documento: "99980001",
        sucursal_nombre: "Sede Lince",
        total_sueldo: 1250,
        total_pagar: 1250,
        total_pendiente: 1250,
    },
    {
        colaborador_nombre: "[FICTICIO DOM] Operador Tarde",
        colaborador_documento: "99980002",
        sucursal_nombre: "Sede Lince",
        total_sueldo: 2500,
        total_pagar: 2500,
        total_pendiente: 2500,
    },
    {
        colaborador_nombre: "[FICTICIO DOM] Virtual sin Marcación",
        colaborador_documento: "99980005",
        sucursal_nombre: "Sede Norte",
        total_sueldo: 1500,
        total_pagar: 1500,
        total_pendiente: 1500,
    },
].map((row) => ({ ...row, total_bonos: 0, total_comisiones: 0, total_descuentos: 0, total_pagado: 0 }));
const summary = {
    total_colaboradores: 3,
    total_sueldo_bruto: 5250,
    total_bonos: 0,
    total_comisiones: 0,
    total_ingresos: 5250,
    total_descuentos: 0,
    total_pagar: 5250,
    total_pagado: 0,
    total_pendiente: 5250,
};
document.querySelector<HTMLButtonElement>("#generate")!.onclick = async () => {
    const button = document.querySelector<HTMLButtonElement>("#generate")!;
    button.disabled = true;
    try {
        const long = document.querySelector<HTMLSelectElement>("#scenario")!.value === "long";
        const selectedRows = long
            ? Array.from({ length: 100 }, (_, index) => {
                  const row = rows[index % rows.length];
                  return {
                      ...row,
                      colaborador_nombre: `[FICTICIO ${String(index + 1).padStart(3, "0")}] Colaborador de prueba con nombre y apellidos extensos para verificar continuidad`,
                      colaborador_documento: String(99970001 + index),
                  };
              })
            : rows;
        const total = selectedRows.reduce((sum, row) => sum + row.total_pagar, 0);
        const selectedSummary = {
            ...summary,
            total_colaboradores: selectedRows.length,
            total_sueldo_bruto: total,
            total_ingresos: total,
            total_pagar: total,
            total_pendiente: total,
        };
        const file = await buildReporteFile("PDF", "Compensaciones - General financiero", "2026-10-01", columns, selectedRows, selectedSummary);
        const link = document.querySelector<HTMLAnchorElement>("#download")!;
        if (link.href.startsWith("blob:")) URL.revokeObjectURL(link.href);
        link.href = URL.createObjectURL(file.blob);
        link.download = file.fileName;
        link.hidden = false;
        const bytes = new Uint8Array(await file.blob.arrayBuffer());
        let binary = "";
        for (const byte of bytes) binary += String.fromCharCode(byte);
        document.querySelector<HTMLTextAreaElement>("#bytes")!.value = btoa(binary);
        document.querySelector<HTMLElement>("#bytes-label")!.hidden = false;
        document.querySelector("#status")!.textContent = `Generado: ${selectedRows.length} filas · ${file.blob.size} bytes · SHA256 ${file.hash}`;
    } catch (error) {
        document.querySelector("#status")!.textContent = error instanceof Error ? error.message : String(error);
    } finally {
        button.disabled = false;
    }
};
