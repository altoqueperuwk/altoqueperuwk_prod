import { useRef, useState } from "react";
import { Check, Eye, Link01, Save01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Input } from "@/components/base/input/input";
import { useAlert } from "@/components/shared/alert-center";
import { adminRevisionService } from "../administracion/admin-revision.service";
import { CompensacionDialogFooter, CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { useCompensacionRequestScope } from "../shared/use-compensacion-request-scope";
import { evidenciasService } from "./evidencias.service";
import type { EvidenciaEvento, LlamadaContexto } from "./evidencias.types";

// Contrato con el mapper compartido: id_colaborador_beneficiario → idColaboradorBeneficiario.
const beneficiaryId = (item: EvidenciaEvento) => ("idColaboradorBeneficiario" in item ? Number(item.idColaboradorBeneficiario) : 0);

export const isEvidenceBeneficiary = (item: EvidenciaEvento, contexto: LlamadaContexto | null) =>
    Boolean(contexto && Number(contexto.idColaborador) > 0 && beneficiaryId(item) === contexto.idColaborador);

export const isOwnEvidence = (item: EvidenciaEvento, contexto: LlamadaContexto | null) =>
    Boolean(
        contexto &&
        (item.usuarioRegistraId === contexto.idUsuario ||
            isEvidenceBeneficiary(item, contexto) ||
            (Number(contexto.idColaborador) > 0 && item.idColaboradorResponsable === contexto.idColaborador)),
    );

export const canReviewEvidence = (item: EvidenciaEvento, contexto: LlamadaContexto | null) =>
    Boolean(
        contexto &&
        !isOwnEvidence(item, contexto) &&
        // Sin el beneficiario de una calificación no se puede descartar un bono propio.
        (item.categoria !== "CALIFICACION" || !contexto.idColaborador || beneficiaryId(item) > 0),
    );

export const LlamadaActions = ({
    item,
    contexto,
    onChanged,
    onDetail,
    compact = false,
    iconOnly = false,
}: {
    item: EvidenciaEvento;
    contexto: LlamadaContexto | null;
    onChanged: () => void;
    onDetail: () => void;
    compact?: boolean;
    iconOnly?: boolean;
}) => {
    const notify = useAlert();
    const { isAdministrator } = useCompensacionPerfil();
    const beginRequest = useCompensacionRequestScope();
    const [editingProof, setEditingProof] = useState(false);
    const [proof, setProof] = useState("");
    const [operationCode, setOperationCode] = useState("");
    const traceable = ["LLAMADA", "TARJETA_TERCERO"].includes(item.categoria);
    const savedProof = (item.evidencia ?? []).find(
        (value) => value && typeof value === "object" && (value as Record<string, unknown>).tipo === "SUSTENTO_ATC",
    ) as Record<string, unknown> | undefined;
    const proofUrl = typeof savedProof?.url === "string" && /^https:\/\/\S+$/.test(savedProof.url) ? savedProof.url : "";
    const hasStoredProof = (item.evidencia ?? []).some((entry) => {
        const value = entry && typeof entry === "object" ? (entry as Record<string, unknown>) : null;
        return value?.tipo === "IMAGEN_TARJETA" && value.bucket === "compensaciones-tarjetas-erroneas" && typeof value.path === "string" && !!value.path;
    });
    const canCompleteProof =
        item.categoria === "TARJETA_TERCERO" &&
        contexto?.puedeRegistrar &&
        item.usuarioRegistraId === contexto.idUsuario &&
        ["BORRADOR", "PENDIENTE"].includes(item.estado) &&
        !savedProof &&
        !hasStoredProof;
    const [busy, setBusy] = useState(false);
    const lock = useRef(false);
    const pending = item.estado === "PENDIENTE" && canReviewEvidence(item, contexto);
    const canApprove = pending && contexto?.puedeAprobar && item.calificacionValida !== false;
    const canReject = pending && contexto?.puedeRevisar;
    const resolve = async (decision: "APROBADO" | "RECHAZADO") => {
        if (!(decision === "APROBADO" ? canApprove : canReject) || lock.current) return;
        lock.current = true;
        setBusy(true);
        const isCurrent = beginRequest();
        try {
            if (isAdministrator) {
                const revision = await adminRevisionService.get(item.id);
                if (!isCurrent()) return;
                if (!(decision === "APROBADO" ? revision.puede_aprobar : revision.puede_revisar))
                    throw new Error(revision.motivo || "El registro ya no admite esta acción. Actualiza la tabla.");
                await adminRevisionService.resolve({
                    id: item.id,
                    version: revision.version,
                    action: decision,
                    reason: "",
                    quantity: decision === "APROBADO" && item.tarifaRegistro?.tipoCalculo === "POR_UNIDAD" ? 1 : null,
                });
            } else
                await evidenciasService.resolve(
                    item.id,
                    decision,
                    "",
                    null,
                    decision === "APROBADO" && item.tarifaRegistro?.tipoCalculo === "POR_UNIDAD" ? 1 : null,
                );
            if (!isCurrent()) return;
            const label = item.categoria === "CALIFICACION" ? "Calificación" : item.categoria === "TARJETA_TERCERO" ? "Tarjeta" : "Llamada";
            notify("success", `${label} ${decision === "APROBADO" ? "aprobada" : "rechazada"}`);
            onChanged();
        } catch (error) {
            if (isCurrent())
                notify("error", error && typeof error === "object" && "message" in error ? String(error.message) : "No se pudo actualizar el registro");
        } finally {
            lock.current = false;
            if (isCurrent()) setBusy(false);
        }
    };
    const iconClass = compensationTableActionClass;
    const detailTooltip = isOwnEvidence(item, contexto) ? "Registro propio: solo consulta, sin aprobar ni rechazar" : "Ver detalle";
    if (!canApprove && !canReject && !canCompleteProof && !proofUrl)
        return iconOnly ? (
            <ButtonUtility size="xs" color="tertiary" icon={Eye} tooltip={detailTooltip} className={iconClass} onClick={onDetail} />
        ) : (
            <Button size="xs" color="tertiary" title={detailTooltip} onClick={onDetail}>
                Ver detalle
            </Button>
        );
    return (
        <div className={`flex flex-wrap items-end gap-2 ${compact ? "min-w-0" : "min-w-40"}`}>
            {!canApprove && !canReject && (
                <ButtonUtility size="xs" color="tertiary" icon={Eye} tooltip={detailTooltip} className={iconClass} onClick={onDetail} />
            )}
            {traceable && proofUrl && (
                <a href={proofUrl} target="_blank" rel="noopener noreferrer" className="text-xs text-brand-secondary underline">
                    Ver Evidencia
                </a>
            )}
            {canCompleteProof && (
                <ButtonUtility
                    size="xs"
                    color="tertiary"
                    icon={Link01}
                    tooltip="Completar evidencia"
                    className={iconClass}
                    isDisabled={busy}
                    onClick={() => setEditingProof(!editingProof)}
                />
            )}
            {editingProof && canCompleteProof && (
                <CompensacionSurface title="Adjuntar Evidencia" busy={busy} onClose={() => setEditingProof(false)}>
                    <div className="mx-auto flex w-full max-w-md flex-col overflow-hidden rounded-xl border border-secondary bg-primary shadow-xl">
                        <CompensacionDialogHeader title={<>Adjuntar Evidencia</>} onClose={() => setEditingProof(false)} busy={busy} />
                        <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4">
                            <form
                                className="flex flex-col gap-3"
                                onSubmit={async (event) => {
                                    event.preventDefault();
                                    if (lock.current || !/^https:\/\/\S+$/.test(proof.trim())) return;
                                    lock.current = true;
                                    setBusy(true);
                                    try {
                                        await evidenciasService.saveContactEvidence(item.id, proof, operationCode);
                                        setEditingProof(false);
                                        notify("success", "Evidencia guardada.");
                                        onChanged();
                                    } catch (cause) {
                                        notify(
                                            "error",
                                            cause instanceof Error
                                                ? cause.message
                                                : String((cause as { message?: string })?.message ?? "No se pudo guardar la evidencia"),
                                        );
                                    } finally {
                                        lock.current = false;
                                        setBusy(false);
                                    }
                                }}
                            >
                                <Input
                                    label="Evidencia"
                                    size="sm"
                                    value={proof}
                                    onChange={setProof}
                                    maxLength={2000}
                                    isRequired
                                    isDisabled={busy}
                                    placeholder="https://…"
                                />
                                {item.categoria === "TARJETA_TERCERO" && (
                                    <Input
                                        label="Operación"
                                        size="sm"
                                        value={operationCode}
                                        onChange={setOperationCode}
                                        maxLength={100}
                                        isDisabled={busy}
                                        placeholder="Código, si existe"
                                    />
                                )}
                                <CompensacionDialogFooter>
                                    <Button
                                        type="button"
                                        size="xs"
                                        color="secondary"
                                        iconLeading={XClose}
                                        isDisabled={busy}
                                        onClick={() => setEditingProof(false)}
                                    >
                                        Cancelar
                                    </Button>
                                    <Button type="submit" size="xs" color="primary" iconLeading={Save01} isLoading={busy}>
                                        Guardar
                                    </Button>
                                </CompensacionDialogFooter>
                            </form>
                        </div>
                    </div>
                </CompensacionSurface>
            )}
            {(canApprove || canReject) && ["CALIFICACION", "TARJETA_TERCERO"].includes(item.categoria) && (
                <ButtonUtility size="xs" color="tertiary" icon={Eye} tooltip="Ver detalle" className={iconClass} onClick={onDetail} />
            )}
            {canApprove && (
                <ButtonUtility
                    size="xs"
                    color="tertiary"
                    icon={Check}
                    tooltip="Aprobar"
                    className={iconClass}
                    isDisabled={busy}
                    onClick={() => void resolve("APROBADO")}
                />
            )}
            {canReject && (
                <ButtonUtility
                    size="xs"
                    color="tertiary"
                    icon={XClose}
                    tooltip="Rechazar"
                    className={iconClass}
                    isDisabled={busy}
                    onClick={() => void resolve("RECHAZADO")}
                />
            )}
        </div>
    );
};
