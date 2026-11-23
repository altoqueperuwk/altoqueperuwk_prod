import { beforeEach, describe, expect, it, vi } from "vitest";
import { asistenciaService } from "./asistencia.service";

const { rpcMock } = vi.hoisted(() => ({ rpcMock: vi.fn() }));
vi.mock("@/lib/supabase", () => ({ supabase: { rpc: rpcMock } }));

const params = { from: "2026-09-01", to: "2026-09-30", search: "  prueba  ", idSucursal: 2, estado: "COMPLETO", page: 1, pageSize: 20 };
const horario = {
    id: 1,
    nombre: "General",
    hora_entrada: "09:00:00",
    hora_salida: "18:00:00",
    minutos_tolerancia: 5,
    minutos_descanso: 60,
    dias_semana: [1, 2, 3, 4, 5, 6],
};
const response = (cabecera: Record<string, unknown> = {}, items: Record<string, unknown>[] = []) => ({
    version_contrato: "B2_02",
    cabecera: { archivo: null, horarios: [], horario_unico: null, ...cabecera },
    items,
    resumen: { integrantes: "2", jornadas: "3", tardanzas: 1 },
    total: "3",
    pagina: 1,
    tamano_pagina: 20,
    total_paginas: 1,
});
const resolve = (data: unknown) => rpcMock.mockResolvedValue({ data, error: null });

describe("asistencia: contrato del panel B2_02", () => {
    beforeEach(() => rpcMock.mockReset());

    it("conserva mensaje real al fallar aprobación", async () => {
        rpcMock.mockResolvedValue({ data: null, error: { message: "El solicitante no puede resolver su propia correccion", code: "P0001" } });
        await expect(asistenciaService.resolveSolicitud(1, "APROBADA", "QA")).rejects.toThrow("El solicitante no puede resolver su propia correccion");
    });

    it("lee justificaciones por jornada", async () => {
        resolve(response({}, [{ id: 1, ingreso_justificado: true, salida_justificada: false, dia_justificado: true }]));
        expect((await asistenciaService.getJornadas(params)).items[0]).toMatchObject({
            ingresoJustificado: true,
            salidaJustificada: false,
            diaJustificado: true,
        });
    });

    it("consulta restricción de revisión sin inferir permisos por el nombre", async () => {
        resolve({ items: [{ id: 1, es_solicitud_propia: true, puede_resolver: false }] });
        expect((await asistenciaService.getSolicitudes(params)).items[0]).toMatchObject({ esSolicitudPropia: true, puedeResolver: false });
    });

    it("consume el panel filtrado en una sola RPC", async () => {
        resolve(response());
        const result = await asistenciaService.getJornadas(params);
        expect(rpcMock).toHaveBeenCalledExactlyOnceWith("f_get_tb_asistencia_panel", {
            p_busqueda: "prueba",
            p_estado_dia: "COMPLETO",
            p_fecha_desde: params.from,
            p_fecha_hasta: params.to,
            p_id_colaborador: null,
            p_id_sucursal: 2,
            p_pagina: 1,
            p_tamano_pagina: 20,
        });
        expect(result).toMatchObject({ versionContrato: "B2_02", page: 1, pageSize: 20, total: 3, summary: { integrantes: 2, jornadas: 3, tardanzas: 1 } });
    });

    it("respeta el archivo contextual y no inventa estadísticas globales de importación", async () => {
        resolve(
            response({
                multiples_archivos: true,
                archivo: {
                    id: 8,
                    nombre_archivo: "huellero.xlsx",
                    estado_carga: "CONFIRMADA",
                    fecha_confirmacion: "2026-09-30T18:00:00-05:00",
                    jornadas_visibles_vinculadas: 3,
                },
            }),
        );
        const header = (await asistenciaService.getJornadas(params)).cabecera;
        expect(header).toMatchObject({
            multiplesArchivos: true,
            archivo: { nombreArchivo: "huellero.xlsx", jornadasVisiblesVinculadas: 3, fechaConfirmacion: "2026-09-30T18:00:00-05:00" },
        });
        expect(header.archivo).not.toHaveProperty("totalValidas");
    });

    it("mantiene restricción PROPIO y ausencia de información de múltiples archivos", async () => {
        resolve(response({ alcance: "PROPIO", estado_archivo: "RESTRINGIDO_POR_ALCANCE", multiples_archivos: null }));
        expect((await asistenciaService.getJornadas(params)).cabecera).toMatchObject({
            alcance: "PROPIO",
            archivo: null,
            multiplesArchivos: null,
            estadoArchivo: "RESTRINGIDO_POR_ALCANCE",
        });
        expect(rpcMock).toHaveBeenCalledTimes(1);
    });

    it("conserva horarios actuales, mixtos y actualización independiente del archivo", async () => {
        resolve(
            response({
                horarios: [horario, { ...horario, id: 2, nombre: "Part time" }],
                horarios_mixtos: true,
                origen_parametros_horario: "CONFIGURACION_JORNADA_ACTUAL",
                ultima_actualizacion_jornadas: "2026-10-01T10:00:00-05:00",
            }),
        );
        const header = (await asistenciaService.getJornadas(params)).cabecera;
        expect(header.horarios).toHaveLength(2);
        expect(header.horarios[0]).toMatchObject({ minutosTolerancia: 5, minutosDescanso: 60, diasSemana: [1, 2, 3, 4, 5, 6] });
        expect(header.horarioUnico).toBeNull();
        expect(header.horariosMixtos).toBe(true);
        expect(header.origenParametrosHorario).toBe("CONFIGURACION_JORNADA_ACTUAL");
    });

    it.each(["TARDE", "NO_APLICA", "SIN_MARCACION", "DATOS_INCONSISTENTES", "JUSTIFICADO"])(
        "conserva %s sin recalcular marcaciones o importes",
        async (estado) => {
            resolve(
                response({}, [
                    {
                        id: 1,
                        entrada_real: null,
                        minutos_tardanza: "22",
                        estado_dia: "COMPLETO",
                        estado_entrada: estado,
                        estado_salida: "ANTICIPADA",
                        horario: { requiere_marcacion: false },
                    },
                ]),
            );
            expect((await asistenciaService.getJornadas(params)).items[0]).toMatchObject({
                estadoEntrada: estado,
                estadoSalida: "ANTICIPADA",
                estadoDia: "COMPLETO",
                minutosTardanza: 22,
                entradaReal: null,
                horario: { requiere_marcacion: false },
            });
        },
    );

    it("conserva la cabecera aunque la página actual esté vacía", async () => {
        resolve(response({ horarios: [horario], sin_jornadas_visibles: false }));
        const result = await asistenciaService.getJornadas(params);
        expect(result.items).toEqual([]);
        expect(result.cabecera.sinJornadasVisibles).toBe(false);
        expect(result.cabecera.horarios).toHaveLength(1);
    });

    it("rechaza versiones incompatibles sin volver a cargas globales", async () => {
        resolve({ ...response(), version_contrato: "ANTERIOR" });
        await expect(asistenciaService.getJornadas(params)).rejects.toThrow("B2_02");
        expect(rpcMock).toHaveBeenCalledTimes(1);
    });

    it("propaga errores de autorización", async () => {
        const error = { code: "P0001", message: "Sin acceso a ASISTENCIA" };
        rpcMock.mockResolvedValue({ data: null, error });
        await expect(asistenciaService.getJornadas(params)).rejects.toThrow(error.message);
    });
});
