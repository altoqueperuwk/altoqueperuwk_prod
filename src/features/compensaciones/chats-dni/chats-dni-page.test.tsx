import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { MemoryRouter } from "react-router";
import { afterEach, describe, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { ChatsDniPage } from "./chats-dni-page";
import type { ChatsDniResult } from "./chats-dni.service";

const { list, register, cancel, certify, reopen, perfil } = vi.hoisted(() => ({
    list: vi.fn(),
    register: vi.fn(),
    cancel: vi.fn(),
    certify: vi.fn(),
    reopen: vi.fn(),
    perfil: vi.fn(),
}));
vi.mock("./chats-dni.service", () => ({ chatsDniService: { list, register, cancel, certify, reopen } }));
vi.mock("../shared/compensacion-perfil", () => ({ useCompensacionPerfil: perfil }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));

vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: React.ReactNode }) => <div>{children}</div> }));
vi.mock("../shared/compensacion-heading", () => ({ CompensacionHeading: ({ title }: { title: string }) => <h1>{title}</h1> }));
vi.mock("@/components/application/date-picker/month-picker", () => ({ MonthPicker: () => <span>mes</span> }));
vi.mock("@/components/base/select/select", () => ({ Select: Object.assign(() => <span>select</span>, { Item: () => null }) }));

const base: ChatsDniResult = {
    periodo: "2026-11-01",
    admin: false,
    total: 1,
    pagina: 1,
    tamano: 20,
    items: [
        {
            id: 5,
            documento: "10005584",
            cliente: "Cliente Uno",
            fecha_atencion: "2026-11-10",
            id_colaborador: 15,
            colaborador: "Ivonne",
            estado: "ACTIVO",
            motivo_anulacion: null,
            fecha_registro: "2026-11-10T10:00:00Z",
        },
    ],
    resumen: [{ id_colaborador: 15, colaborador: "Ivonne", activos: 1 }],
    certificada: false,
    certificacion: null,
    usa_pancake: false,
    adjudicado: false,
    editable: true,
};
const advisor = { isAdvisor: true, isAdministrator: false, isResolving: false };
const admin = { isAdvisor: false, isAdministrator: true, isResolving: false };
const view = () =>
    render(
        <MemoryRouter>
            <ChatsDniPage />
        </MemoryRouter>,
    );
afterEach(() => {
    cleanup();
    vi.resetAllMocks();
});

describe("Chats por DNI", () => {
    it("el ATC ve sus chats y puede registrar con el mes editable", async () => {
        perfil.mockReturnValue(advisor);
        list.mockResolvedValue(base);
        view();
        expect((await screen.findAllByText("10005584")).length).toBeGreaterThan(0);
        expect(screen.getByRole("button", { name: /Registrar chat/ })).toBeInTheDocument();
        expect(screen.queryByText("Certificación del mes")).not.toBeInTheDocument();
    });

    it("el registro valida el DNI antes de llamar al servidor y reutiliza la clave al reintentar", async () => {
        perfil.mockReturnValue(advisor);
        list.mockResolvedValue(base);
        register.mockRejectedValueOnce(new Error("Este DNI ya fue registrado en el mes por Nicolle")).mockResolvedValueOnce({ id: 9, idempotente: false });
        view();
        fireEvent.click(await screen.findByRole("button", { name: /Registrar chat/ }));
        const input = await screen.findByLabelText(/DNI del cliente/);
        fireEvent.change(input, { target: { value: "123" } });
        fireEvent.click(screen.getAllByRole("button", { name: "Registrar chat" }).at(-1)!);
        await waitFor(() => expect(screen.getByText(/El DNI debe tener 8 dígitos/)).toBeVisible());
        expect(register).not.toHaveBeenCalled();
        fireEvent.change(input, { target: { value: "10005584" } });
        fireEvent.click(screen.getAllByRole("button", { name: "Registrar chat" }).at(-1)!);
        await waitFor(() => expect(screen.getByText(/ya fue registrado en el mes por Nicolle/)).toBeVisible());
        fireEvent.click(screen.getAllByRole("button", { name: "Registrar chat" }).at(-1)!);
        await waitFor(() => expect(register).toHaveBeenCalledTimes(2));
        expect(register.mock.calls[0][2]).toBe(register.mock.calls[1][2]);
    });

    it("anular exige un motivo", async () => {
        perfil.mockReturnValue(advisor);
        list.mockResolvedValue(base);
        cancel.mockResolvedValue({ id: 5 });
        view();
        fireEvent.click(await screen.findByRole("button", { name: "Anular chat" }));
        const confirm = (await screen.findAllByRole("button", { name: "Anular chat" })).at(-1)!;
        expect(confirm).toBeDisabled();
        fireEvent.change(screen.getByLabelText(/Motivo/), { target: { value: "error de digitación" } });
        await waitFor(() => expect(screen.getByRole("button", { name: "Anular chat" })).toBeEnabled());
        fireEvent.click(screen.getByRole("button", { name: "Anular chat" }));
        await waitFor(() => expect(cancel).toHaveBeenCalledWith(5, "error de digitación"));
    });

    it("un mes certificado no permite registrar ni anular", async () => {
        perfil.mockReturnValue(advisor);
        list.mockResolvedValue({ ...base, certificada: true, editable: false });
        view();
        await waitFor(() => expect(screen.getByText(/Mes certificado por administración/)).toBeVisible());
        expect(screen.queryByRole("button", { name: /Registrar chat/ })).not.toBeInTheDocument();
        expect(screen.queryByRole("button", { name: "Anular" })).not.toBeInTheDocument();
    });

    it("administración ve la certificación y no registra chats", async () => {
        perfil.mockReturnValue(admin);
        list.mockResolvedValue({ ...base, admin: true });
        view();
        await waitFor(() => expect(screen.getByText("Certificación del mes")).toBeVisible());
        expect(screen.queryByRole("button", { name: /Registrar chat/ })).not.toBeInTheDocument();
    });

    it("con fuente Pancake se informa que el registro no aplica", async () => {
        perfil.mockReturnValue(advisor);
        list.mockResolvedValue({ ...base, usa_pancake: true, editable: false });
        view();
        await waitFor(() => expect(screen.getByText(/usa la fuente Pancake/)).toBeVisible());
        expect(screen.queryByRole("button", { name: /Registrar chat/ })).not.toBeInTheDocument();
    });

    it("otros perfiles no acceden", async () => {
        perfil.mockReturnValue({ isAdvisor: false, isAdministrator: false, isResolving: false });
        view();
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent(/atención al cliente y administración/);
        expect(list).not.toHaveBeenCalled();
    });
});
