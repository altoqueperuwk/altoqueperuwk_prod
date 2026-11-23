const fs=require('fs'),os=require('os'),path=require('path'),assert=require('assert/strict');
const {execFileSync,spawnSync}=require('child_process');
const root=process.cwd(),base='1cf9074a9d782e94724804cb96b52a5d5772f7b4';
const files=['src/features/operaciones/efectivizacion/shared/utils/excel-parser.ts','src/features/operaciones/efectivizacion/shared/utils/excel-parser.test.ts'];
const dir=root+'/archivo-historico/outputs/safetypay-release-20261112';fs.mkdirSync(dir,{recursive:true});
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'atk-safetypay-'));
const git=(args,input)=>execFileSync('git',args,{cwd:root,env:{...process.env,GIT_INDEX_FILE:path.join(temp,'index')},input,encoding:'utf8'}).trim();
const remote=(expected)=>{const lines=git(['ls-remote','--heads','origin','develop','main']).split('\n');assert.equal(lines.length,2);assert.ok(lines.every(l=>l.split(/\s/)[0]===expected));};
remote(base);git(['read-tree',base]);git(['add','--',...files]);git(['diff','--cached','--check',base]);
assert.deepEqual(git(['diff','--cached','--name-only',base]).split('\n').sort(),files.slice().sort());
const diff=git(['diff','--cached',base]);assert.ok(!/postgres(?:ql)?:\/\/|eyJ[A-Za-z0-9_-]{60}/.test(diff));fs.writeFileSync(dir+'/release.diff',diff);
const commit=git(['commit-tree',git(['write-tree']),'-p',base],'fix: admitir nuevo formato de carga SafetyPay\n');
const check=path.join(temp,'check');fs.mkdirSync(check);const tar=path.join(temp,'release.tar');git(['archive',commit,'--format=tar','--output',tar]);execFileSync('tar',['-xf',tar,'-C',check]);fs.symlinkSync(root+'/node_modules',check+'/node_modules','junction');
for(const [label,args] of [['tests',[root+'/node_modules/vitest/vitest.mjs','run',files[1]]],['typescript',[root+'/node_modules/typescript/bin/tsc','--noEmit','-p','tsconfig.app.json']]]){const r=spawnSync(process.execPath,args,{cwd:check,encoding:'utf8'});fs.writeFileSync(dir+'/'+label+'.log',(r.stdout||'')+(r.stderr||''));console.log(label,r.status,r.stdout||'',r.stderr||'');assert.equal(r.status,0);}
remote(base);git(['push','--atomic','origin',commit+':refs/heads/develop',commit+':refs/heads/main']);remote(commit);
fs.writeFileSync(dir+'/published.json',JSON.stringify({base,commit,files,verified:true},null,2));console.log(JSON.stringify({commit,branches:['develop','main'],files}));
