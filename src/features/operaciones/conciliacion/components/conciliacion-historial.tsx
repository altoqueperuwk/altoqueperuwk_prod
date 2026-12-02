import { useState } from "react";
import { parseDate } from "@internationalized/date";
import { AlertTriangle, CheckCircle, ClockRewind, RefreshCcw01, SlashCircle01, XCircle } from "@untitledui/icons";
import type { DateValue } from "react-aria-components";
import { BasicDatePicker } from "@/components/application/date-picker/basic-date-picker";
import { Button } from "@/components/base/buttons/button";
import { cx } from "@/utils/cx";
import type { ConciliacionResumen } from "../services/conciliacion.service";
import { diaLima, formatFechaHora } from "../utils/formato";

interface ConciliacionHistorialProps {
    items: ConciliacionResumen[];
    cargando: boolean;
    seleccionada: number | null;
    isDisabled: boolean;
    onSelect: (id: number) => void;
    /** Vuelve a la pantalla en blanco. */
    onLimpiar: () => void;
}

const columnas = [
    { campo: "total", titulo: "Filas del archivo", icono: null, tono: "" },
    { campo: "validadas", titulo: "Registrados", icono: CheckCircle, tono: "text-fg-success-primary" },
    { campo: "revisar", titulo: "Observados", icono: AlertTriangle, tono: "text-fg-warning-primary" },
    { campo: "no_encontradas", titulo: "No registrados", icono: XCircle, tono: "text-fg-error-primary" },
    { campo: "no_leidas", titulo: "Error de lectura", icono: SlashCircle01, tono: "text-fg-quaternary" },
] as const;

export const ConciliacionHistorial = ({ items, cargando, seleccionada, isDisabled, onSelect, onLimpiar }: ConciliacionHistorialProps) => {
    const hoy = diaLima(new Date().toISOString());
    const [dia, setDia] = useState<DateValue>(() => parseDate(hoy));
    const visibles = items.filter((item) => diaLima(item.fecha_registro) === dia.toString());

    return (
        <section
            aria-label="Conciliaciones históricas"
            className="atk-card flex min-w-0 flex-col overflow-hidden rounded-xl border border-secondary bg-primary shadow-xs"
        >
            <div className="atk-strip">
                <h2 className="atk-strip-title">Conciliaciones históricas ({visibles.length})</h2>
            </div>

            <div className="flex items-center gap-2 px-3 pt-3">
                <BasicDatePicker aria-label="Fecha de la conciliación" size="sm" value={dia} onChange={(valor) => valor && setDia(valor)} />
                <Button
                    size="sm"
                    color="secondary"
                    iconLeading={RefreshCcw01}
                    isDisabled={isDisabled}
                    onClick={() => {
                        setDia(parseDate(diaLima(new Date().toISOString())));
                        onLimpiar();
                    }}
                >
                    Limpiar
                </Button>
            </div>

            <div className="m-3 max-h-44 min-h-24 flex-1 overflow-y-auto rounded-lg border border-secondary">
                {visibles.length ? (
                    <table className="w-full text-left text-xs">
                        <thead className="sticky top-0 z-10 bg-secondary font-semibold text-tertiary">
                            <tr>
                                <th scope="col" className="px-2 py-1.5">
                                    Fecha
                                </th>
                                <th scope="col" className="px-2 py-1.5">
                                    Archivo
                                </th>
                                {columnas.map(({ campo, titulo, icono: Icono, tono }) => (
                                    <th key={campo} scope="col" title={titulo} className="px-1.5 py-1.5 text-center">
                                        {Icono ? <Icono aria-hidden="true" className={cx("mx-auto size-3.5", tono)} /> : "Total"}
                                        {Icono && <span className="sr-only">{titulo}</span>}
                                    </th>
                                ))}
                            </tr>
                        </thead>
                        <tbody className="text-primary [&>tr]:border-t [&>tr]:border-secondary">
                            {visibles.map(({ id, fecha_registro, nombre_archivo, nombre_usuario, resumen }) => (
                                <tr
                                    key={id}
                                    aria-selected={seleccionada === id}
                                    onClick={() => !isDisabled && onSelect(id)}
                                    className={cx(
                                        "cursor-pointer transition duration-100 ease-linear hover:bg-primary_hover",
                                        seleccionada === id && "bg-active",
                                        isDisabled && "cursor-not-allowed opacity-50",
                                    )}
                                >
                                    <td className="px-2 py-1.5 whitespace-nowrap tabular-nums">
                                        <button
                                            type="button"
                                            disabled={isDisabled}
                                            aria-pressed={seleccionada === id}
                                            aria-label={`Ver conciliación de ${nombre_archivo}, ${formatFechaHora(fecha_registro)}`}
                                            className="cursor-pointer text-left font-semibold outline-focus-ring focus-visible:outline-2 disabled:cursor-not-allowed"
                                        >
                                            {formatFechaHora(fecha_registro)}
                                        </button>
                                    </td>
                                    <td className="max-w-24 px-2 py-1.5">
                                        <span className="block truncate" title={`${nombre_archivo} · ${nombre_usuario}`}>
                                            {nombre_archivo}
                                        </span>
                                    </td>
                                    {columnas.map(({ campo, tono }) => (
                                        <td
                                            key={campo}
                                            className={cx("px-1.5 py-1.5 text-center font-semibold tabular-nums", resumen[campo] ? tono : "text-tertiary")}
                                        >
                                            {resumen[campo]}
                                        </td>
                                    ))}
                                </tr>
                            ))}
                        </tbody>
                    </table>
                ) : (
                    <p className="flex h-full min-h-24 items-center justify-center gap-2 px-3 text-sm text-tertiary">
                        <ClockRewind aria-hidden="true" className="size-4 text-fg-quaternary" />
                        {cargando ? "Cargando..." : dia.toString() === hoy ? "Hoy no hay conciliaciones." : "No hay conciliaciones ese día."}
                    </p>
                )}
            </div>
        </section>
    );
};
