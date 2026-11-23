// Contratos de fuente y especificacion temporal: no ejecuta SQL ni escribe DB.
// node --test backend/backend_pruebas/facturacion-descuentos.test.mjs
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

const read = (name) => readFileSync(new URL(`../backend_implementacion/${name}`, import.meta.url), 'utf8').replace(/\r\n/g, '\n');
const sql = read('69.compensaciones_facturacion_descuentos.sql');
const jefe = read('65.compensaciones_jefatura_descuentos.sql');
const code = (s) => s.replace(/--[^\n]*/g, '');
const temporal = (s, prefix) => code(s.slice(s.indexOf(`  IF pt.codigo='${prefix}_UNIFORME'`), s.indexOf('\nEND;')))
    .replaceAll(prefix, 'CARGO').replace(/\s+/g, '');

test('contrato privado numeric STABLE, sin escrituras, publicaciones, cuadro ni tarifas fijas', () => {
    assert.match(sql, /FUNCTION public\.f_private_compensacion_facturacion_descuento_incidente\(p_id_evento bigint\)\s+RETURNS numeric\s+LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public/);
    assert.equal((sql.match(/CREATE OR REPLACE FUNCTION/g) ?? []).length, 1);
    assert.doesNotMatch(code(sql), /\b(?:INSERT|UPDATE|DELETE|ALTER|TRUNCATE|NOTIFY|GRANT|CREATE TABLE|DROP TABLE)\b/i);
    assert.doesNotMatch(code(sql), /\b(?:10|15|20|50)\b/);
    assert.doesNotMatch(sql, /cuadro|JEFE_|ATC_/);
    assert.match(sql, /REVOKE ALL ON FUNCTION public\.f_private_compensacion_facturacion_descuento_incidente\(bigint\)\s+FROM PUBLIC,anon,authenticated/);
});

test('candidato existente, codigos FAC explicitos, snapshot PT y mes del hecho obligatorio', () => {
    assert.match(sql, /IF ev.id IS NULL THEN RAISE EXCEPTION/);
    assert.match(sql, /pt:=public\.f_private_compensacion_incidencia_penalidad_registrada\(p_id_evento\)/);
    assert.match(sql, /pt.codigo IS NULL OR pt.codigo NOT IN \('FAC_UNIFORME','FAC_INDISCIPLINA'\)/);
    assert.match(sql, /dia:=\(ev.fecha_evento AT TIME ZONE 'America\/Lima'\)::date/);
    assert.match(sql, /mes:=date_trunc\('month',dia\)::date/);
    assert.match(sql, /ev.periodo_imputacion IS DISTINCT FROM mes/);
    assert.match(sql, /IF ev.estado_evento NOT IN \('PENDIENTE','APROBADO','LIQUIDADO'\) THEN RETURN 0::numeric/);
    assert.match(sql, /RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END/);
});

test('cargo FACTURACION de PT y ultima asignacion activa al hecho, sin exigir rol o sede al actor', () => {
    const guard = sql.slice(sql.indexOf('  IF NOT EXISTS ('), sql.indexOf("  IF pt.codigo='FAC_UNIFORME'"));
    assert.match(guard, /a.id_colaborador=ev.id_colaborador_responsable/);
    assert.match(guard, /upper\(btrim\(ea.nombre\)\)='ACTIVO'/);
    assert.match(guard, /dia BETWEEN a.fecha_inicio AND coalesce\(a.fecha_fin,'infinity'::date\)/);
    assert.match(guard, /ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1/);
    assert.match(guard, /ca.codigo='FACTURACION' AND ca.id=pt.id_cargo/);
    assert.doesNotMatch(code(sql), /auth.uid|id_rol|id_sucursal|CURRENT_DATE|now\(\)/);
});

