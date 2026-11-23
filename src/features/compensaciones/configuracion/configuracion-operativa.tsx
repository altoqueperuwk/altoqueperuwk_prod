import { useEffect, useMemo, useRef, useState } from "react";
import { Coins01, Plus, RefreshCw01, Save01, Target04, Users01 } from "@untitledui/icons";
import { motion } from "motion/react";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { useAlert } from "@/components/shared/alert-center";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { agruparCuotas, esCuotaCalidad } from "./configuracion-cuota";
import { prepararCambiosParametros } from "./configuracion-parametros";
import { ConfiguracionSectionHeading, type ConfigurationSection, configurationSections } from "./configuracion-section-heading";
import { configuracionService } from "./configuracion.service";
import type { Cargo, Concepto, Jornada, MetaSede, PenalidadTipo, PlanVersion, Regla } from "./configuracion.types";

interface Props {
    version: PlanVersion | null;
    concepts: Concepto[];
    cargos: Cargo[];
    jornadas: Jornada[];
    rules: Regla[];
    goals: MetaSede[];
    penalties: PenalidadTipo[];
    isLoading: boolean;
    onChanged: () => void;
    onNewGoal?: () => void;
    onDirtyChange?: (dirty: boolean) => void;
}

const primaryCodes = new Set(["SUELDO_BASE", "PENALIDAD_TARDANZA", "BONO_PUNTUALIDAD", "BONO_CUADRE_PERFECTO"]);
// Unidades que no llevan prefijo monetario en el campo.
const plainUnits = ["UNIDAD", "PUNTO", "min"];
const calculationUnits: Record<string, string> = { POR_MINUTO: "/ min", POR_HORA: "/ hora", POR_DIA: "/ día", POR_UNIDAD: "/ unidad" };
const humanize = (value: string) =>
    value
        .toLocaleLowerCase("es-PE")
        .replaceAll("_", " ")
        .replace(/^./, (letter) => letter.toLocaleUpperCase("es-PE"));

