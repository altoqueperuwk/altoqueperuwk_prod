import { beforeEach, describe, expect, it, vi } from "vitest";
import { safetypayRegistroService } from "./safetypay-registro.service";

const rpc = vi.hoisted(() => vi.fn());
vi.mock("@/lib/supabase", () => ({ supabase: { rpc } }));
beforeEach(() => {
    vi.resetAllMocks();
    rpc.mockResolvedValue({ data: { id: 7 }, error: null });
});
const value = {
    codigo: " 0126296481558758 ",
    documento: "70176064",
    tipoDocumento: 1,
    monto: 99999.99,
    comunidad: 1,
    fechaDeposito: "2026-10-25",
    codigoCliente: "481558",
    tarjeta: "4521",
    banco: "CMR",
};
describe("RPC SafetyPay propias pendientes", () => {
    it("edita todos los datos sin enviar usuario, estado o sede manipulables", async () => {
        await safetypayRegistroService.update(7, value);
        expect(rpc).toHaveBeenCalledWith("f_patch_compensacion_atc_safetypay_codigo", {
            p_id: 7,
            p_codigo: "0126296481558758",
            p_documento: "70176064",
            p_tipo_documento: 1,
            p_monto: 99999.99,
            p_id_comunidad: 1,
            p_fecha_deposito: "2026-10-25",
            p_codigo_cliente: "481558",
            p_tarjeta: "4521",
            p_banco: "CMR",
        });
    });
    it("elimina por id con guardas del servidor, sin usar la RPC core directamente", async () => {
        await safetypayRegistroService.remove(7);
        expect(rpc).toHaveBeenCalledWith("f_delete_compensacion_atc_safetypay_codigo", { p_id: 7 });
    });
    it("propaga un cambio de estado sin presentarlo como éxito", async () => {
        rpc.mockResolvedValue({ data: null, error: { message: "Ya no esta PENDIENTE" } });
        await expect(safetypayRegistroService.update(7, value)).rejects.toMatchObject({ message: "Ya no esta PENDIENTE" });
    });
    it("rechaza una eliminación no confirmada", async () => {
        rpc.mockResolvedValue({ data: { error: "Sin permiso" }, error: null });
        await expect(safetypayRegistroService.remove(7)).rejects.toThrow("Sin permiso");
    });
});
