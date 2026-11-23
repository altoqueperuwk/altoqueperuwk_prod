import type { ComponentProps } from "react";
import { act, cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { ConfiguracionOperativa } from "./configuracion-operativa";
import type { Cargo, Concepto, PenalidadTipo, PlanVersion, Regla } from "./configuracion.types";

const mocks = vi.hoisted(() => ({ saveRule: vi.fn(), savePenalty: vi.fn(), saveParameters: vi.fn() }));

vi.mock("./configuracion.service", () => ({ configuracionService: { saveParameters: mocks.saveParameters } }));

const version: PlanVersion = {
    id: 1,
    idPlan: 1,
    planNombre: "Beta",
    numeroVersion: 1,
    nombre: "Beta",
    fechaInicio: "2026-10-01",
    fechaFin: "",
    estado: "BORRADOR",
    observacion: "",
    cantidadReglas: 4,
    esVigente: true,
};
const cargos: Cargo[] = [
    { id: 1, codigo: "ATENCION_CLIENTE", nombre: "Atención al Cliente", descripcion: "", orden: 1, idEstado: 1, estado: "ACTIVO" },
    { id: 2, codigo: "JEFE_TIENDA", nombre: "Jefe de Tienda", descripcion: "", orden: 2, idEstado: 1, estado: "ACTIVO" },
];
const concepts: Concepto[] = ["COMISION_LLAMADA", "COMISION_REFERIDO", "BONO_HORAS_EXTRA", "BONO_META_SEDE"].map((codigo, i) => ({
    id: i + 1,
    codigo,
    nombre: ["Llamada", "Referido", "Horas extra por tramos", "Meta de sede"][i],
    categoria: "BONO",
    naturaleza: "INGRESO",
    unidad: "MONTO",
    requiereEvidencia: false,
    requiereAprobacion: false,
    permiteExcepcion: false,
    orden: i,
    idEstado: 1,
    estado: "ACTIVO",
}));
const rule = (id: number, overrides: Partial<Regla> = {}): Regla => ({
    id,
    idPlanVersion: 1,
    planNombre: "Beta",
    numeroVersion: 1,
    estadoVersion: "BORRADOR",
    idConcepto: id,
    conceptoNombre: concepts[id - 1].nombre,
    categoria: "BONO",
    naturaleza: "INGRESO",
    idCargo: 1,
    cargoNombre: "Atención al Cliente",
    idSucursal: null,
    sucursalNombre: "",
    tipoCalculo: "FIJO",
    monto: 0.2,
    porcentaje: null,
    valorMinimo: null,
    valorMaximo: null,
    topeImporte: null,
    prioridad: 1,
    configuracion: {},
    fuenteOperacion: "",
    idEstado: 1,
    estado: "ACTIVO",
    ...overrides,
});
const rules = [
    rule(1),
    rule(2, { tipoCalculo: "PORCENTAJE", porcentaje: 0.4 }),
    rule(3, {
        tipoCalculo: "POR_MINUTO",
        monto: 0,
        configuracion: { metodo_extra: "RECARGO_TRAMOS", limite_primer_tramo: 120, recargo_primero: 25, recargo_siguiente: 35 },
    }),
    rule(4, { idCargo: 2, cargoNombre: "Jefe de Tienda", monto: 200 }),
];
const penalty = (id: number, idCargo: number): PenalidadTipo => ({
    id,
    idPlanVersion: 1,
    planNombre: "Beta",
    numeroVersion: 1,
    estadoVersion: "BORRADOR",
    codigo: `INTERNO_${id}`,
    nombre: idCargo === 1 ? "Error de datos" : "Error de supervisión",
    descripcion: "Descripción",
    idCargo,
    cargoNombre: cargos[idCargo - 1].nombre,
    idConceptoDescuento: 1,
    conceptoDescuentoNombre: "Descuento",
    idConceptoBono: null,
    conceptoBonoNombre: "",
    montoReferencia: 2,
    montoBono: null,
    requiereRespuesta: true,
    configuracion: {},
    idEstado: 1,
    estado: "ACTIVO",
});
const onChanged = vi.fn();
const show = (state = "BORRADOR", extra: Partial<ComponentProps<typeof ConfiguracionOperativa>> = {}) =>
    render(
        <ConfiguracionOperativa
            version={{ ...version, estado: state }}
            concepts={concepts}
            cargos={cargos}
            jornadas={[]}
            rules={rules}
            goals={[]}
            penalties={[penalty(1, 1), penalty(2, 2)]}
            isLoading={false}
            onChanged={onChanged}
            {...extra}
        />,
    );
beforeEach(() => {
    vi.clearAllMocks();
    mocks.saveRule.mockResolvedValue(undefined);
    mocks.savePenalty.mockResolvedValue(undefined);
    mocks.saveParameters.mockResolvedValue({ parametros_guardados: 1 });
});
afterEach(cleanup);

describe("Administración familiar al legacy", () => {
    it("deshabilita también horarios durante carga y guardado", async () => {
        let resolve!: (value: object) => void;
        mocks.saveParameters.mockImplementationOnce(
            () =>
                new Promise((yes) => {
                    resolve = yes;
                }),
        );
        const jornadas = [
            {
                id: 1,
                codigo: "DIA",
                nombre: "Día",
                modalidad: "PRESENCIAL",
                horaEntrada: "09:00",
                horaSalida: "18:00",
                minutosTolerancia: 5,
                minutosDescanso: 60,
                diasSemana: [1],
                cruzaMedianoche: false,
                idEstado: 1,
                estado: "ACTIVO",
            },
        ];
        const view = show("BORRADOR", { jornadas, isLoading: true });
        expect(screen.getByLabelText(/Entrada/)).toBeDisabled();
        view.unmount();
        show("BORRADOR", { jornadas });
        fireEvent.change(screen.getByLabelText(/Entrada/), { target: { value: "09:30" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar parámetros" }));
        expect(screen.getByLabelText(/Entrada/)).toBeDisabled();
        expect(screen.getByLabelText(/Salida/)).toBeDisabled();
        expect(screen.getByLabelText(/Tolerancia/)).toBeDisabled();
        expect(mocks.saveParameters).toHaveBeenCalledWith(1, [{ tipo: "ENTRADA", id: 1, anterior: "09:00", valor: "09:30" }]);
        await act(async () => resolve({ parametros_guardados: 1 }));
    });

    it("solo muestra parámetros de la versión seleccionada y conserva el histórico fuera del envío", async () => {
        show("BORRADOR", { rules: [...rules, rule(1, { id: 99, idPlanVersion: 2, monto: 999 })] });
        expect(screen.getByRole("spinbutton", { name: /Llamada aprobada/ })).toHaveValue(0.2);
        fireEvent.change(screen.getByRole("spinbutton", { name: /Llamada aprobada/ }), { target: { value: "0.3" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar parámetros" }));
        await waitFor(() => expect(mocks.saveParameters).toHaveBeenCalledWith(1, [{ tipo: "REGLA", id: 1, anterior: "0.2", valor: "0.3" }]));
    });

    it("no inventa recargos cuando faltan las condiciones registradas", () => {
        show("BORRADOR", { rules: [rule(3, { configuracion: { metodo_extra: "RECARGO_TRAMOS" } })] });
        expect(screen.getByText("Recargos por tramos según la configuración registrada.")).toBeTruthy();
        expect(screen.queryByText(/Primeros 120 min/)).toBeNull();
    });

    it("no notifica ni recarga por un guardado que terminó después de salir", async () => {
        let resolve!: (value: object) => void;
        mocks.saveParameters.mockImplementationOnce(
            () =>
                new Promise((yes) => {
                    resolve = yes;
                }),
        );
        const view = show();
        fireEvent.click(screen.getByRole("button", { name: "Guardar parámetros" }));
        view.unmount();
        await act(async () => resolve({ parametros_guardados: 1 }));
        expect(alertSpy).not.toHaveBeenCalled();
        expect(onChanged).not.toHaveBeenCalled();
    });

    it("avisa al formulario de meta cuando hay parámetros sin guardar", async () => {
        const onDirtyChange = vi.fn();
        show("BORRADOR", { onDirtyChange });
        expect(onDirtyChange).toHaveBeenLastCalledWith(false);
        fireEvent.change(screen.getByRole("spinbutton", { name: /Llamada aprobada/ }), { target: { value: "0.3" } });
        expect(onDirtyChange).toHaveBeenLastCalledWith(true);
    });
    it("permite inicializar sin cambiar tarifas artificialmente", async () => {
        show();
        fireEvent.click(screen.getByRole("button", { name: "Guardar parámetros" }));
        await waitFor(() => expect(mocks.saveParameters).toHaveBeenCalledWith(1, []));
    });
    it("ofrece accesos con texto a las seis secciones sin alterar datos", () => {
        show();
        expect(screen.getByRole("navigation", { name: "Secciones de configuración" })).toBeTruthy();
        for (const [label, target] of [
            ["Pagos", "pagos"],
            ["Bonos", "bonos"],
            ["Metas", "metas"],
            ["Sueldos por cargo", "cargos"],
            ["Horarios", "jornadas"],
            ["Penalidades", "penalidades"],
        ]) {
            const href = screen.getByRole("link", { name: label }).getAttribute("href");
            expect(href).toBe(`#config-${target}`);
            expect(document.getElementById(`config-${target}`)).toBeTruthy();
        }
        expect(mocks.saveRule).not.toHaveBeenCalled();
        expect(mocks.savePenalty).not.toHaveBeenCalled();
    });
    it("mantiene todos los bloques visibles sin acordeones", () => {
        show();
        expect(screen.getByRole("heading", { name: "Metas SafetyPay por Sede" })).toBeTruthy();
        expect(screen.getByRole("heading", { name: "Bonos por Cargo" })).toBeVisible();
        expect(screen.getByRole("heading", { name: "Jornadas y Asistencia" })).toBeVisible();
        expect(screen.getByRole("spinbutton", { name: "Referido para Atención al Cliente (%)" })).toBeVisible();
        expect(document.querySelector("details")).toBeNull();
        expect(screen.getByRole("button", { name: "Guardar parámetros" }).closest("div[aria-label='Guardar parámetros']")?.className).toContain("sticky");
    });
    it("muestra unidades monetarias y porcentaje sin convertir valores", () => {
        show();
        expect(screen.getByRole("spinbutton", { name: /Llamada aprobada/ }).getAttribute("value")).toBe("0.2");
        fireEvent.click(screen.getByText("Bonos por Cargo"));
        expect(screen.getByRole("spinbutton", { name: "Referido para Atención al Cliente (%)" }).getAttribute("value")).toBe("0.4");
    });
    it("presenta recargos por tramos y no permite editar una falsa tarifa cero", () => {
        show();
        fireEvent.click(screen.getByText("Bonos por Cargo"));
        expect(screen.getByText("Primeros 120 min: +25%; siguientes: +35%.")).toBeTruthy();
        expect(screen.queryByRole("spinbutton", { name: /Horas extra/ })).toBeNull();
        expect(screen.queryByRole("button", { name: "Ver condiciones" })).toBeNull();
        expect(screen.queryByText("Configuración avanzada")).toBeNull();
    });
    it("no repite bonos de jefatura y oculta códigos internos en la vista operativa", () => {
        show();
        fireEvent.click(screen.getByText("Bonos por Cargo"));
        expect(screen.getAllByText("Meta de sede")).toHaveLength(1);
        expect(screen.queryByText("INTERNO_1")).toBeNull();
        expect(screen.getByText("Error de datos")).toBeTruthy();
        expect(screen.queryByText("Error de supervisión")).toBeNull();
    });
    it("guarda solo cambios usando el contrato existente con los bloques visibles", async () => {
        show();
        fireEvent.click(screen.getByText("Bonos por Cargo"));
        fireEvent.change(screen.getByRole("spinbutton", { name: "Referido para Atención al Cliente (%)" }), { target: { value: "0.5" } });
        fireEvent.click(screen.getByText("Bonos por Cargo"));
        fireEvent.click(screen.getByRole("button", { name: "Guardar parámetros" }));
        await waitFor(() => expect(onChanged).toHaveBeenCalledTimes(1));
        expect(mocks.saveParameters).toHaveBeenCalledTimes(1);
        expect(mocks.saveParameters).toHaveBeenCalledWith(1, [{ tipo: "REGLA", id: 2, anterior: "0.4", valor: "0.5" }]);
        expect(mocks.saveRule).not.toHaveBeenCalled();
        expect(mocks.savePenalty).not.toHaveBeenCalled();
    });
    it("mantiene una versión publicada en solo lectura", () => {
        show("PUBLICADO");
        expect(screen.getByRole("spinbutton", { name: /Llamada aprobada/ }).hasAttribute("disabled")).toBe(true);
        expect(screen.getByRole("button", { name: "Guardar parámetros" }).hasAttribute("disabled")).toBe(true);
    });
    it("informa desde cuándo se aplicarán las tarifas guardadas", async () => {
        show();
        mocks.saveParameters.mockResolvedValueOnce({ parametros_guardados: 1, tarifas_desde: "2026-10-05" });
        fireEvent.change(screen.getByRole("spinbutton", { name: /Llamada aprobada/ }), { target: { value: "0.3" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar parámetros" }));
        await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("success", expect.stringContaining("Tarifas desde")));
        expect(screen.getByText(/La vigencia de los cambios se confirma al guardar/)).toBeTruthy();
    });
    it("muestra la cuota diaria aparte de la meta en monto y la guarda por id de meta", async () => {
        const goal = (id: number, codigoIndicador: string, unidad: string, valorMeta: number) => ({
            id,
            idPlanVersion: 1,
            planNombre: "Beta",
            numeroVersion: 1,
            estadoVersion: "BORRADOR",
            idSucursal: 5,
            sucursalNombre: "Lince",
            codigoIndicador,
            periodo: "2026-11-01",
            valorMeta,
            unidad,
            configuracion: {},
            idEstado: 1,
            estado: "ACTIVO",
        });
        show("BORRADOR", {
            goals: [
                goal(10, "SAFETYPAY_MONTO", "MONTO", 50000),
                goal(11, "CALIDAD_MENSAJES_DIA", "UNIDAD", 300),
                goal(12, "CALIDAD_RESPUESTAS_DIA", "UNIDAD", 150),
            ],
        });
        expect(screen.getByRole("heading", { name: "Cuota Diaria de Calidad por Sede" })).toBeTruthy();
        expect(screen.getAllByText("Lince · 2026-11")).toHaveLength(2);
        expect(screen.getByRole("spinbutton", { name: /Mensajes por día/ }).getAttribute("value")).toBe("300");
        expect(screen.getByRole("spinbutton", { name: /Respuestas por día/ }).getAttribute("value")).toBe("150");
        expect(screen.getByText("Metas por Sede").closest("section")?.textContent).toContain("1");
        fireEvent.change(screen.getByRole("spinbutton", { name: /Mensajes por día/ }), { target: { value: "320" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar parámetros" }));
        await waitFor(() => expect(mocks.saveParameters).toHaveBeenCalledWith(1, [{ tipo: "META", id: 11, anterior: "300", valor: "320" }]));
    });
    it("edita la tolerancia de tardanza por cargo y avisa cuando un cargo usa la jornada", async () => {
        show("BORRADOR", {
            cargos: [
                { ...cargos[0], minutosTolerancia: 5 },
                { ...cargos[1], minutosTolerancia: null },
            ],
        });
        expect(screen.getByText("Usa la jornada")).toBeTruthy();
        const field = screen.getByRole("spinbutton", { name: /Tolerancia de tardanza para Atención al Cliente/ });
        expect(field.getAttribute("value")).toBe("5");
        fireEvent.change(field, { target: { value: "8" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar parámetros" }));
        await waitFor(() => expect(mocks.saveParameters).toHaveBeenCalledWith(1, [{ tipo: "TOLERANCIA_CARGO", id: 1, anterior: "5", valor: "8" }]));
    });
    it("indica cuando la cuota diaria de una sede está incompleta", () => {
        show("BORRADOR", {
            goals: [
                {
                    id: 11,
                    idPlanVersion: 1,
                    planNombre: "Beta",
                    numeroVersion: 1,
                    estadoVersion: "BORRADOR",
                    idSucursal: 5,
                    sucursalNombre: "Lince",
                    codigoIndicador: "CALIDAD_MENSAJES_DIA",
                    periodo: "2026-11-01",
                    valorMeta: 300,
                    unidad: "UNIDAD",
                    configuracion: {},
                    idEstado: 1,
                    estado: "ACTIVO",
                },
            ],
        });
        expect(screen.getByText("Respuestas por día sin configurar")).toBeTruthy();
    });
    it("guarda varios campos con una llamada y conserva cambios ante un conflicto", async () => {
        show();
        mocks.saveParameters.mockRejectedValueOnce({ message: "Otro usuario cambió el parámetro" });
        fireEvent.change(screen.getByRole("spinbutton", { name: /Llamada aprobada/ }), { target: { value: "0.3" } });
        fireEvent.change(screen.getByRole("spinbutton", { name: /Monto Error de datos/ }), { target: { value: "3" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar parámetros" }));
        await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("error", "Otro usuario cambió el parámetro"));
        expect(mocks.saveParameters).toHaveBeenCalledTimes(1);
        expect(mocks.saveParameters.mock.calls[0][1]).toHaveLength(2);
        expect(onChanged).not.toHaveBeenCalled();
        expect(screen.getByRole("spinbutton", { name: /Llamada aprobada/ }).getAttribute("value")).toBe("0.3");
    });
});
