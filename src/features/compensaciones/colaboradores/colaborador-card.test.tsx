import { cleanup, fireEvent, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { ColaboradorCard } from "./colaborador-card";
import type { Colaborador } from "./colaboradores.types";

const collaborator = (): Colaborador => ({
    id: 1,
    idUsuario: 2,
    nombreCompleto: "Persona Beta",
    nombres: "Persona",
    apellidoPaterno: "Beta",
    apellidoMaterno: "",
    tipoDocumento: "DNI",
    numeroDocumento: "12345678",
    usuarioNombre: "Persona",
    usuarioUsername: "beta",
    email: "",
    celular: "",
    codigoHuellero: "",
    fechaIngreso: "2026-09-01",
    fechaCese: null,
    motivoCese: "",
    idEstado: 1,
    estadoNombre: "Activo",
    asignacion: null,
    ficha: {
        permisos: { puedeVerFicha: true, puedeVerCompensacion: true, puedeEditarFicha: true, puedeVerCuentasCompletas: false },
        jornada: {
            nombre: "General",
            modalidad: "TIEMPO_COMPLETO",
            horaEntrada: "09:00:00",
            horaSalida: "18:00:00",
            minutosTolerancia: 5,
            minutosDescanso: 60,
            diasSemana: [1, 2, 3, 4, 5, 6],
        },
        compensacion: {
            estado: "REFERENCIA_MATRIZ",
            esImporteLiquidado: false,
            idPlanVersion: 1,
            numeroVersion: 1,
            fechaInicioVersion: "2026-09-01",
            fechaFinVersion: null,
            sueldoMensualReferencia: 2500,
            sueldoRegla: null,
            requiereRevisionExcepcion: false,
            reglasReferencia: [
                { codigo: "BONO_PUNTUALIDAD", tipo_calculo: "FIJO", monto: 75 },
                { codigo: "PENALIDAD_TARDANZA", tipo_calculo: "POR_MINUTO", monto: 1 },
            ],
        },
        cuentasDeposito: {
            total: 1,
            datosEnmascarados: true,
            principal: null,
            items: [
                {
                    id: 3,
                    idBanco: 2,
                    bancoNombre: "Banco beta",
                    numeroCuenta: "****1234",
                    numeroCci: null,
                    tipoCuenta: "AHORRO",
                    moneda: "PEN",
                    esPrincipal: true,
                    fechaInicio: "2026-09-01",
                    fechaFin: null,
                },
            ],
        },
    },
});
afterEach(cleanup);
const show = (item = collaborator()) => render(<ColaboradorCard item={item} onDetail={vi.fn()} onEdit={vi.fn()} />);

describe("Tarjeta laboral", () => {
    it("muestra solo el username del usuario vinculado", () => {
        show();
        expect(screen.getByText("beta", { exact: true })).toBeTruthy();
        expect(screen.queryByText("Persona @beta", { exact: true })).toBeNull();
    });
    it("indica cuando no hay username vinculado", () => {
        const item = collaborator();
        item.usuarioUsername = "";
        show(item);
        expect(screen.getByText("Sin vínculo")).toBeTruthy();
    });
    it("presenta las cuatro secciones y cuentas enmascaradas", () => {
        show();
        for (const label of ["Información laboral", "Compensación", "Jornada", "Cuentas para depósito"])
            expect(screen.getByRole("heading", { name: label })).toBeTruthy();
        expect(screen.getByText("****1234")).toBeTruthy();
        expect(screen.getByText(/Montos de referencia/)).toBeTruthy();
        expect(screen.getByText(/Lun · Mar · Mié · Jue · Vie · Sáb/)).toBeTruthy();
    });
    it("no muestra montos cuando no hay permiso financiero, incluso con un payload poblado", () => {
        const item = collaborator();
        item.ficha!.permisos.puedeVerCompensacion = false;
        show(item);
        expect(screen.getAllByText("Restringido")).toHaveLength(4);
        expect(screen.queryByText(/2,500/)).toBeNull();
    });
    it("distingue configuración no publicada y bono inexistente de cero", () => {
        const item = collaborator();
        item.ficha!.compensacion.estado = "SIN_MATRIZ_PUBLICADA";
        item.ficha!.compensacion.sueldoMensualReferencia = null;
        item.ficha!.compensacion.reglasReferencia = [];
        show(item);
        expect(screen.getByText("Configuración pendiente")).toBeTruthy();
        expect(screen.getAllByText("No configurado")).toHaveLength(3);
        expect(screen.queryByText(/0\.00/)).toBeNull();
    });
    it("no convierte un bono porcentual en monto fijo", () => {
        const item = collaborator();
        item.ficha!.compensacion.reglasReferencia = [{ codigo: "BONO_PUNTUALIDAD", tipo_calculo: "PORCENTAJE", porcentaje: 10, monto: 75 }];
        show(item);
        expect(screen.getByText("Ver condiciones en ficha")).toBeTruthy();
    });
    it("el horario virtual no se presenta como marcación obligatoria", () => {
        const item = collaborator();
        item.ficha!.jornada!.codigo = "VIRTUAL_PAGOS_DESCANSO_JUEVES";
        show(item);
        expect(screen.getByText("Sin marcación obligatoria")).toBeTruthy();
    });
    it("muestra una sola entrada a la ficha editable", () => {
        const onDetail = vi.fn(),
            onEdit = vi.fn();
        render(<ColaboradorCard item={collaborator()} onDetail={onDetail} onEdit={onEdit} />);
        expect(screen.queryByRole("button", { name: "Ver ficha" })).toBeNull();
        fireEvent.click(screen.getByRole("button", { name: "Editar colaborador" }));
        expect(onDetail).not.toHaveBeenCalled();
        expect(onEdit).toHaveBeenCalledTimes(1);
    });
});
