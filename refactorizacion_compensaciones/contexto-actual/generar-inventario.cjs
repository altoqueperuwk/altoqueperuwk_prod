// Inventario documental local; no ejecuta SQL ni conecta a servicios.
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '../..');
const slash = value => value.split(path.sep).join('/');
function walk(dir) {
    if (!fs.existsSync(dir)) return [];
    return fs.readdirSync(dir, { withFileTypes: true }).flatMap(entry => {
        const file = path.join(dir, entry.name);
        return entry.isDirectory() ? walk(file) : [file];
    });
}
const rel = file => slash(path.relative(root, file));
const link = file => `[${rel(file)}](../../${rel(file)})`;
const lines = ['# Inventario Técnico Generado', '', `Generado: ${new Date().toISOString()}. Solo extracción estática del repositorio.`, '',
    'No describe la base instalada. Las funciones repetidas indican evolución o sobrecarga: comprobar firmas, dependencias e informe de instalación. El orden numérico ayuda a localizar, pero no es un instalador.', '',
    'Los nombres RPC se extraen de llamadas literales; contratos dinámicos y llamadas internas requieren leer el servicio/SQL. Los exports son símbolos, no necesariamente funciones públicas.', '', '## Frontend y consumidores RPC', ''];
const sourceDirs = ['src/features/compensaciones', 'src/features/atencion/mi-enlace-qr'];
const sources = sourceDirs.flatMap(dir => walk(path.join(root, dir))).filter(file => /\.(ts|tsx)$/.test(file) && !/\.(test|spec)\./.test(file));
const rpcConsumers = new Map();
for (const file of sources.sort()) {
    const text = fs.readFileSync(file, 'utf8');
    const exports = [...text.matchAll(/export\s+(?:(?:async|default)\s+)?(?:const|function|class)\s+(\w+)/g)].map(match => match[1]);
    const rpcs = [...new Set([...text.matchAll(/\brpc(?:\s*<[^;]*?>)?\s*\(\s*["'`]([^"'`]+)["'`]/g)].map(match => match[1]))];
    lines.push(`### ${link(file)}`, '', `Exports: ${exports.map(name => '`' + name + '`').join(', ') || 'Ver archivo (tipos, reexports o implementación interna).'}`, '');
    if (rpcs.length) lines.push('RPC: ' + rpcs.map(name => '`' + name + '`').join(', '), '');
    for (const rpc of rpcs) rpcConsumers.set(rpc, [...(rpcConsumers.get(rpc) || []), file]);
}
lines.push('## SQL: tablas y funciones por archivo', '');
const sqlDir = path.join(root, 'backend/backend_implementacion');
const sqlFiles = walk(sqlDir).filter(file => /compensacion.*\.sql$/i.test(path.basename(file))).sort((a, b) => a.localeCompare(b, undefined, { numeric: true }));
const definitions = new Map();
for (const file of sqlFiles) {
    const text = fs.readFileSync(file, 'utf8');
    const functions = [...text.matchAll(/CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+((?:[\w"]+\.)?[\w"]+)\s*\(/gi)];
    const tables = [...new Set([...text.matchAll(/CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?((?:[\w"]+\.)?[\w"]+)/gi)].map(match => match[1]))];
    lines.push(`### ${link(file)}`, '');
    if (tables.length) lines.push('Tablas creadas: ' + tables.map(name => '`' + name + '`').join(', '), '');
    lines.push(`Definiciones de función: ${functions.length}.`, '');
    for (const match of functions) {
        const line = text.slice(0, match.index).split('\n').length;
        const name = match[1].replaceAll('"', '').split('.').at(-1);
        lines.push(`- \`${match[1]}\` — línea ${line}`);
        definitions.set(name, [...(definitions.get(name) || []), { file, line }]);
    }
    lines.push('');
}
lines.push('## RPC consumidor → definiciones SQL localizadas', '');
for (const [rpc, consumers] of [...rpcConsumers].sort(([a], [b]) => a.localeCompare(b))) {
    lines.push(`### ${rpc}`, '', 'Consumidores: ' + consumers.map(link).join(', '), '');
    const matches = definitions.get(rpc) || [];
    lines.push(matches.length ? matches.map(item => `- ${link(item.file)} — línea ${item.line}`).join('\n') : 'Sin definición en los SQL de Compensaciones inventariados: buscar en los SQL operativos/core, wrappers o contrato dinámico.', '');
}
lines.push('## Definiciones SQL repetidas', '', 'No borrar duplicados automáticamente: pueden ser sobrecargas y reemplazos deliberados.', '');
for (const [name, items] of [...definitions].sort(([a], [b]) => a.localeCompare(b))) {
    if (items.length > 1) lines.push(`- \`${name}\`: ${items.map(item => `${path.basename(item.file)}:${item.line}`).join('; ')}`);
}
fs.writeFileSync(path.join(__dirname, '04-inventario-generado.md'), lines.join('\n') + '\n', 'utf8');
console.log(JSON.stringify({ frontend: sources.length, sql: sqlFiles.length, rpc: rpcConsumers.size, funcionesUnicas: definitions.size, destino: '04-inventario-generado.md' }));
