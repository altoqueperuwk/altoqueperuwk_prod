import { useEffect, useRef, useState } from "react";
import { ArrowLeft, File07, UploadCloud02, XClose } from "@untitledui/icons";
import { useSearchParams } from "react-router";
import { Button } from "@/components/base/buttons/button";
import { Select } from "@/components/base/select/select";
import { useRouteCompanies } from "@/features/operaciones/efectivizacion/shared/hooks/use-route-companies";
import type { OperacionRutaBancaria } from "@/features/operaciones/efectivizacion/shared/types/operaciones.types";
import { bancariaRouteKeys, getRutaLabel } from "@/features/operaciones/efectivizacion/shared/utils/route-config";
import { useToast } from "@/providers/toast-provider";
import { ConciliacionHistorial } from "../components/conciliacion-historial";
import { ConciliacionResultado } from "../components/conciliacion-resultado";
import { EmpresaSelect } from "../components/empresa-select";
import { type Conciliacion, type ConciliacionResumen, conciliacionService } from "../services/conciliacion.service";
import { type ControlCabecera, leerParaConciliar } from "../utils/lectura-conciliacion";

const extensiones = [".zip", ".xlsx", ".xls", ".html", ".htm", ".txt"];

const normalizar = (valor: string) => valor.trim().toLowerCase();

/** Lo que se está mostrando: una conciliación recién hecha o una anterior. */
interface Mostrado {
    idCuenta: number;
    conciliacion: Conciliacion;
    controles: ControlCabecera[];
    avisos: string[];
    nombreArchivo: string;
}

