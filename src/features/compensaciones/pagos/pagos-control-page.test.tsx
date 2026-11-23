import type { ReactNode } from "react";
import { act, cleanup, fireEvent, screen, waitFor, within } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { PagosControlPage } from "./pagos-control-page";

const mocks = vi.hoisted(() => ({
    list: vi.fn(),
    voucher: vi.fn(),
    review: vi.fn(),
    cuadre: vi.fn(),
    descargo: vi.fn(),
    actividad: vi.fn(),
    profile: { userId: 11, isPagos: true, isAdministrator: false, isResolving: false },
}));
vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: ReactNode }) => <>{children}</> }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));

vi.mock("../shared/compensacion-perfil", () => ({ useCompensacionPerfil: () => mocks.profile }));
vi.mock("./pagos-control.service", () => ({
    pagosControlService: { list: mocks.list, voucher: mocks.voucher, reviewVoucher: mocks.review, cuadre: mocks.cuadre, descargo: mocks.descargo },
}));

vi.mock("./pagos-actividad.service", async (original) => ({
    ...(await original<typeof import("./pagos-actividad.service")>()),
    pagosActividadService: { list: mocks.actividad },
}));

const data = () => ({
    id_colaborador: 31,
    es_admin: false,
    mes: "2026-11-01",
    plazo_horas: 48,
    total: 1,
    total_paginas: 1,
    colaboradores: [{ id: 31, nombre: "Operador" }],
    resumen: { operaciones: 1, pagadas: 1, cerradas: 0, vouchers_validados: 0 },
    cuadre: {},
    incidencias: [],
    items: [
        {
            id: 9,
            dni: "70176064",
            cliente: "Cliente de Prueba",
            codigo: "OP-01",
            monto: 1000,
            pagada: true,
            fecha: "2026-11-01T15:00:00Z",
            limite: "2026-11-03T15:00:00Z",
            cierre_estado: "PENDIENTE",
            voucher_estado: "SIN_ENTREGA",
            entrega_id: null,
        },
    ],
});
beforeEach(() => {
    vi.resetAllMocks();
    mocks.profile.isPagos = true;
    mocks.profile.isAdministrator = false;
    mocks.profile.isResolving = false;
    mocks.list.mockResolvedValue(data());
    mocks.voucher.mockResolvedValue({ id: 3 });
    mocks.review.mockResolvedValue({ id: 3 });
    mocks.cuadre.mockResolvedValue({ id: 4 });
    mocks.descargo.mockResolvedValue({ id: 5 });
    mocks.actividad.mockResolvedValue({ disponible: false });
});
afterEach(cleanup);
describe("Control propio de Pagos", () => {
    it("muestra plazos, fuente operativa y entrega sin ofrecer sanciones", async () => {
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        expect(screen.getByRole("columnheader", { name: "DNI" })).toBeInTheDocument();
        expect(screen.getByRole("columnheader", { name: "Cliente" })).toBeInTheDocument();
        expect(screen.getByText(/48 horas desde el pago/)).toBeVisible();
        expect(screen.queryByRole("button", { name: /Aprobar|Descontar|Revisar voucher/ })).toBeNull();
    });
    it("la entrega exige evidencia y evita doble envío", async () => {
        let finish!: (result: unknown) => void;
        mocks.voucher.mockImplementation(
            () =>
                new Promise((resolve) => {
                    finish = resolve;
                }),
        );
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        fireEvent.click(screen.getByRole("button", { name: "Entregar voucher" }));
        expect(screen.getByRole("button", { name: "Guardar" })).toBeDisabled();
        fireEvent.change(screen.getByRole("textbox", { name: /Evidencia/ }), { target: { value: "https://example.com/voucher" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(mocks.voucher).toHaveBeenCalledTimes(1);
        expect(mocks.voucher).toHaveBeenCalledWith(9, "https://example.com/voucher", expect.any(String));
        finish({ id: 3 });
        await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("success", "Sustento registrado"));
    });
    it("un rol ajeno no consulta el servidor", async () => {
        mocks.profile.isPagos = false;
        render(<PagosControlPage />);
        expect(await screen.findByRole("status")).toHaveTextContent("403");
        expect(mocks.list).not.toHaveBeenCalled();
    });
    it("la conciliación administrativa exige confirmación explícita", async () => {
        mocks.profile.isPagos = false;
        mocks.profile.isAdministrator = true;
        mocks.list.mockResolvedValue({ ...data(), es_admin: true, cuadre: { estado: "PENDIENTE" } });
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        fireEvent.click(screen.getByRole("button", { name: /^Revisar$/ }));
        fireEvent.change(screen.getByRole("textbox", { name: /Evidencia/ }), { target: { value: "https://example.com/conciliacion" } });
        fireEvent.change(screen.getByRole("textbox", { name: /Motivo/ }), { target: { value: "Conciliación bancaria comprobada con sustento." } });
        expect(screen.getByRole("button", { name: "Guardar" })).toBeDisabled();
        fireEvent.click(screen.getByRole("checkbox", { name: /Verifiqué la conciliación/ }));
        expect(screen.getByRole("button", { name: "Guardar" })).toBeEnabled();
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() =>
            expect(mocks.cuadre).toHaveBeenCalledExactlyOnceWith(
                mocks.list.mock.calls[0][0],
                31,
                "APROBAR",
                "https://example.com/conciliacion",
                "Conciliación bancaria comprobada con sustento.",
            ),
        );
        expect(mocks.review).not.toHaveBeenCalled();
    });

    it.each([null, new Error("Consulta sin conexión")])("presenta carga fallida sin KPI cero ni un cuadre sin solicitud ficticio: %s", async (failure) => {
        if (failure) mocks.list.mockRejectedValue(failure);
        else mocks.list.mockResolvedValue(null);
        render(<PagosControlPage />);
        await screen.findByText(failure ? "Consulta sin conexión" : /No se confirmó la carga/);
        expect(screen.getByText("Cuadre no disponible. Actualiza para reintentar.")).toBeVisible();
        for (const title of ["Operaciones Pagadas", "Cierres Vinculados", "Vouchers Validados"]) {
            const panel = screen.getByRole("heading", { name: title }).closest("section")!;
            expect(within(panel).getByText("—")).toBeVisible();
            expect(within(panel).queryByText("0")).toBeNull();
        }
        expect(screen.queryByText("SIN SOLICITUD")).toBeNull();
        expect(screen.queryByRole("button", { name: /^Revisar$|Entregar voucher/ })).toBeNull();
        mocks.list.mockResolvedValue(data());
        fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
        await screen.findByText("Cliente de Prueba");
        expect(screen.queryByText("No se pudo cargar el control")).toBeNull();
    });

    it("ignora una consulta antigua y conserva los datos de la actualización más reciente", async () => {
        let finish!: (result: unknown) => void;
        mocks.list.mockReturnValueOnce(
            new Promise((resolve) => {
                finish = resolve;
            }),
        );
        render(<PagosControlPage />);
        expect(screen.getByText("Cargando cuadre…")).toBeVisible();
        expect(screen.queryByRole("button", { name: "Entregar voucher" })).toBeNull();
        fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
        await screen.findByText("Cliente de Prueba");
        await act(async () => finish({ ...data(), items: [{ ...data().items[0], cliente: "Respuesta antigua" }] }));
        expect(screen.queryByText("Respuesta antigua")).toBeNull();
        expect(screen.getByText("Cliente de Prueba")).toBeInTheDocument();
        expect(mocks.list).toHaveBeenCalledTimes(2);
    });

    it("invalida una decisión al actualizar y descarta su resultado tardío", async () => {
        let finish!: (result: unknown) => void;
        mocks.voucher.mockReturnValue(
            new Promise((resolve) => {
                finish = resolve;
            }),
        );
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        const update = screen.getByRole("button", { name: "Actualizar" });
        fireEvent.click(screen.getByRole("button", { name: "Entregar voucher" }));
        fireEvent.change(screen.getByRole("textbox", { name: /Evidencia/ }), { target: { value: "https://example.com/voucher" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        // Simula una invalidación de la vista mientras la escritura sigue en curso.
        fireEvent.click(update);
        await screen.findByText("Cliente de Prueba");
        expect(screen.queryByRole("button", { name: "Guardar" })).toBeNull();
        await act(async () => finish({ id: 3 }));
        expect(alertSpy).not.toHaveBeenCalled();
        expect(mocks.list).toHaveBeenCalledTimes(2);
        expect(screen.getByRole("button", { name: "Entregar voucher" })).toBeEnabled();
    });

    it("mantiene visible el error de escritura y reintenta con la misma clave de entrega", async () => {
        mocks.voucher.mockRejectedValueOnce(new Error("Voucher no registrado"));
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        fireEvent.click(screen.getByRole("button", { name: "Entregar voucher" }));
        fireEvent.change(screen.getByRole("textbox", { name: /Evidencia/ }), { target: { value: "https://example.com/voucher" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(await screen.findByText("Voucher no registrado")).toBeVisible();
        expect(alertSpy).not.toHaveBeenCalledWith("success", expect.anything());
        expect(screen.getByRole("textbox", { name: /Evidencia/ })).toHaveValue("https://example.com/voucher");
        await waitFor(() => expect(screen.getByRole("button", { name: "Guardar" })).toBeEnabled());
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() => expect(mocks.voucher).toHaveBeenCalledTimes(2));
        expect(mocks.voucher.mock.calls[1]).toEqual(mocks.voucher.mock.calls[0]);
    });

    it("revisa el voucher independientemente del cierre y de las incidencias, con un solo envío", async () => {
        mocks.profile.isAdministrator = true;
        mocks.profile.isPagos = false;
        let finish!: (result: unknown) => void;
        mocks.review.mockReturnValue(
            new Promise((resolve) => {
                finish = resolve;
            }),
        );
        mocks.list.mockResolvedValue({
            ...data(),
            es_admin: true,
            items: [
                {
                    ...data().items[0],
                    cierre_estado: "CERRADO",
                    entrega_id: 77,
                    voucher_estado: "POR_REVISAR",
                    voucher_evidencia: "https://example.com/voucher",
                    entrega_tardia: true,
                },
            ],
            incidencias: [
                {
                    id: 55,
                    concepto: "Entrega tardía",
                    fecha: "2026-11-03",
                    estado: "PENDIENTE",
                    motivo: "Revisión de plazo",
                    importe: null,
                    puede_descargo: false,
                },
            ],
        });
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        expect(screen.getByRole("columnheader", { name: "Fecha de cierre" })).toBeInTheDocument();
        expect(screen.getByRole("columnheader", { name: "Voucher" })).toBeInTheDocument();
        expect(screen.getByRole("columnheader", { name: "Estado" })).toBeInTheDocument();
        expect(screen.getByText("Fuera de plazo · por revisar")).toBeInTheDocument();
        expect(screen.queryByText("S/ 0.00")).toBeNull();
        fireEvent.click(screen.getByRole("button", { name: "Revisar voucher" }));
        expect(screen.getByRole("textbox", { name: /Evidencia/ })).toBeDisabled();
        fireEvent.change(screen.getByRole("textbox", { name: /Motivo/ }), { target: { value: "Voucher comprobado con el banco" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(mocks.review).toHaveBeenCalledExactlyOnceWith(77, "VALIDADO", "Voucher comprobado con el banco");
        expect(mocks.cuadre).not.toHaveBeenCalled();
        expect(mocks.descargo).not.toHaveBeenCalled();
        await act(async () => finish({ id: 77 }));
    });

    it("respeta el plazo devuelto por el servidor y no ofrece entrega de operaciones sin pagar", async () => {
        mocks.list.mockResolvedValue({ ...data(), plazo_horas: 72, items: [{ ...data().items[0], pagada: false, monto: null }] });
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        expect(screen.getByText(/72 horas desde el pago/)).toBeVisible();
        expect(screen.queryByRole("button", { name: "Entregar voucher" })).toBeNull();
        expect(screen.queryByText("S/ 0.00")).toBeNull();
    });

    it("Limpiar restablece usuario y páginas, manteniendo consultas en servidor", async () => {
        mocks.profile.isAdministrator = true;
        mocks.profile.isPagos = false;
        mocks.list.mockResolvedValue({ ...data(), es_admin: true });
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        fireEvent.click(screen.getByRole("button", { name: /Usuario/ }));
        fireEvent.click(await screen.findByRole("option", { name: "Operador" }));
        await waitFor(() => expect(mocks.list).toHaveBeenLastCalledWith(expect.any(String), 31, 1, 20, 1));
        await screen.findByText("Cliente de Prueba");
        fireEvent.click(screen.getByRole("button", { name: "Limpiar" }));
        await waitFor(() => expect(mocks.list).toHaveBeenLastCalledWith(expect.any(String), null, 1, 20, 1));
    });
});

const actividadEquipo = () => ({
    disponible: true,
    data: {
        periodo: "2026-11-01",
        es_admin: false,
        es_jefe_superior: true,
        total_detalle: 1,
        detalle_truncado: false,
        colaboradores: [
            {
                id_usuario: 11,
                id_colaborador: 31,
                nombre: "Operador Uno",
                cargo: "Operador",
                operaciones_pagadas: 12,
                monto_pagado: 3500,
                derivadas: 0,
                recibidas: 0,
                dias_con_pagos: 3,
                dias_cierre_a_tiempo: 2,
                dias_cierre_tardio: 1,
                dias_cierre_pendiente: 0,
                carga_cartera: [{ banco: "BCP", operaciones: 12, monto: 3500 }],
            },
            {
                id_usuario: 12,
                id_colaborador: 32,
                nombre: "Asistente Dos",
                cargo: "Asistente",
                operaciones_pagadas: 4,
                monto_pagado: 800,
                derivadas: 0,
                recibidas: 0,
                dias_con_pagos: 3,
                dias_cierre_a_tiempo: 2,
                dias_cierre_tardio: 1,
                dias_cierre_pendiente: 0,
                carga_cartera: [{ banco: "BCP", operaciones: 4, monto: 800 }],
            },
        ],
        detalle: [
            {
                id_usuario: 11,
                id_operacion_ref: 9,
                tipo: "PAGADA",
                fecha: "2026-11-02T15:00:00Z",
                servicio: "X",
                banco: "BCP",
                monto: 500,
                cierre_estado: "A_TIEMPO",
            },
        ],
    },
});
describe("Actividad y vista del Jefe Superior", () => {
    it("sin función de servidor avisa y no inventa datos", async () => {
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        expect(await screen.findByText(/actividad aún no está disponible/i)).toBeVisible();
        expect(screen.getByText(/no genera bono ni penalidad/i)).toBeVisible();
        expect(screen.queryByText("Operador Uno")).toBeNull();
    });
    it("muestra la actividad con datos y la flecha a Operaciones", async () => {
        mocks.actividad.mockResolvedValue(actividadEquipo());
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        expect((await screen.findAllByText("Asistente Dos")).length).toBeGreaterThan(0);
        expect(screen.getByRole("columnheader", { name: "Monto pagado" })).toBeInTheDocument();
        expect(screen.getAllByRole("link", { name: "Ver en Operaciones" })[0]).toHaveAttribute("href", "/operaciones/bcp");
    });
    it("actividad vacía muestra el estado vacío", async () => {
        mocks.actividad.mockResolvedValue({
            disponible: true,
            data: {
                periodo: "2026-11-01",
                es_admin: false,
                es_jefe_superior: false,
                colaboradores: [],
                detalle: [],
                total_detalle: 0,
                detalle_truncado: false,
            },
        });
        render(<PagosControlPage />);
        expect(await screen.findByText("Sin actividad en el periodo")).toBeInTheDocument();
    });
    it("el Jefe Superior elige colaborador y, al ver a otro, no puede entregar ni solicitar", async () => {
        mocks.list.mockImplementation(async (_m: string, person: number | null) => ({
            ...data(),
            es_jefe_superior: true,
            id_colaborador: person ?? 31,
            colaboradores: [
                { id: 31, nombre: "Operador" },
                { id: 32, nombre: "Asistente" },
            ],
        }));
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        expect(screen.getByRole("button", { name: "Entregar voucher" })).toBeInTheDocument();
        fireEvent.click(screen.getByRole("button", { name: /Colaborador/ }));
        fireEvent.click(await screen.findByRole("option", { name: "Asistente" }));
        await waitFor(() => expect(mocks.list).toHaveBeenLastCalledWith(expect.any(String), 32, 1, 20, 1));
        await screen.findByText(/Vista de lectura del equipo/);
        expect(screen.queryByRole("button", { name: "Entregar voucher" })).toBeNull();
        expect(screen.queryByRole("button", { name: /Solicitar Revisión/ })).toBeNull();
    });
    it("otro cargo no ve selector de colaborador ni aviso de lectura", async () => {
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        expect(screen.queryByRole("button", { name: /Colaborador/ })).toBeNull();
        expect(screen.queryByText(/Vista de lectura del equipo/)).toBeNull();
        expect(screen.getByText("Monto pendiente de conciliación")).toBeVisible();
    });
    it("el Administrador conserva su selector de usuario y la revisión", async () => {
        mocks.profile.isPagos = false;
        mocks.profile.isAdministrator = true;
        mocks.list.mockResolvedValue({ ...data(), es_admin: true, cuadre: { estado: "PENDIENTE" } });
        render(<PagosControlPage />);
        await screen.findByText("Cliente de Prueba");
        expect(screen.getByRole("button", { name: /Usuario/ })).toBeInTheDocument();
        expect(screen.getByRole("button", { name: /^Revisar$/ })).toBeEnabled();
    });
});
