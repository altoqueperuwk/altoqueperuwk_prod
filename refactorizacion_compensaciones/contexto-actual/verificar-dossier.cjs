// Verifica documentación e inventarios locales; no ejecuta aplicación ni SQL.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '../..');
const errors = [];
const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, 'mapa-proyecto.json'), 'utf8'));
const sha = bytes => crypto.createHash('sha256').update(bytes).digest('hex');
for (const f of manifest.files) {
    const p = path.join(root, f.path);
    if (!fs.existsSync(p)) errors.push(`Archivo ausente: ${f.path}`);
    else if (sha(fs.readFileSync(p)) !== f.sha256) errors.push(`Inventario obsoleto: ${f.path}`);
}
const sources = JSON.parse(fs.readFileSync(path.join(__dirname, 'fuentes/manifest.json'), 'utf8'));
for (const f of sources.files) {
    const p = path.join(__dirname, 'fuentes', f.destination);
    if (f.missing || !fs.existsSync(p)) errors.push(`Fuente ausente: ${f.destination}`);
    else if (sha(fs.readFileSync(p)) !== f.sha256) errors.push(`Hash de fuente: ${f.destination}`);
}
const docs = fs.readdirSync(__dirname).filter(f => /\.md$/.test(f));
let links = 0;
for (const file of docs) {
    const text = fs.readFileSync(path.join(__dirname, file), 'utf8');
    for (const m of text.matchAll(/\[[^\]]*\]\(([^)]+)\)/g)) {
        let target = m[1].replace(/^<|>$/g, '').split('#')[0];
        if (!target || /^(?:https?:|plugin:|app:)/i.test(target)) continue;
        target = decodeURIComponent(target);
        const p = path.resolve(__dirname, target);
        links++;
        if (!fs.existsSync(p)) errors.push(`Enlace roto en ${file}: ${target}`);
    }
}
const coverage = fs.readFileSync(path.join(__dirname, '05-cobertura-pdf-legacy.md'), 'utf8');
const rows = [...coverage.matchAll(/^\| C\d{2} · /gm)];
const ids = new Set([...coverage.matchAll(/^\| (C\d{2}) · /gm)].map(m => m[1]));
if (rows.length !== 135 || ids.size !== 40) errors.push(`Cobertura inesperada: ${rows.length} filas / ${ids.size} conceptos`);
for (const p of ['src/features/compensaciones/incidencias/caza-errores-form.tsx', 'backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql', 'supabase/functions/calificacion-publica/index.ts']) {
    if (!manifest.files.some(f => f.path === p)) errors.push(`Mapa incompleto: ${p}`);
}
console.log(JSON.stringify({ files: manifest.files.length, links, sourceCopies: sources.files.length, conceptRows: rows.length, concepts: ids.size, errors }, null, 2));
process.exitCode = errors.length ? 1 : 0;
