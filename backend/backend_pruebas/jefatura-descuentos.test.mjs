import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

const read = (name) => readFileSync(new URL(name, import.meta.url), 'utf8').replace(/\r\n/g, '\n');
const sql = read('../backend_implementacion/65.compensaciones_jefatura_descuentos.sql');
const incidencias = read('../backend_implementacion/29.compensaciones_incidencias_funciones.sql');
const start = incidencias.indexOf('CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_resolver(');
const end = incidencias.indexOf('CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_observar(', start);
const resolver = incidencias.slice(start, end);
const incidente = sql.slice(0, sql.indexOf('CREATE OR REPLACE FUNCTION public.f_private_compensacion_jefatura_cuadro('));
const cuadro = sql.slice(incidente.length);
const code = (s) => s.replace(/--[^\n]*/g, '');

test('SQL29 conserva la validacion de alcance y las restricciones de resolucion de Jefatura', () => {
    assert.match(incidencias, /f_private_compensacion_incidencia_validar_alcance/);
    assert.match(incidencias, /f_post_tb_compensacion_incidencia_descargo/);
    assert.match(resolver, /v_id_actor = v_evento\.id_usuario_registra/);
    assert.match(resolver, /f_private_compensacion_jefatura_descuento_incidente\(p_id\)/);
});

test('contratos privados, sin DML ni tarifas fijas en SQL65', () => {
    assert.match(sql, /f_private_compensacion_jefatura_descuento_incidente\(p_id_evento bigint\)\s+RETURNS numeric/);
    assert.match(sql, /f_private_compensacion_jefatura_cuadro\(\s+p_id_periodo bigint,p_colaborador bigint,p_base_comisiones numeric\s+\)\s+RETURNS SETOF jsonb/);
    assert.equal((sql.match(/FROM PUBLIC,anon,authenticated/g) ?? []).length, 2);
    assert.doesNotMatch(code(sql), /\b(?:INSERT|UPDATE|DELETE|ALTER|CREATE TABLE|GRANT EXECUTE)\b/i);
    assert.doesNotMatch(code(sql), /\b(?:20|15|30|60|90)\b/);
    assert.match(incidente, /THEN pt\.monto_referencia ELSE 0::numeric/);
});

