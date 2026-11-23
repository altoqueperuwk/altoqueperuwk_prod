import { useState } from "react";
import { AppLayout } from "@/components/application/app-layout";
import { MonthPicker } from "@/components/application/date-picker/month-picker";
import { Button } from "@/components/base/buttons/button";
import { AlertMessage, withAlertProvider } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { usePersonalConsulta } from "../shared/use-personal-consulta";
import { puntualidadService } from "./puntualidad.service";
import { fechaLima } from "./tarjeta-tercero-form";

export const TardanzaPersonalPage = withAlertProvider(() => {
    const [month, setMonth] = useState(() => fechaLima().slice(0, 7));
    const [page, setPage] = useState(1);
    const [size, setSize] = useState(20);
    const [refresh, setRefresh] = useState(0);
    const { data, busy, error } = usePersonalConsulta(() => puntualidadService.getMonth(month), [month, refresh]);
    const rows = (data ?? []).flatMap((item) =>
        item.detalle_tardanzas.map((detail, index) => ({ ...detail, id: `${item.id_colaborador}-${detail.fecha}-${index}` })),
    );
    const columns: ColumnDef[] = [
        { key: "fecha", header: "Fecha", render: (v) => String(v).slice(0, 10).split("-").reverse().join("/") },
        { key: "entrada_programada", header: "Entrada programada" },
        { key: "entrada_real", header: "Entrada" },
        { key: "minutos", header: "Min. tarde", render: (v) => `${v} min` },
    ];
    return (
        <AppLayout>
            <div className="space-y-4 [&_td]:text-xs">
                <CompensacionHeading section="asistencia" title="Tardanza" />
                {error && <AlertMessage tone="error">{error}</AlertMessage>}
                <DataTable
                    density="compact"
                    wrapText
                    columns={columns}
                    data={rows.slice((page - 1) * size, page * size)}
                    isLoading={busy}
                    page={page}
                    pageSize={size}
                    totalPages={Math.max(1, Math.ceil(rows.length / size))}
                    onPageChange={setPage}
                    onPageSizeChange={(v) => {
                        setSize(v);
                        setPage(1);
                    }}
                    emptyMessage={error ? "Consulta no disponible" : "Sin tardanzas registradas en este mes"}
                    toolbar={
                        <div className="flex flex-wrap items-end gap-2">
                            <MonthPicker
                                hideLabel
                                label="Periodo"
                                value={month}
                                allowAllMonths={false}
                                onChange={(v) => {
                                    setMonth(v);
                                    setPage(1);
                                }}
                            />
                            <Button size="sm" color="primary" isDisabled={busy} onClick={() => setRefresh((v) => v + 1)}>
                                Actualizar
                            </Button>
                        </div>
                    }
                />
            </div>
        </AppLayout>
    );
});
