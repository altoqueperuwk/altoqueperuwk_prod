// Contratos estaticos: no usa conexiones, credenciales, fixtures ni escrituras DB.
// Ejecutar: node --test backend/backend_pruebas/jefatura-resumen-personal.test.mjs
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const read = (name) => readFileSync(new URL(`../backend_implementacion/${name}`, import.meta.url), 'utf8').replace(/\r\n/g, '\n');
const sql = read('59.compensaciones_mis_bonos_descuentos.sql');
const clientes = read('55.compensaciones_clientes_nuevos_atc.sql');
const config = read('17.compensaciones_personal_configuracion.sql');
const fn = (source, name, args = '') => {
    const start = source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(${args}`);
    assert.ok(start >= 0, `Falta ${name}(${args}`);
    return source.slice(start, source.indexOf('\n$$;', start) + 4);
};
const hash = (s) => createHash('sha256').update(s).digest('hex');
const legacy = fn(sql, 'f_private_compensacion_mis_bonos_catalogo', ')');
const catalogo = fn(sql, 'f_private_compensacion_mis_bonos_catalogo', 'p_id_rol');
const datos = fn(sql, 'f_private_compensacion_mis_bonos_datos');
const resumen = fn(sql, 'f_get_compensacion_mis_bonos_descuentos');
const detalle = fn(sql, 'f_get_compensacion_mis_bonos_descuentos_detalle');
const helper = fn(clientes, 'f_private_compensacion_cliente_nuevo_usuario');
const rows = [...catalogo.slice(0, catalogo.indexOf('WHERE p_id_rol=3') + 'WHERE p_id_rol=3'.length).matchAll(/\('([^']+)','([^']+)','([^']+)',ARRAY\[([^\]]+)\]\)/g)].map((m) => ({
    codigo: m[1], concepto: m[2], tipo: m[3], fuentes: [...m[4].matchAll(/'([^']+)'/g)].map((f) => f[1]),
}));
const byCode = (code) => rows.find((r) => r.codigo === code);

test('ATC conserva byte a byte su catalogo previo y selecciona la firma original', () => {
    assert.equal(hash(legacy), 'e8c6cdc80abe564bf9b35e336bcfbc53c6ea9e4d487657c9994aeefa79057787');
    assert.match(catalogo, /SELECT ca\.\* FROM public\.f_private_compensacion_mis_bonos_catalogo\(\) ca WHERE p_id_rol=4/);
    assert.match(catalogo, /WHERE p_id_rol=3/);
});

test('catalogo Jefe cubre exactamente pagina 3 y usa codigos de fuente existentes', () => {
    assert.deepEqual(rows.map((r) => r.codigo), [
        'BONO_PUNTUALIDAD', 'BONO_META_SEDE', 'BONO_INNOVACION', 'BONO_REGISTRO_PRESENCIAL', 'BONO_LIDERAZGO',
        'COMISION_REGISTRO_EFECTIVIZACION', 'COMISION_CALIFICACION_PRESENCIAL', 'COMISION_AUDITORIA_ACTIVA',
        'COMISION_LLAMADA', 'COMISION_REFERIDO', 'COMISION_TIKTOK_LIVE', 'PENALIDAD_TARDANZA',
        'JEFE_ERROR_SUPERVISION', 'JEFE_ABANDONO_SOLIDARIO', 'JEFE_QUEJA_TARDIA', 'JEFE_UNIFORME', 'JEFE_ERROR_CUADRO', 'JEFE_INDISCIPLINA',
    ]);
    for (const row of rows) for (const fuente of row.fuentes) assert.ok(config.includes(`'${fuente}'`), fuente);
    assert.equal(rows.filter((r) => r.tipo === 'BONO').length, 5);
    assert.equal(rows.filter((r) => r.tipo === 'COMISION').length, 6);
    assert.equal(rows.filter((r) => r.tipo === 'DESCUENTO').length, 7);
    assert.ok(!rows.some((r) => r.codigo.startsWith('ATC_')));
});

test('registro presencial es bono separado y cada fuente corresponde a una sola fila', () => {
    assert.deepEqual(byCode('BONO_REGISTRO_PRESENCIAL').fuentes, ['BONO_REGISTRO_PRESENCIAL']);
    assert.equal(byCode('BONO_REGISTRO_PRESENCIAL').tipo, 'BONO');
    assert.deepEqual(byCode('COMISION_CALIFICACION_PRESENCIAL').fuentes, ['COMISION_CALIFICACION_PRESENCIAL']);
    assert.equal(byCode('COMISION_CALIFICACION_PRESENCIAL').tipo, 'COMISION');
    const fuentes = rows.flatMap((r) => r.fuentes);
    assert.equal(new Set(fuentes).size, fuentes.length, 'Un JOIN al catalogo no debe multiplicar lineas');
});

test('auditoria reconoce la recompensa existente del reportante sin recalcularla', () => {
    assert.deepEqual(byCode('COMISION_AUDITORIA_ACTIVA').fuentes, ['COMISION_AUDITORIA_ACTIVA', 'BONO_REPORTE_INCIDENCIA']);
    assert.equal(byCode('COMISION_AUDITORIA_ACTIVA').tipo, 'COMISION');
    assert.match(datos, /\(j->>'importe'\)::numeric importe,false pendiente/);
    assert.match(datos, /CASE WHEN j->>'naturaleza'='DESCUENTO' AND pt.codigo IS NOT NULL THEN pt.codigo ELSE j->>'concepto_codigo' END=ANY\(ca.fuentes\)/);
    assert.doesNotMatch(datos, /importe_bono_reportante.*\*|importe_aprobado.*\*|\*.*(?:tarifa|monto)/);
});

test('identidad propia valida sesion, usuario y colaborador activos y rechaza otros roles o alcance', () => {
    assert.match(datos, /f_private_compensacion_contexto\('MIS_BONOS','CONSULTAR'\)/);
    assert.match(datos, /ctx->>'alcance' IS DISTINCT FROM 'PROPIO'/);
    assert.match(datos, /col IS NULL OR rol IS NULL OR rol NOT IN\(3,4,5\)/);
    assert.match(datos, /u\.id=usuario AND u\.auth_user_id=auth\.uid\(\) AND c\.id=col AND NOT coalesce\(u\.flag_super_admin,false\)/);
    for (const alias of ['eu', 'ec']) assert.match(datos, new RegExp(`upper\\(btrim\\(${alias}\\.nombre\\)\\)='ACTIVO'`));
    for (const rpc of [resumen, detalle]) {
        assert.doesNotMatch(rpc.split('RETURNS')[0], /p_id_(?:usuario|colaborador|jefe|rol|sucursal)/);
        assert.match(rpc, /datos:=public\.f_private_compensacion_dashboard_filtrar\([\s\S]*?public\.f_private_compensacion_mis_bonos_datos\(p_mes,p_vista\),p_mes,p_estado,p_desde,p_hasta,p_criterio\)/);
    }
});

test('seguimiento usa simulacion propia y liquidado solo detalle oficial propio', () => {
    assert.match(datos, /IF p_vista='SEGUIMIENTO' AND periodo IS NOT NULL THEN[\s\S]*?to_regprocedure\('public\.f_private_compensacion_seguimiento_consultar\(bigint,bigint\)'\)[\s\S]*?ELSE\s+simulacion:=public\.f_private_compensacion_liquidacion_simular\(periodo,col\)/);
    assert.match(datos, /ELSIF p_vista='LIQUIDADO' AND liquidacion IS NOT NULL THEN/);
    assert.match(datos, /l\.id_periodo=periodo AND l\.id_colaborador=col/);
    assert.match(datos, /l\.estado_liquidacion IN\('APROBADA','PAGO_PARCIAL','PAGADA'\)/);
    assert.match(datos, /'importe',d\.importe/);
    assert.match(datos, /WHERE d\.id_liquidacion=liquidacion/);
    assert.match(datos, /WHERE j->>'categoria'<>'SUELDO'/);
    assert.doesNotMatch(datos, /FROM public\.tb_compensacion_equipo_liderazgo|id_subordinado/);
});

test('RPC usan catalogo de rol validado para listado, filtro y detalle sin exponer marcador interno', () => {
    for (const rpc of [resumen, detalle]) {
        assert.match(rpc, /f_private_compensacion_mis_bonos_catalogo\(\(datos->>'perfil_rol'\)::bigint\)/);
        assert.match(rpc, /RETURN \(datos-ARRAY\['registros','perfil_rol'\]\)\|\|resultado/);
        assert.match(rpc, /RAISE EXCEPTION 'Concepto invalido'/);
        assert.match(rpc, /p_tamano NOT IN\(20,50,100\)/);
    }
    assert.equal((resumen.match(/f_private_compensacion_mis_bonos_catalogo\(/g) ?? []).length, 3);
    assert.match(resumen, /FILTER\(WHERE NOT \(r->>'pendiente'\)::boolean\)/);
});

test('proyeccion protege equipo, snapshots y datos financieros en liderazgo, auditoria y descuentos', () => {
    const confirmadas = datos.slice(datos.indexOf('WITH confirmadas AS ('), datos.indexOf('), pendientes_evento AS ('));
    const proteccion = "rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))";
    assert.equal(confirmadas.split(proteccion).length - 1, 4, 'Descripcion y tres campos operativos deben protegerse');
    assert.match(datos, /jsonb_build_object\('codigo',b->>'codigo','mensaje',[\s\S]*?ELSE b->>'mensaje' END\)/);
    assert.match(datos, /ELSE coalesce\(simulacion->'bloqueos','\[\]'\) END/);
    const retorno = datos.slice(datos.indexOf("RETURN jsonb_build_object('registros'"));
    assert.doesNotMatch(retorno, /'miembros'|'tramos'|'total_sueldo'|'datos_origen'|'colaborador'|'regla_snapshot'/);
    assert.doesNotMatch(sql, /RETURN simulacion|RETURN lineas|to_jsonb\(ev\)|to_jsonb\(d\)/);
});

test('pendiente de auditoria es propio, sin dinero, sin duplicar pendiente del responsable', () => {
    const pendientes = datos.slice(datos.indexOf('), pendientes_auditoria AS ('), datos.indexOf('), pendientes_tiktok AS ('));
    assert.match(pendientes, /rol=3 AND ca\.codigo='COMISION_AUDITORIA_ACTIVA' AND p_vista='SEGUIMIENTO'/);
    assert.match(pendientes, /ev\.estado_evento='PENDIENTE' AND ev\.id_colaborador_beneficiario=col/);
    assert.match(pendientes, /ev\.id_colaborador_responsable IS DISTINCT FROM col AND pt\.monto_bono_reportante>0/);
    assert.match(pendientes, /co\.id=pt\.id_concepto_bono_reportante/);
    assert.match(pendientes, /NULL::numeric importe/);
    assert.match(pendientes, /NULL::text documento,NULL::text cliente,NULL::text operacion/);
    assert.match(datos, /CASE WHEN pt\.codigo IS NOT NULL THEN ev\.id_colaborador_responsable=col ELSE ev\.id_colaborador_beneficiario=col END/);
});

test('clientes propios mantienen ventana de 168 horas y barrera MATERIALIZED de operaciones', () => {
    assert.match(datos, /public\.tb_cliente c WHERE p_vista='SEGUIMIENTO' AND c\.id_usuario=usuario/);
    assert.match(datos, /now\(\)<=c\.fecha_registro\+interval '168 hours'/);
    assert.match(datos, /WITH candidatas AS MATERIALIZED \([\s\S]*?op\.id_cliente=c\.id/);
    assert.match(datos, /estados AS MATERIALIZED/);
    assert.match(datos, /BETWEEN c\.fecha_registro AND c\.fecha_registro\+interval '168 hours'/);
    assert.match(datos, /f_private_compensacion_tiktok_clientes\(col\)/);
});

test('helper 55 depende de 44, exige permiso y colaborador activo, limita Jefe a cargo vigente', () => {
    assert.match(helper, /ctx:=public\.f_private_compensacion_atencion_contexto\(\)/);
    assert.match(helper, /NOT coalesce\(\(ctx->>'puede_registrar'\)::boolean,false\)/);
    assert.match(helper, /coalesce\(\(ctx->>'es_admin'\)::boolean,false\)/);
    assert.match(helper, /NOT coalesce\(u\.flag_super_admin,false\)/);
    assert.match(helper, /u\.id_rol=4 OR \(u\.id_rol=3 AND EXISTS/);
    assert.match(helper, /ca\.codigo='JEFE_TIENDA'/);
    assert.match(helper, /a\.id_colaborador=c\.id/);
    assert.match(helper, /u\.auth_user_id=auth\.uid\(\)/);
    assert.match(helper, /America\/Lima'\)::date BETWEEN a\.fecha_inicio AND coalesce\(a\.fecha_fin,'infinity'::date\)/);
    for (const alias of ['eu', 'ec', 'ea', 'ect']) assert.match(helper, new RegExp(`upper\\(btrim\\(${alias}\\.nombre\\)\\)='ACTIVO'`));
});

test('55 conserva identidad propia, duplicados y ventana inclusiva con proyeccion LIVE sin doble bono', () => {
    // 55 evolved to expose General + LIVE and use the final-payment helper (57).
    // A historical byte hash rejected those approved changes without testing security.
    const validar = fn(clientes, 'f_get_compensacion_cliente_nuevo_validar');
    const registrar = fn(clientes, 'f_post_compensacion_cliente_nuevo');
    const listar = fn(clientes, 'f_get_compensacion_clientes_nuevos');
    for (const rpc of [validar, registrar, listar]) {
        assert.match(rpc, /f_private_compensacion_cliente_nuevo_usuario\(\)/);
        assert.doesNotMatch(rpc.split('RETURNS')[0], /p_id_(?:usuario|colaborador|rol|sucursal)/);
        assert.match(rpc, /SECURITY DEFINER SET search_path=pg_catalog,public,auth/);
    }
    assert.match(validar, /id=p_id_excluir AND id_usuario=public\.f_private_compensacion_cliente_nuevo_usuario\(\)/);
    assert.match(validar, /FROM public\.tb_cliente_his/);
    assert.match(registrar, /pg_advisory_xact_lock/);
    assert.match(registrar, /IF \(public\.f_get_compensacion_cliente_nuevo_validar\(p_documento,p_tipo_documento\)->>'existe'\)::boolean THEN/);
    assert.match(registrar, /'vence',nuevo\.fecha_registro\+interval '168 hours'/);
    assert.match(listar, /WHERE c\.id_usuario=usuario/);
    assert.match(listar, /f_private_compensacion_cliente_nuevo_operacion_estado\(op\.id\)->>'fecha_pago'\)::timestamptz BETWEEN c\.fecha_registro AND c\.fecha_registro\+interval '168 hours'/);
    assert.match(listar, /NOT EXISTS\(SELECT 1 FROM public\.tb_operacion_proceso_eliminada e WHERE e\.id_operacion_proceso=op\.id\)/);
    assert.match(listar, /CASE WHEN canal\.es_live AND live\.j IS NULL THEN 'EN_REVISION'/);
    assert.match(listar, /WHEN canal\.es_live THEN NULL WHEN pagada\.id IS NULL THEN 0::numeric ELSE bono\.ganancia END ganancia/);
});

test('59 permanece de lectura, sin tarifas fijas, tablas nuevas ni escrituras', () => {
    const source = sql.replace(/--[^\n]*/g, '');
    assert.doesNotMatch(source, /\b(?:INSERT|UPDATE|DELETE|ALTER|TRUNCATE|DROP TABLE|CREATE TABLE)\b/i);
    assert.doesNotMatch(source, /\b(?:70\.00|200\.00|50\.00|30\.00|0\.30|0\.40|0\.20|2\.00|1\.00)\b/);
    for (const body of [datos, resumen, detalle]) assert.match(body, /STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth/);
});

test('helpers privados y RPC autenticadas; generadores DROP limitados a las firmas afectadas', () => {
    for (const signature of ['f_private_compensacion_mis_bonos_catalogo()', 'f_private_compensacion_mis_bonos_catalogo(bigint)', 'f_private_compensacion_mis_bonos_datos(date,text)']) {
        const revoke = sql.split('\n').find((l) => l.startsWith('REVOKE ALL') && l.includes(signature));
        assert.ok(revoke?.endsWith('FROM PUBLIC,anon,authenticated;'), signature);
    }
    assert.match(clientes, /REVOKE ALL ON FUNCTION public\.f_private_compensacion_cliente_nuevo_usuario\(\) FROM PUBLIC,anon,authenticated/);
    const drop59 = sql.slice(sql.lastIndexOf("SELECT 'DROP FUNCTION IF EXISTS '"));
    assert.match(drop59, /WHERE p\.proname IN \('f_private_compensacion_mis_bonos_datos','f_private_compensacion_dashboard_filtrar',\s*'f_get_compensacion_mis_bonos_descuentos','f_get_compensacion_mis_bonos_descuentos_detalle'\)/);
    assert.doesNotMatch(drop59, /mis_bonos_catalogo/);
    const drop55 = clientes.slice(clientes.lastIndexOf("SELECT 'DROP FUNCTION IF EXISTS '"));
    const affected55 = drop55.match(/WHERE p\.proname IN \(([^)]+)\)/)?.[1].match(/'([^']+)'/g)?.map((name) => name.slice(1, -1));
    assert.deepEqual(affected55, ['f_get_compensacion_cliente_nuevo_validar', 'f_post_compensacion_cliente_nuevo', 'f_get_compensacion_clientes_nuevos']);
    for (const name of affected55) assert.match(clientes, new RegExp(`REVOKE ALL ON FUNCTION[^;]*public\\.${name}\\([^;]*FROM PUBLIC,anon;`));
    assert.match(sql, /GRANT EXECUTE ON FUNCTION public\.f_get_compensacion_mis_bonos_descuentos\(date,text,text,text,integer,integer,text,date,date,text\),public\.f_get_compensacion_mis_bonos_descuentos_detalle\(date,text,text,integer,integer,text,date,date,text\)[^;]+TO authenticated/);
});
