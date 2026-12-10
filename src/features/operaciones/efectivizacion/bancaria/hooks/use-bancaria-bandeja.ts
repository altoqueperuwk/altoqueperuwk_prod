import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { matchesBancariaEstadoFilter } from "@/features/operaciones/efectivizacion/bancaria/utils/bancaria-estado-label";
import { operacionesRpcService } from "@/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service";
import type {
    OperacionCajaMovimiento,
    OperacionProceso,
    OperacionRutaBancaria,
} from "@/features/operaciones/efectivizacion/shared/types/operaciones.types";
import { reconcileRows } from "@/features/operaciones/efectivizacion/shared/utils/reconcile-rows";
import { getPagoDeudaEstadoVisual } from "@/features/operaciones/pago-deuda/components/pago-deuda-board";
import {
    getUnifiedFlowLabel,
    mergeMovimientos,
    sortMovimientosChronologically,
    sortPagoDeudaChronologically,
    sortOperacionesChronologically,
    type MovimientoMerged,
    type UnifiedFlowFilter,
} from "@/features/operaciones/efectivizacion/bancaria/utils/bancaria-bandeja-data";

export {
    getUnifiedFlowLabel,
    sortMovimientosChronologically,
    sortPagoDeudaChronologically,
    sortOperacionesChronologically,
};
export type { MovimientoMerged, UnifiedFlowFilter };

export type BancariaTab = "Efectivizacion" | "Unificado" | "Pago Deuda" | "Derivados" | "POS" | "Movimientos" | "Retenidos" | "Eliminados";
const retentionRoutes = new Set<OperacionRutaBancaria>(["bcp", "scotiabank", "banbif", "safetypay"]);

const toLimaDayStart = (date: string) => `${date}T00:00:00-05:00`;
const toLimaDayEnd = (date: string) => `${date}T23:59:59-05:00`;

const matchesOptionalId = (value: unknown, filter: number | null | undefined) =>
    filter == null || (value != null && Number(value) === Number(filter));

export const tabContracts: Record<BancariaTab, { filters: string[]; actions: string[] }> = {
    Efectivizacion: {
        filters: ["Todos", "Pendientes", "Pagados"],
        actions: ["Pagar", "Derivar", "Reiniciar", "Eliminar Operacion", "Eliminar Excel"],
    },
    Unificado: {
        filters: ["Todos", "Pendientes", "Pagados"],
        actions: ["Pagar", "Derivar", "Reiniciar", "Eliminar Operacion"],
    },
    "Pago Deuda": {
        filters: ["Todos", "Solicitado", "Transferido", "Devuelto", "Pagado"],
        actions: ["Transferencia", "Derivar", "Reiniciar"],
    },
    Derivados: {
        filters: ["Todos", "Pendientes", "Pagados"],
        actions: ["Pagar", "Derivar", "Reiniciar"],
    },
    POS: {
        filters: ["Todos", "Solicitado", "Pagados"],
        actions: ["Pagar", "Derivar", "Reiniciar"],
    },
    Movimientos: {
        filters: ["Todos", "Efectivizacion", "Pago Deuda", "Otros"],
        actions: [],
    },
    Retenidos: {
        filters: [],
        actions: [],
    },
    Eliminados: {
        filters: [],
        actions: [],
    },
};

const estadoByFilter: Record<string, string> = {
    Pendientes: "Pendiente",
    Rechazados: "Rechazado",
    Pagados: "Pagado",
    Solicitado: "Solicitado",
    Procesados: "Procesado",
};

const filterPagoDeudaByVisualState = (rows: OperacionProceso[], activeFilter: string) => {
    if (activeFilter === "Todos") return rows;
    return rows.filter((row) => getPagoDeudaEstadoVisual(row).label === activeFilter);
};

export const filterBandejaByEstado = (rows: OperacionProceso[], tab: BancariaTab, filter: string) => {
    if (tab === "Pago Deuda") return filterPagoDeudaByVisualState(rows, filter);
    const estado = estadoByFilter[filter];
    return filter === "Todos" || !estado ? rows : rows.filter((row) => matchesBancariaEstadoFilter(row, estado));
};

