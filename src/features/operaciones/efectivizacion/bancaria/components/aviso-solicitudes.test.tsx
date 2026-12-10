import { act, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { operacionesRpcService } from "@/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service";
import { sonarAviso } from "../utils/sonido-aviso";
import { AvisoSolicitudes, DURACION_AVISO_MS, INTERVALO_REVISION_MS } from "./aviso-solicitudes";

vi.mock("@/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service", () => ({
    operacionesRpcService: { getAvisoSolicitudes: vi.fn() },
}));
const senal = vi.hoisted(() => ({ recibir: () => {} }));
vi.mock("@/features/operaciones/efectivizacion/shared/utils/senal-solicitud", () => ({
    escucharSenalSolicitud: (alRecibir: () => void) => {
        senal.recibir = alRecibir;
        return () => {};
    },
}));
vi.mock("../utils/sonido-aviso", () => ({ prepararSonidoAviso: () => () => {}, sonarAviso: vi.fn() }));
// Sin animaciones de salida: la prueba solo mira qué aviso está a la vista.
vi.mock("motion/react", async (importOriginal) => ({
    ...(await importOriginal<typeof import("motion/react")>()),
    AnimatePresence: ({ children }: { children: React.ReactNode }) => children,
}));

const consulta = vi.mocked(operacionesRpcService.getAvisoSolicitudes);
const fila = (id: number, tipo: "POS" | "Pago Deuda" = "POS", pendiente = true) => ({ id, tipo, dni_cliente: `0000000${id}`, monto: 100, pendiente });
const avanzar = (ms: number) => act(async () => void (await vi.advanceTimersByTimeAsync(ms)));
const pantalla = (idEmpresa = 2) => <AvisoSolicitudes rutas={["bcp"]} idEmpresa={idEmpresa} idCuenta={1} />;

beforeEach(() => {
    vi.useFakeTimers();
    vi.clearAllMocks();
});
afterEach(() => vi.useRealTimers());

describe("aviso de solicitudes en bancos", () => {
    it("no avisa lo que ya existía y muestra de una en una lo que llega, una sola vez", async () => {
        consulta.mockResolvedValue([fila(1)]);
        render(pantalla());
        await avanzar(0);
        expect(screen.queryByRole("status")).toBeNull();

        consulta.mockResolvedValue([fila(1), fila(2), fila(3, "Pago Deuda")]);
        await avanzar(INTERVALO_REVISION_MS);
        expect(screen.getAllByRole("status")).toHaveLength(1);
        expect(screen.getByRole("status")).toHaveTextContent("Nueva solicitud · POS");
        expect(screen.getByRole("status")).toHaveTextContent("DNI 00000002");
        expect(sonarAviso).toHaveBeenCalledTimes(1);

        await avanzar(DURACION_AVISO_MS);
        expect(screen.getByRole("status")).toHaveTextContent("Nueva solicitud · Pago Deuda");
        await avanzar(DURACION_AVISO_MS);
        expect(screen.queryByRole("status")).toBeNull();

        await avanzar(INTERVALO_REVISION_MS);
        expect(screen.queryByRole("status")).toBeNull();
        expect(sonarAviso).toHaveBeenCalledTimes(1);
    });

    it("con la señal avisa al instante, sin esperar la revisión periódica", async () => {
        consulta.mockResolvedValue([]);
        render(pantalla());
        await avanzar(0);
        consulta.mockResolvedValue([fila(8)]);
        senal.recibir();
        await avanzar(0);
        expect(screen.getByRole("status")).toHaveTextContent("DNI 00000008");
        await avanzar(INTERVALO_REVISION_MS);
        expect(sonarAviso).toHaveBeenCalledTimes(1);
    });

    it("al cambiar de empresa no avisa lo que ya tenía la otra", async () => {
        consulta.mockResolvedValue([]);
        const vista = render(pantalla(2));
        await avanzar(0);
        consulta.mockResolvedValue([fila(9)]);
        vista.rerender(pantalla(7));
        await avanzar(0);
        expect(screen.queryByRole("status")).toBeNull();
        expect(consulta).toHaveBeenLastCalledWith({ p_rutas: ["bcp"], p_id_empresa: 7, p_id_empresa_cuenta: 1 });
    });

    it("no suelta lo acumulado después de una pausa larga", async () => {
        consulta.mockResolvedValue([]);
        render(pantalla());
        await avanzar(0);
        consulta.mockResolvedValue([fila(4), fila(5)]);
        vi.setSystemTime(Date.now() + 60 * 60_000);
        await avanzar(INTERVALO_REVISION_MS);
        expect(screen.queryByRole("status")).toBeNull();
    });

    it("no avisa solicitudes atendidas que luego se reinician", async () => {
        consulta.mockResolvedValue([fila(6, "Pago Deuda", false)]);
        render(pantalla());
        await avanzar(0);
        consulta.mockResolvedValue([fila(6, "Pago Deuda", true)]);
        await avanzar(INTERVALO_REVISION_MS);
        expect(screen.queryByRole("status")).toBeNull();
    });
});
