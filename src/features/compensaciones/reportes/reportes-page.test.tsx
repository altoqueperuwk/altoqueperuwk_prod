import type { ReactNode } from "react";
import { act, cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { ReportesPage } from "./reportes-page";
import type { ReportePayload } from "./reportes.types";

const mocks = vi.hoisted(() => ({
    getPeriods: vi.fn(),
    getReport: vi.fn(),
    getExports: vi.fn(),
    registerExport: vi.fn(),
    buildReporteFile: vi.fn(),
    downloadBlob: vi.fn(),
}));
vi.mock("../liquidaciones/liquidaciones.service", () => ({ liquidacionesService: { getPeriods: mocks.getPeriods } }));
vi.mock("./reportes.service", () => ({ reportesService: mocks }));
vi.mock("./reportes-export", () => ({ buildReporteFile: mocks.buildReporteFile, downloadBlob: mocks.downloadBlob }));
vi.mock("@/services/sucursal.service", () => ({ sucursalService: { getList: async () => [{ id: 3, nombre: "Lince" }] } }));

vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: ReactNode }) => <div>{children}</div> }));
vi.mock("@/components/base/buttons/button", () => ({
    Button: ({ children, onClick, isDisabled }: { children: ReactNode; onClick?: () => void; isDisabled?: boolean }) => (
        <button disabled={isDisabled} onClick={onClick}>
            {children}
        </button>
    ),
}));
vi.mock("@/components/base/select/select", () => ({
    Select: ({
        label,
        items,
        selectedKey,
        onSelectionChange,
        isDisabled,
    }: {
        label: string;
        items: Array<{ id: number | string; label: string }>;
        selectedKey: number | string;
        onSelectionChange: (key: string) => void;
        isDisabled?: boolean;
    }) => (
        <select aria-label={label} disabled={isDisabled} value={selectedKey ?? ""} onChange={(event) => onSelectionChange(event.target.value)}>
            {items.map((item) => (
                <option key={item.id} value={item.id}>
                    {item.label}
                </option>
            ))}
        </select>
    ),
}));
vi.mock("@/components/shared/data-table", () => ({
    DataTable: ({ data, onPageChange }: { data: unknown; onPageChange: (page: number) => void }) => (
        <div>
            <pre>{JSON.stringify(data)}</pre>
            <button onClick={() => onPageChange(2)}>Siguiente</button>
        </div>
    ),
}));

