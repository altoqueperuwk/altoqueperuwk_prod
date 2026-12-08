import type { TipoDocumentoOperacion } from "@/features/operaciones/efectivizacion/shared/components/documento-input-group";
import type { OperacionRutaBancaria, RutaOperacionCaja } from "@/features/operaciones/efectivizacion/shared/types/operaciones.types";
import { getPeruTimestamp } from "./date";

interface Referencia {
    id: number;
    nombre: string;
}

interface OperacionManual {
    codigoServicio: Referencia;
    comunidad: Referencia;
    tipoDocumento: TipoDocumentoOperacion;
    documento: string;
    monto: number;
    codigoOperacion: string;
    /** AAAA-MM-DD; sin ella el depósito toma el momento del registro. */
    fechaDeposito: string | null;
    empresa: RutaOperacionCaja;
    estado: Referencia;
    userId: number | null;
    userName: string | null;
    ruta: OperacionRutaBancaria;
}

const getLimaTime = (date = new Date()) => {
    const parts = new Intl.DateTimeFormat("en-US", {
        hour: "2-digit",
        hourCycle: "h23",
        minute: "2-digit",
        second: "2-digit",
        timeZone: "America/Lima",
    }).formatToParts(date);
    const getPart = (type: Intl.DateTimeFormatPartTypes) => parts.find((part) => part.type === type)?.value ?? "00";

    return `${getPart("hour")}:${getPart("minute")}:${getPart("second")}`;
};

/** Parámetros del registro manual de una operación de efectivización. */
export const buildOperacionManualPayload = (datos: OperacionManual) => {
    const now = getPeruTimestamp();

    return {
        p_id_codigo_servicio: datos.codigoServicio.id,
        p_nombre_codigo_servicio: datos.codigoServicio.nombre,
        p_tipo_servicio: "EFECTIVIZACION",
        p_id_comunidad: datos.comunidad.id,
        p_nombre_comunidad: datos.comunidad.nombre,
        p_tipo_documento_cliente: datos.tipoDocumento,
        p_dni_cliente: datos.documento,
        p_monto_deposito_cliente: datos.monto,
        p_codigo_operacion_deposito_cliente: datos.codigoOperacion.trim(),
        p_fecha_deposito_cliente: datos.fechaDeposito ? `${datos.fechaDeposito}T${getLimaTime()}-05:00` : now,
        p_id_empresa_ingreso: datos.empresa.id_empresa,
        p_nombre_empresa_ingreso: datos.empresa.nombre_empresa,
        p_id_estado: datos.estado.id,
        p_nombre_estado: datos.estado.nombre,
        p_id_usuario: datos.userId,
        p_nombre_usuario: datos.userName,
        p_id_usuario_gestor: datos.userId,
        p_nombre_usuario_gestor: datos.userName,
        p_ruta_actual: datos.ruta,
        p_fecha_pendiente: now,
    };
};
