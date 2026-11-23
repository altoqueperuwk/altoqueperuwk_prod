import { useState } from "react";
import { RefreshCw01 } from "@untitledui/icons";
import { AppLayout } from "@/components/application/app-layout";
import { MonthPicker } from "@/components/application/date-picker/month-picker";
import { Button } from "@/components/base/buttons/button";
import { withAlertProvider } from "@/components/shared/alert-center";
import { fechaLima } from "../evidencias/tarjeta-tercero-form";
import { atcDescuentos } from "../shared/atc-conceptos";
import { CompensacionFiltros } from "../shared/compensacion-filtros";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { DescuentoPersonalTable } from "./descuento-personal-table";

export const DescuentoPersonalPage = withAlertProvider(({ codigo }: { codigo: string }) => {
    const concept = atcDescuentos.find((item) => item.codigo === codigo);
    const [month, setMonth] = useState(() => fechaLima().slice(0, 7));
    const [refresh, setRefresh] = useState(0);
    return (
        <AppLayout>
            <div className="space-y-4 [&_td]:text-xs">
                <CompensacionHeading section="liquidaciones" title={concept?.nombre ?? "Descuento no disponible"} />
                <DescuentoPersonalTable
                    key={`${codigo}-${month}`}
                    codigo={codigo}
                    month={month}
                    refresh={refresh}
                    toolbar={
                        <CompensacionFiltros toolbar>
                            <div className="flex flex-wrap items-end gap-2">
                                <MonthPicker hideLabel label="Periodo" value={month} allowAllMonths={false} onChange={setMonth} />
                                <Button size="sm" color="primary" iconLeading={RefreshCw01} onClick={() => setRefresh((v) => v + 1)}>
                                    Actualizar
                                </Button>
                            </div>
                        </CompensacionFiltros>
                    }
                />
            </div>
        </AppLayout>
    );
});
