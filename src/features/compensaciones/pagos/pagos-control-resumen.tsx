import { CheckCircle, Clock, Edit03, FileCheck02 } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { CompensacionEstado } from "../shared/compensacion-estado";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { money } from "./pagos-control-formato";
import { type PagosControlResult } from "./pagos-control.service";

export const PagosResumenCards = ({ data, bloqueado }: { data: PagosControlResult | null; bloqueado: boolean }) => (
    <div className="grid gap-4 sm:grid-cols-3">
        {[
            { title: "Operaciones Pagadas", value: data?.resumen.pagadas, Icon: Clock },
            { title: "Cierres Vinculados", value: data?.resumen.cerradas, Icon: CheckCircle },
            { title: "Vouchers Validados", value: data?.resumen.vouchers_validados, Icon: FileCheck02 },
        ].map(({ title, value, Icon }) => (
            <CompensacionPanel key={title} title={title} trailing={<Icon aria-hidden="true" className="size-5 text-brand-secondary" />}>
                <p className="text-display-xs font-semibold text-primary tabular-nums">{bloqueado ? "—" : (value ?? "—")}</p>
            </CompensacionPanel>
        ))}
    </div>
);

export const PagosCuadrePanel = ({
    data,
    loading,
    saving,
    error,
    soloLectura,
    onOpen,
}: {
    data: PagosControlResult | null;
    loading: boolean;
    saving: boolean;
    error: string;
    soloLectura: boolean;
    onOpen: () => void;
}) => (
    <CompensacionPanel
        title="Cuadre Perfecto"
        trailing={
            data?.id_colaborador && !soloLectura ? (
                <Button
                    size="xs"
                    color="primary"
                    iconLeading={Edit03}
                    isDisabled={loading || saving || Boolean(error) || (data.es_admin && data.cuadre.estado !== "PENDIENTE")}
                    onClick={onOpen}
                >
                    {data.es_admin ? "Revisar" : "Solicitar Revisión"}
                </Button>
            ) : undefined
        }
    >
        {data && !loading && !error ? (
            <div className="flex flex-wrap items-center gap-3">
                <CompensacionEstado dominio="aprobacion" valor={data.cuadre.estado} />
                <span className="text-xs text-secondary">{data.cuadre.importe == null ? "Monto pendiente de conciliación" : money(data.cuadre.importe)}</span>
            </div>
        ) : (
            <p role={loading ? "status" : undefined} className="text-xs text-tertiary">
                {loading ? "Cargando cuadre…" : "Cuadre no disponible. Actualiza para reintentar."}
            </p>
        )}
        {data?.cuadre.motivo && <p className="mt-2 text-xs text-tertiary">{data.cuadre.motivo}</p>}
        <p className="mt-2 text-xs text-tertiary">
            Cierre y voucher: {data?.plazo_horas ?? 48} horas desde el pago. El estado por revisar no aplica un descuento. Cuadre Perfecto requiere mes completo
            y conciliación bancaria independiente.
        </p>
    </CompensacionPanel>
);
