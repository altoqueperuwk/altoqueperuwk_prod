// Publicación acotada con índice alternativo; conserva el workspace del usuario.
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),assert=require('node:assert/strict');
const {execFileSync,spawnSync}=require('node:child_process');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/bcp-serviprest-release-20261106';
const base='459321f678d599ea5915f045befb7289c1568d2d';
const files=[
 'src/features/operaciones/efectivizacion/shared/utils/excel-parser.ts',
 'src/features/operaciones/efectivizacion/shared/utils/excel-parser.test.ts',
 'backend/documentacion_funcional/bcp_excel_historico_serviprest_desarrollo_20261106.md',
];
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'atk-serviprest-index-'));
const git=(args,input)=>execFileSync('git',args,{cwd:root,env:{...process.env,GIT_INDEX_FILE:path.join(temp,'index')},input,encoding:'utf8',maxBuffer:10*1024*1024}).trimEnd();
const remote=expected=>{const rows=git(['ls-remote','--heads','origin','develop','main']).split('\n');assert.equal(rows.length,2);assert.ok(rows.every(x=>x.split(/\s/)[0]===expected),'Remote changed');};
fs.mkdirSync(dir,{recursive:true});
if(process.argv.includes('--prepare')){
 assert.ok(!fs.existsSync(dir+'/release.json'),'Already prepared');remote(base);
 git(['read-tree',base]);git(['add','--',...files]);git(['diff','--cached','--check',base]);
 const changed=git(['diff','--cached','--name-only',base]).split('\n');assert.deepEqual(changed.slice().sort(),files.slice().sort());
 const diff=git(['diff','--cached',base]);assert.ok(!/postgres(?:ql)?:\/\/|Altoqueperuwk@|eyJ[A-Za-z0-9_-]{60}/.test(diff),'Potential secret');
 const commit=git(['commit-tree',git(['write-tree']),'-p',base],'fix: importar movimientos historicos BCP con filtro EFECTIVO\n');
 fs.writeFileSync(dir+'/release.json',JSON.stringify({base,commit,files},null,2));fs.writeFileSync(dir+'/release.diff',diff);
 const destination=fs.mkdtempSync(path.join(os.tmpdir(),'atk-serviprest-check-')),tar=path.join(destination,'release.tar');
 git(['archive',commit,'--format=tar','--output',tar]);execFileSync('tar',['-xf',tar,'-C',destination]);fs.symlinkSync(root+'/node_modules',path.join(destination,'node_modules'),'junction');
 const test=spawnSync(process.execPath,[root+'/node_modules/vitest/vitest.mjs','run',files[1]],{cwd:destination,encoding:'utf8'});
 fs.writeFileSync(dir+'/test.log',(test.stdout||'')+(test.stderr||''));console.log(test.stdout||'',test.stderr||'');
 const type=spawnSync(process.execPath,[root+'/node_modules/typescript/bin/tsc','--noEmit','-p','tsconfig.app.json'],{cwd:destination,encoding:'utf8'});
 fs.writeFileSync(dir+'/typecheck.log',(type.stdout||'')+(type.stderr||''));console.log(type.stdout||'',type.stderr||'');
 fs.writeFileSync(dir+'/validation.json',JSON.stringify({commit,test:test.status,typecheck:type.status,destination},null,2));
 console.log(JSON.stringify({commit,files,test:test.status,typecheck:type.status}));if(test.status||type.status)process.exitCode=1;
}
if(process.argv.includes('--publish')){
 const r=JSON.parse(fs.readFileSync(dir+'/release.json','utf8')),v=JSON.parse(fs.readFileSync(dir+'/validation.json','utf8'));
 assert.equal(v.commit,r.commit);assert.equal(v.test,0);assert.equal(v.typecheck,0);remote(base);
 console.log(git(['push','--atomic','origin',r.commit+':refs/heads/develop',r.commit+':refs/heads/main']));remote(r.commit);
 fs.writeFileSync(dir+'/published.json',JSON.stringify({...r,verified:true,branches:['develop','main'],at:new Date().toISOString()},null,2));
 console.log(JSON.stringify({published:true,commit:r.commit,files:r.files.length}));
}
