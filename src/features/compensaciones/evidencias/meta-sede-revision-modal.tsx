import { useEffect, useRef, useState } from "react";
import { RefreshCw01, Send01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionDialogFooter, CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { CompensacionNoteField } from "../shared/compensacion-note-field";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { type MetaSedeRevision, metaSedeRevisionService } from "./meta-sede-revision.service";

const message = (cause: unknown) => (cause && typeof cause === "object" && "message" in cause ? String(cause.message) : "No fue posible procesar la revisión");

const columns: ColumnDef[] = [
    { key: "fecha_solicitud", header: "Solicitud", render: (value) => <CompensacionFechaCell value={value} /> },
    { key: "motivo", header: "Motivo", render: (value) => String(value || "—") },
    {
        key: "estado",
        header: "Estado",
        render: (_, row) => (
            <CompensacionEstado dominio="registro" valor={row.estado === "BORRADOR" && row.decision === "OBSERVADO" ? "OBSERVADO" : row.estado} />
        ),
    },
    {
        key: "respuesta",
        header: "Respuesta",
        render: (value, row) => (
            <div className="space-y-1">
                <p>
                    {String(
                        value ||
                            (["PENDIENTE", "BORRADOR"].includes(String(row.estado)) ? "Aún no hay respuesta de la revisión." : "Sin comentario de revisión."),
                    )}
                </p>
                {Boolean(row.revisor) && <p className="text-tertiary">{String(row.revisor)}</p>}
                {Boolean(row.fecha_respuesta) && <CompensacionFechaCell value={row.fecha_respuesta} />}
            </div>
        ),
    },
];

export const MetaSedeRevisionModal = ({
    mode,
    month,
    sede,
    onClose,
    onSaved,
}: {
    mode: "request" | "result";
    month: string;
    sede: string | null;
    onClose: () => void;
    onSaved: () => void;
}) => {
    const notify = useAlert();
    const [reason, setReason] = useState("");
    const [link, setLink] = useState("");
    const [busy, setBusy] = useState(false);
    const [error, setError] = useState("");
    const [rows, setRows] = useState<MetaSedeRevision[]>([]);
    const [total, setTotal] = useState(0);
    const [page, setPage] = useState(1);
    const [size, setSize] = useState(20);
    const [retry, setRetry] = useState(0);
    const saving = useRef(false);
    useEffect(() => {
        if (mode !== "result") return;
        let active = true;
        setBusy(true);
        setError("");
        setRows([]);
        setTotal(0);
        void metaSedeRevisionService
            .results(month, page, size)
            .then((result) => {
                if (active) {
                    setRows(result.items);
                    setTotal(result.total);
                }
            })
            .catch((cause) => {
                if (active) setError(message(cause));
            })
            .finally(() => {
                if (active) setBusy(false);
            });
        return () => {
            active = false;
        };
    }, [mode, month, page, size, retry]);
    const submit = async () => {
        if (saving.current || !reason.trim()) return;
        saving.current = true;
        setBusy(true);
        setError("");
        try {
            await metaSedeRevisionService.request(month, reason, link);
            notify("success", "Solicitud enviada. Consulta la respuesta en Resultado.");
            onSaved();
        } catch (cause) {
            setError(message(cause));
        } finally {
            saving.current = false;
            setBusy(false);
        }
    };
    const title = mode === "request" ? "Solicitar Revisión del Bono" : "Resultado de la Revisión";
    return (
        <CompensacionSurface title={title} busy={mode === "request" && busy} onClose={onClose}>
            <div
                className={`mx-auto flex w-full ${mode === "request" ? "max-w-lg" : "max-w-4xl"} flex-col overflow-hidden! rounded-xl border border-secondary bg-primary shadow-xl`}
            >
                <CompensacionDialogHeader title={title} onClose={onClose} busy={mode === "request" && busy} />
                <div className="min-h-0 flex-1 shrink! space-y-3 overflow-y-auto p-4">
                    <p className="text-xs text-tertiary">
                        {sede || "Mi Sede"} · {month}
                    </p>
                    {error && <AlertMessage tone="error">{error}</AlertMessage>}
                    {mode === "request" ? (
                        <>
                            <CompensacionNoteField
                                label="Motivo de Revisión"
                                isRequired
                                value={reason}
                                onChange={setReason}
                                isDisabled={busy}
                                placeholder="Explica por qué no se aplica el bono o qué información debe revisarse."
                            />
                            <Input
                                label="Enlace de Sustento"
                                type="url"
                                size="sm"
                                value={link}
                                onChange={setLink}
                                isDisabled={busy}
                                placeholder="https://..."
                            />
                            <p className="text-xs text-tertiary">La solicitud será revisada. Enviarla no aprueba ni paga el bono.</p>
                        </>
                    ) : (
                        <DataTable
                            columns={columns}
                            data={rows.map((row) => ({ ...row }))}
                            density="compact"
                            wrapText
                            isLoading={busy}
                            page={page}
                            pageSize={size}
                            totalPages={Math.max(1, Math.ceil(total / size))}
                            onPageChange={setPage}
                            onPageSizeChange={(value) => {
                                setPage(1);
                                setSize(value);
                            }}
                            emptyMessage={error ? "No se pudo consultar el resultado" : "Sin Solicitudes de Revisión"}
                            emptyDescription={error ? "Vuelve a intentar la consulta." : "Todavía no tienes solicitudes para el mes seleccionado."}
                        />
                    )}
                </div>
                <CompensacionDialogFooter>
                    {mode === "result" && (
                        <Button size="sm" color="primary" iconLeading={RefreshCw01} isDisabled={busy} onClick={() => setRetry((value) => value + 1)}>
                            Recargar resultados
                        </Button>
                    )}
                    {mode === "request" && (
                        <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={busy} onClick={onClose}>
                            Cancelar
                        </Button>
                    )}
                    {mode === "request" && (
                        <Button
                            size="sm"
                            color="primary"
                            iconLeading={Send01}
                            isLoading={busy}
                            isDisabled={!reason.trim() || busy}
                            onClick={() => void submit()}
                        >
                            Solicitar
                        </Button>
                    )}
                </CompensacionDialogFooter>
            </div>
        </CompensacionSurface>
    );
};