const payload = (type: string): ReportePayload => ({
    periodo: "2026-09",
    estadoPeriodo: "ABIERTO",
    fuente: "VIGENTE",
    nota: "",
    resumenSedes: [{ id_sucursal: 3, sucursal_nombre: "Lince", operaciones_pagadas_atribuidas: 12 }],
    items: type === "FINANCIERO" ? [{ id_colaborador: 1, colaborador_nombre: "Persona vigente", total_pagar: 1200 }] : [],
    resumen:
        type === "PRODUCTIVIDAD"
            ? {
                  clientes_registrados: 20,
                  clientes_convertidos_7_dias: 5,
                  clientes_solo_registro: 15,
                  porcentaje_conversion_7_dias: 25,
                  operaciones_pagadas_atribuidas: 12,
                  calificaciones_aprobadas: 4,
              }
            : type === "ASISTENCIA"
              ? { dias_pagables: 40, dias_con_tardanza: 3 }
              : {
                    total_sueldo_bruto: 1000,
                    total_bonos: 100,
                    total_comisiones: 100,
                    total_descuentos: 0,
                    total_pagar: 1200,
                    total_pagado: 500,
                    total_pendiente: 700,
                },
});
describe("Reportes: portada y exportación", () => {
    beforeEach(() => {
        vi.clearAllMocks();
        mocks.getPeriods.mockResolvedValue([
            { id: 1, nombre: "Septiembre", periodo: "2026-09", estado: "ABIERTO" },
            { id: 2, nombre: "Octubre", periodo: "2026-10", estado: "ABIERTO" },
        ]);
        mocks.getReport.mockImplementation(async (type: string) => payload(type));
        mocks.getExports.mockResolvedValue([]);
        mocks.buildReporteFile.mockResolvedValue({ blob: new Blob(), fileName: "reporte.pdf", hash: "abc" });
        mocks.registerExport.mockResolvedValue({});
    });
    afterEach(cleanup);
    it("reúne totales e indicadores sin usar cifras históricas", async () => {
        render(<ReportesPage />);
        await screen.findByText("25%");
        expect(screen.getByText("Sueldo bruto")).toBeTruthy();
        expect(screen.getByText("Clientes nuevos")).toBeTruthy();
        expect(screen.getByText("Resumen Financiero por Sede")).toBeTruthy();
        expect(mocks.getReport).toHaveBeenCalledWith("ASISTENCIA", 1, 0);
        expect(mocks.getReport).toHaveBeenCalledWith("SEDES", 1, 0);
        expect(mocks.registerExport).not.toHaveBeenCalled();
    });
    it("sin meses no consulta ni habilita descargar", async () => {
        mocks.getPeriods.mockResolvedValue([]);
        render(<ReportesPage />);
        await screen.findByText("Mes del reporte: Sin mes disponible");
        expect(mocks.getReport).not.toHaveBeenCalled();
        expect((screen.getByRole("button", { name: "Descargar reporte PDF" }) as HTMLButtonElement).disabled).toBe(true);
    });
    it("un indicador sin permiso no elimina el financiero ni se presenta como cero", async () => {
        mocks.getReport.mockImplementation(async (type: string) => {
            if (type === "ASISTENCIA") throw new Error("Sin acceso");
            return payload(type);
        });
        render(<ReportesPage />);
        await screen.findByText(/Faltan indicadores/);
        expect(await screen.findByText(/Persona vigente/)).toBeTruthy();
        expect((screen.getByRole("button", { name: "Descargar reporte PDF" }) as HTMLButtonElement).disabled).toBe(false);
    });
    it("ignora la respuesta financiera anterior al cambiar mes", async () => {
        let resolveOld!: (value: ReportePayload) => void;
        mocks.getReport.mockImplementation((type: string, id: number) =>
            type === "FINANCIERO" && id === 1
                ? new Promise((resolve) => {
                      resolveOld = resolve;
                  })
                : Promise.resolve(payload(type)),
        );
        render(<ReportesPage />);
        await waitFor(() => expect(mocks.getReport).toHaveBeenCalledWith("FINANCIERO", 1, 0));
        fireEvent.change(screen.getByLabelText("Periodo"), { target: { value: "2" } });
        await screen.findByText(/Persona vigente/);
        const old = payload("FINANCIERO");
        old.items = [{ colaborador_nombre: "Persona obsoleta" }];
        await act(async () => {
            resolveOld(old);
        });
        expect(screen.queryByText(/Persona obsoleta/)).toBeNull();
    });
    it("exporta el reporte completo y registra los filtros seleccionados", async () => {
        render(<ReportesPage />);
        await screen.findByText(/Persona vigente/);
        fireEvent.click(screen.getByRole("button", { name: "Descargar reporte PDF" }));
        await waitFor(() => expect(mocks.downloadBlob).toHaveBeenCalled());
        expect(mocks.registerExport).toHaveBeenCalledWith(
            expect.objectContaining({ periodId: 1, branchId: 0, format: "PDF", type: "GENERAL_FINANCIERO", totalRows: 1 }),
        );
    });
    it("paginar no cambia los registros incluidos en la exportación", async () => {
        mocks.getReport.mockImplementation(async (type: string) => {
            const result = payload(type);
            if (type === "FINANCIERO")
                result.items = Array.from({ length: 25 }, (_, index) => ({ id_colaborador: index + 1, colaborador_nombre: `Fila ${index + 1}` }));
            return result;
        });
        render(<ReportesPage />);
        await screen.findByText(/Fila 20/);
        expect(screen.queryByText(/Fila 25/)).toBeNull();
        fireEvent.click(screen.getAllByRole("button", { name: "Siguiente" })[2]);
        await screen.findByText(/Fila 25/);
        fireEvent.click(screen.getByRole("button", { name: "Descargar reporte PDF" }));
        await waitFor(() => expect(mocks.registerExport).toHaveBeenCalledWith(expect.objectContaining({ totalRows: 25 })));
    });
});
