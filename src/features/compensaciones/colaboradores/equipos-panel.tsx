import { useCallback, useEffect, useRef, useState } from "react";
import { Edit03, Save01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionFiltros } from "@/features/compensaciones/shared/compensacion-filtros";
import { oracionValidacion } from "@/features/compensaciones/shared/compensacion-validacion";
import { CompensacionDatePicker } from "../shared/compensacion-date-picker";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { colaboradoresService } from "./colaboradores.service";
import type { CatalogItem } from "./colaboradores.types";

export const limaToday = () => {
    const parts = new Intl.DateTimeFormat("en-CA", { timeZone: "America/Lima", year: "numeric", month: "2-digit", day: "2-digit" }).formatToParts(new Date());
    return ["year", "month", "day"].map((key) => parts.find((part) => part.type === key)?.value).join("-");
};

export const teamDateError = (desde: string, hasta: string) => {
    const valid = (value: string) =>
        /^\d{4}-\d{2}-\d{2}$/.test(value) &&
        Number.isFinite(Date.parse(`${value}T12:00:00Z`)) &&
        new Date(`${value}T12:00:00Z`).toISOString().slice(0, 10) === value;
    if (!valid(desde) || !desde.endsWith("-01")) return "Desde debe ser el primer día del mes.";
    if (hasta) {
        if (!valid(hasta) || hasta < desde) return "Hasta debe ser una fecha igual o posterior a Desde.";
        const next = new Date(`${hasta}T12:00:00Z`);
        next.setUTCDate(next.getUTCDate() + 1);
        if (next.getUTCDate() !== 1) return "Hasta debe ser el último día del mes.";
    }
    return "";
};

const PersonSelect = ({
    label,
    items,
    value,
    onChange,
    disabled = false,
    all = false,
}: {
    label: string;
    items: CatalogItem[];
    value: number;
    onChange: (id: number) => void;
    disabled?: boolean;
    all?: boolean;
}) => (
    <Select
        label={label}
        size="sm"
        placeholder="Selecciona"
        isDisabled={disabled}
        className="w-full min-w-0 [&_label]:whitespace-nowrap"
        items={[...(all ? [{ id: 0, label: "Todos" }] : []), ...items.map((item) => ({ id: item.id, label: item.nombre }))]}
        selectedKey={value || (all ? 0 : null)}
        onSelectionChange={(key) => onChange(Number(key) || 0)}
    >
        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
    </Select>
);

