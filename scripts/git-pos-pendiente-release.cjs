const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict');
const {execFileSync,spawnSync}=require('node:child_process');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/pos-pendiente-filter-prod-20261021';
const base='043bed29f5c863f6dc4fa98dd1e623d9f87838a7';
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'atk-pos-index-'));
const git=(args,input)=>execFileSync('git',args,{cwd:root,env:{...process.env,GIT_INDEX_FILE:path.join(temp,'index')},input,encoding:'utf8',maxBuffer:10*1024*1024}).trimEnd();
const front=[
 'src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-bandeja.ts',
 'src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-bandeja.test.ts',
 'src/features/operaciones/efectivizacion/bancaria/utils/bancaria-estado-label.ts',
 'src/features/operaciones/efectivizacion/bancaria/utils/bancaria-estado-label.test.ts',
];
const doc='backend/documentacion_funcional/81_filtro_pendientes_pos_bandeja_bancaria_desarrollo.md';
const sqlFile='backend/backend_implementacion/10.retenciones_scotiabank_banbif.sql';
const name='f_get_tb_operacion_bandeja_unificada';
function remote(expected){const r=git(['ls-remote','--heads','origin','develop','main']).split('\n');assert.equal(r.length,2);assert.ok(r.every(x=>x.split(/\s/)[0]===expected),'Remote changed');}
if(process.argv.includes('--prepare')){
 assert.equal(JSON.parse(fs.readFileSync(dir+'/deployed.json','utf8')).committed,true);remote(base);
 const applied=fs.readFileSync(dir+'/applied.sql','utf8').replace(/\r\n/g,'\n').trim();
 let sql=git(['show',base+':'+sqlFile]);
 const start=sql.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'(');assert.ok(start>=0);
 const m=sql.slice(start).match(/\bAS\s+(\$\w*\$)/);assert.ok(m);const closing=sql.indexOf(m[1],start+m.index+m[0].length);assert.ok(closing>=0);let end=closing+m[1].length;if(sql[end]===';')end++;
 sql=sql.slice(0,start)+applied+sql.slice(end);
 const gen=sql.lastIndexOf("SELECT 'DROP FUNCTION IF EXISTS '");assert.ok(gen>start);
 sql=sql.slice(0,gen)+`SELECT 'DROP FUNCTION IF EXISTS ' ||\n       n.nspname || '.' ||\n       p.proname || '(' ||\n       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement\nFROM pg_proc p\nJOIN pg_namespace n ON n.oid = p.pronamespace\nWHERE p.proname IN ('${name}')\nORDER BY n.nspname, p.proname;\n`;
 git(['read-tree',base]);git(['add','--',...front,doc]);const blob=git(['hash-object','-w','--stdin'],sql);git(['update-index','--add','--cacheinfo','100644',blob,sqlFile]);git(['diff','--cached','--check',base]);
 const files=git(['diff','--cached','--name-only',base]).split('\n');assert.deepEqual(files.slice().sort(),[...front,doc,sqlFile].sort());
 const diff=git(['diff','--cached',base]);assert.ok(!/postgres(?:ql)?:\/\/|Altoqueperuwk@|eyJ[A-Za-z0-9_-]{60}/.test(diff),'Potential secret');
 const tree=git(['write-tree']),commit=git(['commit-tree',tree,'-p',base],'fix: incluir POS solicitado en filtro de pendientes bancario\n');
 fs.writeFileSync(dir+'/release.diff',diff);fs.writeFileSync(dir+'/release.json',JSON.stringify({base,commit,files},null,2));console.log(JSON.stringify({commit,files},null,2));
 const destination=fs.mkdtempSync(path.join(os.tmpdir(),'atk-pos-check-')),tar=path.join(destination,'release.tar');git(['archive',commit,'--format=tar','--output',tar]);execFileSync('tar',['-xf',tar,'-C',destination]);fs.symlinkSync(root+'/node_modules',path.join(destination,'node_modules'),'junction');
 const tests=[front[1],front[3],'src/features/operaciones/efectivizacion/bancaria/utils/saldo-banco.test.ts'];
 const test=spawnSync(process.execPath,[root+'/node_modules/vitest/vitest.mjs','run',...tests],{cwd:destination,encoding:'utf8'});fs.writeFileSync(dir+'/test.log',(test.stdout||'')+(test.stderr||''));console.log(test.stdout||'',test.stderr||'');
 const type=spawnSync(process.execPath,[root+'/node_modules/typescript/bin/tsc','--noEmit','-p','tsconfig.app.json'],{cwd:destination,encoding:'utf8'});fs.writeFileSync(dir+'/typecheck.log',(type.stdout||'')+(type.stderr||''));console.log(type.stdout||'',type.stderr||'');
 fs.writeFileSync(dir+'/validation.json',JSON.stringify({commit,test:test.status,typecheck:type.status,destination},null,2));if(test.status||type.status)process.exitCode=1;
}
if(process.argv.includes('--publish')){
 const r=JSON.parse(fs.readFileSync(dir+'/release.json','utf8')),v=JSON.parse(fs.readFileSync(dir+'/validation.json','utf8'));assert.equal(v.commit,r.commit);assert.equal(v.test,0);assert.equal(v.typecheck,0);remote(base);
 assert.ok(git(['show',r.commit+':'+sqlFile]).includes(fs.readFileSync(dir+'/applied.sql','utf8').replace(/\r\n/g,'\n').trim()),'Committed SQL differs from deployed SQL');
 console.log(git(['push','--atomic','origin',r.commit+':refs/heads/develop',r.commit+':refs/heads/main']));remote(r.commit);fs.writeFileSync(dir+'/published.json',JSON.stringify({...r,verified:true,at:new Date().toISOString()},null,2));console.log(JSON.stringify({published:true,commit:r.commit,files:r.files},null,2));
}
