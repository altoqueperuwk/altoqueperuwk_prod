import { useCallback, useEffect, useRef, useState } from "react";
import { CheckCircle, Eye, RefreshCw01, Save01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { Checkbox } from "@/components/base/checkbox/checkbox";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { TextArea } from "@/components/base/textarea/textarea";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionDialogFooter } from "../shared/compensacion-dialog-chrome";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { descargarComprobante } from "./comprobante-sueldo";
import { liquidacionesService } from "./liquidaciones.service";
import type { AprobacionLiquidacion, Liquidacion, LiquidacionDecision, LiquidacionRevision, LiquidacionSimulacion, PagoInfo } from "./liquidaciones.types";
import { pagoFechaLocal as localDateTime } from "./pago-fecha";

interface Props {
    readOnly?: boolean;
    item: Liquidacion | null;
    onClose: () => void;
    onChanged: () => void;
}
const currency = new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" });
const money = (value: number | null | undefined) => (value == null || !Number.isFinite(value) ? "—" : currency.format(value));
const message = (cause: unknown) =>
    cause && typeof cause === "object" && "message" in cause ? String(cause.message) : "No fue posible actualizar el expediente";
const humanize = (value: string) =>
    value
        .toLocaleLowerCase("es-PE")
        .replaceAll("_", " ")
        .replace(/^./, (letter) => letter.toLocaleUpperCase("es-PE"));

export const LiquidacionDetailModal = ({ item, readOnly: requestedReadOnly = false, ...props }: Props) => {
    const { isAdministrator, isResolving, userId } = useCompensacionPerfil();
    const readOnly = requestedReadOnly || !isAdministrator || isResolving;
    return item ? <LiquidacionDetailContent key={`${userId}:${item.id}:${item.numeroCalculo}:${readOnly}`} item={item} readOnly={readOnly} {...props} /> : null;
};

