// Solo aplica el archivo 35 al destino explícitamente marcado como development.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection } = require('./db-development.cjs');
const c = connection(process.argv[2]);
async function run() {
    try {
        await c.connect();
        const source = fs.readFileSync(path.join(root, 'backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql'), 'utf8');
        await c.query(source);
        await c.query("NOTIFY pgrst,'reload schema'");
        console.log('Archivo 35 aplicado en desarrollo. No se generaron enlaces ni respuestas.');
    } finally { await c.end(); }
}
run().catch((error) => { console.error(error.message); process.exitCode = 1; });
