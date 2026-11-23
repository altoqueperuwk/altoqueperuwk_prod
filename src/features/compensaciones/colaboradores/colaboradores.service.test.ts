import { beforeEach, describe, expect, it, vi } from "vitest";
import { colaboradoresService } from "./colaboradores.service";
import type { ColaboradorFormValues } from "./colaboradores.types";

const { rpcMock } = vi.hoisted(() => ({ rpcMock: vi.fn() }));
vi.mock("@/lib/supabase", () => ({ supabase: { rpc: rpcMock } }));

const filters = { search: "  asesor  ", idCargo: 3, idSucursal: 2, page: 2, pageSize: 20 };
const response = (item: Record<string, unknown> = {}, patch: Record<string, unknown> = {}) => ({
    version_contrato: "B2_01",
    fecha_referencia: "2026-10-03",
    permisos_accion: { puede_crear: true },
    items: [{ id: "7", nombre_completo: "Asesor de prueba", id_usuario: "9", ...item }],
    total: "21",
    pagina: 2,
    tamano_pagina: 20,
    total_paginas: 2,
    ...patch,
});
const resolve = (data: unknown) => rpcMock.mockResolvedValue({ data, error: null });

describe("colaboradores: contrato de ficha B2_01", () => {
    beforeEach(() => rpcMock.mockReset());

    it("solo ofrece usuarios sin ficha al crear y conserva solo el vínculo propio al editar", async () => {
        resolve([
            { id: 1, nombre: "Libre", id_colaborador: null },
            { id: 2, nombre: "Asociado", id_colaborador: 7 },
            { id: 3, nombre: "Otro", id_colaborador: 8 },
        ]);
        expect((await colaboradoresService.getEligibleUsers()).map((user) => user.id)).toEqual([1]);
        expect((await colaboradoresService.getEligibleUsers(7)).map((user) => user.id)).toEqual([2]);
    });
    it("lee KPI completos del servidor y mantiene ausencia como desconocida", async () => {
        resolve(response({}, { resumen: { colaboradores: "31", activos: "29", inactivos: "2", sedes: "4" } }));
        expect((await colaboradoresService.getList(filters)).resumen).toEqual({ colaboradores: 31, activos: 29, inactivos: 2, sedes: 4 });
        resolve(response());
        expect((await colaboradoresService.getList(filters)).resumen).toBeNull();
    });
    it("usa SQL95 para los catálogos administrativos sin consultas de sucursal separadas", async () => {
        resolve({
            cargos: [{ id: "3", nombre: "Jefe", codigo: "JEFE_TIENDA", id_estado: "1" }],
            jornadas: [],
            planes: [],
            sedes: [{ id: "2", nombre: "Centro" }],
        });
        expect(await colaboradoresService.getAdminCatalogs()).toMatchObject({
            cargos: [{ id: 3, codigo: "JEFE_TIENDA", idEstado: 1 }],
            sedes: [{ id: 2, nombre: "Centro" }],
        });
        expect(rpcMock).toHaveBeenCalledExactlyOnceWith("f_get_compensacion_personal_catalogos", {});
    });

    it("consulta equipos con fecha, filtros y paginación exactos y conserva vigencias", async () => {
        resolve({
            items: [
                { id: "4", id_jefe: "1", jefe_nombre: "Ana", id_subordinado: "2", subordinado_nombre: "Luis", fecha_desde: "2026-01-01", fecha_hasta: null },
            ],
            total: 21,
            total_paginas: 2,
            jefes: [{ id: 1, nombre: "Ana" }],
            colaboradores: [{ id: 2, nombre: "Luis" }],
        });
        const result = await colaboradoresService.getTeams({ fecha: "2026-11-01", idJefe: 1, idSubordinado: 2, page: 2, pageSize: 20 });
        expect(rpcMock).toHaveBeenCalledExactlyOnceWith("f_get_compensacion_equipo_administracion", {
            p_fecha: "2026-11-01",
            p_id_jefe: 1,
            p_id_subordinado: 2,
            p_pagina: 2,
            p_tamano: 20,
        });
        expect(result.items[0]).toMatchObject({ idJefe: 1, idSubordinado: 2, fechaDesde: "2026-01-01", fechaHasta: null });
        expect(result).toMatchObject({ total: 21, totalPages: 2 });
    });

    it("persiste vínculo explícito mediante la RPC existente con fin abierto como NULL", async () => {
        resolve({ id: 1 });
        await colaboradoresService.saveTeam({ idJefe: 1, idSubordinado: 2, desde: "2026-11-01", hasta: "" });
        expect(rpcMock).toHaveBeenCalledExactlyOnceWith("f_put_compensacion_equipo_liderazgo", {
            p_id_jefe: 1,
            p_id_subordinado: 2,
            p_desde: "2026-11-01",
            p_hasta: null,
        });
    });

    it("no transforma contrato incompleto o error de SQL95 en cero relaciones", async () => {
        resolve({ items: [] });
        await expect(colaboradoresService.getTeams({ fecha: "2026-11-01", page: 1, pageSize: 20 })).rejects.toThrow("consulta completa");
        await expect(colaboradoresService.getAdminCatalogs()).rejects.toThrow("catálogos completos");
        rpcMock.mockResolvedValueOnce({ data: null, error: new Error("Sin acceso") });
        await expect(colaboradoresService.getTeams({ fecha: "2026-11-01", page: 1, pageSize: 20 })).rejects.toThrow("Sin acceso");
    });

    it("consume la nueva RPC con filtros, referencia y paginación", async () => {
        resolve(response());
        const result = await colaboradoresService.getList({ ...filters, fechaReferencia: "2026-09-30" });
        expect(rpcMock).toHaveBeenCalledExactlyOnceWith("f_get_tb_compensacion_colaborador_ficha", {
            p_busqueda: "asesor",
            p_fecha_referencia: "2026-09-30",
            p_id: null,
            p_id_cargo: 3,
            p_id_estado: null,
            p_id_sucursal: 2,
            p_pagina: 2,
            p_tamano_pagina: 20,
        });
        expect(result).toMatchObject({ versionContrato: "B2_01", fechaReferencia: "2026-10-03", puedeCrear: true, total: 21, page: 2, totalPages: 2 });
        expect(result.items[0]).toMatchObject({ id: 7, idUsuario: 9 });
    });

    it("mantiene sueldo nulo y no convierte tarifa por día en sueldo mensual", async () => {
        resolve(
            response({ compensacion: { estado: "REFERENCIA_MATRIZ", sueldo_mensual_referencia: null, sueldo_regla: { tipo_calculo: "POR_DIA", monto: 50 } } }),
        );
        const { items } = await colaboradoresService.getList(filters);
        expect(items[0].ficha?.compensacion.sueldoMensualReferencia).toBeNull();
        expect(items[0].ficha?.compensacion.sueldoRegla).toEqual({ tipo_calculo: "POR_DIA", monto: 50 });
        expect(items[0].ficha?.compensacion.esImporteLiquidado).toBe(false);
    });

    it("conserva sueldo numérico, regla, versión, excepciones y jornada", async () => {
        resolve(
            response({
                compensacion: {
                    estado: "REFERENCIA_MATRIZ",
                    sueldo_mensual_referencia: "2500",
                    id_plan_version: "4",
                    numero_version: 2,
                    requiere_revision_excepcion: true,
                    reglas_referencia: [{ monto: 75 }],
                },
                jornada: {
                    nombre: "General",
                    hora_entrada: "09:00:00",
                    hora_salida: "18:00:00",
                    minutos_tolerancia: 5,
                    minutos_descanso: 60,
                    dias_semana: [1, 2, 3, 4, 5, 6],
                },
            }),
        );
        const ficha = (await colaboradoresService.getList(filters)).items[0].ficha;
        expect(ficha?.compensacion).toMatchObject({
            sueldoMensualReferencia: 2500,
            idPlanVersion: 4,
            numeroVersion: 2,
            requiereRevisionExcepcion: true,
            reglasReferencia: [{ monto: 75 }],
        });
        expect(ficha?.jornada).toMatchObject({ horaEntrada: "09:00:00", minutosTolerancia: 5, minutosDescanso: 60, diasSemana: [1, 2, 3, 4, 5, 6] });
    });

    it("separa las cuentas de referencia enmascaradas del DTO editable", async () => {
        const account = { id: "3", id_banco: 2, banco_nombre: "Banco", numero_cuenta: "****1234", numero_cci: null, es_principal: true };
        resolve(response({ cuentas_deposito: { total: 1, items: [account], principal: account } }));
        const accounts = (await colaboradoresService.getList(filters)).items[0].ficha?.cuentasDeposito;
        expect(accounts).toMatchObject({ total: 1, datosEnmascarados: true, principal: { numeroCuenta: "****1234", numeroCci: null } });
        expect(accounts?.items[0]).not.toHaveProperty("titular");
    });

    it.each([undefined, false, "false"])("no concede permisos con %s", async (permission) => {
        resolve(
            response(
                { permisos_accion: { puede_editar_ficha: permission, puede_ver_compensacion: permission } },
                { permisos_accion: { puede_crear: permission } },
            ),
        );
        const result = await colaboradoresService.getList(filters);
        expect(result.puedeCrear).toBe(false);
        expect(result.items[0].ficha?.permisos).toMatchObject({ puedeEditarFicha: false, puedeVerCompensacion: false, puedeVerCuentasCompletas: false });
    });

    it("conserva vacío sin inventar asignaciones, matriz ni cuentas", async () => {
        resolve(response({}, { items: [], total: 0, total_paginas: 0 }));
        expect(await colaboradoresService.getList(filters)).toMatchObject({ items: [], total: 0, totalPages: 0 });
    });

    it("rechaza otro contrato sin recurrir a la consulta anterior", async () => {
        resolve(response({}, { version_contrato: undefined }));
        await expect(colaboradoresService.getList(filters)).rejects.toThrow("B2_01");
        expect(rpcMock).toHaveBeenCalledTimes(1);
    });

    it("propaga errores del backend", async () => {
        const error = { code: "P0001", message: "Sin acceso" };
        rpcMock.mockResolvedValue({ data: null, error });
        await expect(colaboradoresService.getList(filters)).rejects.toBe(error);
    });

    it("mantiene la consulta independiente de cuentas, sin pedir números completos", async () => {
        resolve([]);
        await colaboradoresService.getAccounts(7);
        expect(rpcMock).toHaveBeenCalledWith(
            "f_get_tb_compensacion_cuenta_pago",
            expect.objectContaining({ p_id_colaborador: 7, p_incluir_datos_completos: false }),
        );
    });

    const simpleForm: ColaboradorFormValues = {
        idUsuario: 9,
        tipoDocumento: "DNI",
        numeroDocumento: " 12345678 ",
        nombreCompleto: " María  Del Carmen Rojas ",
        fechaIngreso: "2026-10-01",
        fechaCese: "",
        motivoCese: "",
        idEstado: 1,
        idCargo: 1,
        idSucursal: 1,
        idJornada: 1,
        idPlan: 1,
        modalidad: "PRESENCIAL",
    };
    it("envía un nombre completo y usa el DNI como identificador de asistencia", async () => {
        resolve({ id: 7 });
        await colaboradoresService.create(simpleForm);
        expect(rpcMock).toHaveBeenCalledWith(
            "f_post_tb_compensacion_colaborador",
            expect.objectContaining({
                p_nombre_completo: "María Del Carmen Rojas",
                p_nombres: "María Del Carmen Rojas",
                p_numero_documento: "12345678",
                p_codigo_huellero: "12345678",
                p_email: null,
                p_celular: null,
                p_apellido_paterno: null,
                p_apellido_materno: null,
            }),
        );
    });
    it("edita el nombre visible sin borrar datos históricos ocultos", async () => {
        resolve({ id: 7 });
        await colaboradoresService.update(7, simpleForm);
        expect(rpcMock).toHaveBeenCalledWith(
            "f_post_compensacion_colaborador_ficha",
            expect.objectContaining({
                p_id: 7,
                p_importes: null,
                p_datos: expect.objectContaining({
                    p_id: 7,
                    p_id_usuario: null,
                    p_nombre_completo: "María Del Carmen Rojas",
                    p_nombres: null,
                    p_apellido_paterno: null,
                    p_apellido_materno: null,
                    p_email: null,
                    p_celular: null,
                    p_codigo_huellero: "12345678",
                }),
            }),
        );
    });
    it("envía cuentas y asignación en una RPC conservando números enmascarados", async () => {
        resolve({ id: 7 });
        await colaboradoresService.update(7, {
            ...simpleForm,
            cuentas: [{ id: 8, idBanco: 1, tipoCuenta: "AHORROS", numeroCuenta: "******1234", esPrincipal: true }],
        });
        expect(rpcMock).toHaveBeenCalledExactlyOnceWith(
            "f_post_compensacion_colaborador_ficha",
            expect.objectContaining({
                p_id: 7,
                p_importes: null,
                p_datos: expect.objectContaining({
                    p_id_cargo: 1,
                    p_id_jornada: 1,
                    cuentas: [{ id: 8, idBanco: 1, tipoCuenta: "AHORROS", numeroCuenta: null, esPrincipal: true }],
                }),
            }),
        );
    });
    it("guarda ficha e importes mediante una sola RPC atómica", async () => {
        resolve({ id: 7 });
        await colaboradoresService.create({ ...simpleForm, importes: { sueldoMensual: "2000", penalidadMinuto: "0", bonoPuntualidad: "" } });
        expect(rpcMock).toHaveBeenCalledExactlyOnceWith(
            "f_post_compensacion_colaborador_ficha",
            expect.objectContaining({ p_id: null, p_importes: { sueldo_mensual: 2000, penalidad_minuto: 0, bono_puntualidad: null } }),
        );
    });
    it.each(["-1", "1.234", "NaN", "1e3"])("rechaza monto inválido %s antes de enviar", async (amount) => {
        await expect(
            colaboradoresService.update(7, { ...simpleForm, importes: { sueldoMensual: amount, penalidadMinuto: "1", bonoPuntualidad: "100" } }),
        ).rejects.toThrow("montos");
        expect(rpcMock).not.toHaveBeenCalled();
    });
});
