import { useEffect, useRef, useState } from "react";
import { CheckCircle, Edit03, RefreshCw01, XClose } from "@untitledui/icons";
import { AppLayout } from "@/components/application/app-layout";
import { MonthPicker } from "@/components/application/date-picker/month-picker";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionFiltros } from "@/features/compensaciones/shared/compensacion-filtros";
import { fechaLima } from "../evidencias/tarjeta-tercero-form";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { useCompensacionRequestScope } from "../shared/use-compensacion-request-scope";
import { PagosActividadSection } from "./pagos-actividad-section";
import { type PagosAccion as Action, PagosAccionDialog } from "./pagos-control-accion-dialog";
import { columnasIncidencias, columnasOperaciones } from "./pagos-control-columnas";
import { errorText } from "./pagos-control-formato";
import { PagosCuadrePanel, PagosResumenCards } from "./pagos-control-resumen";
import { type PagosControlResult, pagosControlService } from "./pagos-control.service";

export const PagosControlPage = withAlertProvider(() => {
    const profile = useCompensacionPerfil();
    if (profile.isResolving)
        return (
            <AppLayout>
                <p role="status">Verificando acceso…</p>
            </AppLayout>
        );
    if (!profile.isPagos && !profile.isAdministrator)
        return (
            <AppLayout>
                <AlertMessage tone="notice">403 · Control exclusivo de Pagos y Administración.</AlertMessage>
            </AppLayout>
        );
    return <PagosControlContent key={`${profile.userId}:${profile.isAdministrator}`} />;
});
const PagosControlContent = () => {
    const notify = useAlert();
    const beginRequest = useCompensacionRequestScope();
    const [month, setMonth] = useState(fechaLima().slice(0, 7)),
        [person, setPerson] = useState<number | null>(null);
    const [page, setPage] = useState(1),
        [size, setSize] = useState(20),
        [refresh, setRefresh] = useState(0);
    const [incidentPage, setIncidentPage] = useState(1);
    const [data, setData] = useState<PagosControlResult | null>(null),
        [error, setError] = useState(""),
        [loading, setLoading] = useState(true);
    const [action, setAction] = useState<(Action & { version: number }) | null>(null),
        [evidence, setEvidence] = useState(""),
        [reason, setReason] = useState("");

    const [decision, setDecision] = useState("VALIDADO"),
        [confirm, setConfirm] = useState(false),
        [saving, setSaving] = useState(false);
    const key = useRef(crypto.randomUUID()),
        lock = useRef(false),
        viewVersion = useRef(0),
        loadedVersion = useRef<number | null>(null),
        ownId = useRef<number | null>(null);
    const changeView = (update: () => void) => {
        ++viewVersion.current;
        loadedVersion.current = null;
        setData(null);
        setLoading(true);
        setError("");

        setAction(null);
        setConfirm(false);
        update();
        setRefresh((value) => value + 1);
    };
    useEffect(() => {
        let active = true;
        const version = viewVersion.current;
        const isCurrent = () => active && version === viewVersion.current;
        setData(null);
        setLoading(true);
        setError("");
        setAction(null);
        void pagosControlService
            .list(month, person, page, size, incidentPage)
            .then((result) => {
                if (!result?.resumen || !result.cuadre || !Array.isArray(result.items) || !Array.isArray(result.incidencias)) {
                    throw new Error("No se confirmó la carga del control de pagos. Actualiza para reintentar.");
                }
                if (isCurrent()) {
                    loadedVersion.current = version;
                    if (person == null) ownId.current = result.id_colaborador;
                    setData(result);
                }
            })
            .catch((cause) => {
                if (isCurrent()) setError(errorText(cause));
            })
            .finally(() => {
                if (isCurrent()) setLoading(false);
            });
        return () => {
            active = false;
        };
    }, [month, person, page, size, incidentPage, refresh]);
    const puedeElegir = Boolean(data?.es_admin || data?.es_jefe_superior);
    const soloLectura = Boolean(data?.es_jefe_superior && !data.es_admin && data.id_colaborador != null && data.id_colaborador !== ownId.current);
    const open = (value: Action) => {
        if (loading || error || !data || lock.current || loadedVersion.current !== viewVersion.current) return;
        key.current = crypto.randomUUID();

        setEvidence(value.evidence ?? "");
        setReason("");
        setConfirm(false);
        setDecision("VALIDADO");
        setAction({ ...value, version: viewVersion.current });
    };
    const invalidAction =
        !action ||
        (action.mode !== "descargo" && !/^https:\/\/\S+$/.test(evidence.trim())) ||
        (action.mode !== "voucher" && reason.trim().length < 10) ||
        (action.mode === "cuadre" && data?.es_admin && (data.cuadre.estado !== "PENDIENTE" || (decision !== "RECHAZADO" && !confirm)));
    const save = async () => {
        if (
            !action ||
            lock.current ||
            loading ||
            error ||
            invalidAction ||
            !data?.id_colaborador ||
            action.version !== viewVersion.current ||
            loadedVersion.current !== viewVersion.current
        )
            return;
        const isMounted = beginRequest();
        const version = viewVersion.current;
        const isCurrent = () => isMounted() && version === viewVersion.current;
        lock.current = true;
        setSaving(true);

        try {
            if (action.mode === "voucher") await pagosControlService.voucher(action.id, evidence.trim(), key.current);
            else if (action.mode === "revision") await pagosControlService.reviewVoucher(action.id, decision, reason.trim());
            else if (action.mode === "descargo") await pagosControlService.descargo(action.id, reason.trim(), evidence.trim());
            else
                await pagosControlService.cuadre(
                    month,
                    data.id_colaborador,
                    data.es_admin ? (decision === "RECHAZADO" ? "RECHAZAR" : "APROBAR") : "SOLICITAR",
                    evidence.trim(),
                    reason.trim(),
                );
            if (isCurrent()) {
                notify("success", action.mode === "cuadre" ? "Solicitud de cuadre actualizada" : "Sustento registrado");
                changeView(() => {});
            }
        } catch (cause) {
            if (isCurrent()) {
                notify("error", errorText(cause));
            }
        } finally {
            lock.current = false;
            if (isMounted()) setSaving(false);
        }
    };
    return (
        <AppLayout>
            <div className="min-w-0 space-y-4">
                <CompensacionHeading section="resumen" title="Control de Pagos" />
                {error && <AlertMessage tone="error">{error}</AlertMessage>}
                {soloLectura && (
                    <AlertMessage tone="notice">
                        Vista de lectura del equipo: no puedes entregar vouchers ni solicitar cuadre por otro colaborador.
                    </AlertMessage>
                )}
                <PagosResumenCards data={data} bloqueado={loading || Boolean(error)} />
                <PagosCuadrePanel
                    data={data}
                    loading={loading}
                    saving={saving}
                    error={error}
                    soloLectura={soloLectura}
                    onOpen={() => data?.id_colaborador && open({ mode: "cuadre", id: data.id_colaborador })}
                />
                <DataTable
                    density="compact"
                    columns={columnasOperaciones}
                    data={data?.items ?? []}
                    page={page}
                    totalPages={data?.total_paginas ?? 1}
                    pageSize={size}
                    isLoading={loading}
                    onPageChange={(value) => changeView(() => setPage(value))}
                    onPageSizeChange={(value) =>
                        changeView(() => {
                            setSize(value);
                            setPage(1);
                            setIncidentPage(1);
                        })
                    }
                    toolbar={
                        <CompensacionFiltros toolbar>
                            <div className="flex flex-wrap items-end gap-3">
                                <MonthPicker
                                    hideLabel
                                    allowAllMonths={false}
                                    label="Periodo"
                                    value={month}
                                    onChange={(value) =>
                                        changeView(() => {
                                            setMonth(value);
                                            setPage(1);
                                            setIncidentPage(1);
                                        })
                                    }
                                />
                                {puedeElegir && (
                                    <div className="w-72 max-w-full">
                                        <Select
                                            label={data?.es_admin ? "Usuario" : "Colaborador"}
                                            size="sm"
                                            placeholder="Seleccionar Pagos"
                                            selectedKey={person}
                                            items={(data?.colaboradores ?? []).map((c) => ({ id: c.id, label: c.nombre }))}
                                            onSelectionChange={(id) =>
                                                changeView(() => {
                                                    setPerson(id == null ? null : Number(id));
                                                    setPage(1);
                                                    setIncidentPage(1);
                                                })
                                            }
                                        >
                                            {(item) => <Select.Item {...item} />}
                                        </Select>
                                    </div>
                                )}
                                <Button
                                    color="primary"
                                    size="sm"
                                    iconLeading={XClose}
                                    onClick={() =>
                                        changeView(() => {
                                            setMonth(fechaLima().slice(0, 7));
                                            setPerson(null);
                                            setPage(1);
                                            setIncidentPage(1);
                                        })
                                    }
                                >
                                    Limpiar
                                </Button>
                                <Button color="primary" size="sm" iconLeading={RefreshCw01} onClick={() => changeView(() => {})}>
                                    Actualizar
                                </Button>
                            </div>
                        </CompensacionFiltros>
                    }
                    renderActions={(row) => (
                        <>
                            {!data?.es_admin && !soloLectura && row.pagada === true && (!row.entrega_id || row.voucher_estado === "OBSERVADO") && (
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={Edit03}
                                    tooltip={row.entrega_id ? "Corregir voucher observado" : "Entregar voucher"}
                                    isDisabled={saving || loading || Boolean(error)}
                                    className={compensationTableActionClass}
                                    onClick={() => open({ mode: "voucher", id: Number(row.id) })}
                                />
                            )}
                            {data?.es_admin && row.entrega_id != null && (
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={CheckCircle}
                                    tooltip="Revisar voucher"
                                    isDisabled={saving || loading || Boolean(error)}
                                    className={compensationTableActionClass}
                                    onClick={() => open({ mode: "revision", id: Number(row.entrega_id), evidence: String(row.voucher_evidencia ?? "") })}
                                />
                            )}
                        </>
                    )}
                />
                <PagosActividadSection month={month} refresh={refresh} />
                <CompensacionPanel title="Incidencias y Descargos">
                    <DataTable
                        density="compact"
                        columns={columnasIncidencias}
                        data={data?.incidencias ?? []}
                        isLoading={loading}
                        page={incidentPage}
                        totalPages={data?.incidencias_paginas ?? 1}
                        pageSize={size}
                        onPageChange={(value) => changeView(() => setIncidentPage(value))}
                        onPageSizeChange={(value) =>
                            changeView(() => {
                                setSize(value);
                                setPage(1);
                                setIncidentPage(1);
                            })
                        }
                        renderActions={(row) =>
                            row.puede_descargo === true && !soloLectura ? (
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={Edit03}
                                    tooltip="Presentar descargo"
                                    isDisabled={saving || loading || Boolean(error)}
                                    className={compensationTableActionClass}
                                    onClick={() => open({ mode: "descargo", id: Number(row.id) })}
                                />
                            ) : null
                        }
                    />
                </CompensacionPanel>
                {action && (
                    <PagosAccionDialog
                        action={action}
                        esAdmin={Boolean(data?.es_admin)}
                        saving={saving}
                        disabled={saving || loading || Boolean(error)}
                        invalid={Boolean(invalidAction)}
                        evidence={evidence}
                        reason={reason}
                        decision={decision}
                        confirm={confirm}
                        onEvidence={setEvidence}
                        onReason={setReason}
                        onDecision={setDecision}
                        onConfirm={setConfirm}
                        onClose={() => setAction(null)}
                        onSave={save}
                    />
                )}
            </div>
        </AppLayout>
    );
};
