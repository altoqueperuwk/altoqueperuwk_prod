import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const mocks = vi.hoisted(() => {
    const canal = {
        topic: "realtime:atk-solicitudes",
        httpSend: vi.fn(),
        on: vi.fn(),
        subscribe: vi.fn(),
    };
    return { canal, channel: vi.fn(), getChannels: vi.fn(), removeChannel: vi.fn(), rpc: vi.fn() };
});

vi.mock("@/lib/supabase", () => ({
    supabase: { channel: mocks.channel, getChannels: mocks.getChannels, removeChannel: mocks.removeChannel, rpc: mocks.rpc },
}));

import { operacionesRpcService } from "@/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service";
import { pagoDeudaService } from "@/features/operaciones/pago-deuda/services/pago-deuda.service";
import { escucharSenalSolicitud } from "./senal-solicitud";

beforeEach(() => {
    vi.clearAllMocks();
    mocks.channel.mockReturnValue(mocks.canal);
    mocks.getChannels.mockReturnValue([]);
    mocks.canal.httpSend.mockResolvedValue({ success: true });
    mocks.canal.on.mockReturnValue(mocks.canal);
    mocks.canal.subscribe.mockReturnValue(mocks.canal);
});
afterEach(() => vi.useRealTimers());

describe("señal de solicitud nueva", () => {
    it.each([
        ["Pago Deuda", () => pagoDeudaService.postSolicitud({})],
        ["POS", () => operacionesRpcService.postOperacionAsistida({})],
    ])("se envía al registrar en %s", async (_, registrar) => {
        mocks.rpc.mockResolvedValue({ data: { id: 1 }, error: null });
        await expect(registrar()).resolves.toEqual({ id: 1 });
        expect(mocks.canal.httpSend).toHaveBeenCalledWith("revisar", {});
    });

    it("no se envía si el registro falla", async () => {
        mocks.rpc.mockResolvedValue({ data: null, error: { message: "rechazado" } });
        await expect(pagoDeudaService.postSolicitud({})).rejects.toBeTruthy();
        expect(mocks.canal.httpSend).not.toHaveBeenCalled();
    });

    it("un fallo de la señal no afecta el registro", async () => {
        mocks.rpc.mockResolvedValue({ data: { id: 2 }, error: null });
        mocks.canal.httpSend.mockRejectedValue(new Error("sin red"));
        await expect(pagoDeudaService.postSolicitud({})).resolves.toEqual({ id: 2 });
        mocks.channel.mockImplementation(() => {
            throw new Error("sin realtime");
        });
        await expect(pagoDeudaService.postSolicitud({})).resolves.toEqual({ id: 2 });
    });

    it("avisa a quien escucha y cierra la conexión cuando ya nadie escucha", () => {
        vi.useFakeTimers();
        const oyente = vi.fn();
        const dejar = escucharSenalSolicitud(oyente);
        mocks.canal.on.mock.calls[0][2]();
        expect(oyente).toHaveBeenCalledOnce();
        dejar();
        vi.advanceTimersByTime(1_000);
        expect(mocks.removeChannel).toHaveBeenCalledWith(mocks.canal);
    });
});
