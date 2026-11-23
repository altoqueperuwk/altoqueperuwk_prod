import { useEffect, useState } from "react";
import { ArrowUpRight } from "@untitledui/icons";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { AlertMessage } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "../shared/compensacion-data-table";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { type PagosActividadResult, pagosActividadService } from "./pagos-actividad.service";
import { errorText, money, rutaOperaciones } from "./pagos-control-formato";

type Estado = { cargando: boolean; disponible: boolean; error: string; data: PagosActividadResult | null };

const TIPO: Record<string, string> = { PAGADA: "Pagada", DERIVADA: "Derivada", RECIBIDA: "Recibida" };
const CIERRE: Record<string, string> = { A_TIEMPO: "A tiempo", TARDIO: "Tardío", PENDIENTE: "Pendiente" };
const monto = (v: unknown) => <span className="whitespace-nowrap tabular-nums">{money(v)}</span>;

const columnasResumen = (equipo: boolean): ColumnDef[] => [
    ...(equipo
        ? [
              { key: "nombre", header: "Colaborador", minWidth: 160 },
              { key: "cargo", header: "Cargo", minWidth: 150, render: (v: unknown) => (v ? String(v) : "—") },
          ]
        : []),
    { key: "operaciones_pagadas", header: "Operaciones pagadas", align: "right" },
    { key: "monto_pagado", header: "Monto pagado", align: "right", render: monto },
    { key: "derivadas", header: "Derivadas", align: "right" },
    { key: "recibidas", header: "Recibidas", align: "right" },
    { key: "dias_cierre_a_tiempo", header: "Días con cierre a tiempo", align: "right" },
    { key: "dias_cierre_tardio", header: "Días con cierre tardío", align: "right" },
    { key: "dias_cierre_pendiente", header: "Días con cierre pendiente", align: "right" },
];
const columnasCarga = (equipo: boolean): ColumnDef[] => [
    ...(equipo ? [{ key: "nombre", header: "Colaborador", minWidth: 160 }] : []),
    { key: "banco", header: "Cartera", minWidth: 120 },
    { key: "operaciones", header: "Operaciones", align: "right" },
    { key: "monto", header: "Monto", align: "right", render: monto },
];
const columnasDetalle = (equipo: boolean): ColumnDef[] => [
    ...(equipo ? [{ key: "nombre", header: "Colaborador", minWidth: 160 }] : []),
    { key: "tipo", header: "Tipo", render: (v) => TIPO[String(v)] ?? String(v) },
    { key: "fecha", header: "Fecha", render: (v) => (v ? <CompensacionFechaCell value={String(v)} /> : "—") },
    { key: "banco", header: "Cartera", minWidth: 120 },
    { key: "monto", header: "Monto", align: "right", render: monto },
    { key: "cierre_estado", header: "Cierre", render: (v) => (v ? (CIERRE[String(v)] ?? String(v)) : "—") },
];

const verEnOperaciones = (row: Record<string, unknown>) => {
    const href = rutaOperaciones(row.banco);
    if (!href) return null;
    return (
        <ButtonUtility
            icon={ArrowUpRight}
            size="xs"
            color="tertiary"
            tooltip="Ver en Operaciones"
            aria-label="Ver en Operaciones"
            href={href}
            className={compensationTableActionClass}
        />
    );
};
const tabla = (columns: ColumnDef[], data: Record<string, unknown>[], cargando: boolean, vacio: string, acciones?: typeof verEnOperaciones) => (
    <DataTable
        density="compact"
        columns={columns}
        data={data}
        isLoading={cargando}
        page={1}
        totalPages={1}
        pageSize={data.length || 20}
        onPageChange={() => {}}
        onPageSizeChange={() => {}}
        hidePagination
        hidePageSizeSelector
        emptyMessage={vacio}
        renderActions={acciones}
    />
);

/** Actividad de Pagos: volumen leído de Operaciones. Solo informa; no genera bono ni penalidad. */
export const PagosActividadSection = ({ month, refresh }: { month: string; refresh: number }) => {
    const [estado, setEstado] = useState<Estado>({ cargando: true, disponible: true, error: "", data: null });
    useEffect(() => {
        let activo = true;
        setEstado({ cargando: true, disponible: true, error: "", data: null });
        pagosActividadService
            .list(month)
            .then((r) => {
                if (activo) setEstado({ cargando: false, disponible: r.disponible, error: "", data: r.disponible ? r.data : null });
            })
            .catch((cause) => {
                if (activo) setEstado({ cargando: false, disponible: true, error: errorText(cause), data: null });
            });
        return () => {
            activo = false;
        };
    }, [month, refresh]);

    const d = estado.data;
    const equipo = Boolean(d && (d.es_jefe_superior || d.es_admin || d.colaboradores.length > 1));
    const nombres = new Map((d?.colaboradores ?? []).map((c) => [c.id_usuario, c.nombre]));
    const filas = (d?.colaboradores ?? []).map((c) => ({ ...c, id: c.id_usuario }));
    const carga = (d?.colaboradores ?? []).flatMap((c) => c.carga_cartera.map((k, i) => ({ ...k, nombre: c.nombre, id: `${c.id_usuario}-${k.banco}-${i}` })));
    const detalle = (d?.detalle ?? []).map((x, i) => ({ ...x, nombre: nombres.get(x.id_usuario) ?? "—", id: `${x.id_operacion_ref ?? "s"}-${x.tipo}-${i}` }));
    return (
        <CompensacionPanel title="Actividad">
            <div className="space-y-3">
                <p className="text-xs text-tertiary">Volumen leído de Operaciones. Solo informa: no genera bono ni penalidad.</p>
                {estado.error && <AlertMessage tone="error">{estado.error}</AlertMessage>}
                {!estado.cargando && !estado.disponible && (
                    <AlertMessage tone="notice">La actividad aún no está disponible en este entorno. No se muestran datos.</AlertMessage>
                )}
                {(estado.cargando || (estado.disponible && !estado.error)) && (
                    <>
                        {tabla(columnasResumen(equipo), filas, estado.cargando, "Sin actividad en el periodo")}
                        {tabla(columnasCarga(equipo), carga, estado.cargando, "Sin carga por cartera en el periodo")}
                        {tabla(columnasDetalle(equipo), detalle, estado.cargando, "Sin operaciones en el periodo", verEnOperaciones)}
                        {d?.detalle_truncado && (
                            <p className="text-xs text-tertiary">
                                Se muestran las {d.detalle.length} operaciones más recientes de {d.total_detalle}.
                            </p>
                        )}
                    </>
                )}
            </div>
        </CompensacionPanel>
    );
};
