import { type ReactNode, useCallback, useEffect, useRef, useState } from "react";
import { Copy01, RefreshCw01 } from "@untitledui/icons";
import { AnimatePresence, motion } from "motion/react";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { StatusBadge } from "@/components/shared/status-badge";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { colaboradoresService } from "./colaboradores.service";
import type { Colaborador, ColaboradorAsignacion, ColaboradorCuentaPago } from "./colaboradores.types";

interface ColaboradorFichaPopupProps {
    isOpen: boolean;
    onClose: () => void;
    colaborador: Colaborador | null;
    fechaReferencia?: string;
}
const limaToday = () => new Intl.DateTimeFormat("en-CA", { timeZone: "America/Lima", year: "numeric", month: "2-digit", day: "2-digit" }).format(new Date());
const humanize = (value: string) =>
    value
        .toLocaleLowerCase("es-PE")
        .replaceAll("_", " ")
        .replace(/^./, (letter) => letter.toLocaleUpperCase("es-PE"));
const dateFormatter = new Intl.DateTimeFormat("es-PE", { day: "2-digit", month: "short", year: "numeric", timeZone: "UTC" });
const formatDate = (value: string | null) => (value ? dateFormatter.format(new Date(value.slice(0, 10) + "T12:00:00Z")) : "—");
const currencyFormatter = new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" });
const FichaDato = ({ label, children, wide = false, title }: { label: string; children: ReactNode; wide?: boolean; title?: string }) => (
    <div className={wide ? "col-span-2 min-w-0" : "min-w-0"}>
        <dt className="text-xs text-tertiary">{label}</dt>
        <dd className="mt-1 text-sm font-medium break-words text-primary" title={title}>
            {children || <span className="font-normal text-tertiary">—</span>}
        </dd>
    </div>
);
const canCopyAccount = (value: string) => Boolean(value.trim()) && !/[*•·]/.test(value);
type Importes = Awaited<ReturnType<typeof colaboradoresService.getImportes>>;

