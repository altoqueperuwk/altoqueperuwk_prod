import { useEffect, useState } from "react";
import { InfoCircle, Trash01, XClose } from "@untitledui/icons";
import ExcelJS from "exceljs";
import { AppLayout } from "@/components/application/app-layout";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { AlertMessage, useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { useAtkBrand } from "@/hooks/use-atk-brand";
import { CompensacionDialogFooter, CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { CalidadDiariaPanel } from "./calidad-diaria-panel";
import { MetaSedeRevisionModal } from "./meta-sede-revision-modal";
import { SafetyPayInfoDialog } from "./safetypay-info-dialog";
import { SafetyPayMetaSummary } from "./safetypay-meta-summary";
import { SafetyPayMetaTable } from "./safetypay-meta-table";
import { type SafetyPayCodigo, type SafetyPayPanel, getSafetyPayPanel } from "./safetypay-panel.service";
import { SafetyPayRegistroForm } from "./safetypay-registro";
import { safetypayRegistroService } from "./safetypay-registro.service";
import { fechaLima } from "./tarjeta-tercero-form";

const causeMessage = (cause: unknown) =>
    cause && typeof cause === "object" && "message" in cause ? String(cause.message) : "No fue posible consultar SafetyPay";
const money = (value: unknown) => (value == null ? "—" : new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" }).format(Number(value)));
const monthBounds = (month: string) => {
    const [year, number] = month.split("-").map(Number);
    return { from: `${month}-01`, to: `${month}-${new Date(Date.UTC(year, number, 0)).getUTCDate()}` };
};
type TextFilters = { documento: string; nombreCliente: string; colaborador: string };

export const SafetyPayMetaPage = withAlertProvider(() => {
    useAtkBrand();
    const profile = useCompensacionPerfil();
    if (profile.isResolving)
        return (
            <AppLayout>
                <p role="status">Verificando acceso a SafetyPay…</p>
            </AppLayout>
        );
    return <SafetyPayMetaContent key={`${profile.userId}:${profile.isAdvisor}:${profile.isStoreManager}`} />;
});

const SafetyPayMetaContent = () => {
    const { isStoreManager, isAdvisor, isAdministrator } = useCompensacionPerfil();
    const notify = useAlert();
    const currentMonth = fechaLima().slice(0, 7);
    const [month, setMonth] = useState(currentMonth);
    const [textFilters, setTextFilters] = useState<TextFilters>({ documento: "", nombreCliente: "", colaborador: "" });
    const [query, setQuery] = useState<TextFilters>({ documento: "", nombreCliente: "", colaborador: "" });
    const [bank, setBank] = useState("");
    const [code, setCode] = useState("");
    const [duplicates, setDuplicates] = useState(false);
    const [from, setFrom] = useState(() => monthBounds(currentMonth).from);
    const [to, setTo] = useState(() => monthBounds(currentMonth).to);
    const [page, setPage] = useState(1);
    const [size, setSize] = useState(20);
    const [refresh, setRefresh] = useState(0);
    const [revision, setRevision] = useState(0);
    const [data, setData] = useState<SafetyPayPanel | null>(null);
    const [busy, setBusy] = useState(true);
    const [error, setError] = useState("");
    const [editing, setEditing] = useState<SafetyPayCodigo | null>(null);
    const [deleting, setDeleting] = useState<SafetyPayCodigo | null>(null);
    const [bonusReview, setBonusReview] = useState<"request" | "result" | null>(null);
    const [mutating, setMutating] = useState(false);
    const [showInfo, setShowInfo] = useState(false);
    const [exporting, setExporting] = useState(false);

    useEffect(() => {
        const timer = setTimeout(() => {
            setQuery(textFilters);
            setPage(1);
        }, 250);
        return () => clearTimeout(timer);
    }, [textFilters]);

    const selectMonth = (value: string) => {
        const range = monthBounds(value);
        setMonth(value);
        setFrom(range.from);
        setTo(range.to);
        setPage(1);
    };
    const panelFilters = {
        mes: month,
        documento: query.documento,
        nombreCliente: query.nombreCliente,
        colaborador: query.colaborador,
        banco: bank,
        codigo: code,
        duplicados: duplicates,
        pagina: page,
        tamano: size,
        desde: from,
        hasta: to,
    };
    useEffect(() => {
        let active = true;
        setBusy(true);
        setError("");
        setData(null);
        getSafetyPayPanel(panelFilters)
            .then((value) => {
                if (active) setData(value);
            })
            .catch((cause) => {
                if (active) setError(causeMessage(cause));
            })
            .finally(() => {
                if (active) setBusy(false);
            });
        return () => {
            active = false;
        };
        // The query intentionally follows each visible filter and pagination setting.
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [month, query.documento, query.nombreCliente, query.colaborador, bank, code, duplicates, page, size, refresh, from, to]);

    const clearFilters = () => {
        const nextMonth = fechaLima().slice(0, 7);
        const range = monthBounds(nextMonth);
        setMonth(nextMonth);
        setTextFilters({ documento: "", nombreCliente: "", colaborador: "" });
        setQuery({ documento: "", nombreCliente: "", colaborador: "" });
        setBank("");
        setCode("");
        setDuplicates(false);
        setFrom(range.from);
        setTo(range.to);
        setPage(1);
    };
    const updateText = (key: keyof TextFilters, value: string) => {
        setTextFilters((current) => ({ ...current, [key]: value }));
        setPage(1);
    };
    const exportExcel = async () => {
        if (exporting || busy || !data) return;
        setExporting(true);
        try {
            const rows: SafetyPayCodigo[] = [];
            for (let current = 1; ; current++) {
                const result = await getSafetyPayPanel({ ...panelFilters, pagina: current, tamano: 100 });
                rows.push(...result.items);
                if (current * 100 >= result.total) break;
                if (current >= 1000) throw new Error("El volumen supera el límite de exportación; acota los filtros.");
            }
            const book = new ExcelJS.Workbook();
            const sheet = book.addWorksheet("SafetyPay");
            sheet.addRow(["DNI", "Cliente", "Código cliente", "Tarjeta", "Banco", "Código", "Monto", "Operación", "Colaborador", "Fecha", "Estado"]);
            rows.forEach((row) =>
                sheet.addRow([
                    row.documento,
                    row.cliente,
                    row.codigo_cliente,
                    row.tarjeta ? `•••• ${row.tarjeta}` : "",
                    row.banco,
                    row.codigo,
                    Number(row.monto),
                    row.operacion,
                    row.colaborador,
                    row.fecha,
                    row.estado,
                ]),
            );
            sheet.getColumn(7).numFmt = '"S/ "#,##0.00';
            sheet.columns.forEach((column) => {
                column.width = 22;
            });
            const buffer = await book.xlsx.writeBuffer();
            const url = URL.createObjectURL(new Blob([buffer], { type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" }));
            const link = document.createElement("a");
            link.href = url;
            link.download = `safetypay-${month}.xlsx`;
            link.click();
            setTimeout(() => URL.revokeObjectURL(url), 1000);
        } catch (cause) {
            notify("error", causeMessage(cause));
        } finally {
            setExporting(false);
        }
    };

    return (
        <AppLayout>
            <div className="flex min-w-0 flex-col gap-4 [&_td]:text-xs">
                <div className="flex min-w-0 items-center justify-between gap-3">
                    <CompensacionHeading section="evidencias" title="SafetyPay" />
                    <ButtonUtility
                        size="sm"
                        color="tertiary"
                        icon={InfoCircle}
                        aria-label="Ver información de SafetyPay"
                        tooltip="Ver cómo se evalúa el bono de sede"
                        className={compensationTableActionClass}
                        onClick={() => setShowInfo(true)}
                    />
                </div>
                {showInfo && <SafetyPayInfoDialog isStoreManager={isStoreManager} isAdvisor={isAdvisor} onClose={() => setShowInfo(false)} />}
                {error && <AlertMessage tone="error">{error}</AlertMessage>}
                {data?.estado === "SIN_ASIGNACION" && <AlertMessage tone="notice">No tienes una asignación de sede vigente para este mes.</AlertMessage>}
                <SafetyPayMetaSummary
                    data={data}
                    busy={busy}
                    error={error}
                    isStoreManager={isStoreManager}
                    isAdvisor={isAdvisor}
                    onRequestReview={() => setBonusReview("request")}
                    onResultReview={() => setBonusReview("result")}
                />
                {isStoreManager && bonusReview && (
                    <MetaSedeRevisionModal
                        key={`${month}-${bonusReview}`}
                        mode={bonusReview}
                        month={month}
                        sede={data?.sede ?? null}
                        onClose={() => setBonusReview(null)}
                        onSaved={() => {
                            setBonusReview("result");
                            setRefresh((value) => value + 1);
                        }}
                    />
                )}
                {(isStoreManager || isAdministrator) && <CalidadDiariaPanel />}
                <SafetyPayRegistroForm
                    key={revision}
                    full
                    onCancel={() => setRevision((value) => value + 1)}
                    onSaved={(date) => {
                        setRevision((value) => value + 1);
                        selectMonth(date.slice(0, 7));
                        setPage(1);
                        setRefresh((value) => value + 1);
                        notify("success", "Código registrado como operación pendiente en Interbank → SafetyPay.");
                    }}
                />
                <SafetyPayMetaTable
                    data={data}
                    busy={busy}
                    error={error}
                    page={page}
                    size={size}
                    onPageChange={setPage}
                    onPageSizeChange={(value) => {
                        setSize(value);
                        setPage(1);
                    }}
                    filters={{
                        month,
                        onMonthChange: selectMonth,
                        documento: textFilters.documento,
                        onDocumentoChange: (value) => updateText("documento", value),
                        nombreCliente: textFilters.nombreCliente,
                        onNombreClienteChange: (value) => updateText("nombreCliente", value),
                        colaborador: textFilters.colaborador,
                        onColaboradorChange: (value) => updateText("colaborador", value),
                        bank,
                        onBankChange: (value) => {
                            setBank(value);
                            setPage(1);
                        },
                        code,
                        codeOptions: (data?.codigos ?? []).map((row) => row.nombre),
                        onCodeChange: (value) => {
                            setCode(value);
                            setPage(1);
                        },
                        from,
                        onFromChange: (value) => {
                            setFrom(value);
                            setPage(1);
                        },
                        to,
                        onToChange: (value) => {
                            setTo(value);
                            setPage(1);
                        },
                        duplicates,
                        onDuplicatesChange: (value) => {
                            setDuplicates(value);
                            setPage(1);
                        },
                        onClear: clearFilters,
                    }}
                    onEdit={setEditing}
                    onDelete={setDeleting}
                    exporting={exporting}
                    exportDisabled={busy || !!error || !data?.total}
                    onExport={() => void exportExcel()}
                />
                {editing && (
                    <CompensacionSurface title="Editar código SafetyPay" onClose={() => !mutating && setEditing(null)} busy={mutating}>
                        <div className="mx-auto w-full max-w-xl rounded-xl border border-secondary bg-primary shadow-xl">
                            <SafetyPayRegistroForm
                                key={editing.id}
                                full
                                initial={editing}
                                onBusyChange={setMutating}
                                onCancel={() => setEditing(null)}
                                onSaved={(date) => {
                                    setEditing(null);
                                    selectMonth(date.slice(0, 7));
                                    setPage(1);
                                    setRefresh((value) => value + 1);
                                    notify("success", "Código actualizado en la misma operación pendiente de Interbank → SafetyPay.");
                                }}
                            />
                        </div>
                    </CompensacionSurface>
                )}
                {deleting && (
                    <CompensacionSurface title="Eliminar código SafetyPay" onClose={() => !mutating && setDeleting(null)} busy={mutating}>
                        <div className="mx-auto flex max-w-lg flex-col overflow-hidden rounded-xl border border-secondary bg-primary shadow-xl">
                            <CompensacionDialogHeader title="Eliminar código SafetyPay" onClose={() => !mutating && setDeleting(null)} busy={mutating} />
                            <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4">
                                <p className="text-sm text-secondary">
                                    ¿Eliminar la operación {deleting.operacion} por {money(deleting.monto)}? Debe seguir pendiente y ser tuya. Se conservará en
                                    Eliminados del flujo operativo.
                                </p>
                            </div>
                            <CompensacionDialogFooter>
                                <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={mutating} onClick={() => setDeleting(null)}>
                                    Cancelar
                                </Button>
                                <Button
                                    size="sm"
                                    color="primary-destructive"
                                    iconLeading={Trash01}
                                    isLoading={mutating}
                                    onClick={async () => {
                                        if (mutating) return;
                                        setMutating(true);
                                        try {
                                            await safetypayRegistroService.remove(deleting.id);
                                            setDeleting(null);
                                            setPage(1);
                                            setRefresh((value) => value + 1);
                                            notify("success", "Operación pendiente eliminada. El registro se conserva en Eliminados.");
                                        } catch (cause) {
                                            notify("error", causeMessage(cause));
                                        } finally {
                                            setMutating(false);
                                        }
                                    }}
                                >
                                    Eliminar operación
                                </Button>
                            </CompensacionDialogFooter>
                        </div>
                    </CompensacionSurface>
                )}
            </div>
        </AppLayout>
    );
};
