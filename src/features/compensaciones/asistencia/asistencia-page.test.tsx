import type { ReactNode } from "react";
import { act, cleanup, fireEvent, screen, waitFor, within } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { AsistenciaPage } from "./asistencia-page";
import type { AsistenciaJornadasResult } from "./asistencia.types";

const { getJornadas, getSolicitudes, getCargas, getBranches } = vi.hoisted(() => ({
    getJornadas: vi.fn(),
    getSolicitudes: vi.fn(),
    getCargas: vi.fn(),
    getBranches: vi.fn().mockResolvedValue([]),
}));
const profile = vi.hoisted(() => ({ isAdvisor: false, isFacturacion: false, isPagos: false, isMarketing: false, userId: 24, isResolving: false }));
vi.mock("../shared/compensacion-perfil", () => ({ useCompensacionPerfil: () => profile }));
vi.mock("./asistencia.service", () => ({ asistenciaService: { getJornadas, getSolicitudes, getCargas } }));

vi.mock("@/services/sucursal.service", () => ({ sucursalService: { getList: getBranches } }));
vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: ReactNode }) => <div>{children}</div> }));
vi.mock("@/components/base/buttons/button", () => ({
    Button: ({ children, onClick, isDisabled }: { children: ReactNode; onClick?: () => void; isDisabled?: boolean }) => (
        <button onClick={onClick} disabled={isDisabled}>
            {children}
        </button>
    ),
}));
vi.mock("@/components/base/input/input", () => ({ Input: () => null }));
vi.mock("@/components/base/select/select", () => ({ Select: () => null }));
vi.mock("@/components/shared/data-table", () => ({
    DataTable: ({
        columns,
        data,
        onPageChange,
        toolbar,
    }: {
        columns: Array<{ header: string }>;
        data: unknown;
        onPageChange: (page: number) => void;
        toolbar?: ReactNode;
    }) => (
        <section aria-label={columns.some((column) => column.header === "Sede") ? "Jornadas de asistencia" : "Solicitudes de asistencia"}>
            {toolbar}
            {columns.map((column) => (
                <span key={column.header}>{column.header}</span>
            ))}
            <pre data-testid="rows">{JSON.stringify(data)}</pre>
            <button onClick={() => onPageChange(2)}>Página siguiente</button>
        </section>
    ),
}));
vi.mock("../shared/compensacion-date-picker", () => ({
    CompensacionDatePicker: ({ label, value, onChange }: { label: string; value: string; onChange: (value: string) => void }) => (
        <label>
            {label}
            <input type="date" value={value} onChange={(event) => onChange(event.target.value)} />
        </label>
    ),
}));
vi.mock("./asistencia-upload-modal", () => ({ AsistenciaUploadModal: () => null }));
vi.mock("./asistencia-correction-modal", () => ({ AsistenciaCorrectionModal: () => null }));
vi.mock("./solicitud-resolver-modal", () => ({ SolicitudResolverModal: () => null }));

const rowsContain = (text: string) => screen.getAllByTestId("rows").some((row) => row.textContent?.includes(text));
const waitForRowsContaining = (text: string) => waitFor(() => expect(rowsContain(text)).toBe(true));

const panel = (): AsistenciaJornadasResult => ({
    versionContrato: "B2_02",
    items: [],
    summary: { integrantes: 0, jornadas: 0, tardanzas: 0, faltasEntrada: 0, faltasSalida: 0, ausencias: 0, diasCompletos: 0, pendientes: 0 },
    page: 1,
    pageSize: 20,
    total: 0,
    totalPages: 1,
    cabecera: {
        fechaDesde: "2026-09-01",
        fechaHasta: "2026-09-30",
        alcance: "GLOBAL",
        estadoArchivo: "CARGA_CONFIRMADA_VINCULADA",
        multiplesArchivos: true,
        horarios: [
            {
                id: 1,
                nombre: "General",
                modalidad: "PRESENCIAL",
                horaEntrada: "09:00:00",
                horaSalida: "18:00:00",
                minutosTolerancia: 5,
                minutosDescanso: 60,
                diasSemana: [1, 2, 3, 4, 5, 6],
                cruzaMedianoche: false,
            },
        ],
        horarioUnico: null,
        horariosMixtos: false,
        origenParametrosHorario: "CONFIGURACION_JORNADA_ACTUAL",
        origenEstadoEntrada: "MINUTOS_TARDANZA_CONSOLIDADOS",
        origenEstadoSalida: "SALIDA_REAL_VS_PROGRAMADA",
        ultimaActualizacionJornadas: null,
        sinJornadasVisibles: false,
        archivo: {
            id: 8,
            nombreArchivo: "huellero-vinculado.xlsx",
            formato: "XLSX",
            nombreHoja: null,
            fechaDesde: null,
            fechaHasta: null,
            zonaHoraria: "America/Lima",
            fechaConfirmacion: "2026-09-30T18:00:00-05:00",
            estadoCarga: "CONFIRMADA",
            jornadasVisiblesVinculadas: 3,
        },
    },
});