test('nucleo cronologico conserva exactamente SQL65 sustituyendo solo codigos de cargo', () => {
    assert.ok(temporal(sql, 'FAC').length > 500);
    assert.equal(temporal(sql, 'FAC'), temporal(jefe, 'JEFE'));
    assert.equal((sql.match(/ant.id<>ev.id/g) ?? []).length, 2);
    assert.equal((sql.match(/\(ant.fecha_evento,ant.id\)<\(ev.fecha_evento,ev.id\)/g) ?? []).length, 2);
    assert.equal((sql.match(/ant.estado_evento IN \('APROBADO','LIQUIDADO'\)/g) ?? []).length, 2);
    assert.equal((sql.match(/ant.criterios_validacion_snapshot->>'codigo_penalidad'/g) ?? []).length, 2);
    assert.equal((sql.match(/ant.datos#>>'\{penalidad_tipo_snapshot,codigo\}',ap.codigo/g) ?? []).length, 2);
    assert.doesNotMatch(code(sql), /fecha_decision|fecha_revision|fecha_actualizacion/);
});

test('tardanza es propia, previa, del mismo mes y de carga confirmada o correccion manual', () => {
    assert.match(sql, /j.id_colaborador=ev.id_colaborador_responsable AND j.fecha>=mes AND j.fecha<dia/);
    assert.match(sql, /j.id_carga IS NULL OR c.estado_carga='CONFIRMADA'/);
    assert.match(sql, /j.estado_dia NOT IN \('PENDIENTE','DATOS_INCONSISTENTES','SIN_MARCACION'\)/);
    assert.match(sql, /j.entrada_real>j.entrada_programada\+interval '5 minutes'/);
});

test('consulta DROP final enumera exclusivamente la funcion nueva', () => {
    const drop = sql.slice(sql.lastIndexOf("SELECT 'DROP FUNCTION IF EXISTS '"));
    assert.deepEqual([...drop.matchAll(/'(f_[^']+)'/g)].map((m) => m[1]), ['f_private_compensacion_facturacion_descuento_incidente']);
    assert.match(drop, /pg_get_function_identity_arguments\(p.oid\)/);
    assert.match(drop, /ORDER BY n.nspname, p.proname;\s*$/);
});

// Especificacion ejecutable del resultado esperado; NO es ejecucion del helper SQL.
const make = (id, day, type = 'FAC_UNIFORME', extra = {}) => ({
    id, day, month: day.slice(0, 7), at: `${day}T10:00:00-05:00`, type,
    person: 18, state: 'APROBADO', rate: type === 'FAC_UNIFORME' ? 10 : 15, ...extra,
});
const before = (a, b) => a.at < b.at || (a.at === b.at && a.id < b.id);
const confirmed = (e) => ['APROBADO', 'LIQUIDADO'].includes(e.state);
function expected(e, all, tardies = []) {
    if (!['PENDIENTE', 'APROBADO', 'LIQUIDADO'].includes(e.state)) return 0;
    const prior = all.filter((p) => p.id !== e.id && p.person === e.person && confirmed(p) && before(p, e));
    if (e.type === 'FAC_UNIFORME' && prior.some((p) => p.day === e.day && p.type === e.type)) return 0;
    const lost = prior.some((p) => p.month === e.month && p.day.slice(0, 7) === e.month && ['FAC_UNIFORME', 'FAC_INDISCIPLINA'].includes(p.type))
        || tardies.some((j) => j.person === e.person && j.day.slice(0, 7) === e.month && j.day < e.day && j.minutes > 5
            && (j.manual || j.confirmed) && !['PENDIENTE', 'DATOS_INCONSISTENTES', 'SIN_MARCACION'].includes(j.state));
    return lost ? e.rate : 0;
}

test('primer hecho pierde bono sin multa; uniforme cobra una vez por dia posterior', () => {
    const all = [make(1, '2026-10-02'), make(2, '2026-10-02'), make(3, '2026-10-03'), make(4, '2026-10-03')];
    assert.deepEqual(all.map((e) => expected(e, all)), [0, 0, 10, 0]);
});

test('indisciplina y uniforme comparten perdida y desempatan cronologia con ID', () => {
    const all = [make(1, '2026-10-02', 'FAC_INDISCIPLINA'), make(2, '2026-10-02', 'FAC_INDISCIPLINA'), make(3, '2026-10-03')];
    assert.deepEqual(all.map((e) => expected(e, all)), [0, 15, 10]);
    assert.equal(expected(all[0], all), 0, 'El propio hecho no es antecedente');
});

test('aprobar posterior antes que anterior no altera el orden del hecho ni snapshots congelados', () => {
    const early = make(2, '2026-10-02');
    const late = make(1, '2026-10-03');
    const frozen = expected(late, [late]);
    assert.equal(frozen, 0);
    assert.equal(expected(early, [late, early]), 0);
    assert.equal(expected(late, [late, early]), 10);
    assert.equal(frozen, 0);
});

test('pendientes/rechazados/otro colaborador/mes/cargo no habilitan multa', () => {
    const e = make(9, '2026-10-06');
    const prior = [make(1, '2026-10-02', 'FAC_UNIFORME', { state: 'PENDIENTE' }),
        make(2, '2026-10-02', 'FAC_INDISCIPLINA', { state: 'RECHAZADO' }),
        make(3, '2026-10-02', 'FAC_UNIFORME', { person: 99 }), make(4, '2026-09-30'),
        make(5, '2026-10-02', 'JEFE_UNIFORME'), make(6, '2026-10-02', 'ATC_INDISCIPLINA')];
    assert.equal(expected(e, [e, ...prior]), 0);
    assert.equal(expected(e, [e, make(7, '2026-10-02', 'FAC_INDISCIPLINA', { state: 'LIQUIDADO' })]), 10);
    assert.equal(expected({ ...e, state: 'RECHAZADO' }, [make(8, '2026-10-02')]), 0);
});

test('tardanza >5 confirmada previa cobra; mismo dia, posterior, otro mes o inconsistente no', () => {
    const e = make(9, '2026-10-06');
    const j = { person: 18, day: '2026-10-05', minutes: 6, confirmed: true, state: 'TARDANZA' };
    assert.equal(expected(e, [e], [j]), 10);
    assert.equal(expected(e, [e], [{ ...j, confirmed: false, manual: true }]), 10);
    for (const change of [{ day: '2026-10-06' }, { day: '2026-10-07' }, { day: '2026-09-30' }, { minutes: 5 },
        { confirmed: false }, { person: 99 }, { state: 'PENDIENTE' }, { state: 'DATOS_INCONSISTENTES' }, { state: 'SIN_MARCACION' }]) {
        assert.equal(expected(e, [e], [{ ...j, ...change }]), 0, JSON.stringify(change));
    }
});

test('tarifa modificada en PT y candidato pendiente mantienen importes configurables', () => {
    const early = make(1, '2026-10-02');
    const late = make(2, '2026-10-03', 'FAC_UNIFORME', { state: 'PENDIENTE', rate: 23.75 });
    assert.equal(expected(late, [early, late]), 23.75);
    assert.equal(expected({ ...late, type: 'FAC_INDISCIPLINA', rate: 31.25 }, [early, late]), 31.25);
});
