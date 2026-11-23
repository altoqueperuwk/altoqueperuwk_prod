import { useCallback, useEffect, useMemo, useState } from "react";
import { CheckCircle, Clock, InfoCircle, Plus, Users03, XClose } from "@untitledui/icons";
import { AppLayout } from "@/components/application/app-layout";
import { MonthPicker } from "@/components/application/date-picker/month-picker";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { NombreCell } from "@/features/compensaciones/shared/compensacion-cells";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { fechaLima } from "../evidencias/tarjeta-tercero-form";
import { CompensacionDialogFooter } from "../shared/compensacion-dialog-chrome";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { CompensacionFiltros } from "../shared/compensacion-filtros";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { CompensacionInfoDialog } from "../shared/compensacion-info-dialog";
import { CompensacionNoteField } from "../shared/compensacion-note-field";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { ChatDniDialog } from "./chat-dni-dialog";
import { type ChatDni, type ChatsDniResult, chatsDniService } from "./chats-dni.service";

const message = (cause: unknown) => (cause instanceof Error ? cause.message : "No se pudo completar la solicitud");

/** Registro de chats por DNI: base manual del Colaborador del Mes por Atenciones cuando el mes no usa Pancake. */
export const ChatsDniPage = withAlertProvider(() => {
    const { isAdvisor, isAdministrator, isResolving } = useCompensacionPerfil();
    const notify = useAlert();
    const [month, setMonth] = useState(() => fechaLima().slice(0, 7));
    const [colaborador, setColaborador] = useState("all");
    const [page, setPage] = useState(1);
    const [size, setSize] = useState(20);
    const [data, setData] = useState<ChatsDniResult | null>(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");
    const [refresh, setRefresh] = useState(0);
    const [creating, setCreating] = useState(false);
    const [cancelTarget, setCancelTarget] = useState<ChatDni | null>(null);
    const [reason, setReason] = useState("");
    const [justification, setJustification] = useState("");
    const [busy, setBusy] = useState(false);
    const [showInfo, setShowInfo] = useState(false);

    useEffect(() => {
        if (isResolving || (!isAdvisor && !isAdministrator)) return;
        let active = true;
        setLoading(true);
        setError("");
        chatsDniService
            .list(month, colaborador === "all" ? null : Number(colaborador), page, size)
            .then((result) => active && setData(result))
            .catch((cause) => active && setError(message(cause)))
            .finally(() => active && setLoading(false));
        return () => {
            active = false;
        };
    }, [month, colaborador, page, size, refresh, isResolving, isAdvisor, isAdministrator]);

    const reload = useCallback(() => setRefresh((value) => value + 1), []);
    const clearFilters = () => {
        setMonth(fechaLima().slice(0, 7));
        setColaborador("all");
        setPage(1);
    };
    const run = async (action: () => Promise<unknown>, success: string, done?: () => void) => {
        if (busy) return;
        setBusy(true);
        try {
            await action();
            notify("success", success);
            done?.();
            reload();
        } catch (cause) {
            notify("error", message(cause));
        } finally {
            setBusy(false);
        }
    };

    const columns: ColumnDef[] = useMemo(
        () => [
            { key: "documento", header: "DNI", render: (value) => <span className="whitespace-nowrap tabular-nums">{String(value ?? "—")}</span> },
            { key: "cliente", header: "Cliente", render: (value) => <NombreCell value={value} /> },
            { key: "fecha_atencion", header: "Fecha", render: (value) => <CompensacionFechaCell value={value} includeTime={false} /> },
            ...(isAdministrator ? [{ key: "colaborador", header: "Colaborador", render: (value: unknown) => <NombreCell value={value} /> }] : []),
            {
                key: "estado",
                header: "Estado",
                render: (value, row) =>
                    value === "ACTIVO" ? (
                        <CompensacionEstado dominio="personal" valor={"ACTIVO"} />
                    ) : (
                        <span className="inline-flex flex-col gap-1">
                            <CompensacionEstado dominio="registro" valor={"ANULADO"} />
                            <span className="text-xs text-tertiary">{String(row.motivo_anulacion ?? "")}</span>
                        </span>
                    ),
            },
            {
                key: "acciones",
                header: "Acciones",
                render: (_value, row) =>
                    row.estado === "ACTIVO" && data?.editable ? (
                        <ButtonUtility
                            size="xs"
                            color="tertiary"
                            icon={XClose}
                            tooltip="Anular chat"
                            className={compensationTableActionClass}
                            onClick={() => {
                                setCancelTarget(row as unknown as ChatDni);
                                setReason("");
                            }}
                        />
                    ) : (
                        "—"
                    ),
            },
        ],
        [isAdministrator, data?.editable],
    );

    if (isResolving)
        return (
            <AppLayout>
                <p role="status">Verificando acceso…</p>
            </AppLayout>
        );
    if (!isAdvisor && !isAdministrator)
        return (
            <AppLayout>
                <AlertMessage tone="error">Este registro está disponible para atención al cliente y administración.</AlertMessage>
            </AppLayout>
        );

    const active = (data?.resumen ?? []).reduce((total, item) => total + item.activos, 0);
    const monthOver = month < fechaLima().slice(0, 7);
    const statusText = data?.usa_pancake
        ? "Este mes usa la fuente Pancake. El registro por DNI no aplica."
        : data?.adjudicado
          ? "El Colaborador del Mes por atenciones de este mes ya fue adjudicado."
          : data?.certificada
            ? "Mes certificado por administración. Ya no admite cambios."
            : null;
    const colaboradorItems = [
        { id: "all", label: "Todos" },
        ...(data?.resumen ?? []).map((item) => ({ id: String(item.id_colaborador), label: item.colaborador })),
    ];

    return (
        <AppLayout>
            <div className="min-w-0 space-y-5">
                <div className="flex min-w-0 items-center justify-between gap-3">
                    <CompensacionHeading section="evidencias" title="Chats por DNI" />
                    <div className="flex shrink-0 items-center gap-2">
                        {isAdvisor && data?.editable && (
                            <Button size="sm" color="primary" iconLeading={Plus} onClick={() => setCreating(true)}>
                                Registrar chat
                            </Button>
                        )}
                        <ButtonUtility
                            size="sm"
                            color="tertiary"
                            icon={InfoCircle}
                            tooltip="Información de Chats por DNI"
                            className={compensationTableActionClass}
                            onClick={() => setShowInfo(true)}
                        />
                    </div>
                </div>
                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4 [&>section]:flex [&>section]:flex-col [&>section>div:last-child]:flex-1">
                    <CompensacionPanel
                        title={isAdministrator ? "Chats activos del mes" : "Tus chats activos"}
                        trailing={<Clock aria-hidden="true" className="size-5 text-warning-primary" />}
                    >
                        <p className="text-display-xs font-semibold text-warning-primary tabular-nums">{loading || error ? "—" : active}</p>
                        <p className="mt-1 text-xs text-tertiary">Registros vigentes en la consulta</p>
                    </CompensacionPanel>
                    <CompensacionPanel title="Colaboradores con chat" trailing={<Users03 aria-hidden="true" className="size-5 text-brand-secondary" />}>
                        <p className="text-display-xs font-semibold text-brand-secondary tabular-nums">
                            {loading || error ? "—" : (data?.resumen.length ?? 0)}
                        </p>
                        <p className="mt-1 text-xs text-tertiary">Personal con registros activos</p>
                    </CompensacionPanel>
                    <CompensacionPanel title="Registros del mes" trailing={<CheckCircle aria-hidden="true" className="size-5 text-success-primary" />}>
                        <p className="text-display-xs font-semibold text-success-primary tabular-nums">{loading || error ? "—" : (data?.total ?? 0)}</p>
                        <p className="mt-1 text-xs text-tertiary">Incluye registros anulados</p>
                    </CompensacionPanel>
                    <CompensacionPanel title="Fuente del mes" trailing={<InfoCircle aria-hidden="true" className="size-5 text-brand-secondary" />}>
                        <p className="text-display-xs font-semibold text-brand-secondary">{loading || error ? "—" : data?.usa_pancake ? "Pancake" : "DNI"}</p>
                        <p className="mt-1 text-xs text-tertiary">Pancake bloquea el registro manual</p>
                    </CompensacionPanel>
                </div>
                {statusText && <AlertMessage tone="notice">{statusText}</AlertMessage>}
                {error && <AlertMessage tone="error">{error}</AlertMessage>}
                <DataTable
                    density="compact"
                    wrapText
                    toolbar={
                        <CompensacionFiltros toolbar>
                            <div className="flex flex-wrap items-end gap-3">
                                <MonthPicker
                                    hideLabel
                                    label="Periodo"
                                    value={month}
                                    allowAllMonths={false}
                                    onChange={(value) => {
                                        setMonth(value);
                                        setColaborador("all");
                                        setPage(1);
                                    }}
                                />
                                {isAdministrator && (
                                    <div className="w-full min-w-0 sm:w-64">
                                        <Select
                                            aria-label="Filtrar por colaborador"
                                            placeholder="Todos los colaboradores"
                                            size="sm"
                                            selectedKey={colaborador}
                                            items={colaboradorItems}
                                            onSelectionChange={(key) => {
                                                setColaborador(String(key ?? "all"));
                                                setPage(1);
                                            }}
                                        >
                                            {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                        </Select>
                                    </div>
                                )}
                                <Button size="sm" color="secondary" iconLeading={XClose} onClick={clearFilters}>
                                    Limpiar
                                </Button>
                            </div>
                        </CompensacionFiltros>
                    }
                    columns={columns}
                    data={(data?.items ?? []) as unknown as Record<string, unknown>[]}
                    isLoading={loading}
                    page={page}
                    totalPages={Math.max(1, Math.ceil((data?.total ?? 0) / size))}
                    pageSize={size}
                    onPageChange={setPage}
                    onPageSizeChange={(value) => {
                        setSize(value);
                        setPage(1);
                    }}
                    emptyMessage="Sin chats registrados en este mes"
                />
                {isAdministrator && data && !data.usa_pancake && !data.adjudicado && (
                    <CompensacionPanel title="Certificación del mes">
                        {data.certificada ? (
                            <>
                                <p className="text-sm text-secondary">
                                    Certificado con {data.certificacion?.chats_activos ?? "—"} chats activos. {data.certificacion?.justificacion}
                                </p>
                                <CompensacionNoteField
                                    label="Justificación para reabrir"
                                    isRequired
                                    value={justification}
                                    onChange={setJustification}
                                    maxLength={500}
                                    placeholder="Motivo de la reapertura (mínimo 10 caracteres)"
                                />
                                <Button
                                    size="sm"
                                    color="secondary"
                                    isLoading={busy}
                                    isDisabled={justification.trim().length < 10}
                                    onClick={() =>
                                        void run(
                                            () => chatsDniService.reopen(month, justification),
                                            "Mes reabierto",
                                            () => setJustification(""),
                                        )
                                    }
                                >
                                    Reabrir mes
                                </Button>
                            </>
                        ) : (
                            <>
                                <p className="text-sm text-tertiary">
                                    {monthOver
                                        ? "Certifica que los chats del mes están completos para habilitar el Colaborador del Mes por Atenciones."
                                        : "Podrás certificar el mes cuando termine."}
                                </p>
                                <CompensacionNoteField
                                    label="Justificación"
                                    isRequired
                                    value={justification}
                                    onChange={setJustification}
                                    maxLength={500}
                                    placeholder="Sustenta la revisión (mínimo 20 caracteres)"
                                    isDisabled={!monthOver}
                                />
                                <Button
                                    size="sm"
                                    isLoading={busy}
                                    isDisabled={!monthOver || justification.trim().length < 20}
                                    onClick={() =>
                                        void run(
                                            () => chatsDniService.certify(month, justification),
                                            "Mes certificado",
                                            () => setJustification(""),
                                        )
                                    }
                                >
                                    Certificar mes
                                </Button>
                            </>
                        )}
                    </CompensacionPanel>
                )}
            </div>
            {creating && (
                <ChatDniDialog
                    month={month}
                    onClose={() => setCreating(false)}
                    onSaved={() => {
                        setCreating(false);
                        notify("success", "Chat registrado.");
                        setPage(1);
                        reload();
                    }}
                />
            )}
            {cancelTarget && (
                <CompensacionSurface title="Anular chat" onClose={() => setCancelTarget(null)} busy={busy}>
                    <div className="mx-auto flex w-full max-w-md flex-col overflow-hidden rounded-xl border border-secondary bg-primary shadow-xl">
                        <CompensacionDialogHeader title={<>Anular chat del DNI {cancelTarget.documento}</>} onClose={() => setCancelTarget(null)} busy={busy} />
                        <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4">
                            <CompensacionNoteField
                                label="Motivo"
                                isRequired
                                value={reason}
                                onChange={setReason}
                                maxLength={300}
                                placeholder="Motivo de la anulación (mínimo 5 caracteres)"
                            />
                        </div>
                        <CompensacionDialogFooter>
                            <Button size="sm" color="secondary" isDisabled={busy} onClick={() => setCancelTarget(null)}>
                                Cancelar
                            </Button>
                            <Button
                                size="sm"
                                color="primary-destructive"
                                isLoading={busy}
                                isDisabled={reason.trim().length < 5}
                                onClick={() =>
                                    void run(
                                        () => chatsDniService.cancel(cancelTarget.id, reason),
                                        "Chat anulado",
                                        () => setCancelTarget(null),
                                    )
                                }
                            >
                                Anular chat
                            </Button>
                        </CompensacionDialogFooter>
                    </div>
                </CompensacionSurface>
            )}
            {showInfo && (
                <CompensacionInfoDialog
                    title="Información de Chats por DNI"
                    resumen={[
                        {
                            concepto: "Registro de chats por DNI",
                            tipo: { label: "Registro operativo", tone: "gray" },
                            monto: "No aplica",
                            observacion: "Cada DNI activo cuenta una sola vez por mes y debe corresponder a un cliente existente.",
                        },
                    ]}
                    pasos={[
                        "Selecciona el mes y registra el DNI del cliente atendido.",
                        "El mes no admite altas manuales si ya tiene fuente Pancake, certificación o adjudicación.",
                        "Administración certifica el mes después de su cierre y puede reabrirlo con justificación.",
                    ]}
                    nota="Esta opción no crea clientes ni mezcla registros manuales con Pancake."
                    onClose={() => setShowInfo(false)}
                />
            )}
        </AppLayout>
    );
});