describe("Asistencia: conexión de pantalla", () => {
    it("Marketing consulta solo sus marcaciones y solicitudes sin herramientas administrativas", async () => {
        profile.isMarketing = true;
        render(<AsistenciaPage />);
        await waitFor(() => expect(getJornadas).toHaveBeenCalledTimes(1));
        expect(screen.getByRole("heading", { name: "Mi Asistencia" })).toBeVisible();
        expect(getCargas).not.toHaveBeenCalled();
        expect(getBranches).not.toHaveBeenCalled();
        expect(screen.queryByRole("button", { name: /Subir Excel|Aprobar|Rechazar/ })).toBeNull();
        expect(getSolicitudes).toHaveBeenCalledWith(expect.objectContaining({ estado: "" }));
    });
    it("Pagos consulta asistencia propia sin importar archivos ni resolver solicitudes", async () => {
        profile.isPagos = true;
        render(<AsistenciaPage />);
        await waitFor(() => expect(getJornadas).toHaveBeenCalledTimes(1));
        expect(screen.getByRole("heading", { name: "Mi Asistencia" })).toBeVisible();
        expect(getCargas).not.toHaveBeenCalled();
        expect(getBranches).not.toHaveBeenCalled();
        expect(getSolicitudes).toHaveBeenCalledWith(expect.objectContaining({ estado: "" }));
        expect(screen.queryByRole("button", { name: /Subir Excel|Aprobar|Rechazar/ })).toBeNull();
    });
    it("Facturación consulta asistencia y solicitudes propias sin carga de Excel ni resolución administrativa", async () => {
        profile.isFacturacion = true;
        render(<AsistenciaPage />);
        await waitFor(() => expect(getJornadas).toHaveBeenCalledTimes(1));
        expect(screen.getByRole("heading", { name: "Mi Asistencia" })).toBeVisible();
        expect(screen.queryByRole("button", { name: /Subir Excel|Aprobar|Rechazar/ })).toBeNull();
        expect(getCargas).not.toHaveBeenCalled();
        expect(getBranches).not.toHaveBeenCalled();
        expect(getSolicitudes).toHaveBeenCalledWith(expect.objectContaining({ estado: "" }));
    });
    it("actualiza los filtros vigentes y al limpiar restaura el mes inicial", async () => {
        profile.isAdvisor = true;
        render(<AsistenciaPage />);
        await waitFor(() => expect(getJornadas).toHaveBeenCalledTimes(1));
        const initial = getJornadas.mock.calls[0][0];
        fireEvent.change(screen.getByLabelText("Desde"), { target: { value: "2026-09-02" } });
        fireEvent.change(screen.getByLabelText("Hasta"), { target: { value: "2026-09-19" } });
        await waitFor(() => expect(getJornadas).toHaveBeenLastCalledWith(expect.objectContaining({ from: "2026-09-02", to: "2026-09-19", page: 1 })));
        fireEvent.click(screen.getByRole("button", { name: "Limpiar" }));
        await waitFor(() =>
            expect(getJornadas).toHaveBeenLastCalledWith(
                expect.objectContaining({ from: initial.from, to: initial.to, search: "", estado: "", idSucursal: 0, page: 1 }),
            ),
        );
    });
    it("ATC consulta marcaciones sin importar Excel ni seleccionar otras personas", async () => {
        profile.isAdvisor = true;
        render(<AsistenciaPage />);
        await waitFor(() => expect(getJornadas).toHaveBeenCalled());
        expect(screen.getByRole("heading", { name: "Mi Asistencia" })).toBeTruthy();
        expect(screen.queryByRole("button", { name: "Subir Excel" })).toBeNull();
        expect(screen.queryByText("Persona", { selector: "label" })).toBeNull();
        expect(screen.queryByText("Archivo vinculado: huellero-vinculado.xlsx")).toBeNull();
        expect(getCargas).not.toHaveBeenCalled();
        expect(getBranches).not.toHaveBeenCalled();
        expect(getSolicitudes).toHaveBeenCalledWith(expect.objectContaining({ estado: "" }));
    });
    beforeEach(() => {
        profile.isAdvisor = false;
        profile.isFacturacion = false;
        profile.isPagos = false;
        profile.isMarketing = false;
        profile.isResolving = false;
        profile.userId = 24;
        vi.clearAllMocks();
        getJornadas.mockResolvedValue(panel());
        getSolicitudes.mockResolvedValue({ items: [], total: 0, totalPages: 1 });
    });
    afterEach(cleanup);

    it("no consulta datos ni sedes mientras se resuelve el perfil", () => {
        profile.isResolving = true;
        render(<AsistenciaPage />);
        expect(screen.getByRole("status")).toHaveTextContent("Verificando acceso");
        expect(getJornadas).not.toHaveBeenCalled();
        expect(getSolicitudes).not.toHaveBeenCalled();
        expect(getBranches).not.toHaveBeenCalled();
    });

    it("descarta consultas del usuario anterior al cambiar de identidad", async () => {
        let finish!: (value: AsistenciaJornadasResult) => void;
        getJornadas.mockImplementationOnce(
            () =>
                new Promise((resolve) => {
                    finish = resolve;
                }),
        );
        const view = render(<AsistenciaPage />);
        profile.userId = 25;
        view.rerender(<AsistenciaPage />);
        await waitForRowsContaining("huellero-vinculado.xlsx");
        const old = panel();
        old.cabecera.archivo!.nombreArchivo = "archivo-otro-usuario.xlsx";
        await act(async () => {
            finish(old);
        });
        expect(rowsContain("archivo-otro-usuario.xlsx")).toBe(false);
    });

    it("distingue una consulta fallida de solicitudes de una bandeja vacía", async () => {
        profile.isAdvisor = true;
        getSolicitudes.mockRejectedValue(new Error("Sin permiso de solicitudes"));
        render(<AsistenciaPage />);
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Sin permiso de solicitudes");
    });

    it("muestra el nombre del último archivo y los estados sin solicitar cargas globales", async () => {
        render(<AsistenciaPage />);
        await waitForRowsContaining("huellero-vinculado.xlsx");
        expect(screen.getByText("Último Archivo Cargado")).toBeTruthy();
        expect(screen.queryByText(/jornadas visibles vinculadas/)).toBeNull();
        expect(screen.queryByText(/Tolerancia:/)).toBeNull();
        expect(screen.getByText("Estado entrada")).toBeTruthy();
        expect(screen.getByText("Estado salida")).toBeTruthy();
        expect(getCargas).not.toHaveBeenCalled();
    });

    it("distingue archivo restringido de archivo inexistente", async () => {
        const value = panel();
        value.cabecera.archivo = null;
        value.cabecera.estadoArchivo = "RESTRINGIDO_POR_ALCANCE";
        getJornadas.mockResolvedValue(value);
        render(<AsistenciaPage />);
        await waitForRowsContaining("Sin archivo confirmado");
    });

    it("no usa una respuesta obsoleta para reemplazar la nueva página", async () => {
        let resolveOld!: (value: AsistenciaJornadasResult) => void;
        getJornadas.mockImplementationOnce(
            () =>
                new Promise<AsistenciaJornadasResult>((resolve) => {
                    resolveOld = resolve;
                }),
        );
        render(<AsistenciaPage />);
        await waitFor(() => expect(getJornadas).toHaveBeenCalledTimes(1));
        fireEvent.click(within(screen.getByRole("region", { name: "Jornadas de asistencia" })).getByRole("button", { name: "Página siguiente" }));
        await waitForRowsContaining("huellero-vinculado.xlsx");
        const old = panel();
        old.cabecera.archivo!.nombreArchivo = "respuesta-obsoleta.xlsx";
        await act(async () => {
            resolveOld(old);
        });
        expect(rowsContain("respuesta-obsoleta")).toBe(false);
        expect(getJornadas.mock.calls[1][0].page).toBe(2);
    });

    it("limpia la cabecera anterior al fallar la actualización", async () => {
        render(<AsistenciaPage />);
        await waitForRowsContaining("huellero-vinculado.xlsx");
        getJornadas.mockRejectedValue(new Error("Error de prueba"));
        fireEvent.click(within(screen.getByRole("region", { name: "Jornadas de asistencia" })).getByRole("button", { name: "Página siguiente" }));
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Error de prueba");
        expect(rowsContain("huellero-vinculado.xlsx")).toBe(false);
        expect(alertSpy).toHaveBeenCalledWith("error", "Error de prueba");
        expect(screen.getByRole("alert", { hidden: true }).textContent).toContain("Error de prueba");
    });

    it("mantiene visible el motivo de acceso denegado", async () => {
        getJornadas.mockRejectedValue(new Error("No tiene acceso al recurso de compensaciones: ASISTENCIA"));
        render(<AsistenciaPage />);
        expect((await screen.findByRole("alert", { hidden: true })).textContent).toContain("No tiene acceso al recurso de compensaciones: ASISTENCIA");
    });
});
