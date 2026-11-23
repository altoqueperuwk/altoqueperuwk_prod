const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { connection } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const client = connection(path.join(os.tmpdir(), 'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const names = [
    'f_post_tb_compensacion_evento_resolver', 'f_post_compensacion_administracion_revision',
    'f_post_compensacion_captacion_resolver', 'f_post_compensacion_captacion_resolver_concepto',
    'f_post_tb_compensacion_referido_resolver', 'f_post_compensacion_referido_efectivizacion_resolver',
    'f_private_compensacion_atc_trazabilidad_validar',
];
(async () => {
    await client.connect();
    try {
        const { rows } = await client.query('select p.proname, pg_get_functiondef(p.oid) definition from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname=$1 and p.proname=any($2) order by p.proname', ['public', names]);
        const dir = path.resolve('tmp/ui-decisiones');
        fs.mkdirSync(dir, { recursive: true });
        for (const row of rows) fs.writeFileSync(path.join(dir, `${row.proname}.sql`), row.definition);
        console.log(JSON.stringify({ snapshots: rows.map((row) => row.proname) }));
    } finally { await client.end(); }
})().catch((error) => { console.error(error.message); process.exitCode = 1; });