const uniqueById = <T extends { id: number }>(rows: T[]) => {
    const seen = new Set<number>();
    return rows.filter((row) => {
        if (seen.has(row.id)) return false;
        seen.add(row.id);
        return true;
    });
};

const filterMovimientos = (rows: MovimientoMerged[], activeFilter: string) => {
    if (activeFilter === "Todos") return rows;

    return rows.filter((row) => {
        const service = row.tipo_servicio.toUpperCase();
        const serviceFallback = row.nombre_codigo_servicio.toUpperCase();

        if (activeFilter === "Efectivizacion") {
            return service.includes("EFECTIVIZACION") || serviceFallback.includes("EFECTIVIZACION");
        }

        if (activeFilter === "Pago Deuda") {
            return (service.includes("PAGO") && service.includes("DEUDA")) || (serviceFallback.includes("PAGO") && serviceFallback.includes("DEUDA"));
        }

        if (activeFilter === "Otros") {
            const isEfectivizacion = service.includes("EFECTIVIZACION") || serviceFallback.includes("EFECTIVIZACION");
            const isPagoDeuda = (service.includes("PAGO") && service.includes("DEUDA")) || (serviceFallback.includes("PAGO") && serviceFallback.includes("DEUDA"));
            return !isEfectivizacion && !isPagoDeuda;
        }

        return true;
    });
};

interface UseBancariaBandejaArgs {
    activeAccountId?: number | null;
    activeCajaId?: number | null;
    activeCompanyId: number | null;
    code?: string;
    activeFilter: string;
    dateFrom?: string;
    dateTo?: string;
    dni: string;
    enabled?: boolean;
    unifiedFlowFilter?: boolean;
    historyDate?: string | null;
    refreshKey?: number;
    ruta: OperacionRutaBancaria;
    tab: BancariaTab;
}

