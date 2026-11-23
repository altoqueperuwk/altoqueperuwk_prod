import type { ReactNode } from "react";
import { motion } from "motion/react";
import { Avatar } from "@/components/base/avatar/avatar";
import { Button } from "@/components/base/buttons/button";
import { StatusBadge } from "@/components/shared/status-badge";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import type { Colaborador } from "./colaboradores.types";

const money = new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" });
const labels: Record<string, string> = {
    SIN_ASIGNACION: "Sin asignación",
    ASIGNACION_INACTIVA: "Asignación inactiva",
    SIN_MATRIZ_PUBLICADA: "Configuración pendiente",
    SIN_REGLA_SUELDO: "Sueldo por definir",
    DATOS_RESTRINGIDOS: "Información restringida",
    REFERENCIA_MATRIZ: "Referencia de configuración",
};
const referenceAmount = (item: Colaborador, code: string, calculation: string) => {
    if (!item.ficha?.permisos.puedeVerCompensacion) return "Restringido";
    const rule = item.ficha.compensacion.reglasReferencia.find((value) => value.codigo === code);
    if (!rule) return "No configurado";
    if (rule.tipo_calculo !== calculation) return "Ver condiciones en ficha";
    if (rule.monto === null || rule.monto === undefined || rule.monto === "") return "Por definir";
    const value = Number(rule.monto);
    return Number.isFinite(value) ? `${money.format(value)}${calculation === "POR_MINUTO" ? " / min" : ""}` : "Por definir";
};
const Field = ({ label, value }: { label: string; value: ReactNode }) => (
    <div className="min-w-0">
        <dt className="text-xs text-tertiary">{label}</dt>
        <dd className="mt-1 text-sm font-semibold break-words text-primary">{value}</dd>
    </div>
);

