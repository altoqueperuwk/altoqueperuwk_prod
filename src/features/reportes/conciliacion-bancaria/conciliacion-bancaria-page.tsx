import { useEffect, useRef, useState, type ReactNode } from "react";
import { CheckCircle, AlertCircle, Upload01 } from "@untitledui/icons";
import { Tab as AriaTab, TabList as AriaTabList, TabPanel as AriaTabPanel, Tabs as AriaTabs } from "react-aria-components";
import { Navigate } from "react-router";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { NativeSelect } from "@/components/base/select/select-native";
import { supabase } from "@/lib/supabase";
import { isAdministrator, useAuth } from "@/providers/auth-provider";
import { formatMoney } from "@/features/operaciones/efectivizacion/shared/utils/money";
import { bancariaRouteKeys, getRutaLabel } from "@/features/operaciones/efectivizacion/shared/utils/route-config";
import { reporteCierreCajaService } from "../services/reporte-cierre-caja.service";
import { conciliarSafetyPay, leerSafetyPay, type OperacionCierre } from "./conciliar-safetypay";

const fechaLima = new Intl.DateTimeFormat("es-PE", {
    dateStyle: "short", timeStyle: "short", timeZone: "America/Lima",
});
const mostrarFecha = (value: string | null) => value ? fechaLima.format(new Date(value)) : "—";
const mostrarImporte = (value: string | null) => value === null ? "—" : formatMoney(Number(value));
const mensajeError = (error: unknown) => error instanceof Error ? error.message : "No se pudo completar la consulta.";

function useConsulta<K, T>(clave: K | null, consultar: (clave: K) => Promise<T>): { data?: T; error?: string } {
    const [estado, setEstado] = useState<{ clave: K; data?: T; error?: string }>();
    useEffect(() => {
        if (clave === null) return;
        let activo = true;
        consultar(clave).then(
            (data) => { if (activo) setEstado({ clave, data }); },
            (error: unknown) => { if (activo) setEstado({ clave, error: mensajeError(error) }); },
        );
        return () => { activo = false; };
    }, [clave, consultar]);
    return estado && estado.clave === clave ? estado : {};
}

function Tabla({ columnas, children }: { columnas: string[]; children: ReactNode }) {
    return (
        <div className="overflow-x-auto">
            <table className="w-full text-left text-sm">
                <thead className="border-b border-secondary bg-secondary text-xs text-tertiary">
                    <tr>{columnas.map((columna) => <th className="px-3 py-2 font-medium" scope="col" key={columna}>{columna}</th>)}</tr>
                </thead>
                <tbody className="divide-y divide-secondary text-primary">{children}</tbody>
            </table>
        </div>
    );
}

const celda = "px-3 py-2 whitespace-nowrap";
const pestana = "cursor-pointer rounded-md px-3 py-2 text-sm font-medium text-secondary outline-focus-ring selected:bg-brand-solid selected:text-white focus-visible:outline-2";

type Revision = { clave_fila: string; fecha_revision: string };

async function obtenerRevisiones(id: number, huella: string, fila?: string) {
    const { data, error } = await supabase.rpc("f_reporte_conciliacion_revisiones", {
        p_id_caja_cierre: id, p_huella_archivo: huella, ...(fila ? { p_clave_fila: fila } : {}),
    });
    if (error) throw new Error(error.message);
    return (data ?? []) as Revision[];
}

