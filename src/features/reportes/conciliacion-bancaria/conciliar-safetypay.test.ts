import { describe, expect, it } from "vitest";
import { conciliarSafetyPay, leerSafetyPay, type OperacionCierre } from "./conciliar-safetypay";

const archivo = (filas: string[][]) => new TextEncoder().encode(
    `<html><table>${[["Referencia", "Operación", "DNI", "Monto", "Estado", "Pagado"], ...filas].map((row) =>
        `<tr>${row.map((value) => `<td>${value}</td>`).join("")}</tr>`).join("")}</table></html>`,
).buffer as ArrayBuffer;
const pago = (referencia: string, monto = "1500", estado = "Pagado") =>
    [referencia, "90000000000001", "01234567", monto, estado, "18/11/26, 10:04 a. m."];
const operacion = (id: number, código: string, monto = "1500.00"): OperacionCierre => ({
    id_operacion: id, codigo_operacion: código, dni: "01234567", fecha_deposito: null,
    monto_bruto: monto, comision: "30.00", transferencia: "1470.00",
});

describe("conciliación de recaudaciones SafetyPay", () => {
    it("usa Referencia, conserva ceros y compara el bruto, incluida la diferencia de días", () => {
        const datos = leerSafetyPay(archivo([pago("00123"), pago("456", "500", "Pendiente"), pago("789", "incorrecto")]));
        expect(datos).toMatchObject({ filas: [{ referencia: "00123", dni: "01234567" }], invalidas: [{ fila: 4 }], excluidas: 1 });
        const resultado = conciliarSafetyPay([{ ...operacion(1, "00123"), fecha_deposito: "2026-11-19T05:00:00Z" }, operacion(2, "123")], datos.filas);
        expect(resultado.validaciones.get(1)?.estado).toBe("Recaudación validada");
        expect(resultado.validaciones.get(2)?.estado).toBe("Sin coincidencia en el XLS");
    });

    it("distingue referencias repetidas, diferencias de centavos y filas sin candidato", () => {
        const { filas } = leerSafetyPay(archivo([pago("123"), pago("123"), pago("456", "1500.01"), pago("789")]));
        const resultado = conciliarSafetyPay([operacion(1, "123"), operacion(2, "456")], filas);
        expect(resultado.validaciones.get(1)?.motivo).toBe("La referencia está repetida.");
        expect(resultado.validaciones.get(2)?.estado).toBe("Requiere revisión");
        expect(resultado.noEncontradas.map((fila) => fila.referencia)).toEqual(["789"]);
    });

    it("conserva el documento que reporta SafetyPay y envía diferencias a revisión", () => {
        const { filas, invalidas } = leerSafetyPay(archivo([["123", "90000000000001", "001234567890", "1500", "Pagado", "18/11/26"],
            ["456", "90000000000002", "SinDocumento", "1500", "Pagado", "18/11/26"]]));
        expect(invalidas).toEqual([]);
        expect(filas[0].dni).toBe("001234567890");
        expect(conciliarSafetyPay([operacion(1, "123")], filas).validaciones.get(1)?.estado).toBe("Requiere revisión");
        expect(conciliarSafetyPay([operacion(2, "456")], filas).validaciones.get(2)?.motivo).toContain("no tiene un DNI numérico");
    });
});