export const ConciliacionPage = () => {
    const { addToast } = useToast();
    const [params] = useSearchParams();
    const [ruta, setRuta] = useState<OperacionRutaBancaria>(() => bancariaRouteKeys.find((item) => item === params.get("ruta")) ?? "bcp");
    const [idEmpresa, setIdEmpresa] = useState(() => Number(params.get("empresa")) || null);
    const [idCuentaElegida, setIdCuentaElegida] = useState(() => Number(params.get("cuenta")) || null);
    const [archivo, setArchivo] = useState<File | null>(null);
    const [conciliando, setConciliando] = useState(false);
    const [mostrado, setMostrado] = useState<Mostrado | null>(null);
    const [historial, setHistorial] = useState<{ idCuenta: number; items: ConciliacionResumen[] } | null>(null);
    const [version, setVersion] = useState(0);
    const [consultando, setConsultando] = useState(false);
    // Una respuesta atrasada del historial no debe reemplazar a una posterior.
    const turno = useRef(0);

    const { data, error, isLoading } = useRouteCompanies(ruta);
    // Solo las cuentas del banco elegido; SafetyPay usa la cuenta de su propia ruta.
    const cajas = data.filter((caja) => caja.ruta === ruta && (ruta === "safetypay" || normalizar(caja.nombre_banco) === ruta));
    const empresas = [...new Map(cajas.map((caja) => [caja.id_empresa, caja])).values()];
    const empresa = empresas.find((caja) => caja.id_empresa === idEmpresa) ?? empresas[0] ?? null;
    const cuentas = cajas.filter((caja) => caja.id_empresa === empresa?.id_empresa);
    const cuenta = cuentas.find((caja) => caja.id_empresa_cuenta_bancaria === idCuentaElegida) ?? cuentas[0] ?? null;
    const idCuenta = cuenta?.id_empresa_cuenta_bancaria ?? null;
    const visible = mostrado?.idCuenta === idCuenta ? mostrado : null;
    const anteriores = historial && historial.idCuenta === idCuenta ? historial.items : [];
    const cargandoHistorial = idCuenta !== null && historial?.idCuenta !== idCuenta;
    const nombreCuenta = empresa ? `${empresa.nombre_empresa} · ${getRutaLabel(ruta)}` : getRutaLabel(ruta);

    useEffect(() => {
        if (idCuenta === null) return;
        let vigente = true;
        conciliacionService
            .historial(ruta, idCuenta)
            .then((items) => {
                if (vigente) setHistorial({ idCuenta, items });
            })
            .catch(() => {
                if (!vigente) return;
                setHistorial({ idCuenta, items: [] });
                addToast("error", "No se pudo cargar el historial de conciliaciones.");
            });
        return () => {
            vigente = false;
        };
    }, [addToast, idCuenta, ruta, version]);

    const consultar = async (id: number) => {
        if (idCuenta === null) return;
        const actual = ++turno.current;
        setConsultando(true);
        try {
            const guardada = await conciliacionService.consultar(id);
            if (actual !== turno.current) return;
            setArchivo(null);
            setMostrado({
                idCuenta,
                conciliacion: guardada,
                controles: guardada.controles,
                avisos: guardada.avisos,
                nombreArchivo: guardada.nombre_archivo,
            });
        } catch (err) {
            addToast("error", err instanceof Error ? err.message : "No se pudo consultar la conciliación.");
        } finally {
            if (actual === turno.current) setConsultando(false);
        }
    };

    const elegirBanco = (siguiente: OperacionRutaBancaria) => {
        if (siguiente === ruta) return;
        setRuta(siguiente);
        setIdEmpresa(null);
        setIdCuentaElegida(null);
        setArchivo(null);
        setMostrado(null);
    };

    const elegirArchivo = (file: File | undefined) => {
        if (!file) return;
        if (!extensiones.some((extension) => file.name.toLowerCase().endsWith(extension))) {
            addToast("error", `Formato no soportado. Usa ${extensiones.join(", ")}.`);
            return;
        }
        setArchivo(file);
        setMostrado(null);
    };

    const cancelar = () => {
        turno.current++;
        setConsultando(false);
        setArchivo(null);
        setMostrado(null);
    };

    const confirmar = async (fila: { numero: number }) => {
        if (!visible) return;
        try {
            const guardada = await conciliacionService.confirmar(visible.conciliacion.id, fila.numero);
            setMostrado({ ...visible, conciliacion: guardada });
            setVersion((valor) => valor + 1);
            addToast("success", "Fila confirmada. En la próxima carga saldrá como registrada.");
        } catch (err) {
            addToast("error", err instanceof Error ? err.message : "No se pudo confirmar la fila.");
        }
    };

    const conciliar = async () => {
        if (!archivo || idCuenta === null) return;
        turno.current++;
        setConsultando(false);
        setConciliando(true);
        setMostrado(null);
        try {
            const lectura = await leerParaConciliar(archivo, ruta);
            const conciliacion = await conciliacionService.conciliar({
                ruta,
                idCuenta,
                nombreArchivo: archivo.name,
                filas: lectura.filas,
                controles: lectura.controles,
                avisos: lectura.avisos,
            });
            setMostrado({
                idCuenta,
                conciliacion,
                controles: lectura.controles,
                avisos: lectura.avisos,
                nombreArchivo: archivo.name,
            });
            setVersion((valor) => valor + 1);
        } catch (err) {
            addToast("error", err instanceof Error ? err.message : "No se pudo conciliar el archivo.");
        } finally {
            setConciliando(false);
        }
    };

    return (
        <div className="flex flex-col gap-5">
            <div className="flex flex-wrap items-center justify-between gap-3">
                <div>
                    <h1 className="text-xl font-semibold text-primary">Conciliación</h1>
                    <p className="text-sm text-tertiary">
                        Compara el archivo del banco con las operaciones del sistema. Es informativo: no crea ni modifica operaciones.
                    </p>
                </div>
                <Button size="sm" color="secondary" iconLeading={ArrowLeft} href={`/operaciones/${ruta}`}>
                    Volver a {getRutaLabel(ruta)}
                </Button>
            </div>

            <div className="grid items-stretch gap-4 lg:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]">
                <section aria-label="Nueva conciliación" className="atk-card rounded-xl border border-secondary bg-primary shadow-xs">
                    <div className="atk-strip rounded-t-xl">
                        <h2 className="atk-strip-title">Nueva conciliación</h2>
                        <span className="truncate text-xs text-tertiary">
                            Contra <span className="font-semibold text-secondary">{nombreCuenta}</span>
                        </span>
                    </div>
                    <div className="flex flex-col gap-3 p-4">
                        <div className="flex flex-wrap items-start gap-3">
                            <div className="atk-tile flex flex-wrap gap-1 rounded-lg p-1" role="group" aria-label="Banco">
                                {bancariaRouteKeys.map((banco) => (
                                    <Button
                                        key={banco}
                                        size="sm"
                                        color={banco === ruta ? "primary" : "tertiary"}
                                        aria-pressed={banco === ruta}
                                        isDisabled={conciliando}
                                        onClick={() => elegirBanco(banco)}
                                    >
                                        {getRutaLabel(banco)}
                                    </Button>
                                ))}
                            </div>

                            <div className="flex flex-wrap gap-2 pt-1">
                                <EmpresaSelect
                                    key={ruta}
                                    className="w-64 shrink-0"
                                    placeholder={isLoading ? "Cargando empresas..." : "Selecciona la empresa"}
                                    isDisabled={conciliando || !empresas.length}
                                    empresas={empresas.map((caja) => ({ id: caja.id_empresa, label: caja.nombre_empresa }))}
                                    seleccionada={empresa?.id_empresa ?? null}
                                    onChange={setIdEmpresa}
                                />
                                {cuentas.length > 1 && (
                                    <Select
                                        aria-label="Cuenta"
                                        size="sm"
                                        className="w-36"
                                        isDisabled={conciliando}
                                        items={cuentas.map((caja, indice) => ({
                                            id: caja.id_empresa_cuenta_bancaria,
                                            label: `${caja.nombre_banco} ${indice + 1}`,
                                        }))}
                                        selectedKey={idCuenta}
                                        onSelectionChange={(id) => setIdCuentaElegida(Number(id))}
                                    >
                                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                    </Select>
                                )}
                                <Button
                                    size="sm"
                                    color="primary"
                                    iconLeading={File07}
                                    isDisabled={!archivo || idCuenta === null || isLoading}
                                    isLoading={conciliando}
                                    showTextWhileLoading
                                    onClick={() => void conciliar()}
                                >
                                    {conciliando ? "Procesando..." : "Procesar"}
                                </Button>
                                <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={conciliando || (!archivo && !visible)} onClick={cancelar}>
                                    Cancelar
                                </Button>
                            </div>
                        </div>

                        {!isLoading && !empresas.length && <p className="text-sm text-tertiary">Sin empresas configuradas para este banco.</p>}
                        {error && <p className="text-sm text-error-primary">{error}</p>}

                        <label
                            className="atk-dropzone flex min-h-24 cursor-pointer flex-col items-center justify-center gap-2 rounded-xl border-2 border-dashed px-4 py-4 text-center sm:flex-row sm:gap-4 sm:text-left"
                            onDragOver={(event) => event.preventDefault()}
                            onDrop={(event) => {
                                event.preventDefault();
                                if (!conciliando) elegirArchivo(event.dataTransfer.files?.[0]);
                            }}
                        >
                            <span className="atk-dropzone-icon flex size-11 shrink-0 items-center justify-center rounded-full">
                                {archivo ? <File07 aria-hidden="true" className="size-5" /> : <UploadCloud02 aria-hidden="true" className="size-5" />}
                            </span>
                            <span className="min-w-0">
                                <span className="block text-sm font-semibold break-all text-primary">
                                    {archivo?.name ?? "Selecciona o arrastra el archivo del banco"}
                                </span>
                                <span className="block text-xs text-tertiary">
                                    {archivo ? "Listo para procesar · pulsa aquí para cambiarlo" : extensiones.join(", ")}
                                </span>
                            </span>
                            <input
                                type="file"
                                accept={extensiones.join(",")}
                                className="sr-only"
                                disabled={conciliando}
                                onChange={(event) => {
                                    elegirArchivo(event.currentTarget.files?.[0]);
                                    // Permite volver a elegir el mismo archivo ya corregido.
                                    event.currentTarget.value = "";
                                }}
                            />
                        </label>
                    </div>
                </section>

                <ConciliacionHistorial
                    items={anteriores}
                    cargando={cargandoHistorial}
                    seleccionada={visible?.conciliacion.id ?? null}
                    isDisabled={conciliando || consultando}
                    onSelect={(id) => void consultar(id)}
                    onLimpiar={cancelar}
                />
            </div>

            <ConciliacionResultado
                key={visible?.conciliacion.id ?? "vacio"}
                conciliacion={visible?.conciliacion ?? null}
                controles={visible?.controles ?? []}
                avisos={visible?.avisos ?? []}
                nombreArchivo={visible?.nombreArchivo ?? ""}
                cargando={conciliando || consultando}
                onConfirmar={confirmar}
            />
        </div>
    );
};
