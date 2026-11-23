// Contratos de fuente SQL: sin conexiones ni escrituras DB. No sustituyen fixtures PostgreSQL.
// node --test backend/backend_pruebas/facturacion-mis-bonos.test.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import test from 'node:test';

const read = (name) => readFileSync(new URL(`../backend_implementacion/${name}`, import.meta.url), 'utf8').replace(/\r\n/g, '\n');
const sql = read('59.compensaciones_mis_bonos_descuentos.sql');
const config = read('17.compensaciones_personal_configuracion.sql');
const roles = readFileSync(new URL('../backed_tablas_test/02.tb_rol.sql', import.meta.url), 'utf8');
const fn = (name, args = '') => {
    const start = sql.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(${args}`);
    assert.ok(start >= 0, name);
    const end = sql.indexOf('\n$$;', start);
    assert.ok(end > start, name);
    return sql.slice(start, end + 4);
};
const legacy = fn('f_private_compensacion_mis_bonos_catalogo', ')');
const catalog = fn('f_private_compensacion_mis_bonos_catalogo', 'p_id_rol');
const data = fn('f_private_compensacion_mis_bonos_datos');
const summary = fn('f_get_compensacion_mis_bonos_descuentos');
const detail = fn('f_get_compensacion_mis_bonos_descuentos_detalle');
const branch = (alias, role) => {
    const m = catalog.match(new RegExp(`SELECT ${alias}\\.\\* FROM \\(VALUES([\\s\\S]*?)\\) ${alias}\\(codigo,concepto,tipo,fuentes\\) WHERE p_id_rol=${role}`));
    assert.ok(m, `Catalogo rol ${role}`);
    return [...m[1].matchAll(/\('([^']+)','([^']+)','([^']+)',ARRAY\[([^\]]+)\]\)/g)].map((r) => ({
        code: r[1], type: r[3], sources: [...r[4].matchAll(/'([^']+)'/g)].map((s) => s[1]),
    }));
};
const fact = branch('f', 5);
const jefe = branch('j', 3);
const factCodes = [
    'BONO_PUNTUALIDAD', 'BONO_DETECCION_ERROR_PAGO', 'BONO_OPERACION_EXTRA', 'BONO_INNOVACION',
    'COMISION_REFERIDO', 'PENALIDAD_TARDANZA', 'FAC_ERROR_SOLUCION', 'FAC_ERROR_SIN_SOLUCION', 'FAC_UNIFORME', 'FAC_INDISCIPLINA',
];

test('rol 5 confirmado por catalogo local; rol 2 Pagos no entra en MIS_BONOS', () => {
    assert.match(roles, /VALUES \(5, 'Facturación'/);
    assert.match(roles, /VALUES \(2, 'Área de Pagos'/);
    assert.match(data, /rol NOT IN\(3,4,5\)/);
    assert.deepEqual([...catalog.matchAll(/WHERE p_id_rol=(\d+)/g)].map((m) => Number(m[1])), [4, 3, 5]);
});

test('pagina 4 contiene solo diez conceptos, cuatro bonos, una comision y cinco descuentos', () => {
    assert.deepEqual(fact.map((r) => r.code), factCodes);
    assert.deepEqual(['BONO', 'COMISION', 'DESCUENTO'].map((type) => fact.filter((r) => r.type === type).length), [4, 1, 5]);
    assert.equal(new Set(fact.flatMap((r) => r.sources)).size, 10);
    for (const row of fact) {
        assert.deepEqual(row.sources, [row.code]);
        assert.ok(config.includes(`'FACTURACION', '${row.code}'`), `Fuente configurada: ${row.code}`);
    }
});

test('ATC conserva su funcion exacta y Jefe sus dieciocho conceptos sin fuentes FAC', () => {
    assert.equal(createHash('sha256').update(legacy).digest('hex'), 'e8c6cdc80abe564bf9b35e336bcfbc53c6ea9e4d487657c9994aeefa79057787');
    assert.match(catalog, /SELECT ca\.\* FROM public\.f_private_compensacion_mis_bonos_catalogo\(\) ca WHERE p_id_rol=4/);
    assert.equal(jefe.length, 18);
    assert.ok(jefe.some((r) => r.code === 'BONO_LIDERAZGO'));
    assert.ok(jefe.some((r) => r.code === 'COMISION_AUDITORIA_ACTIVA'));
    assert.ok(jefe.every((r) => r.sources.every((s) => !s.startsWith('FAC_'))));
});

test('sesion propia y activa, sin bypass administrativo ni parametro de identidad', () => {
    assert.match(data, /f_private_compensacion_contexto\('MIS_BONOS','CONSULTAR'\)/);
    assert.match(data, /ctx->>'alcance' IS DISTINCT FROM 'PROPIO'/);
    assert.match(data, /u\.id=usuario AND u\.auth_user_id=auth\.uid\(\) AND c\.id=col AND NOT coalesce\(u\.flag_super_admin,false\)/);
    for (const alias of ['eu', 'ec']) assert.ok(data.includes(`upper(btrim(${alias}.nombre))='ACTIVO'`));
    for (const rpc of [summary, detail]) {
        assert.doesNotMatch(rpc.split('RETURNS')[0], /p_id_(usuario|colaborador|rol|sucursal)/);
        assert.match(rpc, /datos:=public\.f_private_compensacion_dashboard_filtrar\([\s\S]*?public\.f_private_compensacion_mis_bonos_datos\(p_mes,p_vista\),p_mes,p_estado,p_desde,p_hasta,p_criterio\)/);
    }
});

test('Facturacion requiere cargo activo vigente en Lima sin exigir sede', () => {
    const guard = data.slice(data.indexOf('IF rol=5'), data.indexOf('IF p_mes IS NULL'));
    assert.match(guard, /ctx->>'es_admin'/);
    assert.match(guard, /ctx->>'es_super_admin'/);
    assert.match(guard, /OR NOT EXISTS\(/);
    assert.match(guard, /ca\.codigo='FACTURACION'/);
    for (const alias of ['ea', 'ect']) assert.ok(guard.includes(`upper(btrim(${alias}.nombre))='ACTIVO'`));
    assert.match(guard, /a\.id_colaborador=col AND \(now\(\) AT TIME ZONE 'America\/Lima'\)::date\s+BETWEEN a\.fecha_inicio AND coalesce\(a\.fecha_fin,'infinity'::date\)/);
    assert.doesNotMatch(guard, /sucursal|tienda|p_mes/);
    assert.ok(data.indexOf(guard) < data.indexOf('simulacion:=public.'));
});

test('descuentos usan pt.codigo tanto liquidados/simulados como pendientes; no concepto generico', () => {
    assert.match(data, /pt\.id=coalesce\(nullif\(j->'datos_origen'->>'id_penalidad_tipo',''\)::bigint,ev\.id_penalidad_tipo\)/);
    assert.match(data, /CASE WHEN j->>'naturaleza'='DESCUENTO' AND pt.codigo IS NOT NULL THEN pt.codigo ELSE j->>'concepto_codigo' END=ANY\(ca.fuentes\)/);
    assert.match(data, /CASE WHEN pt.codigo IS NOT NULL AND ev.id_colaborador_responsable=col THEN pt.codigo ELSE co.codigo END\)=ANY\(ca.fuentes\)/);
    assert.match(data, /CASE WHEN pt.codigo IS NOT NULL THEN ev.id_colaborador_responsable=col ELSE ev.id_colaborador_beneficiario=col END/);
});

test('motor propio conserva importes y liquidacion oficial, pendientes sin importe', () => {
    assert.match(data, /f_private_compensacion_liquidacion_simular\(periodo,col\)/);
    assert.match(data, /l\.id_periodo=periodo AND l\.id_colaborador=col/);
    assert.match(data, /l\.estado_liquidacion IN\('APROBADA','PAGO_PARCIAL','PAGADA'\)/);
    assert.match(data, /\(j->>'importe'\)::numeric importe,false pendiente/);
    assert.match(data, /0::numeric cantidad,NULL::numeric importe,true pendiente/);
    assert.match(data, /WHERE j->>'categoria'<>'SUELDO'/);
    assert.match(summary, /FILTER\(WHERE NOT \(r->>'pendiente'\)::boolean\)/);
});

test('Facturacion no expone titulo libre, identidades ni snapshots; excluye pendientes ATC/Jefe', () => {
    const confirmed = data.slice(data.indexOf('WITH confirmadas AS ('), data.indexOf('), pendientes_evento AS ('));
    assert.equal((confirmed.match(/CASE WHEN rol=5 OR \(rol=3 AND/g) ?? []).length, 4);
    assert.match(data, /CASE WHEN rol IN\(3,5\) THEN ca.concepto ELSE coalesce\(nullif\(ev.titulo,''\),ca.concepto\) END descripcion/);
    assert.match(data, /f_private_compensacion_tiktok_clientes\(col\) t WHERE p_vista='SEGUIMIENTO' AND rol IN\(3,4\)/);
    assert.match(data, /tb_cliente c WHERE p_vista='SEGUIMIENTO' AND c.id_usuario=usuario AND rol IN\(3,4\)/);
    assert.match(data, /WHERE rol=3 AND ca.codigo='COMISION_AUDITORIA_ACTIVA'/);
    assert.match(data, /CASE WHEN rol=5 THEN 'El motor tiene una observacion en el periodo propio.' ELSE b->>'mensaje' END/);
    assert.doesNotMatch(data, /RETURN simulacion|RETURN lineas|to_jsonb\(ev\)|FROM public\.tb_compensacion_equipo/);
});

test('RPC conservan firmas, catalogo del rol validado, filtros y paginacion en servidor', () => {
    assert.match(summary, /p_mes date,p_vista text,p_tipo text,p_concepto text,p_pagina integer,p_tamano integer,\s+p_estado text,p_desde date,p_hasta date,p_criterio text\)/);
    assert.match(detail, /p_mes date,p_vista text,p_concepto text,p_pagina integer,p_tamano integer,\s+p_estado text,p_desde date,p_hasta date,p_criterio text\)/);
    for (const rpc of [summary, detail]) {
        assert.match(rpc, /f_private_compensacion_mis_bonos_catalogo\(\(datos->>'perfil_rol'\)::bigint\)/);
        assert.match(rpc, /RAISE EXCEPTION 'Concepto invalido'/);
        assert.match(rpc, /p_tamano NOT IN\(20,50,100\)/);
        assert.match(rpc, /LIMIT p_tamano OFFSET \(p_pagina::bigint-1\)\*p_tamano/);
        assert.match(rpc, /RETURN \(datos-ARRAY\['registros','perfil_rol'\]\)/);
    }
});

test('SQL59 permanece lectura, sin tarifas nuevas; helpers privados y DROP exacto de afectados', () => {
    const code = sql.replace(/--[^\n]*/g, '');
    assert.doesNotMatch(code, /\b(?:INSERT|UPDATE|DELETE|ALTER|TRUNCATE|CREATE TABLE|DROP TABLE)\b/i);
    assert.doesNotMatch(code, /\b(?:50\.00|20\.00|100\.00|200\.00|0\.20|0\.40|0\.70)\b/);
    assert.match(sql, /REVOKE ALL ON FUNCTION public\.f_private_compensacion_mis_bonos_catalogo\(\),public\.f_private_compensacion_mis_bonos_catalogo\(bigint\),public\.f_private_compensacion_mis_bonos_datos\(date,text\),public\.f_private_compensacion_dashboard_filtrar\(jsonb,date,text,date,date,text\) FROM PUBLIC,anon,authenticated/);
    const drop = sql.slice(sql.lastIndexOf("SELECT 'DROP FUNCTION IF EXISTS '"));
    const affected = drop.match(/WHERE p\.proname IN \(([^)]+)\)/)?.[1];
    assert.ok(affected);
    assert.deepEqual([...affected.matchAll(/'(f_[^']+)'/g)].map((m) => m[1]), ['f_private_compensacion_mis_bonos_datos', 'f_private_compensacion_dashboard_filtrar', 'f_get_compensacion_mis_bonos_descuentos', 'f_get_compensacion_mis_bonos_descuentos_detalle']);
    assert.doesNotMatch(drop, /mis_bonos_catalogo/);
    assert.match(drop, /pg_get_function_identity_arguments\(p.oid\)/);
});
