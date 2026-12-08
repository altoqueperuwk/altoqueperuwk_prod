import JSZip from "jszip";
import { describe, expect, it } from "vitest";
import { advertenciasDeCarga, leerParaCargar, observadasDeCarga } from "./filas-observadas";

// Trama sintética de ancho fijo; no contiene datos de clientes.
const detalleBcp = (document = "00000012345678") => {
    const line = " ".repeat(203).split("");
    const put = (start: number, value: string) => line.splice(start, value.length, ...value);
    put(0, "DD19100000000");
    put(13, document);
    put(57, "20261030");
    put(73, "000000000100000");
    put(130, "EFECTIVO");
    put(138, document);
    put(168, "103924");
    put(187, "0100000000000123");
    return line.join("");
};

const archivo = (content: string, name = "demo.txt") => new File([content], name);

describe("filas observadas de la carga", () => {
    it("conserva las líneas que el lector descarta, con su número", async () => {
        const lectura = await leerParaCargar(archivo(["CC19100000000", detalleBcp(), "DD cortada"].join("\n")), "bcp");

        expect(lectura.rows).toHaveLength(1);
        expect(lectura.origenes).toEqual([{ archivo: "demo.txt", numero: 2, original: detalleBcp(), fechaLegible: true }]);
        expect(lectura.observadas).toMatchObject([{ numero: 3, original: "DD cortada", motivo: "Línea de detalle con un formato no reconocido" }]);
        expect(lectura.error).toBeNull();
    });

    it("informa las líneas aunque ninguna se pueda procesar", async () => {
        const lectura = await leerParaCargar(archivo("DD cortada"), "bcp");

        expect(lectura.rows).toEqual([]);
        expect(lectura.error).toBeInstanceOf(Error);
        expect(lectura.observadas).toHaveLength(1);
    });

    it("incluye el archivo ilegible de un ZIP", async () => {
        const zip = new JSZip();
        zip.file("bueno.txt", detalleBcp());
        zip.file("malo.txt", "CC19100000000");
        const lectura = await leerParaCargar(new File([await zip.generateAsync({ type: "arraybuffer" })], "demo.zip"), "bcp");

        expect(lectura.rows).toHaveLength(1);
        expect(lectura.aviso).toContain("malo.txt");
        expect(lectura.observadas).toMatchObject([{ archivo: "malo.txt", numero: null }]);
    });

    it("traduce la posición que devuelve la base a la fila del archivo", () => {
        const row = (codigo: string) => ({
            dni: "45678901",
            monto: "850",
            codigo_operacion: codigo,
            fecha_pago: "2026-12-07",
            hora_proceso: "",
            nombre_cliente_banco_ingreso: null,
            estado: null,
        });
        const origen = (numero: number) => ({ archivo: "demo.xlsx", numero, original: `fila ${numero}`, fechaLegible: true });
        const respuesta = {
            detalle: [
                { fila: 1, estado: "PROCESADO" },
                { fila: 2, estado: "ERROR", codigo_operacion: "B", motivo: "No se encontró una regla activa de efectivización" },
                { fila: 3, estado: "OMITIDO" },
                { fila: 0, estado: "ERROR", motivo: "Selecciona una empresa de ingreso para la ruta actual" },
            ],
        };

        expect(observadasDeCarga(respuesta, [row("A"), row("B"), row("C")], [origen(5), origen(8), origen(9)], "demo.xlsx")).toEqual([
            { tipo: "ERROR", archivo: "demo.xlsx", numero: 8, original: "fila 8", motivo: "Sin regla activa", dni: "45678901", codigo: "B", monto: "850", fecha: "2026-12-07" },
            { tipo: "ERROR", archivo: "demo.xlsx", numero: null, original: "", motivo: "Selecciona una empresa de ingreso para la ruta actual", dni: "", codigo: "", monto: "", fecha: "" },
        ]);
    });

    it("advierte las filas registradas con datos dudosos", () => {
        const row = (dni: string, monto: string, fecha = "2026-12-07") => ({
            dni,
            monto,
            codigo_operacion: "A",
            fecha_pago: fecha,
            hora_proceso: "",
            nombre_cliente_banco_ingreso: null,
            estado: null,
        });
        const origen = (numero: number, fechaLegible = true) => ({ archivo: "demo.xlsx", numero, original: `fila ${numero}`, fechaLegible });
        const rows = [row("45678901", "850"), row("XX", "850"), row("45678901", "abc"), row("12345", "10"), row("45678901", "10", "46215-01-01"), row("45678901", "10")];
        const origenes = [origen(2), origen(3), origen(4), origen(5), origen(6), origen(7, false)];
        const detalle = rows.map((_, index) => ({ fila: index + 1, estado: "PROCESADO" }));

        const advertencias = advertenciasDeCarga({ detalle }, rows, origenes, "demo.xlsx", 1);

        expect(advertencias.map((fila) => [fila.numero, fila.motivo])).toEqual([
            [3, "Se registró sin DNI"],
            [4, "Se registró en S/ 0.00"],
            [5, "DNI incompleto"],
            [6, "Revisar la fecha"],
            [7, "Sin fecha: se usó la de hoy"],
        ]);
        expect(advertencias.every((fila) => fila.tipo === "ADVERTENCIA")).toBe(true);
        expect(advertenciasDeCarga({ detalle: [{ fila: 1, estado: "PROCESADO" }] }, [row("1234567", "10")], [origen(2)], "a", 3)).toEqual([]);
    });
});
