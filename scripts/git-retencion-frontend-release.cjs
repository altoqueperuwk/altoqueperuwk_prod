const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {execFileSync,spawnSync}=require('node:child_process');
const root='D:/empresa/altoqueperuwk_prod';
const dir=root+'/archivo-historico/outputs/retencion-frontend-release-20261021';
fs.mkdirSync(dir,{recursive:true});
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'atk-retencion-index-'));
const env={...process.env,GIT_INDEX_FILE:path.join(temp,'index')};
const git=(args,input)=>execFileSync('git',args,{cwd:root,env,input,encoding:'utf8',maxBuffer:10*1024*1024}).trimEnd();
const base='562382dd9c01691c36bfed1fb25be2dba2847ec7';
const prefix='src/features/operaciones/efectivizacion/bancaria/utils/';
const files=[prefix+'saldo-banco.ts',prefix+'saldo-banco.test.ts'];
function remoteCheck(expected){const r=git(['ls-remote','--heads','origin','develop','main']).split('\n');if(r.length!==2||r.some(x=>x.split(/\s/)[0]!==expected))throw Error('Remote branches changed; review required');}
if(process.argv.includes('--prepare')){
 remoteCheck(base);
 const head=git(['rev-parse','HEAD']);const indexBefore=git(['diff','--cached','--raw']);
 git(['read-tree',base]);git(['add','--',...files]);git(['diff','--cached','--check',base]);
 const changed=git(['diff','--cached','--name-only',base]).split('\n');
 if(JSON.stringify(changed.slice().sort())!==JSON.stringify(files.slice().sort()))throw Error('Unexpected scope');
 const diff=git(['diff','--cached',base]);
 if(/postgres(?:ql)?:\/\/|Altoqueperuwk@|eyJ[A-Za-z0-9_-]{60}/.test(diff))throw Error('Potential secret');
 const tree=git(['write-tree']);const commit=git(['commit-tree',tree,'-p',base],'fix: excluir recaudacion retenida BCP de Impulsa Habita y Abitex del saldo banco\n');
 // Verify the caller checkout/index remains untouched (read through normal index).
 const realGit=args=>execFileSync('git',args,{cwd:root,encoding:'utf8'}).trimEnd();
 if(realGit(['rev-parse','HEAD'])!==head)throw Error('Checkout changed');
 fs.writeFileSync(dir+'/release.diff',diff);
 fs.writeFileSync(dir+'/release.json',JSON.stringify({base,commit,files:changed,head,isolatedIndex:true},null,2));
 console.log(JSON.stringify({commit,files:changed},null,2));
 const destination=fs.mkdtempSync(path.join(os.tmpdir(),'atk-retencion-check-'));
 const tar=path.join(destination,'release.tar');git(['archive',commit,'--format=tar','--output',tar]);execFileSync('tar',['-xf',tar,'-C',destination]);
 fs.symlinkSync(root+'/node_modules',path.join(destination,'node_modules'),'junction');
 const test=spawnSync(process.execPath,[root+'/node_modules/vitest/vitest.mjs','run',files[1]],{cwd:destination,encoding:'utf8'});
 fs.writeFileSync(dir+'/test.log',(test.stdout||'')+(test.stderr||''));console.log(test.stdout||'',test.stderr||'');
 const type=spawnSync(process.execPath,[root+'/node_modules/typescript/bin/tsc','--noEmit','-p','tsconfig.app.json'],{cwd:destination,encoding:'utf8'});
 fs.writeFileSync(dir+'/typecheck.log',(type.stdout||'')+(type.stderr||''));console.log(type.stdout||'',type.stderr||'');
 fs.writeFileSync(dir+'/validation.json',JSON.stringify({commit,test:test.status,typecheck:type.status,destination},null,2));
 if(test.status||type.status)process.exitCode=1;
}
if(process.argv.includes('--publish')){
 const r=JSON.parse(fs.readFileSync(dir+'/release.json','utf8'));const v=JSON.parse(fs.readFileSync(dir+'/validation.json','utf8'));
 if(v.commit!==r.commit||v.test!==0||v.typecheck!==0)throw Error('Validation incomplete');
 remoteCheck(base);console.log(git(['push','--atomic','origin',r.commit+':refs/heads/develop',r.commit+':refs/heads/main']));remoteCheck(r.commit);
 fs.writeFileSync(dir+'/published.json',JSON.stringify({...r,verified:true,branches:['develop','main'],at:new Date().toISOString()},null,2));
 console.log(JSON.stringify({published:true,commit:r.commit,files:r.files},null,2));
}
