const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict');
const {execFileSync,spawnSync}=require('node:child_process');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/pos-txt-release-prod-20261104';
const base='d296f5d20593387fc03757acc04c111224d92e78';
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'atk-pos-txt-index-'));
const git=(args,input)=>execFileSync('git',args,{cwd:root,env:{...process.env,GIT_INDEX_FILE:path.join(temp,'index')},input,encoding:'utf8',maxBuffer:15*1024*1024}).trimEnd();
const front=[
 'src/features/operaciones/efectivizacion/asistida/components/asistida-operational-board.tsx',
 'src/features/operaciones/efectivizacion/asistida/components/pos-delete-summary.tsx',
 'src/features/operaciones/efectivizacion/asistida/components/pos-delete-summary.test.tsx',
 'src/features/operaciones/efectivizacion/asistida/utils/asistida-delete-permission.ts',
 'src/features/operaciones/efectivizacion/asistida/utils/asistida-delete-permission.test.ts',
 'src/features/operaciones/efectivizacion/shared/components/operacion-confirm-modal.tsx',
 'src/features/operaciones/efectivizacion/shared/utils/excel-parser.ts',
 'src/features/operaciones/efectivizacion/shared/utils/excel-parser.test.ts',
];
const docs=['backend/documentacion_funcional/pos_pagado_eliminacion_desarrollo_20261104.md','backend/documentacion_funcional/plan_bcp_txt_documento_ocho_digitos_20261104.md'];
const sqlFile='backend/backend_implementacion/03.operacion_proceso_y_excel.sql';
const range=(s,name)=>{const a=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'(');assert.ok(a>=0);const m=s.slice(a).match(/\bAS\s+(\$\w*\$)/);assert.ok(m);const b=s.indexOf(m[1],a+m.index+m[0].length);assert.ok(b>=0);const e=b+m[1].length;return {a,b:e+(s[e]===';'?1:0)};};
const remote=expected=>{const r=git(['ls-remote','--heads','origin','develop','main']).split('\n');assert.equal(r.length,2);assert.ok(r.every(x=>x.split(/\s/)[0]===expected),'Remote changed');};
if(process.argv.includes('--prepare')){
 assert.ok(!fs.existsSync(dir+'/release.json'),'Release already prepared');remote(base);
 const name='f_patch_tb_operacion_proceso_eliminar',candidate=fs.readFileSync(dir+'/candidate.sql','utf8').replace(/\r\n/g,'\n').trim();
 let sql=git(['show',base+':'+sqlFile]).replace(/\r\n/g,'\n');const r=range(sql,name);sql=sql.slice(0,r.a)+candidate+sql.slice(r.b);
 sql=sql.replace('Aplicar soft delete conservando un snapshot para restaurar. Link Pago admite\n  Pagado exclusivamente para administrador o jefe de tienda autenticados.','Aplicar soft delete conservando un snapshot para restaurar. Link Pago y POS\n  pagado admiten administrador o jefe de tienda autenticados.');
 const g=sql.lastIndexOf("SELECT 'DROP FUNCTION IF EXISTS '");assert.ok(g>0);sql=sql.slice(0,g)+`SELECT 'DROP FUNCTION IF EXISTS ' ||\n       n.nspname || '.' ||\n       p.proname || '(' ||\n       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement\nFROM pg_proc p\nJOIN pg_namespace n ON n.oid = p.pronamespace\nWHERE p.proname IN ('${name}')\nORDER BY n.nspname, p.proname;\n`;
 git(['read-tree',base]);git(['add','--',...front,...docs]);const blob=git(['hash-object','-w','--stdin'],sql);git(['update-index','--add','--cacheinfo','100644',blob,sqlFile]);git(['diff','--cached','--check',base]);
 const files=git(['diff','--cached','--name-only',base]).split('\n');assert.deepEqual(files.slice().sort(),[...front,...docs,sqlFile].sort());
 // Solo la función autorizada puede cambiar dentro del archivo SQL existente.
 const original=git(['show',base+':'+sqlFile]).replace(/\r\n/g,'\n');
 const names=s=>[...s.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)\(/g)].map(x=>x[1]);assert.deepEqual(names(sql),names(original));
 for(const other of names(original).filter(x=>x!==name)){const a=range(sql,other),b=range(original,other);assert.equal(sql.slice(a.a,a.b),original.slice(b.a,b.b),'Unrelated function changed: '+other);}
 const diff=git(['diff','--cached',base]);assert.ok(!/postgres(?:ql)?:\/\/|Altoqueperuwk@|eyJ[A-Za-z0-9_-]{60}/.test(diff),'Potential secret');
 const commit=git(['commit-tree',git(['write-tree']),'-p',base],'fix: permitir eliminar POS pagado y reconocer documentos de TXT BCP\n');fs.writeFileSync(dir+'/release.json',JSON.stringify({base,commit,files},null,2));fs.writeFileSync(dir+'/release.diff',diff);console.log(JSON.stringify({commit,files},null,2));
 const dest=fs.mkdtempSync(path.join(os.tmpdir(),'atk-pos-txt-check-')),tar=path.join(dest,'release.tar');git(['archive',commit,'--format=tar','--output',tar]);execFileSync('tar',['-xf',tar,'-C',dest]);fs.symlinkSync(root+'/node_modules',path.join(dest,'node_modules'),'junction');
 const test=spawnSync(process.execPath,[root+'/node_modules/vitest/vitest.mjs','run',front[2],front[4],front[7]],{cwd:dest,encoding:'utf8'});fs.writeFileSync(dir+'/test.log',(test.stdout||'')+(test.stderr||''));console.log(test.stdout||'',test.stderr||'');
 const type=spawnSync(process.execPath,[root+'/node_modules/typescript/bin/tsc','--noEmit','-p','tsconfig.app.json'],{cwd:dest,encoding:'utf8'});fs.writeFileSync(dir+'/typecheck.log',(type.stdout||'')+(type.stderr||''));console.log(type.stdout||'',type.stderr||'');
 fs.writeFileSync(dir+'/validation.json',JSON.stringify({commit,test:test.status,typecheck:type.status,destination:dest},null,2));if(test.status||type.status)process.exitCode=1;
}
if(process.argv.includes('--publish')){
 const r=JSON.parse(fs.readFileSync(dir+'/release.json','utf8')),v=JSON.parse(fs.readFileSync(dir+'/validation.json','utf8')),d=JSON.parse(fs.readFileSync(dir+'/deployed.json','utf8'));
 assert.equal(v.commit,r.commit);assert.equal(v.test,0);assert.equal(v.typecheck,0);assert.equal(d.committed,true);remote(base);
 assert.ok(git(['show',r.commit+':'+sqlFile]).includes(fs.readFileSync(dir+'/candidate.sql','utf8').replace(/\r\n/g,'\n').trim()));
 console.log(git(['push','--atomic','origin',r.commit+':refs/heads/develop',r.commit+':refs/heads/main']));remote(r.commit);
 fs.writeFileSync(dir+'/published.json',JSON.stringify({...r,verified:true,branches:['develop','main'],at:new Date().toISOString()},null,2));console.log(JSON.stringify({published:true,commit:r.commit,files:r.files.length}));
}