export const ConfiguracionOperativa = ({
    version,
    concepts,
    cargos,
    jornadas,
    rules,
    goals,
    penalties,
    isLoading,
    onChanged,
    onNewGoal,
    onDirtyChange,
}: Props) => {
    const notify = useAlert();
    const [values, setValues] = useState<Record<string, string>>({});
    const [initialValues, setInitialValues] = useState<Record<string, string>>({});
    const [isSaving, setIsSaving] = useState(false);
    const saving = useRef(false);
    const session = useRef(0);
    useEffect(() => {
        saving.current = false;
        setIsSaving(false);
        return () => {
            session.current++;
        };
    }, [version?.id]);
    const [bonusCargo, setBonusCargo] = useState("ATENCION_CLIENTE");
    const [penaltyCargo, setPenaltyCargo] = useState("ATENCION_CLIENTE");
    const conceptCode = useMemo(() => new Map(concepts.map((item) => [item.id, item.codigo])), [concepts]);
    const conceptName = useMemo(() => new Map(concepts.map((item) => [item.id, item.nombre])), [concepts]);
    const versionRules = useMemo(() => rules.filter((item) => item.idPlanVersion === version?.id), [rules, version?.id]);
    const versionGoals = useMemo(() => goals.filter((item) => item.idPlanVersion === version?.id), [goals, version?.id]);
    const monetaryGoals = useMemo(() => versionGoals.filter((item) => !esCuotaCalidad(item)), [versionGoals]);
    const versionQuotas = useMemo(() => agruparCuotas(versionGoals), [versionGoals]);
    const versionPenalties = useMemo(() => penalties.filter((item) => item.idPlanVersion === version?.id), [penalties, version?.id]);
    const activeCargos = useMemo(() => cargos.filter((item) => item.estado.toUpperCase() === "ACTIVO"), [cargos]);
    const editable = version?.estado === "BORRADOR";
    const disabled = !editable || isLoading || isSaving;

    useEffect(() => {
        const next: Record<string, string> = {};
        versionRules.forEach((item) => {
            next[`rule-${item.id}`] = String(item.tipoCalculo === "PORCENTAJE" ? (item.porcentaje ?? "") : (item.monto ?? ""));
        });
        versionGoals.forEach((item) => {
            next[`goal-${item.id}`] = String(item.valorMeta);
        });
        jornadas.forEach((item) => {
            next[`journey-${item.id}-entry`] = item.horaEntrada;
            next[`journey-${item.id}-exit`] = item.horaSalida;
            next[`journey-${item.id}-tolerance`] = String(item.minutosTolerancia);
            next[`journey-${item.id}-break`] = String(item.minutosDescanso);
        });
        versionPenalties.forEach((item) => {
            next[`penalty-${item.id}`] = String(item.montoReferencia);
        });
        cargos.forEach((item) => {
            if (item.minutosTolerancia != null) next[`cargotol-${item.id}`] = String(item.minutosTolerancia);
        });
        setValues(next);
        setInitialValues(next);
    }, [cargos, jornadas, versionGoals, versionPenalties, versionRules]);

    const changed = (key: string) => values[key] !== initialValues[key];
    const setValue = (key: string, value: string) => setValues((current) => ({ ...current, [key]: value }));
    const hasChanges = Object.keys(values).some(changed);
    useEffect(() => {
        onDirtyChange?.(hasChanges || isSaving);
    }, [hasChanges, isSaving, onDirtyChange]);
    const ruleCode = (item: Regla) => conceptCode.get(item.idConcepto) ?? "";
    const ruleFor = (cargoId: number, code: string) => versionRules.find((item) => item.idCargo === cargoId && ruleCode(item) === code);
    const valueInput = (key: string, label: string, unit = "S/", showLabel = true) => (
        <div className="relative min-w-0">
            <Input
                label={showLabel ? label : undefined}
                aria-label={showLabel ? undefined : `${label} (${unit})`}
                size="sm"
                type="number"
                value={values[key] ?? ""}
                onChange={(value) => setValue(key, value)}
                isDisabled={!editable || isSaving || isLoading}
                inputClassName={`${unit === "%" || plainUnits.includes(unit) ? "pr-16" : "pl-12 pr-16"} font-semibold`}
            />
            <span
                aria-hidden="true"
                className={`pointer-events-none absolute bottom-2.5 text-xs font-medium text-tertiary ${unit === "%" ? "right-3" : "left-3"}`}
            >
                {unit === "%" ? "%" : plainUnits.includes(unit) ? "" : "S/"}
            </span>
            {unit !== "S/" && unit !== "%" && (
                <span aria-hidden="true" className="pointer-events-none absolute right-3 bottom-2.5 text-xs text-tertiary">
                    {unit}
                </span>
            )}
        </div>
    );
    const renderRule = (item: Regla, label: string, showLabel = true) => {
        if (item.tipoCalculo === "FORMULA" || item.configuracion.metodo_extra === "RECARGO_TRAMOS") {
            const config = item.configuracion;
            return (
                <div className="space-y-1 text-sm text-secondary">
                    {showLabel && <p className="font-medium text-primary">{label}</p>}
                    <p>
                        {config.metodo_extra === "RECARGO_TRAMOS"
                            ? config.limite_primer_tramo != null && config.recargo_primero != null && config.recargo_siguiente != null
                                ? `Primeros ${Number(config.limite_primer_tramo)} min: +${Number(config.recargo_primero)}%; siguientes: +${Number(config.recargo_siguiente)}%.`
                                : "Recargos por tramos según la configuración registrada."
                            : "Calculado según condiciones de la regla."}
                    </p>
                </div>
            );
        }
        return valueInput(`rule-${item.id}`, label, item.tipoCalculo === "PORCENTAJE" ? "%" : (calculationUnits[item.tipoCalculo] ?? "S/"), showLabel);
    };

    const saveAll = async () => {
        if (!editable || saving.current || isLoading) return;
        saving.current = true;
        const current = session.current;
        setIsSaving(true);
        try {
            const changes = prepararCambiosParametros(values, initialValues);
            const result = await configuracionService.saveParameters(version!.id, changes);
            if (current !== session.current) return;
            notify(
                "success",
                result.tarifas_desde
                    ? `Guardado. Tarifas desde ${new Intl.DateTimeFormat("es-PE").format(new Date(`${result.tarifas_desde}T12:00:00`))}.`
                    : "Configuración guardada correctamente",
            );
            onChanged();
        } catch (error) {
            if (current !== session.current) return;
            const message = error && typeof error === "object" && "message" in error ? String(error.message) : "No fue posible guardar la configuración";
            notify("error", message);
        } finally {
            saving.current = false;
            if (current === session.current) setIsSaving(false);
        }
    };

    const parameterRules = [
        { code: "COMISION_REGISTRO_EFECTIVIZACION", label: "Registro válido" },
        { code: "COMISION_LLAMADA", label: "Llamada aprobada" },
        { code: "COMISION_CALIFICACION_PRESENCIAL", label: "Calificación aprobada" },
        { code: "BONO_SEGURIDAD_TARJETA", label: "Tarjeta errónea aprobada" },
    ].map((entry) => ({
        ...entry,
        rule: versionRules.find(
            (item) => item.idCargo === activeCargos.find((cargo) => cargo.codigo === "ATENCION_CLIENTE")?.id && ruleCode(item) === entry.code,
        ),
    }));
    const jefe = activeCargos.find((cargo) => cargo.codigo === "JEFE_TIENDA");
    const leadershipCodes = ["BONO_META_SEDE", "BONO_INNOVACION", "BONO_REGISTRO_PRESENCIAL", "BONO_LIDERAZGO"];
    const leadershipRules = jefe ? versionRules.filter((item) => item.idCargo === jefe.id && leadershipCodes.includes(ruleCode(item))) : [];
    const quickRuleIds = new Set([...parameterRules.flatMap(({ rule }) => (rule ? [rule.id] : [])), ...leadershipRules.map((item) => item.id)]);
    const cargoOptions = [
        { id: "ALL", label: "Todos los cargos" },
        { id: "GENERAL", label: "Reglas generales" },
        ...activeCargos.map((cargo) => ({ id: cargo.codigo, label: cargo.nombre })),
    ];
    const matchesCargo = (idCargo: number | null, code: string) =>
        code === "ALL" || (code === "GENERAL" ? idCargo === null : idCargo === activeCargos.find((cargo) => cargo.codigo === code)?.id);
    const bonusRules = versionRules.filter(
        (item) => !primaryCodes.has(ruleCode(item)) && !quickRuleIds.has(item.id) && ["BONO", "COMISION"].includes(item.categoria),
    );
    const visibleBonuses = bonusRules.filter((item) => matchesCargo(item.idCargo, bonusCargo));
    const visiblePenalties = versionPenalties.filter((item) => matchesCargo(item.idCargo, penaltyCargo));
    const columns = [
        { code: "SUELDO_BASE", label: "Sueldo base" },
        { code: "PENALIDAD_TARDANZA", label: "Penalidad por tardanza" },
        { code: "BONO_PUNTUALIDAD", label: "Bono de puntualidad" },
        { code: "BONO_CUADRE_PERFECTO", label: "Bono por cuadre" },
    ];
    const dayNames = ["", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom"];

    return (
        <div className="space-y-5 pb-4">
            <div className="flex flex-col justify-between gap-3 sm:flex-row sm:items-end">
                <div>
                    <CompensacionHeading section="configuracion" title="Configuración y Reglas" />
                    <p className="mt-2 text-xs text-tertiary">
                        Los pagos anteriores y los meses cerrados se conservan. La vigencia de los cambios se confirma al guardar.
                    </p>
                </div>
            </div>

            <div className="grid gap-4 sm:grid-cols-3" aria-label="Resumen de parámetros">
                {[
                    { title: "Reglas de Pago", value: versionRules.length, icon: Coins01 },
                    { title: "Cargos Activos", value: activeCargos.length, icon: Users01 },
                    { title: "Metas por Sede", value: monetaryGoals.length, icon: Target04 },
                ].map(({ title, value, icon: Icon }) => (
                    <section key={title} className="min-w-0 rounded-2xl border border-secondary bg-secondary">
                        <h2 className="flex items-center justify-between px-4 pt-3 pb-5 text-xs font-medium text-tertiary">
                            {title}
                            <Icon className="size-4" aria-hidden="true" />
                        </h2>
                        <div className="relative -mx-px -mt-2 -mb-px rounded-xl border border-secondary bg-primary p-4 shadow-xs">
                            <p className="text-display-xs font-semibold text-primary tabular-nums">{isLoading ? "—" : value}</p>
                            <p className="text-xs text-tertiary">Configuración {editable ? "en edición" : "de consulta"}</p>
                        </div>
                    </section>
                ))}
            </div>

            <nav aria-label="Secciones de configuración" className="flex flex-wrap gap-2 rounded-xl border border-secondary bg-secondary p-3">
                {(Object.keys(configurationSections) as ConfigurationSection[]).map((section) => {
                    const { label, icon: Icon, color } = configurationSections[section];
                    return (
                        <a
                            key={section}
                            href={`#config-${section}`}
                            className={`inline-flex items-center gap-2 rounded-lg px-3 py-2 text-xs font-semibold ring-1 transition-opacity ring-inset hover:opacity-80 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-brand ${color}`}
                        >
                            <Icon className="size-4" aria-hidden="true" />
                            {label}
                        </a>
                    );
                })}
            </nav>

            {!editable && !isLoading && (
                <div className="border-warning rounded-lg border bg-warning-secondary p-3 text-sm text-warning-primary">
                    Solo lectura. Habilita la edición para ajustar los parámetros.
                </div>
            )}
            {isLoading && (
                <div className="flex items-center gap-2 rounded-xl border border-secondary bg-primary p-4 text-sm text-tertiary">
                    <RefreshCw01 className="size-4 animate-spin" /> Cargando configuración...
                </div>
            )}

            <motion.section
                initial={{ opacity: 0, y: 8 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ duration: 0.2 }}
                id="config-pagos"
                className="min-w-0 scroll-mt-6 rounded-2xl border border-secondary bg-secondary"
            >
                <ConfiguracionSectionHeading
                    section="pagos"
                    title="Parámetros Generales de Pago"
                    description="Tarifas por actividad aprobada de Atención al Cliente."
                />
                <div className="relative -mx-px -mt-2 -mb-px grid gap-4 rounded-xl border border-secondary bg-primary p-4 sm:grid-cols-2 xl:grid-cols-4">
                    {parameterRules.map(({ code, label, rule }) => (
                        <div key={code} className="rounded-xl border border-secondary bg-secondary p-3">
                            {rule ? (
                                renderRule(rule, label)
                            ) : (
                                <div className="rounded-lg border border-secondary p-3">
                                    <p className="text-xs font-medium text-secondary">{label}</p>
                                    <p className="mt-2 text-sm text-quaternary">Sin configurar</p>
                                </div>
                            )}
                        </div>
                    ))}
                </div>
            </motion.section>

            <div className="@container">
                <div className="grid grid-cols-1 items-start gap-5 @min-[880px]:grid-cols-2">
                    <motion.section
                        initial={{ opacity: 0, y: 8 }}
                        animate={{ opacity: 1, y: 0 }}
                        transition={{ duration: 0.2, delay: 0.03 }}
                        id="config-bonos"
                        className="min-w-0 scroll-mt-6 rounded-2xl border border-secondary bg-secondary"
                    >
                        <ConfiguracionSectionHeading
                            section="bonos"
                            title="Bonos de Jefatura y SafetyPay"
                            description="Bonos por gestión y cumplimiento de metas."
                        />
                        <div className="relative -mx-px -mt-2 -mb-px grid gap-4 rounded-xl border border-secondary bg-primary p-4 @min-[400px]:grid-cols-2">
                            {leadershipRules.map((item) => (
                                <div key={item.id} className="rounded-xl border border-secondary bg-secondary p-3">
                                    {renderRule(item, conceptName.get(item.idConcepto) ?? humanize(ruleCode(item)))}
                                </div>
                            ))}
                            {!leadershipRules.length && <p className="text-sm text-tertiary">No hay bonos de jefatura configurados.</p>}
                        </div>
                    </motion.section>

                    <motion.section
                        initial={{ opacity: 0, y: 8 }}
                        animate={{ opacity: 1, y: 0 }}
                        transition={{ duration: 0.2, delay: 0.06 }}
                        id="config-metas"
                        className="min-w-0 scroll-mt-6 rounded-2xl border border-secondary bg-secondary"
                    >
                        <ConfiguracionSectionHeading
                            section="metas"
                            title="Metas SafetyPay por Sede"
                            description="Las operaciones pagadas determinan el bono compartido."
                        />
                        {onNewGoal && (
                            <Button
                                className="mt-3"
                                size="sm"
                                color="secondary"
                                iconLeading={Plus}
                                isDisabled={!editable || isLoading || hasChanges}
                                onClick={onNewGoal}
                            >
                                Nueva Meta Mensual
                            </Button>
                        )}
                        <div className="relative -mx-px -mt-2 -mb-px grid gap-4 rounded-xl border border-secondary bg-primary p-4 @min-[400px]:grid-cols-2">
                            {monetaryGoals.map((item) => (
                                <div key={item.id} className="rounded-xl border border-secondary bg-secondary p-3">
                                    {valueInput(
                                        `goal-${item.id}`,
                                        `${item.sucursalNombre} · ${item.periodo.slice(0, 7)}`,
                                        item.unidad === "PEN" || item.unidad === "MONTO" || item.unidad === "SOLES"
                                            ? "S/"
                                            : item.unidad === "PORCENTAJE"
                                              ? "%"
                                              : item.unidad,
                                    )}
                                </div>
                            ))}
                            {!monetaryGoals.length && <p className="text-sm text-tertiary">No hay metas configuradas.</p>}
                        </div>
                        <p className="p-4 text-xs text-tertiary">Sin una meta nueva, se mantiene la última. El reparto se calcula en Liquidaciones.</p>
                        <div className="px-4 pb-1">
                            <h3 className="text-xs font-medium text-tertiary">Cuota Diaria de Calidad por Sede</h3>
                            <p className="mt-1 text-xs text-tertiary">
                                Control informativo de Jefatura. No decide el bono de Meta de Sede; sin cuota nueva se mantiene la última.
                            </p>
                        </div>
                        <div className="relative -mx-px mt-2 -mb-px grid gap-4 rounded-xl border border-secondary bg-primary p-4 @min-[400px]:grid-cols-2">
                            {versionQuotas.map((item) => (
                                <div key={item.clave} className="space-y-3 rounded-xl border border-secondary bg-secondary p-3">
                                    <p className="text-xs font-medium text-secondary">
                                        {item.sucursalNombre} · {item.periodo}
                                    </p>
                                    {item.mensajes ? (
                                        valueInput(`goal-${item.mensajes.id}`, "Mensajes por día", "UNIDAD")
                                    ) : (
                                        <p className="text-sm text-quaternary">Mensajes por día sin configurar</p>
                                    )}
                                    {item.respuestas ? (
                                        valueInput(`goal-${item.respuestas.id}`, "Respuestas por día", "UNIDAD")
                                    ) : (
                                        <p className="text-sm text-quaternary">Respuestas por día sin configurar</p>
                                    )}
                                </div>
                            ))}
                            {!versionQuotas.length && <p className="text-sm text-tertiary">No hay cuotas diarias configuradas.</p>}
                        </div>
                    </motion.section>
                </div>
            </div>

            <section id="config-cargos" className="min-w-0 scroll-mt-6 rounded-2xl border border-secondary bg-secondary">
                <div>
                    <ConfiguracionSectionHeading
                        section="cargos"
                        title="Valores por Cargo"
                        description="Valores base. Los sueldos personalizados se conservan."
                    />
                </div>
                <div
                    className="relative -mx-px -mt-2 -mb-px overflow-x-auto overscroll-x-contain rounded-xl border border-secondary bg-primary outline-hidden focus-visible:ring-2 focus-visible:ring-brand"
                    tabIndex={0}
                    role="region"
                    aria-label="Valores por Cargo: tabla desplazable"
                >
                    <table className="w-full min-w-[1050px] border-collapse text-left">
                        <thead className="sticky top-0 z-10 bg-secondary">
                            <tr>
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Cargo</th>
                                {columns.map((column) => (
                                    <th key={column.code} className="px-3 py-2 text-xs font-medium text-secondary">
                                        {column.label}
                                    </th>
                                ))}
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Tolerancia de tardanza</th>
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Notas</th>
                            </tr>
                        </thead>
                        <tbody>
                            {activeCargos.map((cargo) => (
                                <tr key={cargo.id} className="border-t border-secondary">
                                    <td className="px-3 py-3 text-xs font-semibold whitespace-nowrap text-primary">{cargo.nombre}</td>
                                    {columns.map((column) => {
                                        const item = ruleFor(cargo.id, column.code);
                                        return (
                                            <td key={column.code} className="w-52 px-3 py-2">
                                                {item ? (
                                                    renderRule(item, `${column.label} para ${cargo.nombre}`, false)
                                                ) : (
                                                    <span className="text-sm text-quaternary">—</span>
                                                )}
                                            </td>
                                        );
                                    })}
                                    <td className="w-44 px-3 py-2">
                                        {`cargotol-${cargo.id}` in values ? (
                                            valueInput(`cargotol-${cargo.id}`, `Tolerancia de tardanza para ${cargo.nombre}`, "min", false)
                                        ) : (
                                            <span className="text-xs text-tertiary">Usa la jornada</span>
                                        )}
                                    </td>
                                    <td className="px-3 py-3 text-xs whitespace-nowrap text-tertiary">
                                        {cargo.codigo === "ASISTENTE_VIRTUAL_PAGOS" ? "Sin marcación" : "Respeta sueldo personal"}
                                    </td>
                                </tr>
                            ))}
                            {!activeCargos.length && (
                                <tr>
                                    <td colSpan={7} className="p-4 text-xs text-tertiary">
                                        No hay cargos activos configurados.
                                    </td>
                                </tr>
                            )}
                        </tbody>
                    </table>
                </div>
            </section>

            <section className="min-w-0 scroll-mt-6 rounded-2xl border border-secondary bg-secondary">
                <h2 className="px-4 pt-3 pb-5 text-xs font-medium text-tertiary">Bonos por Cargo</h2>
                <div className="relative -mx-px -mt-2 mb-2 flex flex-wrap items-end justify-between gap-3 rounded-t-xl border border-secondary bg-primary p-4">
                    <p className="text-sm text-secondary">Bonos adicionales del cargo seleccionado.</p>
                    <Select
                        label="Cargo de bonos"
                        size="sm"
                        className="w-64"
                        items={cargoOptions}
                        selectedKey={bonusCargo}
                        onSelectionChange={(key) => setBonusCargo(String(key))}
                    >
                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                    </Select>
                </div>
                <div
                    className="relative -mx-px -mt-2 -mb-px overflow-x-auto overscroll-x-contain rounded-xl border border-secondary bg-primary outline-hidden focus-visible:ring-2 focus-visible:ring-brand"
                    tabIndex={0}
                    role="region"
                    aria-label="Bonos por cargo: tabla desplazable"
                >
                    <table className="w-full min-w-[850px] border-collapse text-left">
                        <thead className="sticky top-0 z-10 bg-secondary">
                            <tr>
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Cargo</th>
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Concepto</th>
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Valor</th>
                            </tr>
                        </thead>
                        <tbody>
                            {visibleBonuses.map((item) => (
                                <tr key={item.id} className="border-t border-secondary">
                                    <td className="px-3 py-2 text-xs whitespace-nowrap text-primary">{item.cargoNombre || "General"}</td>
                                    <td className="px-3 py-2 text-xs text-primary">{conceptName.get(item.idConcepto) ?? item.conceptoNombre}</td>
                                    <td className="w-56 px-3 py-2">
                                        {renderRule(item, `${item.conceptoNombre} para ${item.cargoNombre || "General"}`, false)}
                                    </td>
                                </tr>
                            ))}
                            {!visibleBonuses.length && (
                                <tr>
                                    <td colSpan={3} className="p-4 text-sm text-tertiary">
                                        No hay bonos adicionales para este cargo.
                                    </td>
                                </tr>
                            )}
                        </tbody>
                    </table>
                </div>
            </section>

            <section id="config-jornadas" className="min-w-0 scroll-mt-6 rounded-2xl border border-secondary bg-secondary">
                <h2 className="px-4 pt-3 pb-5 text-xs font-medium text-tertiary">Jornadas y Asistencia</h2>
                <div className="relative -mx-px -mt-2 -mb-px space-y-3 rounded-xl border border-secondary bg-primary p-4">
                    <p className="text-xs text-tertiary">
                        Horarios, tolerancia y refrigerio. La tolerancia de tardanza se define por cargo en Valores por Cargo; la de la jornada solo se usa si
                        el cargo no la tiene.
                    </p>
                    {!jornadas.length && <p className="text-sm text-tertiary">No hay jornadas configuradas.</p>}
                    {jornadas.map((item) => (
                        <div
                            key={item.id}
                            className="grid gap-3 rounded-lg border border-secondary p-3 sm:grid-cols-2 xl:grid-cols-[minmax(180px,1.4fr)_1fr_1fr_1fr_1fr]"
                        >
                            <div>
                                <p className="text-sm font-semibold text-primary">{item.nombre}</p>
                                <p className="mt-1 text-xs text-tertiary">{item.diasSemana.map((day) => dayNames[day]).join(", ")}</p>
                            </div>
                            <Input
                                label="Entrada"
                                size="sm"
                                type="time"
                                value={values[`journey-${item.id}-entry`] ?? ""}
                                onChange={(value) => setValue(`journey-${item.id}-entry`, value)}
                                isDisabled={disabled}
                            />
                            <Input
                                label="Salida"
                                size="sm"
                                type="time"
                                value={values[`journey-${item.id}-exit`] ?? ""}
                                onChange={(value) => setValue(`journey-${item.id}-exit`, value)}
                                isDisabled={disabled}
                            />
                            <Input
                                label="Tolerancia (min)"
                                size="sm"
                                type="number"
                                value={values[`journey-${item.id}-tolerance`] ?? ""}
                                onChange={(value) => setValue(`journey-${item.id}-tolerance`, value)}
                                isDisabled={disabled}
                            />
                            <Input
                                label="Refrigerio (min)"
                                size="sm"
                                type="number"
                                value={values[`journey-${item.id}-break`] ?? ""}
                                onChange={(value) => setValue(`journey-${item.id}-break`, value)}
                                isDisabled={disabled}
                            />
                        </div>
                    ))}
                </div>
            </section>

            <section id="config-penalidades" className="min-w-0 scroll-mt-6 rounded-2xl border border-secondary bg-secondary">
                <div className="flex flex-wrap items-end justify-between gap-3 px-4 pt-3 pb-5">
                    <div>
                        <ConfiguracionSectionHeading
                            section="penalidades"
                            inset={false}
                            title="Penalidades por Cargo"
                            description="Importes para nuevas incidencias. Las anteriores no cambian."
                        />
                    </div>
                    <Select
                        label="Cargo de penalidades"
                        size="sm"
                        className="w-64"
                        items={cargoOptions}
                        selectedKey={penaltyCargo}
                        onSelectionChange={(key) => setPenaltyCargo(String(key))}
                    >
                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                    </Select>
                </div>
                <div
                    className="relative -mx-px -mt-2 -mb-px overflow-x-auto overscroll-x-contain rounded-xl border border-secondary bg-primary outline-hidden focus-visible:ring-2 focus-visible:ring-brand"
                    tabIndex={0}
                    role="region"
                    aria-label="Penalidades: tabla desplazable"
                >
                    <table className="w-full min-w-[950px] border-collapse text-left">
                        <thead className="sticky top-0 z-10 bg-secondary">
                            <tr>
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Concepto</th>
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Cargo</th>
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Valor</th>
                                <th className="px-3 py-2 text-xs font-medium text-secondary">Detalle</th>
                            </tr>
                        </thead>
                        <tbody>
                            {visiblePenalties.map((item) => (
                                <tr key={item.id} className="border-t border-secondary">
                                    <td className="min-w-52 px-3 py-2">
                                        <p className="text-sm font-semibold text-primary">{item.nombre}</p>
                                    </td>
                                    <td className="px-3 py-2 text-xs whitespace-nowrap text-secondary">{item.cargoNombre || "Todos"}</td>
                                    <td className="w-48 px-3 py-2">
                                        {item.montoReferencia > 0 ? (
                                            valueInput(`penalty-${item.id}`, `Monto ${item.nombre} para ${item.cargoNombre || "Todos"}`, "S/", false)
                                        ) : (
                                            <span className="text-sm text-tertiary">Según escala</span>
                                        )}
                                    </td>
                                    <td className="min-w-[360px] px-3 py-2 text-xs text-secondary">{item.descripcion}</td>
                                </tr>
                            ))}
                            {!visiblePenalties.length && (
                                <tr>
                                    <td colSpan={4} className="p-4 text-sm text-tertiary">
                                        No hay penalidades para este cargo.
                                    </td>
                                </tr>
                            )}
                        </tbody>
                    </table>
                </div>
            </section>

            <div
                className="sticky bottom-0 z-20 flex items-center justify-between gap-2 rounded-xl border border-secondary bg-primary p-3 shadow-lg sm:flex-wrap sm:gap-3 sm:p-4"
                aria-label="Guardar parámetros"
            >
                <p className={`min-w-0 text-xs sm:text-sm ${hasChanges ? "font-medium text-warning-primary" : "text-secondary"}`}>
                    <span className="sm:hidden">{hasChanges ? "Cambios pendientes" : "Sin cambios"}</span>
                    <span className="hidden sm:inline">{hasChanges ? "Cambios sin guardar. " : "Sin cambios pendientes. "}Los meses cerrados no cambian.</span>
                </p>
                <div className="flex gap-2">
                    <Button
                        size="sm"
                        color="primary"
                        iconLeading={Save01}
                        aria-label="Guardar parámetros"
                        isLoading={isSaving}
                        isDisabled={!editable || isLoading}
                        onClick={() => void saveAll()}
                    >
                        <span aria-hidden="true" className="sm:hidden">
                            Guardar
                        </span>
                        <span aria-hidden="true" className="hidden sm:inline">
                            Guardar parámetros
                        </span>
                    </Button>
                </div>
            </div>
        </div>
    );
};
