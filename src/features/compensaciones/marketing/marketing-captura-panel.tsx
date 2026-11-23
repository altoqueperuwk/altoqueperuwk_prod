import { useEffect, useRef, useState } from "react";
import { CheckCircle, Clock, Edit03, XClose } from "@untitledui/icons";
import { AppLayout } from "@/components/application/app-layout";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { AlertMessage, useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { opcionesEstado } from "@/features/compensaciones/shared/compensacion-estados";
import { fechaLima } from "../evidencias/tarjeta-tercero-form";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { useCompensacionRequestScope } from "../shared/use-compensacion-request-scope";
import { MarketingCampaignForm } from "./marketing-campaign-form";
import { MarketingCaptureForm } from "./marketing-capture-form";
import { marketingColumns } from "./marketing-columns";
import { MarketingFilters } from "./marketing-filters";
import { emptyCampaign, emptyCapture, limaInput, marketingMessage as message } from "./marketing-form-state";
import { MarketingReviewDialog } from "./marketing-review-dialog";
import { type MarketingCaso, type MarketingOperacion, type MarketingPanel, type MarketingTipo, marketingService } from "./marketing.service";

const stateOptions = opcionesEstado("registro", ["PENDIENTE", "APROBADO", "RECHAZADO"]);
const headings: Record<MarketingTipo, { title: string; description: string }> = {
    VIDEO_VIRAL: {
        title: "Video Viral",
        description: "Registra el video con sus métricas cargadas a mano y la evidencia. La tarifa la define la configuración.",
    },
    RECUPERACION_CLIENTE: {
        title: "Recuperación",
        description: "Registra al cliente con la evidencia de la campaña; el sistema verifica su inactividad con las operaciones. Valida: Jefe de Tienda.",
    },
    ALERTA_TEMPRANA: { title: "Alerta Temprana", description: "" },
};
/** Panel común de capturas de Marketing; cada ruta fija su tipo y no se mezclan en una pantalla. */
export const MarketingCapturaPanel = withAlertProvider(({ tipo: type }: { tipo: MarketingTipo }) => {
    const alert = type === "ALERTA_TEMPRANA";
    const notify = useAlert();
    const beginRequest = useCompensacionRequestScope();
    const { isStoreManager } = useCompensacionPerfil();
    const [month, setMonth] = useState(fechaLima().slice(0, 7)),
        [search, setSearch] = useState(""),
        [state, setState] = useState("");
    const [query, setQuery] = useState({ month, search: "", state: "" }),
        [page, setPage] = useState(1),
        [size, setSize] = useState(20),
        [refresh, setRefresh] = useState(0);
    const [data, setData] = useState<MarketingPanel | null>(null),
        [error, setError] = useState(""),
        [loading, setLoading] = useState(true);
    const canRegister = Boolean(data && !isStoreManager && (data.puede_registrar ?? !data.es_admin));
    const canReview = Boolean(data && (data.es_revisor ?? data.es_admin));
    const [form, setForm] = useState(emptyCapture),
        [campaign, setCampaign] = useState(emptyCampaign),
        [editId, setEditId] = useState<number | null>(null);
    const [operations, setOperations] = useState<MarketingOperacion[]>([]),
        [lookupBusy, setLookupBusy] = useState(false);
    const [saving, setSaving] = useState(false),
        [review, setReview] = useState<MarketingCaso | null>(null),
        [reviewMode, setReviewMode] = useState<"revision" | "anulacion">("revision"),
        [reason, setReason] = useState(""),
        [decision, setDecision] = useState("APROBADO");
    const [attempted, setAttempted] = useState(false);
    const canCancel = (row: Record<string, unknown>) => data?.es_admin === true && row.estado === "APROBADO" && row.puede_anular === true;
    const reviewAllowed = review && (reviewMode === "anulacion" ? canCancel(review) : canReview && review.estado === "PENDIENTE" && review.puede_revisar);
    const captureKey = useRef(crypto.randomUUID()),
        campaignKey = useRef(crypto.randomUUID()),
        lock = useRef(false),
        lookupVersion = useRef(0);
    useEffect(() => {
        if (month === query.month && search === query.search && state === query.state) return;
        const timer = setTimeout(() => {
            setPage(1);
            setQuery({ month, search, state });
        }, 350);
        return () => clearTimeout(timer);
    }, [month, search, state, query]);

    useEffect(() => {
        let active = true;
        setLoading(true);
        setError("");
        setData(null);
        void marketingService
            .list(type, query.month, query.search, query.state, page, size)
            .then((result) => {
                if (active) setData(result);
            })
            .catch((e) => {
                if (active) setError(message(e));
            })
            .finally(() => {
                if (active) setLoading(false);
            });
        return () => {
            active = false;
        };
    }, [type, query, page, size, refresh]);
    useEffect(
        () => () => {
            ++lookupVersion.current;
        },
        [],
    );
    const reset = () => {
        setAttempted(false);
        setForm(emptyCapture());
        setEditId(null);
        setOperations([]);
        ++lookupVersion.current;
        captureKey.current = crypto.randomUUID();
    };
    const set = (key: string, value: string) => {
        if (key === "dni") {
            ++lookupVersion.current;
            setOperations([]);
        }
        setForm((old) => ({ ...old, [key]: value, ...(key === "dni" ? { operacion_id: "" } : {}) }));
    };
    const mutate = async (fn: () => Promise<unknown>, done: () => void, text: string) => {
        if (lock.current) return;
        const current = beginRequest();
        lock.current = true;
        setSaving(true);
        try {
            await fn();
            if (current()) {
                done();
                notify("success", text);
                setRefresh((v) => v + 1);
            }
        } catch (e) {
            if (current()) notify("error", message(e));
        } finally {
            lock.current = false;
            if (current()) setSaving(false);
        }
    };
    const lookup = async () => {
        if (!canRegister) return;
        const version = ++lookupVersion.current;
        setLookupBusy(true);
        const current = beginRequest();
        try {
            const result = await marketingService.operations(form.dni);
            if (current() && version === lookupVersion.current) setOperations(result.items);
        } catch (e) {
            if (current() && version === lookupVersion.current) notify("error", message(e));
        } finally {
            if (current()) setLookupBusy(false);
        }
    };
    const capture = (send: boolean) => {
        if (!canRegister) return;
        setAttempted(true);
        if (!form.titulo.trim() || !form.descripcion.trim()) return notify("validation", "Título y descripción son obligatorios.");
        const instant = form.desde ? new Date(form.desde + "-05:00") : null;
        if (instant && Number.isNaN(instant.getTime())) return notify("validation", "Indica una fecha y hora válidas.");
        const values = { ...form, desde: instant?.toISOString() ?? "" };
        void mutate(
            () => marketingService.save(type, values, captureKey.current, send, editId),
            reset,
            send ? "Registro enviado a revisión" : "Borrador guardado",
        );
    };
    const openReview = (row: Record<string, unknown>, mode: "revision" | "anulacion") => {
        setReview(row as MarketingCaso);
        setReviewMode(mode);
        setReason("");
        setDecision(mode === "anulacion" ? "ANULADO" : "APROBADO");
    };
    return (
        <AppLayout>
            <div className="min-w-0 space-y-4">
                <CompensacionHeading section="evidencias" title={headings[type].title} description={headings[type].description || undefined} />
                {error && <AlertMessage tone="error">{error}</AlertMessage>}
                <div className="grid gap-4 sm:grid-cols-3">
                    {[
                        { title: "Pendientes", value: data?.kpis.pendientes, Icon: Clock, color: "text-warning-primary" },
                        { title: "Aprobados", value: data?.kpis.aprobados, Icon: CheckCircle, color: "text-success-primary" },
                        { title: "Rechazados", value: data?.kpis.rechazados, Icon: XClose, color: "text-error-primary" },
                    ].map(({ title, value, Icon, color }) => (
                        <CompensacionPanel key={title} title={title} trailing={<Icon className={`size-5 ${color}`} />}>
                            <p className={`text-2xl font-semibold ${color}`}>{loading || error ? "—" : (value ?? 0)}</p>
                        </CompensacionPanel>
                    ))}
                </div>
                {data && canRegister && !alert && (
                    <MarketingCampaignForm
                        campaign={campaign}
                        onChange={(update) => setCampaign(update)}
                        saving={saving}
                        onSave={() =>
                            void mutate(
                                () => marketingService.campaign(campaign, campaignKey.current),
                                () => {
                                    setCampaign(emptyCampaign());
                                    campaignKey.current = crypto.randomUUID();
                                },
                                "Campaña registrada",
                            )
                        }
                    />
                )}
                {data && canRegister && (
                    <MarketingCaptureForm
                        type={type}
                        alert={alert}
                        data={data}
                        form={form}
                        editId={editId}
                        attempted={attempted}
                        saving={saving}
                        operations={operations}
                        lookupBusy={lookupBusy}
                        set={set}
                        onOperationSelect={(id) => {
                            const op = operations.find((o) => o.id === id);
                            setForm((old) => ({ ...old, operacion_id: id == null ? "" : String(id), cliente_nombre: op?.cliente ?? "" }));
                        }}
                        onLookup={() => void lookup()}
                        onSubmit={capture}
                        onCancel={reset}
                    />
                )}
                <DataTable
                    density="compact"
                    columns={marketingColumns(type)}
                    data={data?.items ?? []}
                    isLoading={loading}
                    page={page}
                    totalPages={data?.total_paginas ?? 1}
                    pageSize={size}
                    onPageChange={setPage}
                    onPageSizeChange={(v) => {
                        setSize(v);
                        setPage(1);
                    }}
                    toolbar={
                        <MarketingFilters
                            search={search}
                            onSearch={setSearch}
                            state={state}
                            onState={setState}
                            stateOptions={stateOptions}
                            month={month}
                            onMonth={setMonth}
                            onClear={() => {
                                const m = fechaLima().slice(0, 7);
                                setMonth(m);
                                setSearch("");
                                setState("");
                                setQuery({ month: m, search: "", state: "" });
                                setPage(1);
                            }}
                            onRefresh={() => {
                                setQuery({ month, search, state });
                                setPage(1);
                                setRefresh((v) => v + 1);
                            }}
                        />
                    }
                    renderActions={(row) => (
                        <>
                            {canRegister && row.puede_editar === true && (
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={Edit03}
                                    tooltip="Editar borrador"
                                    className={compensationTableActionClass}
                                    onClick={() => {
                                        setForm({
                                            ...emptyCapture(),
                                            ...(row.captura as Record<string, string>),
                                            desde: limaInput(String((row.captura as Record<string, string>).desde || "")),
                                        });
                                        setEditId(Number(row.id));
                                        captureKey.current = crypto.randomUUID();
                                    }}
                                />
                            )}
                            {canReview && row.estado === "PENDIENTE" && row.puede_revisar === true && (
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={CheckCircle}
                                    tooltip="Revisar registro"
                                    className={compensationTableActionClass}
                                    onClick={() => openReview(row, "revision")}
                                />
                            )}
                            {canCancel(row) && (
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={XClose}
                                    tooltip="Anular registro"
                                    className={compensationTableActionClass}
                                    onClick={() => openReview(row, "anulacion")}
                                />
                            )}
                        </>
                    )}
                />
                {reviewAllowed && review && (
                    <MarketingReviewDialog
                        review={review}
                        mode={reviewMode}
                        saving={saving}
                        decision={decision}
                        reason={reason}
                        onDecision={setDecision}
                        onReason={setReason}
                        onClose={() => setReview(null)}
                        onSave={() =>
                            void mutate(
                                () => marketingService.review(review.id, reviewMode === "anulacion" ? "ANULADO" : decision, reason),
                                () => setReview(null),
                                reviewMode === "anulacion" ? "Registro anulado" : "Revisión guardada",
                            )
                        }
                    />
                )}
            </div>
        </AppLayout>
    );
});
