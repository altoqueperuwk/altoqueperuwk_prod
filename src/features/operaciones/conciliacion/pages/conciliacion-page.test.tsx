import { cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { MemoryRouter } from "react-router";
import { afterEach, describe, expect, it, vi } from "vitest";
import { ConciliacionPage } from "./conciliacion-page";

const conciliar = vi.fn();
const historial = vi.fn(async () => [] as unknown[]);
const consultar = vi.fn();
const confirmar = vi.fn();
vi.mock("../services/conciliacion.service", () => ({
    conciliacionService: {
        conciliar: (params: unknown) => conciliar(params),
        historial: () => historial(),
        consultar: (id: number) => consultar(id),
        confirmar: (id: number, numero: number) => confirmar(id, numero),
    },
}));
vi.mock("../utils/lectura-conciliacion", () => ({
    leerParaConciliar: async () => ({
        filas: [{ numero: 2 }],
        controles: [{ archivo: "banco.txt", registrosDeclarados: 3, registrosLeidos: 2, totalDeclarado: 30, totalLeido: 20, cuadra: false }],
        avisos: [],
    }),
}));
vi.mock("@/providers/toast-provider", () => ({ useToast: () => ({ addToast: vi.fn() }) }));

const caja = (id_empresa: number, nombre_empresa: string, cuenta: number) => ({
    ruta: "bcp",
    id_empresa,
    nombre_empresa,
    id_empresa_cuenta_bancaria: cuenta,
    nombre_banco: "BCP",
});
const cajas = [caja(1, "Hueso Cash", 1), caja(2, "Capital Nova", 4)];
vi.mock("@/features/operaciones/efectivizacion/shared/hooks/use-route-companies", () => ({
    useRouteCompanies: () => ({ data: cajas, error: null, isLoading: false }),
}));

const fila = (numero: number, resultado: string, codigo: string, motivo: string | null) => ({
    archivo: "banco.txt",
    numero,
    original: "trama",
    dni: null,
    codigo,
    monto: 10,
    fecha: "2026-08-22",
    resultado,
    motivo,
    operacion: null,
});

afterEach(cleanup);

describe("página de conciliación", () => {
    it("concilia la cuenta indicada en el enlace y filtra por resultado", async () => {
        conciliar.mockResolvedValue({
            id: 1,
            fecha_registro: "2026-08-22T20:00:00Z",
            resumen: { total: 2, validadas: 1, revisar: 0, no_encontradas: 1, no_leidas: 0 },
            filas: [fila(2, "VALIDADA", "AAA", null), fila(3, "NO_ENCONTRADA", "BBB", "No hay una operación")],
            sistema: [],
        });
        const { container } = render(
            <MemoryRouter initialEntries={["/operaciones/conciliacion?ruta=bcp&empresa=2&cuenta=4"]}>
                <ConciliacionPage />
            </MemoryRouter>,
        );

        const boton = screen.getByRole("button", { name: "Procesar" });
        expect(boton).toBeDisabled();
        fireEvent.change(container.querySelector('input[type="file"]')!, { target: { files: [new File(["x"], "banco.txt")] } });
        fireEvent.click(boton);

        await screen.findByText("BBB");
        expect(conciliar).toHaveBeenCalledWith(expect.objectContaining({ ruta: "bcp", idCuenta: 4, nombreArchivo: "banco.txt" }));
        expect(screen.getByRole("alert")).toHaveTextContent("declara 3 registros");
        expect(screen.getByText("AAA")).toBeInTheDocument();

        fireEvent.click(screen.getByRole("button", { name: /No registrados/ }));
        await waitFor(() => expect(screen.queryByText("AAA")).not.toBeInTheDocument());
        expect(screen.getByText("BBB")).toBeInTheDocument();
        expect(screen.getByRole("button", { name: "Descargar no registrados (1)" })).toBeEnabled();

        fireEvent.click(screen.getByRole("button", { name: "Ver trama de la fila 3" }));
        expect(await screen.findByRole("dialog")).toHaveTextContent("trama");
        fireEvent.click(screen.getByRole("button", { name: "Cerrar" }));
        await waitFor(() => expect(screen.queryByRole("dialog")).not.toBeInTheDocument());

        // Confirmar guarda la marca y la fila pasa a registrada.
        confirmar.mockResolvedValue({
            id: 1,
            fecha_registro: "2026-08-22T20:00:00Z",
            resumen: { total: 2, validadas: 2, revisar: 0, no_encontradas: 0, no_leidas: 0 },
            filas: [fila(2, "VALIDADA", "AAA", null), fila(3, "VALIDADA", "BBB", "Confirmado por ana")],
            sistema: [],
            controles: [],
            avisos: [],
            nombre_archivo: "banco.txt",
            nombre_usuario: "ana",
        });
        fireEvent.click(screen.getByRole("button", { name: "Confirmar que la fila 3 se solucionó" }));
        // La fila ya no es "No registrado": sale del filtro.
        await waitFor(() => expect(screen.queryByText("BBB")).not.toBeInTheDocument());
        fireEvent.click(screen.getByRole("button", { name: /Filas del archivo/ }));
        expect(await screen.findByText("Confirmado por ana")).toBeInTheDocument();
        expect(confirmar).toHaveBeenCalledWith(1, 3);
        expect(screen.queryByRole("button", { name: /Confirmar que la fila/ })).not.toBeInTheDocument();

        // Cancelar limpia el archivo y los resultados.
        fireEvent.click(screen.getByRole("button", { name: "Cancelar" }));
        expect(screen.getByText("Aún no hay resultados")).toBeInTheDocument();
        expect(boton).toBeDisabled();
    });

    it("consulta una conciliación anterior y avisa que es una foto de ese momento", async () => {
        const resumen = { total: 1, validadas: 0, revisar: 0, no_encontradas: 1, no_leidas: 0 };
        const guardada = { id: 7, nombre_archivo: "ayer.txt", nombre_usuario: "ana", fecha_registro: new Date().toISOString(), resumen };
        historial.mockResolvedValue([guardada]);
        consultar.mockResolvedValue({ ...guardada, filas: [fila(2, "NO_ENCONTRADA", "CCC", null)], sistema: [], controles: [], avisos: [] });
        render(
            <MemoryRouter initialEntries={["/operaciones/conciliacion?ruta=bcp&empresa=2&cuenta=4"]}>
                <ConciliacionPage />
            </MemoryRouter>,
        );

        // La tabla está a la vista antes de elegir nada.
        expect(screen.getByText("Aún no hay resultados")).toBeInTheDocument();
        fireEvent.click(await screen.findByRole("button", { name: /ayer\.txt/ }));

        expect(await screen.findByText("CCC")).toBeInTheDocument();
        expect(consultar).toHaveBeenCalledWith(7);

        // Limpiar deja la pantalla en blanco.
        fireEvent.click(screen.getByRole("button", { name: "Limpiar" }));
        expect(screen.getByText("Aún no hay resultados")).toBeInTheDocument();
    });
});
