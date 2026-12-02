import { describe, expect, it } from "vitest";
import * as XLSX from "xlsx";
import { leerParaConciliar, montoANumero } from "./lectura-conciliacion";

// Trama sintética de ancho fijo; no contiene datos de clientes.
const detalle = (codigo: string, centimos: number, fecha = "20260822") => {
    const line = " ".repeat(203).split("");
    const put = (start: number, value: string) => line.splice(start, value.length, ...value);
    put(0, "DD19100000000");
    put(13, "00000012345678");
    put(57, fecha);
    put(73, String(centimos).padStart(15, "0"));
    put(130, "EFECTIVO");
    put(138, "00000012345678");
    put(152, "    BM          ");
    put(168, "103924");
    put(187, codigo.padStart(16, "0"));
    return line.join("");
};
const cabecera = (registros: number, centimos: number) =>
    `CC19100000000P20260822${String(registros).padStart(9, "0")}${String(centimos).padStart(15, "0")}0000`;
const txt = (...lineas: string[]) => new File([lineas.join("\r\n") + "\r\n"], "cobros.txt");

describe("lectura de un TXT de BCP para conciliar", () => {
    it("numera las filas, guarda la trama y cuadra con la cabecera", async () => {
        const primera = detalle("123", 100000);
        const { filas, controles } = await leerParaConciliar(txt(cabecera(2, 120050), primera, detalle("456", 20050)), "bcp");

        expect(filas.map((f) => [f.numero, f.codigo, f.monto, f.fecha, f.estado])).toEqual([
            [2, "00000123", 1000, "2026-08-22", "LEIDA"],
            [3, "00000456", 200.5, "2026-08-22", "LEIDA"],
        ]);
        expect(filas[0].original).toBe(primera.trimEnd());
        expect(filas[0].conHora).toBe(false);
        expect(controles).toEqual([
            { archivo: "cobros.txt", registrosDeclarados: 2, registrosLeidos: 2, totalDeclarado: 1200.5, totalLeido: 1200.5, cuadra: true },
        ]);
    });

    it("informa la línea que el lector descarta y avisa que no cuadra", async () => {
        const { filas, controles } = await leerParaConciliar(txt(cabecera(2, 120000), detalle("123", 100000), "DD línea cortada"), "bcp");

        expect(filas[1]).toMatchObject({ numero: 3, estado: "NO_LEIDA", motivo: "Línea de detalle con un formato no reconocido" });
        expect(controles[0]).toMatchObject({ registrosDeclarados: 2, registrosLeidos: 1, cuadra: false });
    });
});

describe("lectura de un Excel para conciliar", () => {
    const excel = (filas: unknown[][], origen = "A1") => {
        const opciones = { cellDates: false, origin: origen };
        const hoja = XLSX.utils.aoa_to_sheet(filas, opciones);
        const libro = XLSX.utils.book_new();
        XLSX.utils.book_append_sheet(libro, hoja, "Hoja1");
        return new File([XLSX.write(libro, { type: "array", bookType: "xlsx" })], "banco.xlsx");
    };

    it("usa el número de fila de la hoja y no descarta en silencio", async () => {
        const archivo = excel(
            [
                ["Codigo", "Importe Pagado", "Nro Movimiento", "Fecha Pago"],
                ["12345678", "1,250.50", "abc1", "22/08/2026"],
                ["12345678", "10.00", "", "22/08/2026"],
                ["12345678", "10.00", "abc2", "sin fecha"],
            ],
            "A3",
        );
        const { filas, controles } = await leerParaConciliar(archivo, "bbva");

        expect(filas.map((f) => [f.numero, f.estado, f.motivo])).toEqual([
            [4, "LEIDA", null],
            [5, "NO_LEIDA", "Sin código de operación"],
            [6, "NO_LEIDA", "Fecha de depósito no reconocida"],
        ]);
        expect(filas[0]).toMatchObject({ codigo: "ABC1", monto: 1250.5, fecha: "2026-08-22" });
        expect(filas[2].fecha).toBeNull();
        expect(controles).toEqual([]);
    });

    it("en SafetyPay solo concilia las filas pagadas", async () => {
        const archivo = excel([
            ["Nro. Documento", "Importe", "Referencia", "Pagado", "Estado"],
            ["12345678", "10.00", "111", "22/08/2026, 3:20 p. m.", "Pagado"],
            ["12345678", "10.00", "222", "22/08/2026, 3:20 p. m.", "Pendiente"],
        ]);
        const { filas, avisos } = await leerParaConciliar(archivo, "safetypay");

        expect(filas.map((f) => [f.estado, f.fecha, f.conHora])).toEqual([["LEIDA", "2026-08-22", true]]);
        expect(avisos).toEqual(["Se omitieron 1 filas que no están pagadas (Pendiente o Expirado)."]);
    });
});

describe("monto de la fila", () => {
    it.each([
        ["1,250.50", 1250.5],
        ["1.250,50", 1250.5],
        ["10,5", 10.5],
        ["1,000", 1000],
        ['=DECIMAL("2,000.00")', 2000],
        ["S/ 15", 15],
        ["-5", null],
        ["", null],
    ])("interpreta el monto %s como el servidor", (texto, esperado) => {
        expect(montoANumero(texto)).toBe(esperado);
    });
});
