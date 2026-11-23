const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '../..');
function connection(pgModule) {
  const { Client } = require(path.resolve(pgModule));
  const env = {};
  for (const line of fs.readFileSync(path.join(root, '.env.example'), 'utf8').split(/\r?\n/)) {
    const m = line.match(/^\s*(\w+)\s*=\s*(.*?)\s*$/);
    if (m) env[m[1]] = m[2].replace(/^(['"])(.*)\1$/, '$2');
  }
  if (env.DATABASE_ENVIRONMENT !== 'development') throw new Error('Destino no confirmado como desarrollo');
  return new Client({ host: env.PGHOST, port: Number(env.PGPORT || 5432), database: env.PGDATABASE,
    user: env.PGUSER, password: env.PGPASSWORD,
    ssl: env.PGSSLMODE === 'disable' ? false : { rejectUnauthorized: false },
    connectionTimeoutMillis: 10000, statement_timeout: 30000 });
}
function artifactDir(prefix) {
  const dir = path.join(root, 'refactorizacion_compensaciones/ejecuciones', `${prefix}-${new Date().toISOString().replace(/[:.]/g, '-')}`);
  fs.mkdirSync(dir, { recursive: true });
  return dir;
}
const hash = (text) => crypto.createHash('sha256').update(text).digest('hex');
module.exports = { root, connection, artifactDir, hash };
