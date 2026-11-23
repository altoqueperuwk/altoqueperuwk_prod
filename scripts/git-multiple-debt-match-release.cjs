const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict');
const {execFileSync,spawnSync}=require('node:child_process');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/multiple-debt-match-prod-20261028';
const base='bc5334ff3baab6370cf459ae8596e14a56784ab1';
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'atk-multi-index-'));
const git=(args,input)=>execFileSync('git',args,{cwd:root,env:{...process.env,GIT_INDEX_FILE:path.join(temp,'index')},input,encoding:'utf8',maxBuffer:15*1024*1024}).trimEnd();
const front=[
 'src/features/operaciones/efectivizacion/bancaria/components/bancaria-efectivizacion-table.tsx',
 'src/features/operaciones/efectivizacion/bancaria/components/bancaria-operational-tabs.tsx',
 'src/features/operaciones/efectivizacion/shared/types/operaciones.types.ts',
 'src/features/operaciones/pago-deuda/services/pago-deuda.service.ts',
 'src/features/operaciones/pago-deuda/utils/match-distribution.ts',
 'src/features/operaciones/pago-deuda/utils/match-distribution.test.ts',
 'src/features/operaciones/pago-deuda/components/pago-deuda-devolucion.tsx',
 'src/features/operaciones/pago-deuda/components/pago-deuda-devolucion.test.tsx',
 'src/lib/rpc-lock-retry.ts','src/lib/rpc-lock-retry.test.ts',
];
const doc='backend/documentacion_funcional/83_match_multiple_pago_deuda_desarrollo_20261028.md',sqlFile='backend/backend_implementacion/04.pago_deuda.sql';
const range=(s,name)=>{const a=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'(');if(a<0)return null;const m=s.slice(a).match(/\bAS\s+(\$\w*\$)/);assert.ok(m);const b=s.indexOf(m[1],a+m.index+m[0].length);assert.ok(b>=0);const e=b+m[1].length;return {a,b:e+(s[e]===';'?1:0)};};
function remote(expected){const r=git(['ls-remote','--heads','origin','develop','main']).split('\n');assert.equal(r.length,2);assert.ok(r.every(x=>x.split(/\s/)[0]===expected),'Remote changed');}
if(process.argv.includes('--prepare')){
 assert.equal(JSON.parse(fs.readFileSync(dir+'/deployed.json','utf8')).committed,true);remote(base);
 const changes=JSON.parse(fs.readFileSync(dir+'/candidates.json','utf8')).map(x=>({...x,sql:x.sql.replace(/\r\n/g,'\n').trim()}));
 let sql=git(['show',base+':'+sqlFile]);
 for(const x of changes){const r=range(sql,x.name);if(r)sql=sql.slice(0,r.a)+x.sql+sql.slice(r.b);else{
   assert.equal(x.name,'f_patch_tb_pago_deuda_match_multiple');const anchor=range(sql,'f_patch_tb_pago_deuda_pagado').a;const comment=sql.lastIndexOf('/*',anchor);assert.ok(comment>0);sql=sql.slice(0,comment)+x.sql+'\nREVOKE ALL ON FUNCTION public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying) FROM PUBLIC,anon;\nGRANT EXECUTE ON FUNCTION public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying) TO authenticated,service_role;\n\n'+sql.slice(comment);
  }}
 const anchor=range(sql,'f_get_tb_pago_deuda_empresa_comision').a,comment=sql.lastIndexOf('/*',anchor);assert.ok(comment>0);assert.ok(!sql.includes('CREATE TABLE IF NOT EXISTS public.tb_pago_deuda_match_distribucion'));sql=sql.slice(0,comment)+fs.readFileSync(dir+'/schema.sql','utf8').replace(/\r\n/g,'\n').trim()+'\n\n'+sql.slice(comment);
 const g=sql.lastIndexOf("SELECT 'DROP FUNCTION IF EXISTS '");assert.ok(g>0);sql=sql.slice(0,g)+`SELECT 'DROP FUNCTION IF EXISTS ' ||\n       n.nspname || '.' ||\n       p.proname || '(' ||\n       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement\nFROM pg_proc p\nJOIN pg_namespace n ON n.oid = p.pronamespace\nWHERE p.proname IN (${changes.map(x=>"'"+x.name+"'").join(', ')})\nORDER BY n.nspname, p.proname;\n`;
 git(['read-tree',base]);git(['add','--',...front,doc]);const blob=git(['hash-object','-w','--stdin'],sql);git(['update-index','--add','--cacheinfo','100644',blob,sqlFile]);git(['diff','--cached','--check',base]);
 const files=git(['diff','--cached','--name-only',base]).split('\n');assert.deepEqual(files.slice().sort(),[...front,doc,sqlFile].sort());const diff=git(['diff','--cached',base]);assert.ok(!/postgres(?:ql)?:\/\/|Altoqueperuwk@|eyJ[A-Za-z0-9_-]{60}/.test(diff),'Potential secret');
 const commit=git(['commit-tree',git(['write-tree']),'-p',base],'feat: conciliar varias deudas con una devolucion sin duplicar caja\n');fs.writeFileSync(dir+'/release.json',JSON.stringify({base,commit,files},null,2));fs.writeFileSync(dir+'/release.diff',diff);console.log(JSON.stringify({commit,files},null,2));
 const destination=fs.mkdtempSync(path.join(os.tmpdir(),'atk-multi-check-')),tar=path.join(destination,'release.tar');git(['archive',commit,'--format=tar','--output',tar]);execFileSync('tar',['-xf',tar,'-C',destination]);fs.symlinkSync(root+'/node_modules',path.join(destination,'node_modules'),'junction');
 const tests=[front[5],front[7],front[9],'src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-bandeja.test.ts','src/features/operaciones/efectivizacion/bancaria/utils/bancaria-estado-label.test.ts'];
 const test=spawnSync(process.execPath,[root+'/node_modules/vitest/vitest.mjs','run',...tests],{cwd:destination,encoding:'utf8'});fs.writeFileSync(dir+'/test.log',(test.stdout||'')+(test.stderr||''));console.log(test.stdout||'',test.stderr||'');
 const type=spawnSync(process.execPath,[root+'/node_modules/typescript/bin/tsc','--noEmit','-p','tsconfig.app.json'],{cwd:destination,encoding:'utf8'});fs.writeFileSync(dir+'/typecheck.log',(type.stdout||'')+(type.stderr||''));console.log(type.stdout||'',type.stderr||'');
 fs.writeFileSync(dir+'/validation.json',JSON.stringify({commit,test:test.status,typecheck:type.status,destination},null,2));if(test.status||type.status)process.exitCode=1;
}
if(process.argv.includes('--publish')){
 const r=JSON.parse(fs.readFileSync(dir+'/release.json','utf8')),v=JSON.parse(fs.readFileSync(dir+'/validation.json','utf8'));assert.equal(v.commit,r.commit);assert.equal(v.test,0);assert.equal(v.typecheck,0);remote(base);
 const sql=git(['show',r.commit+':'+sqlFile]);for(const x of JSON.parse(fs.readFileSync(dir+'/candidates.json','utf8')))assert.ok(sql.includes(x.sql.replace(/\r\n/g,'\n').trim()),'Committed SQL differs from deployment');
 console.log(git(['push','--atomic','origin',r.commit+':refs/heads/develop',r.commit+':refs/heads/main']));remote(r.commit);fs.writeFileSync(dir+'/published.json',JSON.stringify({...r,verified:true,branches:['develop','main'],at:new Date().toISOString()},null,2));console.log(JSON.stringify({published:true,commit:r.commit,files:r.files.length}));
}