export const ColaboradorFichaPopup = ({ isOpen, onClose, colaborador, fechaReferencia }: ColaboradorFichaPopupProps) => {
    const notify = useAlert();
    const { isResolving } = useCompensacionPerfil();
    const [assignments, setAssignments] = useState<ColaboradorAsignacion[]>([]);
    const [accounts, setAccounts] = useState<ColaboradorCuentaPago[]>([]);
    const [importes, setImportes] = useState<Importes | null>(null);
    const [isLoading, setIsLoading] = useState(true);
    const [loadError, setLoadError] = useState("");
    const requestVersion = useRef(0);
    const canViewMoney = colaborador?.ficha?.permisos.puedeVerCompensacion === true;
    const fecha = fechaReferencia || limaToday();
    const assignmentId = colaborador?.asignacion?.id;
    const loadDetails = useCallback(async () => {
        if (!colaborador || !isOpen || isResolving) return;
        const version = ++requestVersion.current;
        setLoadError("");
        setIsLoading(true);
        setAssignments([]);
        setAccounts([]);
        setImportes(null);
        try {
            const [rows, cuentas] = await Promise.all([colaboradoresService.getAssignments(colaborador.id), colaboradoresService.getAccounts(colaborador.id)]);
            const selected = rows.find((row) => row.id === assignmentId) ?? colaborador.asignacion;
            const money =
                canViewMoney && selected?.idPlan && selected.idCargo && selected.idSucursal
                    ? await colaboradoresService.getImportes(selected.idCargo, selected.idSucursal, selected.idPlan, fecha, colaborador.id)
                    : null;
            if (version !== requestVersion.current) return;
            setAssignments(rows);
            setAccounts(cuentas);
            setImportes(money);
        } catch (error) {
            if (version !== requestVersion.current) return;
            const message = error instanceof Error ? error.message : "No fue posible cargar la ficha del colaborador";
            setLoadError(message);
            notify("error", message);
        } finally {
            if (version === requestVersion.current) setIsLoading(false);
        }
    }, [notify, colaborador?.id, assignmentId, isOpen, isResolving, canViewMoney, fecha]);
    useEffect(() => {
        if (isOpen && colaborador) void loadDetails();
        else {
            setAssignments([]);
            setAccounts([]);
            setImportes(null);
        }
        return () => {
            requestVersion.current++;
        };
    }, [isOpen, loadDetails]);
    if (!colaborador) return null;
    const selected = assignments.find((row) => row.id === assignmentId) ?? colaborador.asignacion;
    const principal = colaborador.ficha?.cuentasDeposito?.principal ?? accounts.find((row) => row.esPrincipal && row.estadoNombre?.toUpperCase() === "ACTIVO");
    const moneyValue = (key: "sueldo_mensual" | "penalidad_minuto" | "bono_puntualidad") => {
        if (!canViewMoney || importes?.puede_personalizar === false) return "Restringido";
        if (isLoading) return "Cargando…";
        if (loadError) return "No disponible";
        return importes?.[key] == null ? "—" : currencyFormatter.format(importes[key]);
    };
    const jornada = colaborador.ficha?.jornada;
    const days = jornada?.diasSemana ?? [];
    const dayNames: Record<number, string> = { 0: "D", 1: "L", 2: "M", 3: "Mi", 4: "J", 5: "V", 6: "S", 7: "D" };
    const dayText =
        days.join(",") === "1,2,3,4,5,6"
            ? "L-S"
            : days
                  .map((day) => dayNames[day] || "")
                  .filter(Boolean)
                  .join(", ");
    const horario = jornada
        ? [dayText, jornada.horaEntrada.slice(0, 5) + " - " + jornada.horaSalida.slice(0, 5)].filter(Boolean).join(" ")
        : selected?.jornadaNombre;
    const horarioTitle = jornada
        ? (selected?.jornadaNombre || "") + " · Tolerancia " + jornada.minutosTolerancia + " min · Refrigerio " + jornada.minutosDescanso + " min"
        : undefined;
    const copyAccount = async (value: string) => {
        if (!canCopyAccount(value)) return;
        try {
            await navigator.clipboard.writeText(value);
            notify("success", "Número de cuenta copiado.");
        } catch {
            notify("error", "No fue posible copiar el número de cuenta.");
        }
    };
    return (
        <AnimatePresence>
            {isOpen && (
                <CompensacionSurface title="Ficha del Colaborador" onClose={onClose}>
                    <motion.div
                        initial={{ opacity: 0, scale: 0.97, y: 10 }}
                        animate={{ opacity: 1, scale: 1, y: 0 }}
                        exit={{ opacity: 0, scale: 0.97, y: 10 }}
                        transition={{ duration: 0.18 }}
                        className="relative z-10 flex max-h-[92dvh] w-full flex-col overflow-hidden! rounded-xl bg-primary shadow-xl ring-1 ring-secondary"
                    >
                        <CompensacionDialogHeader title="Ficha del Colaborador" onClose={onClose} />
                        <div className="min-h-0 flex-1 shrink! space-y-6 overflow-y-auto p-4 sm:p-6">
                            <dl className="grid grid-cols-2 gap-x-6 gap-y-5 md:grid-cols-4">
                                <FichaDato label="Usuario del Sistema">{colaborador.usuarioNombre || colaborador.nombreCompleto}</FichaDato>
                                <FichaDato label="Nombre Completo">{colaborador.nombreCompleto}</FichaDato>
                                <FichaDato label="Documento">{[colaborador.tipoDocumento, colaborador.numeroDocumento].filter(Boolean).join(" ")}</FichaDato>
                                <FichaDato label="Estado">
                                    <CompensacionEstado dominio="personal" valor={colaborador.estadoNombre} />
                                </FichaDato>
                                <FichaDato label="Cargo">{selected?.cargoNombre || "Sin asignación"}</FichaDato>
                                <FichaDato label="Sede">{selected?.sucursalNombre || "Sin sede"}</FichaDato>
                                <FichaDato label="Horario" title={horarioTitle}>
                                    {horario || "Sin horario"}
                                </FichaDato>
                                <FichaDato label="Modalidad">{selected?.modalidad ? humanize(selected.modalidad) : "—"}</FichaDato>
                                <FichaDato label="Fecha de Ingreso">{formatDate(colaborador.fechaIngreso)}</FichaDato>
                                <FichaDato label="Sueldo Mensual">{moneyValue("sueldo_mensual")}</FichaDato>
                                <FichaDato label="Pen. por Min. Tarde">{moneyValue("penalidad_minuto")}</FichaDato>
                                <FichaDato label="Bono Puntualidad">{moneyValue("bono_puntualidad")}</FichaDato>
                                <FichaDato label="Cuenta Principal">
                                    {principal
                                        ? [principal.bancoNombre, principal.numeroCuenta].filter(Boolean).join(" · ")
                                        : isLoading
                                          ? "Cargando…"
                                          : loadError
                                            ? "No disponible"
                                            : "—"}
                                </FichaDato>
                                <FichaDato label="Fecha de Cese">{formatDate(colaborador.fechaCese)}</FichaDato>
                                <FichaDato label="Motivo de Cese" wide>
                                    {colaborador.motivoCese || "—"}
                                </FichaDato>
                            </dl>
                            {loadError && (
                                <div className="flex flex-wrap items-center gap-2">
                                    <AlertMessage tone="error">{loadError}</AlertMessage>
                                    <Button size="sm" color="primary" iconLeading={RefreshCw01} onClick={() => void loadDetails()}>
                                        Reintentar
                                    </Button>
                                </div>
                            )}
                            <section aria-labelledby="ficha-cuentas-title" className="border-t border-secondary pt-5">
                                <h3 id="ficha-cuentas-title" className="mb-3 text-xs font-medium text-tertiary md:sr-only">
                                    Cuentas para Depósito
                                </h3>
                                <div aria-hidden="true" className="hidden grid-cols-3 gap-x-6 border-b border-secondary pb-2 text-xs text-tertiary md:grid">
                                    <span>Cuentas para Depósito</span>
                                    <span>Tipo</span>
                                    <span>Nro. de Cuenta</span>
                                </div>
                                {isLoading ? (
                                    <p role="status" className="py-3 text-sm text-tertiary">
                                        Cargando cuentas…
                                    </p>
                                ) : loadError ? (
                                    <p className="py-3 text-sm text-tertiary">Consulta no disponible.</p>
                                ) : accounts.length === 0 ? (
                                    <p className="py-3 text-sm text-tertiary">No existen cuentas de pago registradas.</p>
                                ) : (
                                    <ul className="divide-y divide-secondary">
                                        {accounts.map((account) => (
                                            <li
                                                key={account.id}
                                                className="grid grid-cols-2 items-start gap-x-6 gap-y-3 py-3 text-sm font-medium text-primary md:grid-cols-3"
                                            >
                                                <div className="flex min-w-0 flex-wrap items-center gap-2">
                                                    <span className="break-words">{account.bancoNombre}</span>
                                                    {account.esPrincipal && <StatusBadge>Principal</StatusBadge>}
                                                </div>
                                                <div className="min-w-0">
                                                    <span className="block text-xs font-normal text-tertiary md:sr-only">Tipo</span>
                                                    {humanize(account.tipoCuenta)}
                                                </div>
                                                <div className="min-w-0">
                                                    <span className="block text-xs font-normal text-tertiary md:sr-only">Nro. de Cuenta</span>
                                                    <div className="flex items-start gap-1">
                                                        <span className="min-w-0 font-mono text-xs break-all tabular-nums">{account.numeroCuenta || "—"}</span>
                                                        {canCopyAccount(account.numeroCuenta) && (
                                                            <ButtonUtility
                                                                size="xs"
                                                                color="tertiary"
                                                                icon={Copy01}
                                                                tooltip="Copiar número de cuenta"
                                                                aria-label={"Copiar cuenta " + account.bancoNombre}
                                                                className={compensationTableActionClass}
                                                                onClick={() => void copyAccount(account.numeroCuenta)}
                                                            />
                                                        )}
                                                    </div>
                                                </div>
                                            </li>
                                        ))}
                                    </ul>
                                )}
                            </section>
                        </div>
                    </motion.div>
                </CompensacionSurface>
            )}
        </AnimatePresence>
    );
};