export const useBancariaBandeja = ({
    activeAccountId = null,
    activeCajaId = null,
    activeCompanyId,
    activeFilter,
    code = "",
    dateFrom = "",
    dateTo = "",
    dni,
    enabled = true,
    unifiedFlowFilter = false,
    historyDate = null,
    refreshKey = 0,
    ruta,
    tab,
}: UseBancariaBandejaArgs) => {
    const [operaciones, setOperaciones] = useState<OperacionProceso[]>([]);
    const [movimientos, setMovimientos] = useState<MovimientoMerged[]>([]);
    const [error, setError] = useState<string | null>(null);
    const [isInitialLoading, setIsInitialLoading] = useState(false);
    const [isRefreshing, setIsRefreshing] = useState(false);
    const [localRefreshKey, setLocalRefreshKey] = useState(0);
    const hasLoadedRows = useRef(false);
    const lastQuerySignature = useRef<string | null>(null);
    // Efectivización TC y Pago Deuda TC cargan todos los estados y filtran en pantalla para
    // poder mostrar la cantidad de cada filtro. El reporte (unifiedFlowFilter) no cambia.
    const filtraEnPantalla = !unifiedFlowFilter && (tab === "Unificado" || tab === "Pago Deuda");
    const queryFilter = filtraEnPantalla ? "Todos" : activeFilter;

    const params = useMemo(() => {
        const base: Record<string, unknown> = {};

        if (dni.trim()) base.p_dni_cliente = dni.trim();
        if (code.trim()) base.p_codigo_operacion_deposito_cliente = code.trim();
        if (queryFilter !== "Todos" && estadoByFilter[queryFilter]) base.p_nombre_estado = estadoByFilter[queryFilter];
        if (historyDate) {
            base.p_fecha_caja_cierre_desde = toLimaDayStart(historyDate);
            base.p_fecha_caja_cierre_hasta = toLimaDayEnd(historyDate);
        }

        const queryTab = tab === "Unificado" ? "Efectivizacion" : tab;

        if (queryTab === "Efectivizacion") {
            base.p_tipo_servicio = "EFECTIVIZACION";
            base.p_ruta_destino = ruta;
            base.p_flag_derivado = false;
            if (dateFrom) base.p_fecha_deposito_desde = toLimaDayStart(dateFrom);
            if (dateTo) base.p_fecha_deposito_hasta = toLimaDayEnd(dateTo);
            if (activeCompanyId) base.p_id_empresa_salida = activeCompanyId;
            if (activeAccountId) {
                base.p_id_empresa_cuenta_salida = activeAccountId;
            }
        }

        if (queryTab === "Derivados") {
            base.p_ruta_destino = ruta;
            base.p_flag_derivado = true;
            if (activeCompanyId) base.p_id_empresa_salida = activeCompanyId;
            if (activeAccountId) base.p_id_empresa_cuenta_salida = activeAccountId;
        }

        if (queryTab === "POS") {
            base.p_ruta_origen = "pos";
            base.p_ruta_destino = ruta;
            base.p_flag_retenido = false;
            if (activeCompanyId) base.p_id_empresa_salida = activeCompanyId;
            if (activeAccountId) base.p_id_empresa_cuenta_salida = activeAccountId;
        }

        if (queryTab === "Retenidos") {
            base.p_ruta_destino = ruta;
            base.p_flag_retenido = true;
            if (dateFrom) base.p_fecha_deposito_desde = toLimaDayStart(dateFrom);
            if (dateTo) base.p_fecha_deposito_hasta = toLimaDayEnd(dateTo);
            if (activeAccountId) base.p_id_empresa_cuenta_ingreso = activeAccountId;
        }

        if (queryTab === "Eliminados") {
            base.p_tipo_servicio = "EFECTIVIZACION";
            base.p_ruta_destino = ruta;
            base.p_flag_derivado = false;
            base.p_id_estado = 10;
            if (activeCompanyId) base.p_id_empresa_salida = activeCompanyId;
            if (activeAccountId) base.p_id_empresa_cuenta_salida = activeAccountId;
        }

        return base;
    }, [activeAccountId, activeCompanyId, code, dateFrom, dateTo, dni, historyDate, queryFilter, ruta, tab]);

    const retentionParams = useMemo(() => {
        const useUnifiedFlowFilter = unifiedFlowFilter && tab === "Unificado";
        const payload: Record<string, unknown> = {
            p_tab: tab === "Unificado" ? "Efectivizacion" : tab,
            p_ruta: ruta,
            p_id_empresa_cuenta_bancaria: activeAccountId,
            p_id_empresa: activeCompanyId,
            p_filtro_estado: useUnifiedFlowFilter || queryFilter === "Todos" ? "Todos" : estadoByFilter[queryFilter] ?? queryFilter,
        };

        if (dni.trim()) payload.p_dni_cliente = dni.trim();
        if (code.trim()) payload.p_codigo_operacion = code.trim();
        if (dateFrom) payload.p_fecha_deposito_desde = toLimaDayStart(dateFrom);
        if (dateTo) payload.p_fecha_deposito_hasta = toLimaDayEnd(dateTo);
        if (historyDate) {
            payload.p_fecha_caja_cierre_desde = toLimaDayStart(historyDate);
            payload.p_fecha_caja_cierre_hasta = toLimaDayEnd(historyDate);
        }

        return payload;
    }, [activeAccountId, activeCompanyId, code, dateFrom, dateTo, dni, historyDate, queryFilter, ruta, tab, unifiedFlowFilter]);

    const matchesCurrentOperacionView = useCallback(
        (row: OperacionProceso) => {
            if (tab !== "Pago Deuda" && queryFilter !== "Todos" && estadoByFilter[queryFilter]) {
                if (!matchesBancariaEstadoFilter(row, estadoByFilter[queryFilter])) return false;
            }

            if (tab === "Unificado") {
                const currentRoute = String(ruta ?? "").toLowerCase();
                const isEffect = (row.tipo_servicio ?? "").toUpperCase() === "EFECTIVIZACION" && row.flag_derivado === false && String(row.ruta_destino ?? "").toLowerCase() === currentRoute;
                const isDerived = row.flag_derivado === true && String(row.ruta_destino ?? "").toLowerCase() === currentRoute;
                const isPos = row.ruta_origen === "pos" && String(row.ruta_destino ?? "").toLowerCase() === currentRoute;
                const isFrozenOrigin = row.flag_derivado === true && String(row.ruta_origen ?? "").toLowerCase() === currentRoute;
                const matchesDestination =
                    matchesOptionalId(row.id_empresa_salida, activeCompanyId) &&
                    matchesOptionalId(row.id_empresa_cuenta_salida, activeAccountId);
                const matchesFrozenOrigin =
                    matchesOptionalId(row.id_empresa_salida_origen ?? row.id_empresa_salida, activeCompanyId) &&
                    matchesOptionalId(row.id_empresa_cuenta_salida_origen ?? row.id_empresa_cuenta_salida, activeAccountId);

                return (
                    row.id_estado !== 10 &&
                    ((isEffect && matchesDestination) ||
                        (isDerived && (matchesDestination || (isFrozenOrigin && matchesFrozenOrigin))) ||
                        (isPos && matchesDestination) ||
                        (isFrozenOrigin && matchesFrozenOrigin))
                );
            }

            if (tab === "Efectivizacion") {
                const currentRoute = String(ruta ?? "").toLowerCase();
                const isFrozenOrigin =
                    row.flag_derivado === true &&
                    String(row.ruta_origen ?? "").toLowerCase() === currentRoute;

                return (
                    row.id_estado !== 10 &&
                    (row.tipo_servicio ?? "").toUpperCase() === "EFECTIVIZACION" &&
                    ((!isFrozenOrigin &&
                        String(row.ruta_destino ?? "").toLowerCase() === currentRoute &&
                        row.flag_derivado === false &&
                        matchesOptionalId(row.id_empresa_salida, activeCompanyId) &&
                        matchesOptionalId(row.id_empresa_cuenta_salida, activeAccountId)) ||
                        (isFrozenOrigin &&
                            matchesOptionalId(row.id_empresa_salida_origen ?? row.id_empresa_salida, activeCompanyId) &&
                            matchesOptionalId(row.id_empresa_cuenta_salida_origen ?? row.id_empresa_cuenta_salida, activeAccountId)))
                );
            }

            if (tab === "Pago Deuda") {
                const currentRoute = String(ruta ?? "").trim().toLowerCase();
                const rowRoute = String(row.ruta_destino ?? "").trim().toLowerCase();

                return (
                    (row.tipo_servicio ?? "").trim().toUpperCase() === "PAGO DEUDA" &&
                    rowRoute === currentRoute &&
                    row.flag_retenido !== true &&
                    (row.tipo_flujo_pago_deuda ?? "").toUpperCase() !== "RETORNO" &&
                    (queryFilter === "Todos" || getPagoDeudaEstadoVisual(row).label === queryFilter)
                );
            }

            if (tab === "Derivados") {
                return (
                    row.ruta_destino === ruta &&
                    row.flag_derivado === true &&
                    matchesOptionalId(row.id_empresa_salida, activeCompanyId) &&
                    matchesOptionalId(row.id_empresa_cuenta_salida, activeAccountId)
                );
            }

            if (tab === "POS") {
                return (
                    row.ruta_origen === "pos" &&
                    row.ruta_destino === ruta &&
                    row.flag_retenido === false &&
                    matchesOptionalId(row.id_empresa_salida, activeCompanyId) &&
                    matchesOptionalId(row.id_empresa_cuenta_salida, activeAccountId)
                );
            }

            if (tab === "Retenidos") {
                return row.ruta_destino === ruta && row.flag_retenido === true && row.flag_fuera_horario !== true && matchesOptionalId(row.id_empresa_cuenta_ingreso, activeAccountId);
            }

            if (tab === "Eliminados") {
                return (
                    row.id_estado === 10 &&
                    row.ruta_destino === ruta &&
                    (row.tipo_servicio ?? "").toUpperCase() === "EFECTIVIZACION" &&
                    matchesOptionalId(row.id_empresa_salida, activeCompanyId) &&
                    matchesOptionalId(row.id_empresa_cuenta_salida, activeAccountId)
                );
            }

            return true;
        },
        [activeAccountId, activeCompanyId, queryFilter, ruta, tab],
    );

    const replaceOperaciones = useCallback(
        (updatedRows: OperacionProceso[]) => {
            if (!updatedRows.length) return;

            const byId = new Map(updatedRows.map((row) => [row.id, row]));

            setOperaciones((current) =>
                current.flatMap((row) => {
                    const updated = byId.get(row.id);
                    if (!updated) return [row];
                    return matchesCurrentOperacionView(updated) ? [updated] : [];
                }),
            );
        },
        [matchesCurrentOperacionView],
    );

    const replaceOperacion = useCallback((updated: OperacionProceso) => replaceOperaciones([updated]), [replaceOperaciones]);

    const removeOperaciones = useCallback((ids: number[]) => {
        if (!ids.length) return;
        const idSet = new Set(ids);
        setOperaciones((current) => current.filter((row) => !idSet.has(row.id)));
    }, []);

    const refreshBandeja = useCallback(() => {
        setLocalRefreshKey((value) => value + 1);
    }, []);

    useEffect(() => {
        let ignore = false;

        if (!enabled) {
            setOperaciones([]);
            setMovimientos([]);
            setError(null);
            setIsInitialLoading(false);
            setIsRefreshing(false);
            hasLoadedRows.current = false;
            lastQuerySignature.current = null;
            return () => {
                ignore = true;
            };
        }

        const querySignature = JSON.stringify({ params, retentionParams, ruta, tab });
        const isBackgroundRefresh = hasLoadedRows.current && lastQuerySignature.current === querySignature;
        lastQuerySignature.current = querySignature;

        setIsInitialLoading(!isBackgroundRefresh);
        setIsRefreshing(isBackgroundRefresh);
        setError(null);

        const request = tab === "Unificado"
            ? operacionesRpcService.getOperacionesBandejaUnificada({ ...retentionParams, p_tab: "UNIFICADO" })
            : tab === "Movimientos"
            ? operacionesRpcService.getMovimientos({
                  p_id_caja: activeCajaId || undefined,
                  p_id_empresa: activeCajaId ? undefined : activeCompanyId,
                  p_dni_cliente: dni.trim() || undefined,
                  p_fecha_caja_cierre_desde: historyDate ? toLimaDayStart(historyDate) : undefined,
                  p_fecha_caja_cierre_hasta: historyDate ? toLimaDayEnd(historyDate) : undefined,
              })
            : tab === "Pago Deuda"
              ? operacionesRpcService.getPagoDeudaBandeja({
                    p_ruta: ruta,
                    p_id_empresa_salida: activeCompanyId || undefined,
                    p_id_empresa_cuenta_salida: activeAccountId || undefined,
                    p_dni_cliente: dni.trim() || undefined,
                    p_codigo_operacion: code.trim() || undefined,
                    p_fecha_caja_cierre_desde: historyDate ? toLimaDayStart(historyDate) : null,
                    p_fecha_caja_cierre_hasta: historyDate ? toLimaDayEnd(historyDate) : null,
                })
              : retentionRoutes.has(ruta)
                ? operacionesRpcService.getOperacionesRetencionBandeja(retentionParams)
                : operacionesRpcService.getOperaciones(params);

        const originRequest = tab === "Efectivizacion" && !retentionRoutes.has(ruta)
            ? operacionesRpcService.getOperaciones({
                  ...params,
                  p_ruta_destino: undefined,
                  p_ruta_origen: ruta,
                  p_flag_derivado: true,
                  p_id_empresa_salida: undefined,
                  p_id_empresa_cuenta_salida: undefined,
              })
            : null;

        (originRequest ? Promise.all([request, originRequest]) : request)
            .then(async (result) => {
                if (ignore) return;
                if (tab === "Unificado") {
                    const rows = sortOperacionesChronologically(uniqueById((result ?? []) as OperacionProceso[])
                        .filter((row) => matchesCurrentOperacionView(row)));
                    const flowRows = unifiedFlowFilter
                        ? rows.filter((row) => activeFilter === "Todos" || getUnifiedFlowLabel(row, ruta, {
                            idEmpresa: activeCompanyId,
                            idEmpresaCuentaBancaria: activeAccountId,
                        }) === activeFilter)
                        : rows;
                    setOperaciones((current) => reconcileRows(current, flowRows));
                    setMovimientos([]);
                } else if (tab === "Movimientos") {
                    const raw = (result ?? []) as OperacionCajaMovimiento[];
                    const visible = raw.filter((row) => (row.nombre_estado ?? "").trim().toUpperCase() !== "RETENIDO");
                    const merged = mergeMovimientos(visible);
                    setMovimientos((current) => reconcileRows(current, filterMovimientos(merged, activeFilter)));
                    setOperaciones([]);
                } else {
                    const sortRows = tab === "Pago Deuda" ? sortPagoDeudaChronologically : sortOperacionesChronologically;
                    const rows = sortRows(uniqueById(originRequest ? (result as [unknown, unknown]).flatMap((part) => (part ?? []) as OperacionProceso[]) : (result ?? []) as OperacionProceso[])
                        .filter((row) => {
                            if (!originRequest || row.flag_derivado !== true) return true;
                            return (
                                matchesOptionalId(row.id_empresa_salida_origen ?? row.id_empresa_salida, activeCompanyId) &&
                                matchesOptionalId(row.id_empresa_cuenta_salida_origen ?? row.id_empresa_cuenta_salida, activeAccountId)
                            );
                        }));
                    if (tab === "Retenidos" && activeAccountId && rows.length) {
                        const infoRows = await operacionesRpcService.getRecaudacionOperacionInfo({
                            p_ids_operacion: rows.map((row) => row.id),
                            p_ruta: ruta,
                            p_id_empresa_cuenta_bancaria: activeAccountId,
                        });
                        if (ignore) return;
                        const infoById = new Map(infoRows.map((item) => [Number(item.id_operacion), item]));
                        setOperaciones((current) => reconcileRows(current, rows.map((row) => ({ ...row, ...(infoById.get(row.id) ?? {}) }))));
                    } else {
                        const nextRows = tab === "Pago Deuda" ? filterPagoDeudaByVisualState(rows, queryFilter) : rows;
                        setOperaciones((current) => reconcileRows(current, nextRows));
                    }
                    setMovimientos([]);
                }
                hasLoadedRows.current = true;
            })
            .catch((err) => {
                if (!ignore) setError(err instanceof Error ? err.message : "No se pudo cargar la bandeja.");
            })
            .finally(() => {
                if (!ignore) {
                    setIsInitialLoading(false);
                    setIsRefreshing(false);
                }
            });

        return () => {
            ignore = true;
        };
    }, [activeAccountId, activeCajaId, activeCompanyId, activeFilter, code, dateFrom, dateTo, dni, enabled, historyDate, localRefreshKey, params, refreshKey, retentionParams, ruta, tab]);

    const operacionesVisibles = useMemo(
        () => (filtraEnPantalla ? filterBandejaByEstado(operaciones, tab, activeFilter) : operaciones),
        [activeFilter, filtraEnPantalla, operaciones, tab],
    );

    return {
        error,
        filtraEnPantalla,
        isInitialLoading,
        isLoading: isInitialLoading,
        isRefreshing,
        movimientos,
        operaciones: operacionesVisibles,
        operacionesTodas: operaciones,
        refreshBandeja,
        removeOperaciones,
        replaceOperacion,
        replaceOperaciones,
    };
};
