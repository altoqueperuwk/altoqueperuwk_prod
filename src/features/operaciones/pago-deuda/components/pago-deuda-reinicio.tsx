import { useState } from "react";
import { RefreshCcw02 } from "@untitledui/icons";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { OperacionConfirmModal } from "@/features/operaciones/efectivizacion/shared/components/operacion-confirm-modal";
import { formatMoney } from "@/features/operaciones/efectivizacion/shared/utils/money";
import { type PagoDeudaReversion, pagoDeudaService } from "@/features/operaciones/pago-deuda/services/pago-deuda.service";
import { isAdministrator, isJefeTienda } from "@/providers/auth-provider";
import { useToast } from "@/providers/toast-provider";

type Perfil = Parameters<typeof isAdministrator>[0];

/** Administrador, Jefe de Tienda y Área de Pagos. La base de datos vuelve a validarlo. */
export const puedeReiniciarDevolucion = (usuario: Perfil) =>
    isAdministrator(usuario)
    || isJefeTienda(usuario)
    || Number(usuario?.id_rol ?? 0) === 2
    || /^[AÁ]REA DE PAGOS$/.test(String(usuario?.rol_nombre ?? "").trim().toUpperCase());

interface PagoDeudaReinicioProps {
    idSolicitud: number;
    estaCerrada: boolean;
    onReiniciado: () => void;
}

const lugar = (empresa: string | null, banco: string | null) => [empresa, banco].filter(Boolean).join(" · ");

export const PagoDeudaReinicio = ({ idSolicitud, estaCerrada, onReiniciado }: PagoDeudaReinicioProps) => {
    const { addToast } = useToast();
    const [vista, setVista] = useState<PagoDeudaReversion | null>(null);
    const [isLoading, setIsLoading] = useState(false);

    const abrir = async () => {
        setIsLoading(true);
        try {
            const resultado = await pagoDeudaService.getReversion(idSolicitud);
            if (resultado.puede_reiniciar) setVista(resultado);
            else addToast("error", resultado.motivo_bloqueo ?? "No se puede reiniciar la devolución.");
        } catch (err) {
            addToast("error", err instanceof Error ? err.message : "No se pudo revisar la devolución.");
        } finally {
            setIsLoading(false);
        }
    };

    const confirmar = async () => {
        setIsLoading(true);
        try {
            await pagoDeudaService.patchReiniciarDevolucion(idSolicitud);
            addToast("success", "Devolución reiniciada.");
            setVista(null);
            onReiniciado();
        } catch (err) {
            addToast("error", err instanceof Error ? err.message : "No se pudo reiniciar la devolución.");
        } finally {
            setIsLoading(false);
        }
    };

    return (
        <>
            <span title={estaCerrada ? "Ya pertenece a un cierre de caja" : undefined}>
                <ButtonUtility
                    size="xs"
                    color="tertiary"
                    tooltip={estaCerrada ? "Ya pertenece a un cierre de caja" : "Reiniciar devolución"}
                    icon={RefreshCcw02}
                    className="atk-row-action rounded-lg text-fg-quaternary"
                    isDisabled={estaCerrada || isLoading}
                    onClick={() => void abrir()}
                />
            </span>
            {vista && (
                <OperacionConfirmModal
                    isOpen
                    title="Reiniciar devolución"
                    description="La solicitud vuelve al paso 2 (Transferido)."
                    confirmLabel="Reiniciar"
                    intent="destructive"
                    isLoading={isLoading}
                    onClose={() => setVista(null)}
                    onConfirm={() => void confirmar()}
                >
                    <div className="mt-3 flex max-h-[50vh] flex-col gap-3 overflow-y-auto text-sm text-secondary">
                        {vista.comisiones.length > 0 && (
                            <div>
                                <p className="font-semibold text-primary">Se elimina la comisión</p>
                                {vista.comisiones.map((item, index) => (
                                    <p key={index} className="tabular-nums">{formatMoney(item.monto)} · {lugar(item.empresa, item.banco)}</p>
                                ))}
                            </div>
                        )}
                        {vista.depositos.length > 0 && (
                            <div>
                                <p className="font-semibold text-primary">Vuelven a Efectivización TC</p>
                                {vista.depositos.map((item) => (
                                    <div key={item.id} className="mt-1">
                                        <p className="tabular-nums">
                                            {formatMoney(item.monto)} · {lugar(item.empresa, item.banco)}
                                            {item.codigo_operacion ? ` · ${item.codigo_operacion}` : ""}
                                            {item.retenido ? " · Retenido" : ""}
                                        </p>
                                        <p className="text-xs text-tertiary tabular-nums">
                                            Comisión {formatMoney(item.comision_servicio)} · A transferir {formatMoney(item.monto_transferencia)}
                                        </p>
                                    </div>
                                ))}
                            </div>
                        )}
                        {vista.deudas.length > 1 && (
                            <div>
                                <p className="font-semibold text-primary">Comparten depósito: se reinician {vista.deudas.length} solicitudes</p>
                                {vista.deudas.map((item) => (
                                    <p key={item.id} className="tabular-nums">{item.nombre_cliente ?? item.dni_cliente} · {formatMoney(item.monto_solicitado)}</p>
                                ))}
                            </div>
                        )}
                        {vista.avisos.map((aviso) => (
                            <p key={aviso} className="text-warning-primary">{aviso}</p>
                        ))}
                    </div>
                </OperacionConfirmModal>
            )}
        </>
    );
};
