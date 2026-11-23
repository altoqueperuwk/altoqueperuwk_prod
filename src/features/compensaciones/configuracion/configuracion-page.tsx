import { useCallback, useEffect, useRef, useState } from "react";
import { RefreshCw01 } from "@untitledui/icons";
import { AppLayout } from "@/components/application/app-layout";
import { Button } from "@/components/base/buttons/button";
import { AlertMessage, useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { isAdministrator, useAuth } from "@/providers/auth-provider";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { ConfiguracionCalificaciones } from "./configuracion-calificaciones";
import { ConfiguracionComunidadesCalificacion } from "./configuracion-comunidades-calificacion";
import { CUOTA_MENSAJES, CUOTA_RESPUESTAS, CUOTA_UNIDAD, cuotaValida, esCuotaCalidad } from "./configuracion-cuota";
import { ConfiguracionOperativa } from "./configuracion-operativa";
import { ConfiguracionPermisos } from "./configuracion-permisos";
import { type ConfigValue, ConfiguracionPopup } from "./configuracion-popup";
import { configuracionService } from "./configuracion.service";
import type { Cargo, Concepto, ConfiguracionCatalogos, Jornada, MetaSede, PenalidadTipo, PlanVersion, Regla } from "./configuracion.types";

interface Parameters {
    version: PlanVersion | null;
    concepts: Concepto[];
    cargos: Cargo[];
    jornadas: Jornada[];
    rules: Regla[];
    goals: MetaSede[];
    penalties: PenalidadTipo[];
}
const limaMonth = () => {
    const parts = new Intl.DateTimeFormat("es-PE", { timeZone: "America/Lima", year: "numeric", month: "2-digit" }).formatToParts(new Date());
    return `${parts.find((p) => p.type === "year")?.value}-${parts.find((p) => p.type === "month")?.value}`;
};
export const selectBusinessConfiguration = (versions: PlanVersion[], planId?: number) => {
    const candidates = versions.filter((item) => item.idPlan === planId);
    return (
        candidates.filter((item) => item.estado === "BORRADOR").sort((a, b) => b.numeroVersion - a.numeroVersion || b.id - a.id)[0] ??
        candidates.filter((item) => item.estado === "PUBLICADA" && item.esVigente).sort((a, b) => b.numeroVersion - a.numeroVersion)[0] ??
        null
    );
};
export const ConfiguracionPage = withAlertProvider(() => {
    const { businessUser, isLoading, isBusinessUserLoading } = useAuth();
    if (isLoading || isBusinessUserLoading)
        return (
            <AppLayout>
                <p role="status">Verificando acceso…</p>
            </AppLayout>
        );
    if (!isAdministrator(businessUser))
        return (
            <AppLayout>
                <AlertMessage tone="notice">Solo Administración puede acceder a esta configuración.</AlertMessage>
            </AppLayout>
        );
    return <ConfiguracionAdmin key={businessUser?.id} />;
});

const ConfiguracionAdmin = () => {
    const notify = useAlert();
    const request = useRef(0);
    const mounted = useRef(false);
    const mutation = useRef(false);
    const [data, setData] = useState<Parameters>({ version: null, concepts: [], cargos: [], jornadas: [], rules: [], goals: [], penalties: [] });
    const [isLoading, setIsLoading] = useState(true);
    const [isPreparing, setIsPreparing] = useState(false);
    const [isGoalSaving, setIsGoalSaving] = useState(false);
    const [error, setError] = useState("");
    const [goalRevision, setGoalRevision] = useState(0);
    const [hasParameterChanges, setHasParameterChanges] = useState(false);
    const [catalogs, setCatalogs] = useState<ConfiguracionCatalogos>({ estados: [], sucursales: [] });
    const load = useCallback(async () => {
        if (!mounted.current) return;
        const current = ++request.current;
        setIsLoading(true);
        setError("");
        try {
            const [plans, versions, concepts, cargos, jornadas, rules, goals, penalties, options] = await Promise.all([
                configuracionService.getPlans(),
                configuracionService.getVersions(),
                configuracionService.getConcepts(),
                configuracionService.getCargos(),
                configuracionService.getJornadas(),
                configuracionService.getRules(),
                configuracionService.getGoals(),
                configuracionService.getPenalties(),
                configuracionService.getCatalogs(),
            ]);
            if (!mounted.current || current !== request.current) return;
            const plan = plans.find((item) => item.codigo === "PLAN_COMPENSACIONES_GENERAL");
            setData({ version: selectBusinessConfiguration(versions, plan?.id), concepts, cargos, jornadas, rules, goals, penalties });
            setCatalogs(options);
            setHasParameterChanges(false);
        } catch (e) {
            if (mounted.current && current === request.current)
                setError(e && typeof e === "object" && "message" in e ? String(e.message) : "No se pudo cargar la configuración");
        } finally {
            if (mounted.current && current === request.current) setIsLoading(false);
        }
    }, []);
    useEffect(() => {
        mounted.current = true;
        void load();
        return () => {
            mounted.current = false;
            request.current++;
        };
    }, [load]);
    const prepare = async () => {
        if (mutation.current || isLoading || error) return;
        mutation.current = true;
        setIsPreparing(true);
        try {
            await configuracionService.prepareConfiguration();
            if (!mounted.current) return;
            notify("success", "Ya puedes editar los parámetros. Guarda para aplicar cambios.");
            await load();
        } catch (e) {
            if (mounted.current) notify("error", e && typeof e === "object" && "message" in e ? String(e.message) : "No se pudo habilitar la edición");
        } finally {
            mutation.current = false;
            if (mounted.current) setIsPreparing(false);
        }
    };
    const newGoal = async (values: Record<string, ConfigValue>) => {
        if (mutation.current || hasParameterChanges || isLoading || isPreparing || error || !data.version || data.version.estado !== "BORRADOR") return;
        if (!Number.isFinite(Number(values.valorMeta)) || Number(values.valorMeta) <= 0) {
            notify("validation", "La meta debe ser mayor que cero.");
            return;
        }
        if (
            data.goals.some(
                (item) =>
                    !esCuotaCalidad(item) &&
                    item.idPlanVersion === data.version!.id &&
                    item.idSucursal === Number(values.idSucursal) &&
                    item.periodo.slice(0, 7) === values.periodo,
            )
        ) {
            notify("validation", "La sede ya tiene una meta para ese mes; edita su importe.");
            return;
        }
        mutation.current = true;
        setIsGoalSaving(true);
        try {
            await configuracionService.saveGoal(null, {
                ...values,
                idPlanVersion: data.version.id,
                codigoIndicador: "SAFETYPAY_MONTO",
                unidad: "MONTO",
                idEstado: catalogs.estados.find((e) => e.nombre.toUpperCase() === "ACTIVO")?.id,
            });
            if (!mounted.current) return;
            setGoalRevision((value) => value + 1);
            notify("success", "Meta mensual guardada.");
            await load();
        } catch (e) {
            if (mounted.current) notify("error", e && typeof e === "object" && "message" in e ? String(e.message) : "No se pudo guardar la meta");
        } finally {
            mutation.current = false;
            if (mounted.current) setIsGoalSaving(false);
        }
    };
    const newQuota = async (values: Record<string, ConfigValue>) => {
        if (mutation.current || hasParameterChanges || isLoading || isPreparing || error || !data.version || data.version.estado !== "BORRADOR") return;
        if (!cuotaValida(values.mensajes) || !cuotaValida(values.respuestas)) {
            notify("validation", "La cuota debe usar números enteros mayores que cero.");
            return;
        }
        const existing = data.goals.filter(
            (item) => item.idPlanVersion === data.version!.id && item.idSucursal === Number(values.idSucursal) && item.periodo.slice(0, 7) === values.periodo,
        );
        const missing = [
            { indicator: CUOTA_MENSAJES, value: values.mensajes },
            { indicator: CUOTA_RESPUESTAS, value: values.respuestas },
        ].filter((entry) => !existing.some((item) => item.codigoIndicador === entry.indicator));
        if (!missing.length) {
            notify("validation", "La sede ya tiene cuota diaria para ese mes; edita sus valores.");
            return;
        }
        mutation.current = true;
        setIsGoalSaving(true);
        try {
            for (const entry of missing) {
                await configuracionService.saveGoal(null, {
                    idSucursal: values.idSucursal,
                    periodo: values.periodo,
                    valorMeta: entry.value,
                    idPlanVersion: data.version.id,
                    codigoIndicador: entry.indicator,
                    unidad: CUOTA_UNIDAD,
                    idEstado: catalogs.estados.find((e) => e.nombre.toUpperCase() === "ACTIVO")?.id,
                });
            }
            if (!mounted.current) return;
            setGoalRevision((value) => value + 1);
            notify("success", "Cuota diaria guardada.");
            await load();
        } catch (e) {
            if (mounted.current) {
                notify("error", e && typeof e === "object" && "message" in e ? String(e.message) : "No se pudo guardar la cuota diaria");
                await load();
            }
        } finally {
            mutation.current = false;
            if (mounted.current) setIsGoalSaving(false);
        }
    };
    return (
        <AppLayout>
            <div className="space-y-5">
                {(isLoading || error || !data.version) && <CompensacionHeading section="configuracion" title="Configuración y Reglas" />}
                {isLoading && (
                    <p role="status" className="text-sm text-tertiary">
                        Cargando configuración…
                    </p>
                )}
                {error && (
                    <div className="flex flex-wrap items-center gap-2">
                        <AlertMessage tone="error">{error}</AlertMessage>
                        <Button size="sm" color="primary" iconLeading={RefreshCw01} onClick={() => void load()}>
                            Reintentar
                        </Button>
                    </div>
                )}
                {!isLoading && !error && data.version && (
                    <ConfiguracionOperativa
                        {...data}
                        isLoading={isPreparing || isGoalSaving}
                        onChanged={() => void load()}
                        onDirtyChange={setHasParameterChanges}
                    />
                )}
                {!isLoading && !error && !data.version && (
                    <p role="status" className="rounded-xl border border-secondary bg-primary p-4 text-sm text-tertiary">
                        No hay parámetros disponibles para el plan general. Puedes habilitar la edición para prepararlos.
                    </p>
                )}
                {!isLoading && data.version?.estado !== "BORRADOR" && !error && (
                    <section className="rounded-xl border border-secondary bg-secondary p-4">
                        <p className="mb-3 text-sm text-secondary">Habilita la edición para ajustar los parámetros. Los pagos anteriores se conservan.</p>
                        <Button size="sm" isLoading={isPreparing} onClick={() => void prepare()}>
                            Habilitar edición
                        </Button>
                    </section>
                )}
                <ConfiguracionPopup
                    key={goalRevision}
                    inline
                    isDisabled={hasParameterChanges}
                    isOpen={!isLoading && !error && data.version?.estado === "BORRADOR"}
                    title="Nueva Meta Mensual"
                    description={
                        hasParameterChanges
                            ? "Guarda los parámetros pendientes antes de registrar una meta para conservar tus cambios."
                            : "Define el objetivo SafetyPay de una sede."
                    }
                    onClose={() => {}}
                    onSave={newGoal}
                    initialValues={{ idSucursal: 0, periodo: limaMonth(), valorMeta: "" }}
                    fields={[
                        {
                            key: "idSucursal",
                            label: "Sede",
                            type: "select",
                            required: true,
                            items: catalogs.sucursales.map((s) => ({ id: s.id, label: s.nombre })),
                        },
                        { key: "periodo", label: "Mes", type: "month", required: true },
                        { key: "valorMeta", label: "Meta (S/)", type: "number", required: true },
                    ]}
                />
                <ConfiguracionPopup
                    key={`cuota-${goalRevision}`}
                    inline
                    isDisabled={hasParameterChanges}
                    isOpen={!isLoading && !error && data.version?.estado === "BORRADOR"}
                    title="Nueva Cuota Diaria de Calidad"
                    description={
                        hasParameterChanges
                            ? "Guarda los parámetros pendientes antes de registrar una cuota para conservar tus cambios."
                            : "Define los mensajes y respuestas diarios de una sede. Es un control informativo; no decide el bono."
                    }
                    onClose={() => {}}
                    onSave={newQuota}
                    initialValues={{ idSucursal: 0, periodo: limaMonth(), mensajes: "", respuestas: "" }}
                    fields={[
                        {
                            key: "idSucursal",
                            label: "Sede",
                            type: "select",
                            required: true,
                            items: catalogs.sucursales.map((s) => ({ id: s.id, label: s.nombre })),
                        },
                        { key: "periodo", label: "Mes", type: "month", required: true },
                        { key: "mensajes", label: "Mensajes por día", type: "number", required: true },
                        { key: "respuestas", label: "Respuestas por día", type: "number", required: true },
                    ]}
                />
                <ConfiguracionCalificaciones />
                <ConfiguracionComunidadesCalificacion />
                <ConfiguracionPermisos />
            </div>
        </AppLayout>
    );
};