type TeamsResult = Awaited<ReturnType<typeof colaboradoresService.getTeams>>;
export const EquiposPanel = () => {
    const notify = useAlert();
    const [filters, setFilters] = useState(() => ({ fecha: limaToday(), idJefe: 0, idSubordinado: 0 }));
    const [applied, setApplied] = useState(filters);
    const [page, setPage] = useState(1);
    const [pageSize, setPageSize] = useState(20);
    useEffect(() => {
        const timer = setTimeout(() => {
            setApplied((current) =>
                current.fecha === filters.fecha && current.idJefe === filters.idJefe && current.idSubordinado === filters.idSubordinado
                    ? current
                    : { ...filters },
            );
            setPage(1);
        }, 250);
        return () => clearTimeout(timer);
    }, [filters]);
    const [result, setResult] = useState<TeamsResult | null>(null);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");
    const [saving, setSaving] = useState(false);

    const [form, setForm] = useState(() => ({ idJefe: 0, idSubordinado: 0, desde: `${limaToday().slice(0, 7)}-01`, hasta: "" }));
    const [editing, setEditing] = useState<TeamsResult["items"][number] | null>(null);
    const formRef = useRef<HTMLFieldSetElement>(null);
    const request = useRef(0);
    const mounted = useRef(false);
    const saveLock = useRef(false);
    useEffect(() => {
        mounted.current = true;
        return () => {
            mounted.current = false;
            request.current++;
        };
    }, []);
    const load = useCallback(async () => {
        const version = ++request.current;
        setLoading(true);
        setError("");
        try {
            const data = await colaboradoresService.getTeams({ ...applied, page, pageSize });
            if (version !== request.current) return;
            if (page > Math.max(1, data.totalPages)) {
                setPage(Math.max(1, data.totalPages));
                return;
            }
            setResult(data);
        } catch (cause) {
            if (version !== request.current) return;
            setResult(null);
            setError(cause instanceof Error ? cause.message : "No fue posible cargar los equipos (SQL95).");
        } finally {
            if (version === request.current) setLoading(false);
        }
    }, [applied, page, pageSize]);
    useEffect(() => {
        void load();
        return () => {
            request.current++;
        };
    }, [load]);

    const save = async () => {
        if (saveLock.current || loading || !result || error) return;
        const validation = teamDateError(form.desde, form.hasta);
        const problemasDeCampos1: string[] = [];
        if (!form.idJefe || !form.idSubordinado) problemasDeCampos1.push("Selecciona jefe y colaborador.");
        if (form.idJefe === form.idSubordinado) problemasDeCampos1.push("El jefe no puede ser su propio colaborador.");
        if (problemasDeCampos1.length) return notify("validation", oracionValidacion(problemasDeCampos1));
        if (validation) return notify("error", validation);
        saveLock.current = true;
        setSaving(true);

        try {
            await colaboradoresService.saveTeam(form);
            if (!mounted.current) return;
            notify("success", "Equipo registrado.");
            setForm((current) => ({ ...current, idJefe: 0, idSubordinado: 0 }));
            setEditing(null);
            await load();
        } catch (cause) {
            if (mounted.current)
                notify("error", cause && typeof cause === "object" && "message" in cause ? String(cause.message) : "No fue posible guardar el equipo.");
        } finally {
            saveLock.current = false;
            if (mounted.current) setSaving(false);
        }
    };
    const columns: ColumnDef[] = [
        {
            key: "jefeNombre",
            header: "Jefe",
            render: (value) => (
                <span className="block max-w-[35ch] truncate" title={String(value)}>
                    {String(value)}
                </span>
            ),
        },
        {
            key: "subordinadoNombre",
            header: "Colaborador",
            render: (value) => (
                <span className="block max-w-[35ch] truncate" title={String(value)}>
                    {String(value)}
                </span>
            ),
        },
        { key: "fechaDesde", header: "Desde", render: (value) => <CompensacionFechaCell value={`${value}T12:00:00-05:00`} includeTime={false} /> },
        {
            key: "fechaHasta",
            header: "Hasta",
            render: (value) => (value ? <CompensacionFechaCell value={`${value}T12:00:00-05:00`} includeTime={false} /> : "Sin fin definido"),
        },
    ];
    const unavailable = loading || !!error || !result;
    const withSelected = (items: CatalogItem[], id?: number, nombre?: string) =>
        id && !items.some((item) => item.id === id) ? [...items, { id, nombre: nombre || String(id) }] : items;
    return (
        <div className="space-y-4">
            <CompensacionPanel title="Asignar Equipo">
                <p className="mb-3 text-xs text-tertiary">Relación explícita por meses completos. La sede no determina el equipo. Hasta es opcional.</p>
                <fieldset ref={formRef} disabled={saving} className="flex min-w-0 flex-wrap items-end gap-3">
                    <div className="w-full max-w-64 min-w-0">
                        <PersonSelect
                            label="Jefe Responsable"
                            items={withSelected(result?.jefes ?? [], editing?.idJefe, editing?.jefeNombre)}
                            value={form.idJefe}
                            onChange={(idJefe) => setForm((current) => ({ ...current, idJefe }))}
                            disabled={unavailable || saving}
                        />
                    </div>
                    <div className="w-full max-w-64 min-w-0">
                        <PersonSelect
                            label="Colaborador"
                            items={withSelected(result?.colaboradores ?? [], editing?.idSubordinado, editing?.subordinadoNombre)}
                            value={form.idSubordinado}
                            onChange={(idSubordinado) => setForm((current) => ({ ...current, idSubordinado }))}
                            disabled={unavailable || saving}
                        />
                    </div>
                    <div className="w-full max-w-44 min-w-0">
                        <CompensacionDatePicker
                            hideLabel
                            label="Desde"
                            value={form.desde}
                            onChange={(desde) => setForm((current) => ({ ...current, desde }))}
                            isRequired
                            isDisabled={saving}
                        />
                    </div>
                    <div className="w-full max-w-44 min-w-0">
                        <CompensacionDatePicker
                            hideLabel
                            label="Hasta"
                            value={form.hasta}
                            onChange={(hasta) => setForm((current) => ({ ...current, hasta }))}
                            isDisabled={saving}
                        />
                    </div>
                    <div className="ml-auto flex flex-wrap items-center justify-end gap-2">
                        <Button
                            size="sm"
                            color="secondary"
                            iconLeading={XClose}
                            isDisabled={saving || !form.hasta}
                            onClick={() => setForm((current) => ({ ...current, hasta: "" }))}
                        >
                            Quitar Fin
                        </Button>
                        <Button
                            size="sm"
                            color="secondary"
                            iconLeading={XClose}
                            isDisabled={saving}
                            onClick={() => {
                                setEditing(null);

                                setForm({ idJefe: 0, idSubordinado: 0, desde: `${limaToday().slice(0, 7)}-01`, hasta: "" });
                            }}
                        >
                            Cancelar
                        </Button>
                        <Button
                            size="sm"
                            color="primary"
                            iconLeading={Save01}
                            isLoading={saving}
                            isDisabled={unavailable || saving}
                            onClick={() => void save()}
                        >
                            Guardar
                        </Button>
                    </div>
                </fieldset>
                {editing && (
                    <p className="mt-3 text-xs text-tertiary">
                        Editando la vigencia seleccionada. Conserva Desde para corregirla o terminarla; cambia Desde para registrar un tramo nuevo.
                    </p>
                )}
            </CompensacionPanel>
            {error && <AlertMessage tone="error">{error}</AlertMessage>}
            <p role="status" className="text-xs text-tertiary">
                {loading
                    ? "Cargando equipos…"
                    : error
                      ? "Consulta no disponible"
                      : `${result?.total} relaciones vigentes al ${applied.fecha.split("-").reverse().join("/")}`}
            </p>
            <DataTable
                columns={columns}
                data={unavailable ? [] : result.items}
                density="compact"
                isLoading={loading}
                page={page}
                totalPages={Math.max(1, result?.totalPages ?? 1)}
                pageSize={pageSize}
                onPageChange={(value) => {
                    if (!saving) setPage(value);
                }}
                onPageSizeChange={(size) => {
                    if (!saving) {
                        setPageSize(size);
                        setPage(1);
                    }
                }}
                renderActions={(row) => (
                    <ButtonUtility
                        icon={Edit03}
                        size="xs"
                        color="tertiary"
                        tooltip="Editar Vigencia"
                        className={compensationTableActionClass}
                        isDisabled={unavailable || saving}
                        onClick={() => {
                            const item = result?.items.find((item) => item.id === Number(row.id));
                            if (!item || unavailable || saving) return;
                            setEditing(item);
                            setForm({ idJefe: item.idJefe, idSubordinado: item.idSubordinado, desde: item.fechaDesde, hasta: item.fechaHasta ?? "" });

                            formRef.current?.scrollIntoView?.({ behavior: "smooth", block: "nearest" });
                        }}
                    />
                )}
                emptyMessage={error ? "Consulta no disponible" : "Sin equipos en esta vigencia"}
                emptyDescription="Consulta otra fecha para revisar las vigencias históricas."
                toolbar={
                    <CompensacionFiltros toolbar>
                        <div className="flex flex-wrap items-end gap-3">
                            <div className="w-full max-w-44 min-w-0">
                                <CompensacionDatePicker
                                    label="Vigente al"
                                    value={filters.fecha}
                                    onChange={(fecha) => setFilters((current) => ({ ...current, fecha }))}
                                    isDisabled={saving}
                                />
                            </div>
                            <div className="w-full max-w-64 min-w-0">
                                <PersonSelect
                                    label="Jefe"
                                    items={result?.jefes ?? []}
                                    value={filters.idJefe}
                                    all
                                    disabled={saving}
                                    onChange={(idJefe) => setFilters((current) => ({ ...current, idJefe }))}
                                />
                            </div>
                            <div className="w-full max-w-64 min-w-0">
                                <PersonSelect
                                    label="Colaborador"
                                    items={result?.colaboradores ?? []}
                                    value={filters.idSubordinado}
                                    all
                                    disabled={saving}
                                    onChange={(idSubordinado) => setFilters((current) => ({ ...current, idSubordinado }))}
                                />
                            </div>
                            <Button
                                size="sm"
                                color="secondary"
                                iconLeading={XClose}
                                isDisabled={saving}
                                onClick={() => {
                                    const next = { fecha: limaToday(), idJefe: 0, idSubordinado: 0 };
                                    setFilters(next);
                                    setApplied(next);
                                    setPage(1);
                                }}
                            >
                                Limpiar
                            </Button>
                        </div>
                    </CompensacionFiltros>
                }
            />
        </div>
    );
};
