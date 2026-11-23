export interface CatalogItem {
    id: number;
    nombre: string;
    codigo?: string;
    idEstado?: number;
}

export interface UsuarioElegible {
    id: number;
    username: string;
    nombre: string;
    email: string;
    idRol: number;
    rolNombre: string;
    idSucursal: number | null;
    sucursalNombre: string;
    estadoNombre: string;
    idColaborador: number | null;
}

export interface ColaboradorAsignacion {
    id: number;
    idCargo: number;
    cargoNombre: string;
    idSucursal: number;
    sucursalNombre: string;
    idJornada: number;
    jornadaNombre: string;
    idPlan: number;
    planNombre: string;
    fechaInicio: string;
    fechaFin: string | null;
    modalidad: string;
    observacion: string | null;
    esVigente: boolean;
    estadoNombre: string;
}

export interface ColaboradorCuentaPago {
    id: number;
    idBanco: number;
    bancoNombre: string;
    tipoCuenta: string;
    moneda: string;
    numeroCuenta: string;
    numeroCci: string | null;
    titular: string;
    esPrincipal: boolean;
    fechaInicio: string;
    fechaFin: string | null;
    idEstado: number;
    estadoNombre: string;
}

export interface Colaborador {
    id: number;
    idUsuario: number | null;
    usuarioNombre: string;
    usuarioUsername: string;
    tipoDocumento: string;
    numeroDocumento: string;
    nombres: string;
    apellidoPaterno: string;
    apellidoMaterno: string;
    nombreCompleto: string;
    email: string;
    celular: string;
    codigoHuellero: string;
    fechaIngreso: string;
    fechaCese: string | null;
    motivoCese: string;
    idEstado: number;
    estadoNombre: string;
    asignacion: ColaboradorAsignacion | null;
    ficha?: ColaboradorFicha;
}

export interface ColaboradorFicha {
    jornada: {
        codigo?: string;
        cruzaMedianoche?: boolean;
        nombre: string;
        modalidad: string;
        horaEntrada: string;
        horaSalida: string;
        minutosTolerancia: number;
        minutosDescanso: number;
        diasSemana: number[];
    } | null;
    compensacion: {
        estado: string;
        esImporteLiquidado: false;
        idPlanVersion: number | null;
        numeroVersion: number | null;
        fechaInicioVersion: string | null;
        fechaFinVersion: string | null;
        sueldoMensualReferencia: number | null;
        sueldoRegla: Record<string, unknown> | null;
        reglasReferencia: Array<Record<string, unknown>>;
        requiereRevisionExcepcion: boolean;
    };
    cuentasDeposito: {
        total: number;
        datosEnmascarados: true;
        items: ColaboradorCuentaReferencia[];
        principal: ColaboradorCuentaReferencia | null;
    };
    permisos: { puedeVerFicha: boolean; puedeVerCompensacion: boolean; puedeEditarFicha: boolean; puedeVerCuentasCompletas: false };
}

// Referencia enmascarada: no es el formulario editable de una cuenta de pago.
export interface ColaboradorCuentaReferencia {
    id: number;
    idBanco: number;
    bancoNombre: string;
    tipoCuenta: string;
    moneda: string;
    numeroCuenta: string;
    numeroCci: string | null;
    esPrincipal: boolean;
    fechaInicio: string;
    fechaFin: string | null;
}

export interface ColaboradoresResult {
    resumen: { colaboradores: number; activos: number; inactivos: number; sedes: number } | null;
    versionContrato: "B2_01";
    fechaReferencia: string;
    puedeCrear: boolean;
    items: Colaborador[];
    total: number;
    page: number;
    pageSize: number;
    totalPages: number;
}

export interface ColaboradorFilters {
    fechaReferencia?: string;
    search?: string;
    idEstado?: number;
    idSucursal?: number;
    idCargo?: number;
    page: number;
    pageSize: number;
}

export interface ColaboradorFormValues {
    cuentas?: Array<{ id?: number; idBanco: number; tipoCuenta: string; numeroCuenta: string; esPrincipal: boolean; eliminar?: boolean }>;
    importes?: { sueldoMensual: string; penalidadMinuto: string; bonoPuntualidad: string };
    idUsuario: number;
    tipoDocumento: string;
    numeroDocumento: string;
    nombreCompleto: string;
    fechaIngreso: string;
    fechaCese: string;
    motivoCese: string;
    idEstado: number;
    idCargo: number;
    idSucursal: number;
    idJornada: number;
    idPlan: number;
    modalidad: string;
}

export interface AsignacionFormValues {
    idCargo: number;
    idSucursal: number;
    idJornada: number;
    idPlan: number;
    fechaInicio: string;
    modalidad: string;
    observacion: string;
    idEstado: number;
}

export interface CuentaPagoFormValues {
    idBanco: number;
    tipoCuenta: string;
    numeroCuenta: string;
    numeroCci: string;
    titular: string;
    moneda: string;
    esPrincipal: boolean;
    fechaInicio: string;
    fechaFin: string;
    idEstado: number;
}
