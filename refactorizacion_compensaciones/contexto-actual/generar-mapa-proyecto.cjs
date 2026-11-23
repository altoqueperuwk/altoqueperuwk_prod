// Inventario estático para traspaso. No conecta a servicios ni ejecuta SQL.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '../..');
const slash = x => x.split(path.sep).join('/');
const rel = x => slash(path.relative(root, x));
const ignored = new Set(['node_modules', '.git', '.temp', 'dist', '.cache', 'archivo-historico']);
function walk(dir) {
    if (!fs.existsSync(dir)) return [];
    return fs.readdirSync(dir, { withFileTypes: true }).flatMap(e => {
        if (ignored.has(e.name) || /^\.env(?:\.|$)/.test(e.name)) return [];
        const p = path.join(dir, e.name);
        return e.isDirectory() ? walk(p) : e.isFile() ? [p] : [];
    });
}
const link = p => `[${p}](../../${p.split('/').map(x => encodeURIComponent(x).replace(/\(/g, '%28').replace(/\)/g, '%29')).join('/')})`;
const hash = b => crypto.createHash('sha256').update(b).digest('hex');
const dirs = ['src', 'public', 'backend', 'supabase/functions', 'scripts', 'refactorizacion_compensaciones/scripts'];
const config = ['AGENTS.md', 'README.md', 'index.html', 'vite.svg', '.gitignore', '.ignore', '.prettierrc', 'package.json', 'package-lock.json', 'bun.lock', 'vite.config.ts', 'vitest.config.ts', 'tsconfig.json', 'tsconfig.app.json', 'tsconfig.node.json', 'supabase/config.toml'];
const paths = [...new Set([...dirs.flatMap(d => walk(path.join(root, d))), ...config.map(p => path.join(root, p)).filter(fs.existsSync)])].sort();
const files = paths.map(p => {
    const bytes = fs.readFileSync(p);
    const name = rel(p);
    const text = /\.(?:tsx?|jsx?|mjs|cjs|sql|json|md|txt|toml|css)$/.test(name) ? bytes.toString('utf8') : '';
    const test = /(?:\.test\.|\.spec\.|backend_pruebas\/|fixtures\/|tests\/)/.test(name);
    const imports = [...new Set([...text.matchAll(/(?:\bfrom\s*|\bimport\s*\(\s*|\brequire\s*\(\s*)["']([^"']+)["']/g)].map(m => m[1]))];
    const localImports = imports.filter(x => x.startsWith('@/') || x.startsWith('.')).map(specifier => {
        const base = specifier.startsWith('@/') ? path.join(root, 'src', specifier.slice(2)) : path.resolve(path.dirname(p), specifier);
        const found = ['', '.ts', '.tsx', '.js', '.cjs', '.mjs', '/index.ts', '/index.tsx'].map(ext => base + ext).find(x => fs.existsSync(x) && fs.statSync(x).isFile());
        return { specifier, target: found ? rel(found) : null };
    });
    const rpc = [...new Set([...text.matchAll(/\brpc(?:\s*<[^;]*?>)?\s*\(\s*["'`]([^"'`]+)["'`]/g)].map(m => m[1]))];
    const definitions = /\.sql$/i.test(name) ? [...text.matchAll(/CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+((?:[\w"]+\.)?[\w"]+)\s*\(/gi)].map(m => ({ name: m[1].replaceAll('"', '').split('.').at(-1), line: text.slice(0, m.index).split('\n').length })) : [];
    return { path: name, bytes: bytes.length, sha256: hash(bytes), test, area: name.startsWith('src/features/compensaciones/') || /compensacion/i.test(name) ? 'Compensaciones' : 'Proyecto/dependencia', imports: localImports, externalImports: imports.filter(x => !x.startsWith('.') && !x.startsWith('@/')), rpc, definitions };
});
const definitions = new Map();
for (const f of files.filter(f => f.path.startsWith('backend/backend_implementacion/'))) for (const d of f.definitions) definitions.set(d.name, [...(definitions.get(d.name) || []), { path: f.path, line: d.line }]);
const rpcMap = new Map();
for (const f of files.filter(f => /\.(tsx?|jsx?|mjs|cjs)$/.test(f.path) && !f.test)) for (const rpc of f.rpc) rpcMap.set(rpc, [...(rpcMap.get(rpc) || []), f.path]);
const generatedAt = new Date().toISOString();
const stats = { files: files.length, frontend: files.filter(f => f.path.startsWith('src/')).length, backend: files.filter(f => f.path.startsWith('backend/')).length, tests: files.filter(f => f.test).length, rpcLiterals: rpcMap.size, sqlFunctions: definitions.size };
fs.writeFileSync(path.join(__dirname, 'mapa-proyecto.json'), JSON.stringify({ generatedAt, scope: dirs, exclusions: [...ignored, '.env*'], limits: 'Extracción textual; imports dinámicos, firmas SQL, permisos y base instalada requieren inspección. Incluye archivos locales sin seguimiento Git.', stats, files, rpc: [...rpcMap].map(([name, consumers]) => ({ name, consumers, definitions: definitions.get(name) || [] })) }, null, 2) + '\n');
const lines = ['# Mapa Completo del Proyecto — Generado', '', `Generado: ${generatedAt}.`, '', `Archivos: ${stats.files}; frontend: ${stats.frontend}; backend: ${stats.backend}; pruebas/fixtures: ${stats.tests}; RPC literales de consumidores: ${stats.rpcLiterals}; nombres de función SQL: ${stats.sqlFunctions}.`, '', 'Incluye todos los archivos locales de src y backend, más Edge Functions, scripts e infraestructura indicada en el JSON. No certifica instalación ni ejecución. No incluye node_modules, dist, .git, .temp ni archivos .env. Los hashes identifican esta versión local, incluidos archivos aún sin seguimiento.', '', 'Detalle de imports locales resueltos, librerías, consumidores RPC, definiciones y SHA256 completos: [mapa-proyecto.json](mapa-proyecto.json). El inventario 04 sigue siendo la entrada por área para Compensaciones.', ''];
for (const dir of [...dirs, 'Configuración raíz']) {
    lines.push(`## ${dir}`, '', '| Archivo | Tipo | Bytes | SHA256 (12) | Imports locales | RPC | Funciones SQL |', '| --- | --- | ---: | --- | ---: | ---: | ---: |');
    for (const f of files.filter(f => dir === 'Configuración raíz' ? !dirs.some(d => f.path.startsWith(d + '/')) : f.path.startsWith(dir + '/'))) lines.push(`| ${link(f.path)} | ${f.test ? 'Prueba/fixture' : f.area} | ${f.bytes} | ${f.sha256.slice(0, 12)} | ${f.imports.length} | ${f.rpc.length} | ${f.definitions.length} |`);
    lines.push('');
}
lines.push('## Rutas literales de aplicación', '', 'Extraídas de main.tsx, no equivalen al menú autorizado de un usuario. Consultar guardas y permisos de servidor.', '');
const main = fs.readFileSync(path.join(root, 'src/main.tsx'), 'utf8');
for (const [i, line] of main.split('\n').entries()) if (/path=/.test(line)) lines.push(`- main.tsx:${i + 1}: \`${line.trim().replace(/`/g, '')}\``);
lines.push('', '## RPC de todos los consumidores → SQL del proyecto', '');
for (const [name, consumers] of [...rpcMap].sort(([a], [b]) => a.localeCompare(b))) lines.push(`- **${name}** — ${consumers.map(link).join(', ')}. Definiciones: ${(definitions.get(name) || []).map(d => `${link(d.path)}:${d.line}`).join('; ') || 'No localizada por extracción estática; revisar contrato dinámico/Edge/base externa.'}`);
fs.writeFileSync(path.join(__dirname, '06-mapa-proyecto-generado.md'), lines.join('\n') + '\n');
const docs = [...walk(path.join(root, 'refactorizacion_compensaciones')), ...walk(path.join(root, 'backend/documentacion_funcional'))].filter(p => /\.md$/i.test(p) && !rel(p).startsWith('refactorizacion_compensaciones/contexto-actual/')).sort();
const sourceLines = ['# Fuentes y Evidencias — Índice Generado', '', `Generado: ${generatedAt}. Este índice registra presencia de archivos; sus títulos y conclusiones son históricos y pueden estar sustituidos por las decisiones vigentes. No convierte una ejecución archivada en una validación actual.`, '', '## Documentación por archivo', ''];
for (const p of docs) {
    const text = fs.readFileSync(p, 'utf8');
    const headings = text.split('\n').filter(l => /^#{1,2} /.test(l)).map(l => l.replace(/^#+ /, '').replace(/\|/g, '/')).slice(0, 12);
    sourceLines.push(`- ${link(rel(p))} — ${headings.join(' · ')}`);
}
sourceLines.push('', '## Evidencia de ejecuciones disponible', '', 'Se enlazan únicamente rutas de reportes. Leerlos antes de ejecutar un script; pueden contener datos de entorno. Las capturas y los resultados brutos no se copian al paquete de traspaso.', '');
const evidence = walk(path.join(root, 'refactorizacion_compensaciones/ejecuciones')).filter(p => /(?:resultado|resumen|report|summary|manifest|verificacion).*\.(json|md|txt)$/i.test(path.basename(p)));
for (const p of evidence.sort()) sourceLines.push(`- ${link(rel(p))}`);
sourceLines.push('', `Documentos indexados: ${docs.length}. Reportes de ejecución localizados: ${evidence.length}.`);
fs.writeFileSync(path.join(__dirname, '07-fuentes-y-evidencias-generado.md'), sourceLines.join('\n') + '\n');
console.log(JSON.stringify(stats));