const LiquidacionDetailContent = ({ item, readOnly, onClose, onChanged }: Omit<Props, "item"> & { item: Liquidacion; readOnly: boolean }) => {
    const notify = useAlert();
    const [review, setReview] = useState<LiquidacionRevision | null>(null);
    const [simulation, setSimulation] = useState<LiquidacionSimulacion | null>(null);

    const [approvals, setApprovals] = useState<AprobacionLiquidacion[]>([]);
    const [payments, setPayments] = useState<PagoInfo | null>(null);
    const [errors, setErrors] = useState<string[]>([]);
    const [isLoading, setIsLoading] = useState(true);
    const [isSaving, setIsSaving] = useState(false);
    const [ready, setReady] = useState(false);
    const [comment, setComment] = useState("");
    const [component, setComponent] = useState("TOTAL");
    const [amount, setAmount] = useState("");
    const [paidAt, setPaidAt] = useState(localDateTime);
    const [reference, setReference] = useState("");
    const [method, setMethod] = useState("TRANSFERENCIA");
    const [confirmed, setConfirmed] = useState(false);
    const [reversalPaymentId, setReversalPaymentId] = useState<number | null>(null);
    const [reversalReference, setReversalReference] = useState("");
    const [reversalReason, setReversalReason] = useState("");
    const mounted = useRef(false),
        generation = useRef(0),
        lock = useRef(false),
        loaded = useRef(false);
    const reload = useCallback(async () => {
        const version = ++generation.current;
        const current = () => mounted.current && version === generation.current;
        loaded.current = false;
        setReady(false);
        setReview(null);
        setPayments(null);
        setSimulation(null);

        setApprovals([]);
        setConfirmed(false);
        setReversalPaymentId(null);
        setIsLoading(true);
        setErrors([]);
        const [pay, history, context, estimate] = await Promise.allSettled([
            Promise.resolve().then(() => liquidacionesService.getPayments(item.id)),
            Promise.resolve().then(() => liquidacionesService.getApprovals(item.id)),
            Promise.resolve().then(() => (readOnly ? null : liquidacionesService.getReview(item.id))),
            Promise.resolve().then(() => (readOnly ? null : liquidacionesService.simulate(item.idPeriodo, item.idColaborador))),
        ]);
        if (!current()) return false;
        const problems: string[] = [];
        if (pay.status === "fulfilled" && pay.value?.resumen && Array.isArray(pay.value.movimientos)) {
            setPayments(pay.value);
            const summary = pay.value.resumen;
            const initial = summary.modalidad === "COMPONENTES" ? (summary.saldoSueldo > 0 ? "SUELDO" : "COMISIONES") : "TOTAL";
            setComponent(initial);
            setAmount(String(initial === "SUELDO" ? summary.saldoSueldo : initial === "COMISIONES" ? summary.saldoComisiones : summary.saldoTotal));
        } else problems.push("No se pudo consultar el saldo y los pagos. " + (pay.status === "rejected" ? message(pay.reason) : "Respuesta no disponible."));
        if (history.status === "fulfilled" && Array.isArray(history.value)) setApprovals(history.value);
        else
            problems.push(
                "No se pudo consultar el historial de revisión. " + (history.status === "rejected" ? message(history.reason) : "Respuesta no disponible."),
            );
        if (!readOnly) {
            if (context.status === "fulfilled" && context.value?.id === item.id && context.value.version && typeof context.value.fuente_vigente === "boolean")
                setReview(context.value);
            else
                problems.push(
                    "No se pudo verificar la revisión vigente. " +
                        (context.status === "rejected" ? message(context.reason) : "El expediente no coincide con la consulta."),
                );
            if (estimate.status === "fulfilled" && estimate.value) setSimulation(estimate.value);
            else
                notify(
                    "error",
                    "No se pudieron consultar las fuentes actuales. " +
                        (estimate.status === "rejected" ? message(estimate.reason) : "Respuesta no disponible."),
                );
        }
        setErrors(problems);
        setIsLoading(false);
        loaded.current = problems.length === 0;
        setReady(loaded.current);
        return loaded.current;
    }, [item.id, item.idPeriodo, item.idColaborador, readOnly]);
    useEffect(() => {
        mounted.current = true;
        void reload();
        return () => {
            mounted.current = false;
            ++generation.current;
            loaded.current = false;
        };
    }, [reload]);
    const contextReady = !readOnly && ready && !isLoading && review?.id === item.id;
    const canManage = contextReady && !isSaving;
    const canPay = contextReady && review?.puede_pagar === true && payments && payments.resumen.saldoTotal > 0;
    const permissions: Record<LiquidacionDecision, boolean> = {
        APROBAR: review?.puede_aprobar === true && review.fuente_vigente === true && simulation?.puedeCalcular === true,
        OBSERVAR: review?.puede_observar === true,
        RECHAZAR: review?.puede_rechazar === true,
        REABRIR: review?.puede_reabrir === true,
    };
    const componentBalance =
        component === "SUELDO" ? payments?.resumen.saldoSueldo : component === "COMISIONES" ? payments?.resumen.saldoComisiones : payments?.resumen.saldoTotal;
    const paymentComponents =
        payments?.resumen.modalidad === "TOTAL"
            ? [{ id: "TOTAL", label: "Total" }]
            : payments?.resumen.modalidad === "COMPONENTES"
              ? [
                    { id: "SUELDO", label: "Sueldo" },
                    { id: "COMISIONES", label: "Bonos" },
                ]
              : [
                    { id: "TOTAL", label: "Total" },
                    { id: "SUELDO", label: "Sueldo" },
                    { id: "COMISIONES", label: "Bonos" },
                ];
    const validPayment = Boolean(
        canPay &&
        Number.isFinite(Number(amount)) &&
        Number(amount) > 0 &&
        componentBalance != null &&
        Number(amount) <= componentBalance &&
        reference.trim() &&
        paidAt &&
        !Number.isNaN(new Date(paidAt).getTime()) &&
        paymentComponents.some((option) => option.id === component),
    );
    const mutate = async (fn: () => Promise<unknown>, success: string) => {
        if (!canManage || !loaded.current || lock.current) return;
        lock.current = true;
        setIsSaving(true);
        setErrors([]);
        const version = generation.current;
        const current = () => mounted.current && version === generation.current;
        try {
            await fn();
            if (!current()) return;
            loaded.current = false;
            setReady(false);
            setConfirmed(false);
            notify("success", success);
            if ((await reload()) && mounted.current) onChanged();
        } catch (cause) {
            if (!current()) return;
            loaded.current = false;
            setReady(false);
            setReview(null);
            setPayments(null);
            setConfirmed(false);
            setReversalPaymentId(null);
            setErrors([message(cause), "Actualiza el expediente antes de volver a decidir o registrar movimientos."]);
        } finally {
            lock.current = false;
            if (mounted.current) setIsSaving(false);
        }
    };
    const decide = (action: LiquidacionDecision) => {
        if (!review || !permissions[action] || comment.trim().length < 10) return;
        void mutate(() => liquidacionesService.reviewDecision(item.id, review.version, action, comment.trim()), "Revisión registrada correctamente");
    };
    const updatePayment = (fn: () => void) => {
        setConfirmed(false);
        fn();
    };
    const changeComponent = (value: string) =>
        updatePayment(() => {
            setComponent(value);
            setAmount(
                String(
                    value === "SUELDO"
                        ? (payments?.resumen.saldoSueldo ?? "")
                        : value === "COMISIONES"
                          ? (payments?.resumen.saldoComisiones ?? "")
                          : (payments?.resumen.saldoTotal ?? ""),
                ),
            );
        });
    const pay = () => {
        if (!validPayment || !confirmed) return;
        void mutate(
            () =>
                liquidacionesService.pay({
                    liquidationId: item.id,
                    component,
                    amount: Number(amount),
                    paidAt,
                    reference: reference.trim(),
                    method: method.trim(),
                    observation: comment.trim(),
                }),
            "Pago registrado correctamente",
        );
    };
    const reverse = (paymentId: number) => {
        if (!payments || !reversalReference.trim() || reversalReason.trim().length < 10) return;
        const original = payments.movimientos.find((payment) => payment.id === paymentId && payment.tipoMovimiento === "PAGO");
        if (!original || payments.movimientos.some((payment) => payment.tipoMovimiento === "REVERSA" && payment.idPagoOrigen === paymentId)) return;
        void mutate(
            () => liquidacionesService.reversePayment({ paymentId, reference: reversalReference.trim(), reason: reversalReason.trim() }),
            "Reversa registrada correctamente",
        );
    };
    return (
        <CompensacionSurface title="Detalle de Sueldo" onClose={onClose} busy={isSaving}>
            <div className="flex min-w-0 flex-col overflow-hidden [&_td]:text-xs">
                <CompensacionDialogHeader title={item.colaboradorNombre} onClose={onClose} busy={isSaving}>
                    <p className="text-xs text-tertiary">{item.colaboradorDocumento}</p>
                    <p className="text-xs text-tertiary">{item.periodoNombre}</p>
                    <CompensacionEstado dominio="liquidacion" valor={review?.estado ?? item.estado} />
                </CompensacionDialogHeader>
                <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4">
                    <Button size="sm" color="primary" iconLeading={RefreshCw01} isDisabled={isLoading || isSaving} onClick={() => void reload()}>
                        Actualizar
                    </Button>
                    {readOnly && <p className="text-xs text-tertiary">Consulta de solo lectura.</p>}
                    {isLoading && (
                        <p role="status" className="text-xs text-tertiary">
                            Consultando sueldo, fuentes y pagos…
                        </p>
                    )}
                    {errors.length > 0 && <AlertMessage tone="error">{errors.join(" ")}</AlertMessage>}
                    <CompensacionPanel title="Cálculo Guardado">
                        <p className="mb-3 text-xs text-tertiary">Importes del cálculo guardado para este mes. Los pagos y saldos se consultan por separado.</p>
                        <div className="grid gap-3 sm:grid-cols-3">
                            {[
                                { label: "Sueldo", value: item.totalSueldo },
                                { label: "Bonos", value: item.totalBonos },
                                { label: "Bonos por Comisión", value: item.totalComisiones },
                                { label: "Penalidades", value: item.totalDescuentos },
                                { label: "Total a Pagar Guardado", value: item.totalPagar },
                                { label: "Pagado al Guardar", value: item.totalPagado },
                            ].map((metric) => (
                                <div key={metric.label}>
                                    <p className="text-xs font-medium text-tertiary">{metric.label}</p>
                                    <p className="text-sm font-semibold text-primary tabular-nums">{money(metric.value)}</p>
                                </div>
                            ))}
                        </div>
                    </CompensacionPanel>
                    <CompensacionPanel title="Pagos y Saldos Consultados">
                        <div className="grid gap-3 sm:grid-cols-2">
                            {[
                                { label: "Pagado Acumulado", value: payments?.resumen.pagadoAcumulado },
                                { label: "Saldo Total", value: payments?.resumen.saldoTotal },
                                { label: "Saldo de Sueldo", value: payments?.resumen.saldoSueldo },
                                { label: "Saldo de Bonos", value: payments?.resumen.saldoComisiones },
                            ].map((metric) => (
                                <div key={metric.label}>
                                    <p className="text-xs font-medium text-tertiary">{metric.label}</p>
                                    <p className="text-sm font-semibold text-primary tabular-nums">{money(metric.value)}</p>
                                </div>
                            ))}
                        </div>
                        {!payments && !isLoading && <p className="mt-2 text-xs text-tertiary">Saldo no disponible. Actualiza para reintentar.</p>}
                    </CompensacionPanel>
                    {!readOnly && (
                        <CompensacionPanel title="Revisión de Fuentes">
                            <p className="text-xs font-medium text-primary">
                                {review ? (review.fuente_vigente ? "Fuentes al Día" : "Hay Cambios por Revisar") : "Revisión no disponible"}
                            </p>
                            {review?.motivo && <p className="mt-2 text-xs text-tertiary">{review.motivo}</p>}
                            {review && !review.fuente_vigente && (
                                <p className="mt-2 text-xs text-warning-primary">
                                    {["APROBADA", "PAGO_PARCIAL", "PAGADA"].includes(review.estado)
                                        ? "Los datos actuales cambiaron. El desembolso autorizado conserva los importes del cálculo aprobado."
                                        : "Los datos de origen cambiaron desde el cálculo guardado. Revisa las diferencias antes de aprobar."}
                                </p>
                            )}
                            {simulation && (
                                <div className="mt-3 text-xs text-secondary">
                                    <p>Estimación con datos actuales: {money(simulation.totalPagar)}. No reemplaza el cálculo guardado.</p>
                                    <ul className="mt-2 space-y-1">
                                        {simulation.bloqueos.map((block, index) => (
                                            <li key={"block-" + index}>{block.mensaje}</li>
                                        ))}
                                        {simulation.detalles.map((detail, index) => (
                                            <li key={"detail-" + index}>
                                                {detail.conceptoNombre}: {money(detail.importe)}
                                            </li>
                                        ))}
                                    </ul>
                                </div>
                            )}
                        </CompensacionPanel>
                    )}
                    <CompensacionPanel title="Desglose del Sueldo">
                        <div className="overflow-x-auto">
                            <table className="w-full text-left text-xs">
                                <thead className="sticky top-0 z-10 border-b border-secondary bg-secondary">
                                    <tr>
                                        {["Concepto", "Origen", "Cálculo", "Importe"].map((title) => (
                                            <th
                                                key={title}
                                                className={`px-3 py-2 text-xs font-medium text-tertiary ${title === "Importe" ? "text-right" : ""}`}
                                            >
                                                {title}
                                            </th>
                                        ))}
                                    </tr>
                                </thead>
                                <tbody className="divide-y divide-secondary">
                                    {!item.detalles.length && (
                                        <tr>
                                            <td colSpan={4} className="p-3 text-tertiary">
                                                No hay desglose guardado para este sueldo.
                                            </td>
                                        </tr>
                                    )}
                                    {item.detalles.map((detail, index) => (
                                        <tr key={index}>
                                            <td className="px-3 py-2">
                                                <p className="font-medium text-primary">{detail.conceptoNombre}</p>
                                                <p className="text-tertiary">
                                                    {humanize(detail.categoria)} · {humanize(detail.naturaleza)}
                                                </p>
                                            </td>
                                            <td className="px-3 py-2">{humanize(detail.tipoOrigen)}</td>
                                            <td className="px-3 py-2 text-right tabular-nums">
                                                Cantidad: {detail.cantidad} · Tarifa: {money(detail.tarifa)}
                                            </td>
                                            <td className="px-3 py-2 text-right whitespace-nowrap tabular-nums">{money(detail.importe)}</td>
                                        </tr>
                                    ))}
                                </tbody>
                            </table>
                        </div>
                    </CompensacionPanel>
                    {approvals.length > 0 && (
                        <CompensacionPanel title="Historial de Aprobación">
                            <div className="space-y-3">
                                {approvals.map((approval) => (
                                    <div key={approval.id} className="text-xs text-secondary">
                                        <p>
                                            {humanize(approval.decision)} · {approval.usuario}
                                        </p>
                                        <CompensacionFechaCell value={approval.fecha} />
                                        {approval.comentario && <p className="whitespace-pre-wrap">{approval.comentario}</p>}
                                    </div>
                                ))}
                            </div>
                        </CompensacionPanel>
                    )}
                    {payments && payments.movimientos.length > 0 && (
                        <CompensacionPanel title="Movimientos de Pago">
                            <div className="space-y-3">
                                {payments.movimientos.map((payment) => {
                                    const reversible =
                                        contextReady &&
                                        payment.tipoMovimiento === "PAGO" &&
                                        !payments.movimientos.some((movement) => movement.tipoMovimiento === "REVERSA" && movement.idPagoOrigen === payment.id);
                                    return (
                                        <div key={payment.id} className="rounded-lg border border-secondary p-3 text-xs text-secondary">
                                            <div className="flex flex-wrap items-center justify-between gap-3">
                                                <div>
                                                    <p>
                                                        {humanize(payment.componente)} · {payment.referencia}
                                                    </p>
                                                    <CompensacionFechaCell value={payment.fechaPago} />
                                                    <p>{payment.usuario}</p>
                                                </div>
                                                <p className="font-semibold tabular-nums">
                                                    {payment.tipoMovimiento === "REVERSA" ? "−" : ""}
                                                    {money(payment.monto)}
                                                </p>
                                                {reversible && (
                                                    <Button
                                                        size="xs"
                                                        color="secondary"
                                                        iconLeading={RefreshCw01}
                                                        isDisabled={isSaving}
                                                        onClick={() => {
                                                            setReversalPaymentId(payment.id);
                                                            setReversalReference("");
                                                            setReversalReason("");
                                                            setConfirmed(false);
                                                        }}
                                                    >
                                                        Reversar pago
                                                    </Button>
                                                )}
                                            </div>
                                            {reversible && reversalPaymentId === payment.id && (
                                                <div className="mt-3 space-y-3 border-t border-secondary pt-3">
                                                    <p>Confirmar reversa de {money(payment.monto)}. El pago original se conserva en el historial.</p>
                                                    <Input
                                                        label="Referencia de Reversa"
                                                        size="sm"
                                                        value={reversalReference}
                                                        onChange={setReversalReference}
                                                        isDisabled={isSaving}
                                                    />
                                                    <TextArea
                                                        label="Motivo de Reversa"
                                                        size="sm"
                                                        value={reversalReason}
                                                        onChange={setReversalReason}
                                                        isDisabled={isSaving}
                                                    />
                                                    <div className="flex justify-end gap-2">
                                                        <Button
                                                            size="sm"
                                                            color="secondary"
                                                            iconLeading={XClose}
                                                            isDisabled={isSaving}
                                                            onClick={() => setReversalPaymentId(null)}
                                                        >
                                                            Cancelar
                                                        </Button>
                                                        <Button
                                                            size="sm"
                                                            color="primary"
                                                            iconLeading={Save01}
                                                            isDisabled={isSaving || !reversalReference.trim() || reversalReason.trim().length < 10}
                                                            onClick={() => reverse(payment.id)}
                                                        >
                                                            Confirmar reversa
                                                        </Button>
                                                    </div>
                                                </div>
                                            )}
                                        </div>
                                    );
                                })}
                            </div>
                        </CompensacionPanel>
                    )}
                    {!readOnly && ready && (
                        <TextArea
                            label="Comentario u Observación"
                            size="sm"
                            rows={3}
                            value={comment}
                            onChange={(value) => updatePayment(() => setComment(value))}
                            isDisabled={isSaving}
                        />
                    )}
                    {canPay && (
                        <CompensacionPanel title="Registrar Pago">
                            <div className="flex flex-wrap items-end gap-3">
                                <div className="w-52">
                                    <Select
                                        label="Qué se Paga"
                                        size="sm"
                                        items={paymentComponents}
                                        selectedKey={component}
                                        onSelectionChange={(key) => key !== null && changeComponent(String(key))}
                                        isDisabled={isSaving}
                                    >
                                        {(option) => <Select.Item id={option.id}>{option.label}</Select.Item>}
                                    </Select>
                                </div>
                                <Input
                                    label="Monto"
                                    size="sm"
                                    type="number"
                                    value={amount}
                                    onChange={(value) => updatePayment(() => setAmount(value))}
                                    isDisabled={isSaving}
                                />
                                <Input
                                    label="Fecha/hora (Lima)"
                                    size="sm"
                                    type="datetime-local"
                                    value={paidAt}
                                    onChange={(value) => updatePayment(() => setPaidAt(value))}
                                    isDisabled={isSaving}
                                />
                                <Input
                                    label="Referencia"
                                    size="sm"
                                    value={reference}
                                    onChange={(value) => updatePayment(() => setReference(value))}
                                    isDisabled={isSaving}
                                />
                                <Input
                                    label="Medio de Pago"
                                    size="sm"
                                    value={method}
                                    onChange={(value) => updatePayment(() => setMethod(value))}
                                    isDisabled={isSaving}
                                />
                            </div>
                            <p className="mt-3 text-xs text-tertiary">
                                Saldo del componente: {money(componentBalance)}. Destinatario: {item.colaboradorNombre}.
                            </p>
                            <Checkbox
                                label={
                                    "Confirmo el pago de " +
                                    money(Number(amount)) +
                                    " a " +
                                    item.colaboradorNombre +
                                    " · " +
                                    (paymentComponents.find((option) => option.id === component)?.label ?? "")
                                }
                                isSelected={confirmed}
                                onChange={setConfirmed}
                                isDisabled={!validPayment || isSaving}
                            />
                        </CompensacionPanel>
                    )}
                </div>
                <CompensacionDialogFooter>
                    {payments && ready && !isLoading && ["APROBADA", "PAGO_PARCIAL", "PAGADA"].includes(review?.estado ?? item.estado) && (
                        <Button
                            size="sm"
                            color="secondary"
                            iconLeading={Eye}
                            isDisabled={isSaving}
                            onClick={() => {
                                try {
                                    descargarComprobante(item, payments);
                                } catch (cause) {
                                    setErrors([message(cause)]);
                                }
                            }}
                        >
                            Descargar comprobante
                        </Button>
                    )}
                    {contextReady && review?.estado === "OBSERVADA" && simulation?.puedeCalcular && (
                        <Button
                            size="sm"
                            color="primary"
                            iconLeading={RefreshCw01}
                            isDisabled={isSaving}
                            onClick={() =>
                                void mutate(() => liquidacionesService.calculate(item.idPeriodo, item.idColaborador, comment.trim()), "Cálculo actualizado")
                            }
                        >
                            Recalcular
                        </Button>
                    )}
                    {contextReady &&
                        (
                            [
                                { action: "OBSERVAR", label: "Observar" },
                                { action: "RECHAZAR", label: "Rechazar" },
                                { action: "APROBAR", label: "Aprobar" },
                                { action: "REABRIR", label: "Reabrir revisión" },
                            ] as const
                        )
                            .filter((option) => permissions[option.action])
                            .map((option) => (
                                <Button
                                    key={option.action}
                                    size="sm"
                                    color={option.action === "APROBAR" ? "primary" : "secondary"}
                                    iconLeading={option.action === "APROBAR" ? CheckCircle : option.action === "RECHAZAR" ? XClose : RefreshCw01}
                                    isDisabled={isSaving || comment.trim().length < 10}
                                    onClick={() => decide(option.action)}
                                >
                                    {option.label}
                                </Button>
                            ))}
                    {canPay && (
                        <Button size="sm" color="primary" iconLeading={Save01} isDisabled={!validPayment || !confirmed || isSaving} onClick={pay}>
                            Confirmar Pago
                        </Button>
                    )}
                </CompensacionDialogFooter>
            </div>
        </CompensacionSurface>
    );
};