function ResultadoCierre({ id, operaciones, consultaError, indicacion }: {
    id: number | null;
    operaciones?: OperacionCierre[];
    consultaError?: string;
    indicacion: string;
}) {
    const [archivo, setArchivo] = useState("");
    const [lectura, setLectura] = useState<ReturnType<typeof leerSafetyPay>>();
    const [resultado, setResultado] = useState<ReturnType<typeof conciliarSafetyPay>>();
    const [error, setError] = useState("");
    const [leyendo, setLeyendo] = useState(false);
    const [codigo, setCodigo] = useState("");
    const [dni, setDni] = useState("");
    const [huella, setHuella] = useState("");
    const [revisiones, setRevisiones] = useState<Record<string, string>>({});
    const [guardando, setGuardando] = useState<string | null>(null);
    const [errorRevision, setErrorRevision] = useState("");
    const [soloPendientes, setSoloPendientes] = useState(false);
    const input = useRef<HTMLInputElement>(null);
    const carga = useRef(0);

    const cargar = async (file: File) => {
        if (!operaciones || id === null) return;
        const actual = ++carga.current;
        setArchivo(file.name);
        setLectura(undefined);
        setResultado(undefined);
        setError("");
        setHuella("");
        setRevisiones({});
        setGuardando(null);
        setErrorRevision("");
        setSoloPendientes(false);
        setLeyendo(true);
        try {
            const buffer = await file.arrayBuffer();
            if (actual !== carga.current) return;
            const datos = leerSafetyPay(buffer);
            setLectura(datos);
            if (!datos.filas.length) {
                setError("El archivo no contiene filas Pagado válidas para comparar.");
                return;
            }
            setResultado(conciliarSafetyPay(operaciones, datos.filas));
            try {
                const hash = await crypto.subtle.digest("SHA-256", buffer);
                const clave = Array.from(new Uint8Array(hash), (byte) => byte.toString(16).padStart(2, "0")).join("");
                const filas = await obtenerRevisiones(id, clave);
                if (actual !== carga.current) return;
                setRevisiones(Object.fromEntries(filas.map((fila) => [fila.clave_fila, fila.fecha_revision])));
                setHuella(clave);
            } catch {
                if (actual === carga.current) setErrorRevision("No se pudieron recuperar las revisiones. Vuelve a cargar el Excel para reintentar.");
            }
        } catch (e) {
            if (actual === carga.current) setError(mensajeError(e));
        } finally {
            if (actual === carga.current) setLeyendo(false);
        }
    };

    const marcar = async (clave: string) => {
        if (id === null || !huella || guardando) return;
        const actual = carga.current;
        setGuardando(clave);
        setErrorRevision("");
        try {
            const [revision] = await obtenerRevisiones(id, huella, clave);
            if (actual !== carga.current) return;
            if (!revision) throw new Error("No se confirmó la revisión.");
            setRevisiones((previas) => ({ ...previas, [clave]: revision.fecha_revision }));
        } catch {
            if (actual === carga.current) setErrorRevision("No se pudo guardar la revisión. Intenta de nuevo.");
        } finally {
            if (actual === carga.current) setGuardando(null);
        }
    };
    const accionRevision = (clave: string) => {
        const fecha = revisiones[clave];
        if (fecha) return <span className="text-success-primary" title={mostrarFecha(fecha)}>Revisada</span>;
        return <Button size="sm" color="secondary" isDisabled={!huella || guardando !== null} onClick={() => void marcar(clave)}>
            {guardando === clave ? "Guardando…" : "Marcar revisada"}
        </Button>;
    };
    const visibles = (operaciones ?? []).filter((row) => (row.codigo_operacion ?? "").includes(codigo.trim()) && (row.dni ?? "").includes(dni.trim())
        && (!soloPendientes || (resultado?.validaciones.get(row.id_operacion)?.estado !== "Recaudación validada" && !revisiones[`cierre:${row.id_operacion}`])));
    const sinCandidato = resultado?.noEncontradas.filter((fila) => !soloPendientes || !revisiones[`archivo:${fila.fila}`]) ?? [];
    const validadas = resultado ? [...resultado.validaciones.values()].filter((item) => item.estado === "Recaudación validada").length : 0;
    return (
        <>
            <div className="space-y-3 border-b border-secondary p-4">
                <div className="flex flex-wrap items-center gap-3">
                    <input ref={input} type="file" accept=".xls,.xlsx" aria-label="Archivo SafetyPay" hidden onChange={(event) => {
                        const file = event.currentTarget.files?.[0];
                        event.currentTarget.value = "";
                        if (file) void cargar(file);
                    }} />
                    <Button size="sm" color="secondary" iconLeading={Upload01} isDisabled={!operaciones} onClick={() => input.current?.click()}>{archivo ? "Cambiar Excel" : "Cargar Excel"}</Button>
                    {archivo && <span className="break-all text-sm text-secondary">{archivo}</span>}
                </div>
                {leyendo && <p role="status" className="text-sm text-tertiary">Leyendo archivo…</p>}
                {error && <p role="alert" className="text-sm text-error-primary">{error}</p>}
                {errorRevision && <p role="alert" className="text-sm text-error-primary">{errorRevision}</p>}
                {lectura && (
                    <p role="status" className="text-sm text-secondary">
                        {lectura.filas.length} filas válidas · {validadas} recaudaciones validadas · {lectura.invalidas.length} filas inválidas · {lectura.excluidas} filas con otro estado
                        {lectura.filas.length > 0 && <span className="block">Fechas del archivo · {[...new Set(lectura.filas.map((fila) => fila.pagado.split(/[ ,]/)[0]))].join(", ")}</span>}
                    </p>
                )}
                {resultado && <label className="flex items-center gap-2 text-sm text-secondary">
                    <input type="checkbox" checked={soloPendientes} onChange={(event) => setSoloPendientes(event.target.checked)} />
                    Solo incidencias por revisar
                </label>}
                {!!lectura?.invalidas.length && (
                    <details className="text-sm text-secondary"><summary>Ver filas inválidas</summary>
                        <ul className="mt-2 space-y-1">{lectura.invalidas.map((fila) => <li key={fila.fila}>Fila {fila.fila} · {fila.motivo}</li>)}</ul>
                    </details>
                )}
            </div>
            {consultaError && <p role="alert" className="border-b border-secondary px-4 py-3 text-sm text-error-primary">{consultaError}</p>}
            <AriaTabs>
                <AriaTabList aria-label="Resultados de conciliación" className="flex flex-wrap gap-1 border-b border-secondary bg-secondary p-3">
                    <AriaTab id="cierre" className={pestana}>Operaciones del cierre{operaciones && ` (${operaciones.length})`}</AriaTab>
                    <AriaTab id="archivo" className={pestana}>Operaciones no encontradas{resultado && ` (${resultado.noEncontradas.length})`}</AriaTab>
                </AriaTabList>
                <AriaTabPanel id="cierre">
                    <div className="flex flex-wrap gap-3 p-3">
                        <Input aria-label="Filtrar por código de operación" placeholder="Cod. Operación" size="sm" isDisabled={!operaciones} value={codigo} onChange={setCodigo} />
                        <Input aria-label="Filtrar por DNI" placeholder="DNI" size="sm" isDisabled={!operaciones} value={dni} onChange={setDni} />
                    </div>
                    <Tabla columnas={["Cod. Op.", "DNI", "Fecha de depósito", "Monto", "Comisión", "Transferencia", "Estado", "Validación", "Fila XLS", "DNI XLS", "Monto XLS", "Pagado XLS", "Observación", "Acción"]}>
                        {visibles.map((op) => {
                            const validacion = resultado?.validaciones.get(op.id_operacion);
                            const confirmado = validacion?.estado === "Recaudación validada";
                            const candidatos = validacion?.candidatos ?? [];
                            const detalle = candidatos.length === 1 ? candidatos[0] : undefined;
                            return <tr key={op.id_operacion}>
                                <td className={celda}>{op.codigo_operacion || "—"}</td>
                                <td className={celda}>{op.dni || "—"}</td>
                                <td className={celda}>{mostrarFecha(op.fecha_deposito)}</td>
                                <td className={celda}>{mostrarImporte(op.monto_bruto)}</td>
                                <td className={celda}>{mostrarImporte(op.comision)}</td>
                                <td className={celda}>{mostrarImporte(op.transferencia)}</td>
                                <td className={celda}>Pagado</td>
                                <td className="min-w-48 px-3 py-2">
                                    <span className={confirmado ? "flex items-center gap-1.5 text-success-primary" : "flex items-center gap-1.5 text-secondary"}>
                                        {confirmado ? <CheckCircle aria-hidden className="size-4" /> : validacion?.estado === "Requiere revisión" ? <AlertCircle aria-hidden className="size-4" /> : null}
                                        {validacion?.estado ?? "Sin validar"}
                                    </span>
                                </td>
                                <td className={celda}>{candidatos.map((fila) => fila.fila).join(", ") || "—"}</td>
                                <td className={celda}>{detalle?.dni || "—"}</td>
                                <td className={celda}>{mostrarImporte(detalle?.monto ?? null)}</td>
                                <td className={celda}>{detalle?.pagado || "—"}</td>
                                <td className="min-w-36 px-3 py-2 text-xs text-tertiary">{validacion?.motivo || "—"}</td>
                                <td className={celda}>{validacion ? accionRevision(`cierre:${op.id_operacion}`) : "—"}</td>
                            </tr>;
                        })}
                    </Tabla>
                    {!visibles.length && <p role="status" className="p-4 text-sm text-tertiary">
                        {operaciones?.length ? (soloPendientes ? "No hay incidencias por revisar con estos filtros." : "Ninguna operación coincide con los filtros.") : indicacion}
                    </p>}
                </AriaTabPanel>
                <AriaTabPanel id="archivo">
                    <Tabla columnas={["Fila", "Referencia", "DNI", "Pagado", "Monto", "Observación", "Acción"]}>
                        {sinCandidato.map((fila) => <tr key={fila.fila}>
                            <td className={celda}>{fila.fila}</td><td className={celda}>{fila.referencia}</td><td className={celda}>{fila.dni}</td>
                            <td className={celda}>{fila.pagado}</td><td className={celda}>{mostrarImporte(fila.monto)}</td>
                            <td className={celda}>Sin operación en el cierre.</td>
                            <td className={celda}>{accionRevision(`archivo:${fila.fila}`)}</td>
                        </tr>)}
                    </Tabla>
                    {!sinCandidato.length && <p className="p-4 text-sm text-tertiary">
                        {resultado ? (resultado.noEncontradas.length ? "Todas las filas sin candidato están revisadas." : "Todas las filas válidas del XLS tienen una referencia candidata.") : operaciones ? "Carga un Excel para consultar las operaciones no encontradas." : indicacion}
                    </p>}
                </AriaTabPanel>
            </AriaTabs>
        </>
    );
}