test('orden cronologico reproducible y no orden de aprobacion, self excluido', () => {
    assert.equal((incidente.match(/ant\.id<>ev\.id/g) ?? []).length, 2);
    assert.equal((incidente.match(/\(ant\.fecha_evento,ant\.id\)<\(ev\.fecha_evento,ev\.id\)/g) ?? []).length, 2);
    assert.equal((incidente.match(/ant\.estado_evento IN \('APROBADO','LIQUIDADO'\)/g) ?? []).length, 2);
    assert.match(incidente, /ant\.periodo_imputacion=mes/);
    assert.match(incidente, /America\/Lima'\)::date=dia/);
    assert.match(incidente, /j\.fecha>=mes AND j\.fecha<dia/);
    assert.match(incidente, /c\.estado_carga='CONFIRMADA'/);
    assert.match(incidente, /j\.entrada_real>j\.entrada_programada\+interval '5 minutes'/);
    assert.doesNotMatch(incidente, /fecha_decision|fecha_revision|fecha_actualizacion/);
});

test('resolver serializa antes de leer duplicados y congela/retorna el importe real', () => {
    assert.ok(resolver.indexOf('pg_advisory_xact_lock') < resolver.indexOf('FROM public.tb_compensacion_evento_referencia actual'));
    assert.equal((resolver.match(/pg_advisory_xact_lock/g) ?? []).length, 2);
    assert.match(resolver, /compensacion:incidencia:persona:[\s\S]*v_evento\.periodo_imputacion/);
    assert.match(resolver, /v_importe_descuento := v_penalidad\.monto_referencia/);
    assert.match(resolver, /IF v_penalidad\.codigo IN \('JEFE_UNIFORME','JEFE_INDISCIPLINA'\) THEN\s+v_importe_descuento := public\.f_private_compensacion_jefatura_descuento_incidente\(p_id\)/);
    assert.match(resolver, /importe_aprobado = v_importe_descuento/);
    assert.match(resolver, /THEN v_importe_descuento ELSE NULL/);
    assert.match(resolver, /'pierde_bono_puntualidad',true/);
    assert.match(resolver, /v_id_actor = v_evento\.id_usuario_registra/);
    assert.match(resolver, /v_penalidad\.requiere_respuesta/);
});

test('cuadro exige revision administrativa explicita y configura importe mensual, no monto por evento', () => {
    assert.match(resolver, /u\.id_rol=1 OR coalesce\(u\.flag_super_admin,false\)/);
    assert.match(resolver, /IF NOT v_revision_admin OR NULLIF\(TRIM\(p_comentario\),''\) IS NULL THEN/);
    assert.match(resolver, /v_importe_descuento := 0/);
    assert.match(cuadro, /revision_admin_confirmada/);
    assert.match(cuadro, /r\.decision='APROBADO' AND r\.etapa='DECISION_SEDE'/);
    assert.match(cuadro, /count\(\*\), \(array_agg\(e\.id ORDER BY e\.fecha_evento DESC,e\.id DESC\)\)\[1\]/);
    assert.match(cuadro, /e\.estado_evento IN \('APROBADO','LIQUIDADO'\)/);
    assert.match(cuadro, /e\.id_colaborador_responsable=p_colaborador AND e\.periodo_imputacion=mes/);
    assert.match(cuadro, /cfg->'tramos'/);
    assert.match(cuadro, /coincidencias<>1/);
    assert.match(cuadro, /round\(base\*porcentaje\/100,2\)/);
    assert.match(cuadro, /'cantidad',errores,'tarifa',porcentaje/);
    assert.match(cuadro, /'id_penalidad_tipo',pt\.id/);
    assert.match(cuadro, /'id_evento',ev\.id/);
    assert.match(cuadro, /'JEFE_CUADRO:'\|\|mes::text\|\|':'\|\|p_colaborador::text/);
    assert.equal((cuadro.match(/RETURN NEXT/g) ?? []).length, 1);
});

test('dedup identifica explicitamente cuadro y resta solo el importe manual identificado', () => {
    assert.match(cuadro, /a\.id_concepto=co\.id AND a\.naturaleza='DESCUENTO'/);
    assert.match(cuadro, /a\.estado_ajuste='APROBADO'/);
    assert.doesNotMatch(code(cuadro), /estado_ajuste[^\n]*APLICADO/);
    assert.match(cuadro, /jsonb_build_object\('id_penalidad_tipo',pt\.id\)/);
    assert.match(cuadro, /'codigo_penalidad','JEFE_ERROR_CUADRO','id_plan_version',pt\.id_plan_version/);
    assert.match(cuadro, /btrim\(a\.motivo\) IN \('JEFE_ERROR_CUADRO','JEFE_ERROR_CUADRO:'\|\|pt\.id::text,clave\)/);
    assert.match(cuadro, /IF bruto<=manual THEN RETURN/);
    assert.match(cuadro, /'importe',bruto-manual/);
    assert.doesNotMatch(code(cuadro), /\bILIKE\b|\bLIKE\b/);
});

test('DROP finales solo enumeran las firmas afectadas por esta entrega', () => {
    const names = (s) => [...s.slice(s.lastIndexOf("SELECT 'DROP FUNCTION IF EXISTS '")).matchAll(/'(f_[^']+)'/g)].map((m) => m[1]);
    assert.deepEqual(names(sql), ['f_private_compensacion_jefatura_descuento_incidente', 'f_private_compensacion_jefatura_cuadro']);
    assert.deepEqual(names(incidencias), ['f_private_compensacion_incidencia_validar_alcance', 'f_get_tb_compensacion_incidencia_catalogo', 'f_post_tb_compensacion_incidencia', 'f_post_tb_compensacion_incidencia_resolver', 'f_get_tb_compensacion_incidencia']);
});

// Especificacion ejecutable del contrato temporal, NO ejecucion del SQL.
// Main ejecuta las fixtures SQL reales; ver el contrato y casos en
// backend/documentacion_funcional/jefatura-descuentos.md.
const confirmed = (e) => ['APROBADO', 'LIQUIDADO'].includes(e.state);
const before = (a, b) => a.at < b.at || (a.at === b.at && a.id < b.id);
const make = (id, day, type = 'JEFE_UNIFORME', state = 'APROBADO', at = `${day}T10:00:00-05:00`) => ({ id, day, at, type, state, person: 1, month: day.slice(0, 7), rate: type === 'JEFE_UNIFORME' ? 20 : 15 });
function expected(e, all, tardies = []) {
    const others = all.filter((p) => p.id !== e.id && p.person === e.person && confirmed(p));
    if (e.type === 'JEFE_UNIFORME' && others.some((p) => p.type === e.type && p.day === e.day && before(p, e))) return 0;
    const lost = others.some((p) => p.month === e.month && ['JEFE_UNIFORME', 'JEFE_INDISCIPLINA'].includes(p.type) && before(p, e))
        || tardies.some((j) => j.person === e.person && j.day.slice(0, 7) === e.month && j.day < e.day && j.minutes > 5 && j.confirmed);
    return lost ? e.rate : 0;
}

test('posterior aprobado primero y anterior despues: preliquidacion cobra solo el posterior', () => {
    const early = make(2, '2026-10-03'); const late = make(1, '2026-10-05');
    const frozenLate = expected(late, [late]);
    assert.equal(frozenLate, 0);
    assert.equal(expected(early, [early, late]), 0);
    assert.equal(expected(late, [late, early]), 20);
    assert.equal(frozenLate, 0, 'No se altera el snapshot historico');
});

test('uniforme se cobra una vez por persona/dia y primer dia sigue gratis', () => {
    const first = make(1, '2026-10-02'); const second = make(2, '2026-10-02', 'JEFE_UNIFORME', 'APROBADO', '2026-10-02T12:00:00-05:00');
    const next = make(3, '2026-10-03'); const duplicate = make(4, '2026-10-03');
    const all = [duplicate, next, second, first];
    assert.deepEqual(all.map((e) => expected(e, all)), [0, 20, 0, 0]);
});

test('indisciplina cuenta hechos posteriores, con desempate por ID y ambas causas compartiendo perdida', () => {
    const first = make(1, '2026-10-03', 'JEFE_INDISCIPLINA'); const second = make(2, '2026-10-03', 'JEFE_INDISCIPLINA');
    const uniform = make(3, '2026-10-04');
    assert.deepEqual([first, second, uniform].map((e, _, all) => expected(e, all)), [0, 15, 20]);
});

test('pendiente/rechazado/otro colaborador/otro mes/ATC no habilitan cobro', () => {
    const e = make(9, '2026-10-04');
    const priors = [make(1, '2026-10-01', 'JEFE_UNIFORME', 'PENDIENTE'), make(2, '2026-10-01', 'JEFE_INDISCIPLINA', 'RECHAZADO'),
        { ...make(3, '2026-10-01'), person: 2 }, make(4, '2026-09-30'), make(5, '2026-10-01', 'ATC_UNIFORME')];
    assert.equal(expected(e, [e, ...priors]), 0);
    assert.equal(expected(e, [e, make(6, '2026-10-01', 'JEFE_INDISCIPLINA', 'LIQUIDADO')]), 20);
});

test('tardanza confirmada >5 anterior habilita, mismo dia o posterior no', () => {
    const e = make(1, '2026-10-05');
    const j = { person: 1, day: '2026-10-04', minutes: 6, confirmed: true };
    assert.equal(expected(e, [e], [j]), 20);
    for (const override of [{ day: '2026-10-05' }, { day: '2026-10-06' }, { day: '2026-09-30' }, { minutes: 5 }, { confirmed: false }]) {
        assert.equal(expected(e, [e], [{ ...j, ...override }]), 0);
    }
});

test('escala de configuracion y dedup parcial conservan importe mensual unico', () => {
    const tramos = [{ errores_desde: 1, errores_hasta: 1, porcentaje: 30 }, { errores_desde: 2, errores_hasta: 2, porcentaje: 60 }, { errores_desde: 3, porcentaje: 90 }];
    const amount = (count, config, manual = 0) => Math.max(0, 1000 * config.find((t) => count >= t.errores_desde && count <= (t.errores_hasta ?? Infinity)).porcentaje / 100 - manual);
    assert.deepEqual([1, 2, 3, 5].map((n) => amount(n, tramos)), [300, 600, 900, 900]);
    assert.equal(amount(2, tramos, 100), 500);
    assert.equal(amount(2, tramos, 600), 0);
    assert.equal(amount(2, tramos, 700), 0);
    assert.equal(amount(1, [{ errores_desde: 1, porcentaje: 42 }]), 420, 'Tarifa modificada solo en fixture, no fija en helper');
});