export const ColaboradorCard = ({ item, onDetail, onEdit }: { item: Colaborador; onDetail: () => void; onEdit: () => void }) => {
    const { isAdvisor, isResolving, isFacturacion, isStoreManager } = useCompensacionPerfil();
    const readOnly = isAdvisor || isResolving || isFacturacion || isStoreManager;
    const ficha = item.ficha;
    const initials = item.nombreCompleto
        .trim()
        .split(/\s+/)
        .slice(0, 2)
        .map((word) => word[0])
        .join("")
        .toUpperCase();
    const salary = ficha?.permisos.puedeVerCompensacion
        ? ficha.compensacion.sueldoMensualReferencia !== null
            ? money.format(ficha.compensacion.sueldoMensualReferencia)
            : labels[ficha.compensacion.estado] || "Ver regla de sueldo"
        : "Restringido";
    const days: Record<number, string> = { 0: "Dom", 1: "Lun", 2: "Mar", 3: "Mié", 4: "Jue", 5: "Vie", 6: "Sáb", 7: "Dom" };
    return (
        <motion.article
            initial={{ opacity: 0, y: 8 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ duration: 0.2 }}
            aria-label={`Ficha de ${item.nombreCompleto}`}
            className="flex min-w-0 flex-col rounded-2xl border border-secondary bg-primary p-5 shadow-xs"
        >
            <header className="flex items-start gap-3 border-b border-secondary pb-4">
                <Avatar size="md" initials={initials} alt={item.nombreCompleto} />
                <div className="min-w-0 flex-1">
                    <h2 className="text-sm font-semibold break-words text-primary">{item.nombreCompleto}</h2>
                    <p className="mt-1 text-xs text-tertiary">
                        {item.tipoDocumento} {item.numeroDocumento}
                    </p>
                </div>
                <CompensacionEstado dominio="personal" valor={item.estadoNombre} />
            </header>
            <section className="border-b border-secondary py-4">
                <h3 className="mb-3 text-sm font-semibold text-primary">Información laboral</h3>
                <dl className="grid gap-4 sm:grid-cols-2">
                    <Field label="Cargo" value={item.asignacion?.cargoNombre || "Sin asignación"} />
                    <Field label="Sede actual" value={item.asignacion?.sucursalNombre || "Sin sede asignada"} />
                    <Field label="Usuario del sistema" value={item.usuarioUsername || "Sin vínculo"} />
                    <Field
                        label="Ingreso"
                        value={
                            item.fechaIngreso ? (
                                <CompensacionFechaCell value={`${item.fechaIngreso.slice(0, 10)}T12:00:00-05:00`} includeTime={false} />
                            ) : (
                                "Sin fecha"
                            )
                        }
                    />
                </dl>
            </section>
            <section className="border-b border-secondary py-4">
                <h3 className="mb-3 text-sm font-semibold text-primary">Compensación</h3>
                <dl className="grid gap-4 sm:grid-cols-2">
                    <Field label="Sueldo mensual" value={salary} />
                    <Field label="Pen. por Min. Tarde" value={referenceAmount(item, "PENALIDAD_TARDANZA", "POR_MINUTO")} />
                    <Field label="Bono de puntualidad" value={referenceAmount(item, "BONO_PUNTUALIDAD", "FIJO")} />
                    <Field label="Bono por cuadre" value={referenceAmount(item, "BONO_CUADRE_PERFECTO", "FIJO")} />
                </dl>
                <p className="mt-3 text-xs text-tertiary">Montos de referencia; no representan el pago liquidado.</p>
                {ficha?.permisos.puedeVerCompensacion && ficha.compensacion.requiereRevisionExcepcion && (
                    <p className="mt-2 text-xs text-warning-primary">Tiene una excepción vigente. Revisar antes de liquidar.</p>
                )}
            </section>
            <section className="py-4">
                <h3 className="mb-3 text-sm font-semibold text-primary">Jornada</h3>
                <dl className="grid gap-4 sm:grid-cols-2">
                    <Field label="Jornada" value={ficha?.jornada?.nombre || item.asignacion?.jornadaNombre || "Sin jornada asignada"} />
                    <Field
                        label="Horario configurado"
                        value={
                            ficha?.jornada?.codigo === "VIRTUAL_PAGOS_DESCANSO_JUEVES"
                                ? "Sin marcación obligatoria"
                                : ficha?.jornada
                                  ? `${ficha.jornada.horaEntrada.slice(0, 5)} a ${ficha.jornada.horaSalida.slice(0, 5)}${ficha.jornada.cruzaMedianoche ? " · Cruza medianoche" : ""}`
                                  : "No disponible"
                        }
                    />
                </dl>
                {ficha?.jornada && (
                    <p className="mt-3 text-xs text-tertiary">
                        {ficha.jornada.diasSemana.map((day) => days[day] || String(day)).join(" · ")} · Tolerancia {ficha.jornada.minutosTolerancia} min ·
                        Refrigerio {ficha.jornada.minutosDescanso} min
                    </p>
                )}
            </section>
            <section className="mb-5 rounded-xl border border-secondary bg-secondary p-4">
                <div className="flex flex-wrap items-center justify-between gap-2">
                    <h3 className="text-sm font-semibold text-primary">Cuentas para depósito</h3>
                    <StatusBadge>{ficha ? `${ficha.cuentasDeposito.total} cuentas` : "No disponible"}</StatusBadge>
                </div>
                {ficha?.cuentasDeposito.items.length ? (
                    <ul className="mt-3 space-y-2">
                        {ficha.cuentasDeposito.items.map((account) => (
                            <li key={account.id} className="flex flex-wrap justify-between gap-1 border-t border-secondary pt-2 text-xs">
                                <span className="text-tertiary">
                                    {account.bancoNombre} · {account.tipoCuenta}
                                    {account.esPrincipal ? " · Principal" : ""}
                                </span>
                                <span className="font-medium break-all text-primary">{account.numeroCuenta}</span>
                            </li>
                        ))}
                    </ul>
                ) : (
                    <p className="mt-3 text-xs text-tertiary">{ficha ? "Sin cuentas vigentes registradas." : "Información de cuentas no disponible."}</p>
                )}
            </section>
            <footer className="mt-auto flex flex-wrap justify-end gap-2 border-t border-secondary pt-4">
                {ficha?.permisos.puedeVerFicha && (readOnly || !ficha.permisos.puedeEditarFicha) && (
                    <Button size="sm" color="secondary" aria-label="Ver ficha" onClick={onDetail}>
                        Ver ficha
                    </Button>
                )}
                {!readOnly && ficha?.permisos.puedeEditarFicha && (
                    <Button size="sm" color="primary" aria-label="Editar colaborador" onClick={onEdit}>
                        Ver / Editar
                    </Button>
                )}
            </footer>
        </motion.article>
    );
};