const cargarOperaciones = async (id: number) => {
    const { data, error } = await supabase.rpc("f_get_tb_reporte_conciliacion_cierre", { p_id_caja_cierre: id });
    if (error) throw new Error(error.message);
    return (data ?? []) as OperacionCierre[];
};

const cargarBandeja = (fecha: string) => reporteCierreCajaService.getBandeja(fecha);
const cargarFechas = () => reporteCierreCajaService.getFechas();

function CierreSeleccionado({ id, indicacion }: { id: number | null; indicacion: string }) {
    const { data, error } = useConsulta(id, cargarOperaciones);
    let mensaje = indicacion;
    if (id !== null) {
        if (error) mensaje = "No se pudieron consultar las operaciones de este cierre.";
        else if (!data) mensaje = "Cargando operaciones del cierre…";
        else mensaje = "Este cierre no tiene operaciones pagadas elegibles.";
    }
    return <ResultadoCierre id={id} operaciones={data} consultaError={error} indicacion={mensaje} />;
}

function ConciliacionBancaria() {
    const [fecha, setFecha] = useState("");
    const [banco, setBanco] = useState("");
    const [empresa, setEmpresa] = useState("");
    const [cierre, setCierre] = useState("");
    const { data: fechas, error: errorFechas } = useConsulta(true, cargarFechas);
    const { data: bandeja, error: errorBandeja } = useConsulta(fecha || null, cargarBandeja);
    const candidatos = (bandeja ?? []).filter((row) => row.tiene_cierre && row.id_caja_cierre != null && row.ruta?.trim().toLowerCase() === "safetypay");
    const empresas = [...new Map(candidatos.map((row) => [String(row.id_empresa), row.nombre_empresa]))];
    const cierres = banco && empresa ? candidatos.filter((row) => String(row.id_empresa) === empresa) : [];
    const seleccionado = cierres.length === 1 ? cierres[0] : cierres.find((row) => String(row.id_caja_cierre) === cierre);
    const id = seleccionado?.id_caja_cierre ?? null;
    let indicacion = "Selecciona una fecha de cierre para consultar operaciones.";
    if (fecha) {
        if (errorBandeja) indicacion = "No se pudieron consultar los cierres de esta fecha.";
        else if (!bandeja) indicacion = "Buscando cierres…";
        else if (!candidatos.length) indicacion = "No hay cierres de SafetyPay para esta fecha.";
        else if (!banco) indicacion = "Selecciona SafetyPay para continuar.";
        else if (!empresa) indicacion = "Selecciona una empresa para consultar sus operaciones.";
        else indicacion = "Selecciona la cuenta y el cierre que quieres consultar.";
    }

    return <div className="space-y-4 p-4 md:p-6">
        <h1 className="text-xl font-semibold text-primary">Conciliación Bancaria</h1>
        <section className="overflow-hidden rounded-lg border border-secondary bg-primary">
            <div className="border-b border-secondary p-4">
                <div className="grid gap-4 lg:grid-cols-[minmax(0,1fr)_16rem]">
                    <div className="lg:col-start-2 lg:row-start-1">
                        <NativeSelect label="Fecha de cierre" size="sm" value={fecha} disabled={!fechas?.length} options={[
                            { value: "", label: "Selecciona una fecha" },
                            ...(fechas ?? []).map(({ fecha_cierre }) => ({
                                value: fecha_cierre, label: fecha_cierre.split("-").reverse().join("/"),
                            })),
                        ]} onChange={(event) => {
                            setFecha(event.target.value);
                            setBanco("");
                            setEmpresa("");
                            setCierre("");
                        }} />
                        {!fechas && !errorFechas && <p role="status" className="mt-1 text-xs text-tertiary">Cargando fechas…</p>}
                        {fechas?.length === 0 && <p className="mt-1 text-xs text-tertiary">No hay fechas de cierre disponibles.</p>}
                    </div>
                    <div role="group" aria-labelledby="conciliacion-bancos" className="lg:col-start-1 lg:row-start-1">
                        <p id="conciliacion-bancos" className="mb-2 text-xs font-semibold uppercase text-tertiary">Bancos</p>
                        <div className="grid grid-cols-2 gap-2 sm:grid-cols-3 xl:grid-cols-6">
                            {bancariaRouteKeys.map((ruta) => (
                                <Button key={ruta} size="sm" color={banco === ruta ? "primary" : "secondary"}
                                    className="w-full justify-center"
                                    isDisabled={ruta !== "safetypay" || !candidatos.length}
                                    aria-pressed={banco === ruta}
                                    onClick={() => setBanco(ruta)}>
                                    {getRutaLabel(ruta)}
                                </Button>
                            ))}
                        </div>
                    </div>
                </div>
                <div className="mt-4 border-t border-secondary pt-3" role="group" aria-labelledby="conciliacion-empresas">
                    <p id="conciliacion-empresas" className="mb-2 text-xs font-semibold uppercase text-tertiary">Empresas</p>
                    {empresas.length ? <div className="flex flex-wrap gap-2">
                        {empresas.map(([value, label]) => (
                            <Button key={value} size="sm" color={empresa === value ? "primary" : "secondary"}
                                isDisabled={!banco} aria-pressed={empresa === value} onClick={() => {
                                    if (empresa !== value) {
                                        setEmpresa(value);
                                        setCierre("");
                                    }
                                }}>
                                {label}
                            </Button>
                        ))}
                    </div> : <Button size="sm" color="secondary" isDisabled>
                        {fecha && bandeja ? "Sin empresas disponibles" : "Selecciona una empresa"}
                    </Button>}
                </div>
                {cierres.length > 1 && <div className="mt-3 max-w-sm">
                    <NativeSelect label="Cuenta y cierre" size="sm" value={cierre} options={[
                        { value: "", label: "Selecciona un cierre" },
                        ...cierres.map((row) => ({
                            value: String(row.id_caja_cierre), label: `Cuenta ${row.id_empresa_cuenta_bancaria} · ${mostrarFecha(row.fecha_cierre)} · Cierre ${row.id_caja_cierre}`,
                        })),
                    ]} onChange={(event) => setCierre(event.target.value)} />
                </div>}
                {(errorFechas || errorBandeja) && <p role="alert" className="mt-3 text-sm text-error-primary">{errorFechas || errorBandeja}</p>}
            </div>
            <CierreSeleccionado key={id ?? "sin-cierre"} id={id} indicacion={indicacion} />
        </section>
    </div>;
}

export function ConciliacionBancariaPage() {
    const { businessUser, isBusinessUserLoading } = useAuth();
    if (isBusinessUserLoading) return <p role="status" className="p-4 text-sm text-tertiary">Cargando perfil…</p>;
    if (!isAdministrator(businessUser)) return <Navigate to="/403" replace />;
    return <ConciliacionBancaria />;
}
