import type { FilaObservada } from "./filas-observadas";

export const construirExcelObservadas = async (filas: FilaObservada[]) => {
    const { default: ExcelJS } = await import("exceljs");
    const libro = new ExcelJS.Workbook();
    const hoja = libro.addWorksheet("Filas observadas", { views: [{ state: "frozen", ySplit: 1 }] });
    hoja.columns = [
        { header: "Archivo", key: "archivo", width: 34 },
        { header: "Fila", key: "numero", width: 8 },
        { header: "Trama", key: "original", width: 90 },
        { header: "Posible error", key: "motivo", width: 48 },
        { header: "Tipo", key: "tipo", width: 16 },
    ];
    hoja.getRow(1).font = { bold: true };
    for (const fila of filas) {
        hoja.addRow({ ...fila, tipo: fila.tipo === "ADVERTENCIA" ? "Advertencia" : "No registrada" });
    }
    return libro.xlsx.writeBuffer();
};

export const descargarObservadas = async (filas: FilaObservada[]) => {
    const buffer = await construirExcelObservadas(filas);
    const url = URL.createObjectURL(new Blob([buffer], { type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" }));
    const enlace = document.createElement("a");
    enlace.href = url;
    enlace.download = "filas-observadas.xlsx";
    enlace.click();
    URL.revokeObjectURL(url);
};
