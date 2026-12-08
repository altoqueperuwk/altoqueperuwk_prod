import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { pagoDeudaService } from "@/features/operaciones/pago-deuda/services/pago-deuda.service";
import { PagoDeudaReinicio, puedeReiniciarDevolucion } from "./pago-deuda-reinicio";

const addToast = vi.fn();

vi.mock("@/providers/toast-provider", () => ({ useToast: () => ({ addToast }) }));
vi.mock("@/providers/auth-provider", () => ({
    isAdministrator: (u: { id_rol?: number; flag_super_admin?: boolean } | null) => u?.id_rol === 1 || u?.flag_super_admin === true,
    isJefeTienda: (u: { id_rol?: number } | null) => u?.id_rol === 3,
}));
vi.mock("@/features/operaciones/pago-deuda/services/pago-deuda.service", () => ({
    pagoDeudaService: { getReversion: vi.fn(), patchReiniciarDevolucion: vi.fn() },
}));

const getReversion = vi.mocked(pagoDeudaService.getReversion);
const reiniciar = vi.mocked(pagoDeudaService.patchReiniciarDevolucion);

const vista = {
    puede_reiniciar: true,
    motivo_bloqueo: null,
    avisos: [],
    comisiones: [{ monto: 20, empresa: "Empresa Uno", banco: "BBVA" }],
    depositos: [{ id: 5, codigo_operacion: "ABC123", monto: 1000, empresa: "Empresa Dos", banco: "BCP", retenido: false, comision_servicio: 12, monto_transferencia: 988 }],
    deudas: [{ id: 1, dni_cliente: "00000000", nombre_cliente: "CLIENTE PRUEBA", monto_solicitado: 1000 }],
};

const onReiniciado = vi.fn();
const perfil = (id_rol: number, rol_nombre?: string) => ({ id: "1", email: "prueba@example.test", id_rol, rol_nombre });
const boton = () => screen.getByRole("button");

describe("reinicio de la devolución de Pago Deuda", () => {
    beforeEach(() => vi.clearAllMocks());

    it("solo lo permite a Administrador, Jefe de Tienda y Área de Pagos", () => {
        expect(puedeReiniciarDevolucion(perfil(1))).toBe(true);
        expect(puedeReiniciarDevolucion(perfil(2))).toBe(true);
        expect(puedeReiniciarDevolucion(perfil(3))).toBe(true);
        expect(puedeReiniciarDevolucion(perfil(9, "Área de Pagos"))).toBe(true);
        expect(puedeReiniciarDevolucion(perfil(4))).toBe(false);
        expect(puedeReiniciarDevolucion(null)).toBe(false);
    });

    it("muestra lo que se deshace y reinicia al confirmar", async () => {
        getReversion.mockResolvedValue(vista);
        reiniciar.mockResolvedValue({ reiniciadas: 1, depositos: 1 });
        render(<PagoDeudaReinicio idSolicitud={1} estaCerrada={false} onReiniciado={onReiniciado} />);

        fireEvent.click(boton());
        expect(await screen.findByText("Vuelven a Efectivización TC")).toBeInTheDocument();
        expect(screen.getByText("Se elimina la comisión")).toBeInTheDocument();
        expect(screen.getByText(/ABC123/)).toBeInTheDocument();
        expect(reiniciar).not.toHaveBeenCalled();

        fireEvent.click(screen.getByRole("button", { name: "Reiniciar" }));
        await waitFor(() => expect(onReiniciado).toHaveBeenCalled());
        expect(reiniciar).toHaveBeenCalledWith(1);
    });

    it("avisa cuando un depósito compartido reinicia varias solicitudes", async () => {
        getReversion.mockResolvedValue({ ...vista, deudas: [...vista.deudas, { id: 2, dni_cliente: "00000000", nombre_cliente: "OTRA SOLICITUD", monto_solicitado: 300 }] });
        render(<PagoDeudaReinicio idSolicitud={1} estaCerrada={false} onReiniciado={onReiniciado} />);

        fireEvent.click(boton());
        expect(await screen.findByText(/se reinician 2 solicitudes/)).toBeInTheDocument();
    });

    it("si está bloqueado muestra el motivo y no abre la confirmación", async () => {
        getReversion.mockResolvedValue({ ...vista, puede_reiniciar: false, motivo_bloqueo: "Ya pertenece a un cierre de caja." });
        render(<PagoDeudaReinicio idSolicitud={1} estaCerrada={false} onReiniciado={onReiniciado} />);

        fireEvent.click(boton());
        await waitFor(() => expect(addToast).toHaveBeenCalledWith("error", "Ya pertenece a un cierre de caja."));
        expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    });

    it("deshabilita el icono cuando ya hay cierre de caja", () => {
        render(<PagoDeudaReinicio idSolicitud={1} estaCerrada onReiniciado={onReiniciado} />);
        expect(boton()).toBeDisabled();
    });
});
