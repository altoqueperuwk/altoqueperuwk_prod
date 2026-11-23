import { useEffect, useRef, useState } from "react";
import { RefreshCw01, Save01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import {
    DocumentoInputGroup,
    type TipoDocumentoOperacion,
    getDocumentoValidationMessage,
} from "@/features/operaciones/efectivizacion/shared/components/documento-input-group";
import { sanitizeAmountInput } from "@/features/operaciones/efectivizacion/shared/utils/amount-input";
import { CompensacionDatePicker } from "../shared/compensacion-date-picker";
import { CompensacionDialogFooter, CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import type { SafetyPayCodigo } from "./safetypay-panel.service";
import { type SafetyPayOperacion, safetypayRegistroService } from "./safetypay-registro.service";
import { fechaLima } from "./tarjeta-tercero-form";

const message = (error: unknown) => (error && typeof error === "object" && "message" in error ? String(error.message) : "No se pudo completar la solicitud");
const columns: ColumnDef[] = [
    { key: "codigo", header: "Operación" },
    { key: "documento", header: "DNI" },
    { key: "monto", header: "Monto efectivizado", render: (value) => new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" }).format(Number(value)) },
    { key: "comunidad", header: "Comunidad" },
    { key: "fecha_atencion", header: "Depósito", render: (value) => <CompensacionFechaCell value={value} includeTime={false} /> },
    {
        key: "estadoVisible",
        header: "Estado",
        render: (value, row) => (
            <CompensacionEstado dominio="atribucion" valor={row.contabiliza ? "VALIDA" : row.estado === "LIBERADA" ? "LIBERADA" : "PENDIENTE"} />
        ),
    },
];

export const SafetyPayRegistro = ({ month, refresh, onSaved }: { month: string; refresh: number; onSaved: (date: string) => void }) => {
    const notify = useAlert();

    const [formRevision, setFormRevision] = useState(0);
    const [page, setPage] = useState(1);
    const [size, setSize] = useState(20);
    const [data, setData] = useState<{ items: SafetyPayOperacion[]; total: number } | null>(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");

    useEffect(() => {
        setPage(1);
    }, [month]);
    useEffect(() => {
        let active = true;
        setLoading(true);
        setError("");
        setData(null);
        safetypayRegistroService
            .list(month, page, size)
            .then((result) => {
                if (active) setData(result);
            })
            .catch((cause) => {
                if (active) setError(message(cause));
            })
            .finally(() => {
                if (active) setLoading(false);
            });
        return () => {
            active = false;
        };
    }, [month, page, size, refresh]);
    return (
        <section className="min-w-0 space-y-4 [&_td]:text-xs">
            <SafetyPayRegistroForm
                key={formRevision}
                onSaved={(date) => {
                    setFormRevision((value) => value + 1);
                    setPage(1);
                    notify("success", "SafetyPay registrada. Pendiente de completar por el Área de Pagos.");
                    onSaved(date);
                }}
            />
            <h2 className="text-sm font-semibold text-primary">Mis operaciones SafetyPay</h2>

            {error && <AlertMessage tone="error">{error}</AlertMessage>}
            <DataTable
                density="compact"
                wrapText
                columns={columns}
                data={
                    error
                        ? []
                        : (data?.items ?? []).map((item) => ({
                              ...item,
                              estadoVisible: item.estado === "LIBERADA" ? "Liberada" : item.contabiliza ? "Pagada · válida" : item.estado_operacion,
                          }))
                }
                isLoading={loading}
                page={page}
                totalPages={Math.max(1, Math.ceil((data?.total ?? 0) / size))}
                pageSize={size}
                onPageChange={setPage}
                onPageSizeChange={(value) => {
                    setSize(value);
                    setPage(1);
                }}
                emptyMessage={error ? "Consulta no disponible" : "Sin operaciones SafetyPay en este mes"}
            />
        </section>
    );
};

export const SafetyPayRegistroForm = ({
    onSaved,
    full = false,
    initial,
    onBusyChange,
    onCancel,
}: {
    onSaved: (date: string) => void;
    full?: boolean;
    initial?: SafetyPayCodigo;
    onBusyChange?: (busy: boolean) => void;
    onCancel?: () => void;
}) => {
    const compact = full && !initial;
    const [communities, setCommunities] = useState<{ id: number; nombre: string }[]>([]);
    const [loading, setLoading] = useState(true);
    const [saving, setSaving] = useState(false);
    const [contextRevision, setContextRevision] = useState(0);
    const [contextError, setContextError] = useState("");
    const [error, setError] = useState("");
    const [code, setCode] = useState(initial?.operacion ?? "");
    const [document, setDocument] = useState(initial?.documento ?? "");
    const [documentType, setDocumentType] = useState<TipoDocumentoOperacion>(initial?.tipo_documento === 2 || initial?.documento?.length === 9 ? 2 : 1);
    const [amount, setAmount] = useState(initial ? String(initial.monto) : "");
    const [customerCode, setCustomerCode] = useState(initial?.codigo_cliente ?? "");
    const [card, setCard] = useState(initial?.tarjeta ?? "");
    const [bank, setBank] = useState(initial ? (["CMR", "IBK", "IO"].includes(initial.banco) ? initial.banco : "") : "CMR");
    const [community, setCommunity] = useState("");
    const [date, setDate] = useState(() =>
        initial
            ? new Intl.DateTimeFormat("en-CA", { timeZone: "America/Lima", year: "numeric", month: "2-digit", day: "2-digit" }).format(new Date(initial.fecha))
            : fechaLima().slice(0, 10),
    );
    const lock = useRef(false);
    useEffect(() => {
        let active = true;
        setLoading(true);
        setContextError("");
        safetypayRegistroService
            .context()
            .then((value) => {
                if (active) {
                    setCommunities(value.comunidades);
                    setCommunity(
                        initial
                            ? String(initial.id_comunidad ?? value.comunidades.find((c) => c.nombre === initial.codigo)?.id ?? "")
                            : String((value.comunidades.find((c) => c.nombre === "ATK1") ?? value.comunidades[0])?.id ?? ""),
                    );
                }
            })
            .catch((cause) => {
                if (active) setContextError(message(cause));
            })
            .finally(() => {
                if (active) setLoading(false);
            });
        return () => {
            active = false;
        };
    }, [contextRevision]);
    const save = async () => {
        if (lock.current || loading || contextError || !communities.length) return;
        const documentError = getDocumentoValidationMessage(document, documentType);
        if (!code.trim()) {
            setError("Ingresa el código de operación");
            return;
        }
        if (documentError) {
            setError(documentError);
            return;
        }
        if (!Number.isFinite(Number(amount)) || Number(amount) <= 0 || Number(amount) >= 100000 || !/^\d+(\.\d{1,2})?$/.test(amount)) {
            setError("El monto debe ser mayor a cero y menor a S/ 100,000.00, con hasta dos decimales");
            return;
        }
        if (!community || !date) {
            setError("Completa la comunidad y la fecha de depósito");
            return;
        }
        if (full && (!/^\d{6}$/.test(customerCode) || !/^\d{4}$/.test(card))) {
            setError("Ingresa el código cliente de 6 dígitos y los últimos 4 dígitos de la tarjeta");
            return;
        }
        if (full && !["CMR", "IBK", "IO"].includes(bank)) {
            setError("Selecciona el banco");
            return;
        }
        lock.current = true;
        setSaving(true);
        onBusyChange?.(true);
        setError("");
        try {
            const value = {
                codigo: code,
                documento: document,
                tipoDocumento: documentType,
                monto: Number(amount),
                comunidad: Number(community),
                fechaDeposito: date,
                ...(full ? { codigoCliente: customerCode, tarjeta: card, banco: bank } : {}),
            };
            if (initial) await safetypayRegistroService.update(initial.id, value);
            else await safetypayRegistroService.register(value);
            onSaved(date);
        } catch (cause) {
            setError(message(cause));
        } finally {
            lock.current = false;
            setSaving(false);
            onBusyChange?.(false);
        }
    };
    return (
        <section
            className={initial ? "min-w-0" : "min-w-0 overflow-hidden rounded-2xl border border-secondary bg-primary shadow-xs"}
            aria-label={initial ? "Editar código SafetyPay" : "Registrar SafetyPay"}
        >
            {initial ? (
                <CompensacionDialogHeader title="Editar código SafetyPay" onClose={onCancel} busy={saving} />
            ) : (
                <h2 className="border-b border-secondary bg-secondary px-4 py-3 text-xs font-medium text-tertiary">
                    {full ? "Subir Código SafetyPay" : "Registrar SafetyPay"}
                </h2>
            )}
            <div
                className={
                    initial
                        ? "space-y-4 rounded-b-2xl border border-secondary bg-primary p-4"
                        : "space-y-4 rounded-b-2xl border border-t-0 border-secondary bg-primary p-4"
                }
            >
                <div
                    className={
                        initial
                            ? "flex flex-col gap-4 [&_label]:whitespace-nowrap"
                            : full
                              ? "flex flex-wrap items-end gap-3 [&_label]:whitespace-nowrap"
                              : "grid items-start gap-3 sm:grid-cols-2 xl:grid-cols-[minmax(9rem,1fr)_minmax(12rem,1fr)_8rem_9rem_11rem]"
                    }
                >
                    <div className={initial ? "flex flex-wrap items-start gap-3" : "contents"}>
                        <Input
                            label="Operación"
                            size="sm"
                            className={initial ? "w-full sm:w-[24ch]" : compact ? "w-full sm:min-w-40 sm:flex-[1.4]" : undefined}
                            value={code}
                            maxLength={100}
                            onChange={setCode}
                            isDisabled={saving}
                        />
                        <DocumentoInputGroup
                            label="Nro. Documento"
                            tipoDocumento={documentType}
                            numeroDocumento={document}
                            onTipoDocumentoChange={setDocumentType}
                            onNumeroDocumentoChange={setDocument}
                            isDisabled={saving}
                            className={initial || compact ? "w-full sm:w-48 sm:shrink-0" : undefined}
                        />
                    </div>
                    {full && (
                        <div className={initial ? "flex flex-wrap items-start gap-3" : "contents"}>
                            <Input
                                label="Código cliente"
                                className={initial ? "w-full sm:w-32" : compact ? "w-full sm:w-28" : "w-full"}
                                size="sm"
                                value={customerCode}
                                maxLength={6}
                                inputMode="numeric"
                                isDisabled={saving}
                                onChange={(value) => setCustomerCode(value.replace(/\D/g, "").slice(0, 6))}
                            />
                            <Input
                                label="Tarjeta"
                                placeholder="4 dígitos"
                                className={initial ? "w-full sm:w-36" : compact ? "w-full sm:w-24" : "w-full"}
                                size="sm"
                                value={card}
                                maxLength={4}
                                inputMode="numeric"
                                isDisabled={saving}
                                onChange={(value) => setCard(value.replace(/\D/g, "").slice(0, 4))}
                            />
                            <Select
                                label="Banco"
                                className={initial ? "w-full sm:w-28" : compact ? "w-full sm:w-24" : "w-full"}
                                size="sm"
                                selectedKey={bank}
                                items={["CMR", "IBK", "IO"].map((id) => ({ id, label: id }))}
                                isDisabled={saving}
                                onSelectionChange={(key) => setBank(String(key ?? "CMR"))}
                            >
                                {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                            </Select>
                        </div>
                    )}
                    <div className={initial ? "flex flex-wrap items-start gap-3" : "contents"}>
                        <Input
                            label="Monto"
                            className={initial ? "w-full sm:w-32" : compact ? "w-full sm:w-28" : undefined}
                            size="sm"
                            placeholder="S/ 0.00"
                            value={amount}
                            onChange={(value) => setAmount(sanitizeAmountInput(value))}
                            isDisabled={saving}
                        />
                        <Select
                            label="Comunidad"
                            className={initial ? "w-full sm:w-40" : compact ? "w-full sm:min-w-32 sm:flex-1" : undefined}
                            size="sm"
                            selectedKey={community}
                            items={communities.map((c) => ({ id: String(c.id), label: c.nombre }))}
                            onSelectionChange={(key) => setCommunity(String(key ?? ""))}
                            isDisabled={loading || saving}
                        >
                            {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                        </Select>
                        <div className={initial ? "w-full sm:w-44" : "w-full sm:w-40 sm:shrink-0"}>
                            <CompensacionDatePicker label="Fecha de depósito" isRequired value={date} onChange={setDate} isDisabled={saving} />
                        </div>
                    </div>
                    <div className="contents">
                        {compact && (
                            <div className="ml-auto flex shrink-0 gap-2">
                                {onCancel && (
                                    <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={saving} onClick={onCancel}>
                                        Cancelar
                                    </Button>
                                )}
                                <Button
                                    size="sm"
                                    color="primary"
                                    iconLeading={Save01}
                                    isLoading={saving}
                                    isDisabled={loading || Boolean(contextError) || !communities.length}
                                    onClick={() => void save()}
                                >
                                    Guardar
                                </Button>
                            </div>
                        )}
                    </div>
                </div>
                {loading && <p role="status">Cargando comunidades…</p>}
                {contextError && (
                    <div className="space-y-2">
                        <AlertMessage tone="error">{contextError}</AlertMessage>
                        <Button size="sm" color="primary" iconLeading={RefreshCw01} onClick={() => setContextRevision((value) => value + 1)}>
                            Reintentar
                        </Button>
                    </div>
                )}
                {error && <AlertMessage tone="error">{error}</AlertMessage>}
                {!full && !initial && (
                    <div className="flex justify-end gap-3">
                        {onCancel && (
                            <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={saving} onClick={onCancel}>
                                Cancelar
                            </Button>
                        )}
                        <Button
                            size="sm"
                            color="primary"
                            iconLeading={Save01}
                            isLoading={saving}
                            isDisabled={loading || Boolean(contextError) || !communities.length}
                            onClick={() => void save()}
                        >
                            Guardar
                        </Button>
                    </div>
                )}
            </div>
            {initial && (
                <CompensacionDialogFooter>
                    {onCancel && (
                        <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={saving} onClick={onCancel}>
                            Cancelar
                        </Button>
                    )}
                    <Button
                        size="sm"
                        color="primary"
                        iconLeading={Save01}
                        isLoading={saving}
                        isDisabled={loading || Boolean(contextError) || !communities.length}
                        onClick={() => void save()}
                    >
                        Guardar
                    </Button>
                </CompensacionDialogFooter>
            )}
        </section>
    );
};
