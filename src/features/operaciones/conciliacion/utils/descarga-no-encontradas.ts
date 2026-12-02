import type { FilaConciliada } from "../services/conciliacion.service";

/** Lo que falta en el sistema: las filas no encontradas y las que no se pudieron leer. */
export const filasFaltantes = (filas: FilaConciliada[]) => filas.filter((fila) => fila.resultado === "NO_ENCONTRADA" || fila.resultado === "NO_LEIDA");

export const construirExcelFaltantes = async (filas: FilaConciliada[]) => {
    const { default: ExcelJS } = await import("exceljs");
    const libro = new ExcelJS.Workbook();
    const hoja = libro.addWorksheet("No registrados", { views: [{ state: "frozen", ySplit: 1 }] });
    hoja.columns = [
        { header: "Archivo", key: "archivo", width: 34 },
        { header: "Fila", key: "numero", width: 8 },
        { header: "Resultado", key: "resultado", width: 22 },
        { header: "Fecha depósito", key: "fecha", width: 16 },
        { header: "Código", key: "codigo", width: 18 },
        { header: "Monto", key: "monto", width: 14, style: { numFmt: "#,##0.00" } },
        { header: "DNI", key: "dni", width: 24 },
        { header: "Motivo", key: "motivo", width: 56 },
        { header: "Texto de la fila", key: "original", width: 90 },
    ];
    hoja.getRow(1).font = { bold: true };
    for (const fila of filasFaltantes(filas)) {
        hoja.addRow({
            ...fila,
            resultado: fila.resultado === "NO_LEIDA" ? "Error de lectura" : "No registrado",
            fecha: fila.fecha ? fila.fecha.split("-").reverse().join("/") : "",
        });
    }
    return libro.xlsx.writeBuffer();
};

export const descargarFaltantes = async (filas: FilaConciliada[], nombreArchivo: string) => {
    const buffer = await construirExcelFaltantes(filas);
    const url = URL.createObjectURL(new Blob([buffer], { type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" }));
    const enlace = document.createElement("a");
    enlace.href = url;
    enlace.download = `no-registrados-${nombreArchivo.replace(/\.[^.]+$/, "")}.xlsx`;
    enlace.click();
    URL.revokeObjectURL(url);
};
