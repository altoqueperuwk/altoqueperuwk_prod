const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {execFileSync,spawnSync}=require('node:child_process');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/match-release-prod-20261021';
const temp=fs.mkdtempSync(path.join(os.tmpdir(),'atk-match-index-'));
const env={...process.env,GIT_INDEX_FILE:path.join(temp,'index')};
const git=(args,input)=>execFileSync('git',args,{cwd:root,env,input,encoding:'utf8',maxBuffer:20*1024*1024}).trimEnd();
const base='d9ebb71545129aa3dc27baa04d4b84ea77edde54';
const range=(s,name)=>{const a=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'(');if(a<0)return null;const m=/\bAS\s+(\$[A-Za-z_0-9]*\$)/.exec(s.slice(a));if(!m)throw Error('No body '+name);const b=s.indexOf(m[1],a+m.index+m[0].length);if(b<0)throw Error('No end '+name);const end=b+m[1].length;return {a,b:end+(s[end]===';'?1:0)};};
const generator=names=>`SELECT 'DROP FUNCTION IF EXISTS ' ||\n       n.nspname || '.' ||\n       p.proname || '(' ||\n       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement\nFROM pg_proc p\nJOIN pg_namespace n ON n.oid = p.pronamespace\nWHERE p.proname IN (${names.map(n=>"'"+n+"'").join(', ')})\nORDER BY n.nspname, p.proname;\n`;
const sqlFiles={};
const changes=JSON.parse(fs.readFileSync(dir+'/candidates.json','utf8'));
changes.push({file:'11.operaciones_asistidas_pos_linkpago.sql',name:'f_get_tb_operacion_asistida_bandeja',sql:JSON.parse(fs.readFileSync(dir+'/assisted-current.json','utf8'))[0].definition});
for(const x of changes)x.sql=x.sql.replace(/\r\n/g,'\n');
for(const file of new Set(changes.map(x=>x.file))){const filePath='backend/backend_implementacion/'+file;let s=git(['show',base+':'+filePath]);for(const x of changes.filter(x=>x.file===file)){const r=range(s,x.name);if(r)s=s.slice(0,r.a)+x.sql.trimEnd()+s.slice(r.b);else{const anchor=file.startsWith('04')?'f_patch_tb_pago_deuda_match':'f_post_tb_operacion_caja_desde_proceso';const at=range(s,anchor)?.a;if(at==null)throw Error('No anchor');s=s.slice(0,at)+x.sql.trimEnd()+`\nREVOKE ALL ON FUNCTION public.${x.name}(${x.name==='f_lock_tb_cajas_operativas'?'bigint[]':'bigint,bigint'}) FROM PUBLIC, anon, authenticated;\n\n`+s.slice(at);}}
 const g=s.lastIndexOf("SELECT 'DROP FUNCTION IF EXISTS '");if(g<0)throw Error('Missing final DROP generator');s=s.slice(0,g)+generator(changes.filter(x=>x.file===file).map(x=>x.name));sqlFiles[filePath]=s;
}
const files=[
 'src/features/operaciones/efectivizacion/bancaria/components/bancaria-efectivizacion-table.tsx',
 'src/features/operaciones/efectivizacion/bancaria/utils/bancaria-estado-label.ts',
 'src/features/operaciones/efectivizacion/bancaria/utils/bancaria-estado-label.test.ts',
 'src/lib/rpc-lock-retry.ts','src/lib/rpc-lock-retry.test.ts',
 ...['75_validacion_estados_dom_desarrollo_20261020.md','76_mapa_entrega_estados_frontend_20261020.md','77_match_pago_deuda_concurrencia_desarrollo_20261021.md','78_release_match_produccion_20261021.md'].map(x=>'backend/documentacion_funcional/'+x),
];
if(process.argv.includes('--prepare')){
 const remote=git(['ls-remote','origin','refs/heads/develop','refs/heads/main']).split('\n');if(remote.length!==2||remote.some(x=>x.split(/\s/)[0]!==base))throw Error('Remote base changed');
 git(['read-tree',base]);for(const [file,s] of Object.entries(sqlFiles)){const blob=git(['hash-object','-w','--stdin'],s);git(['update-index','--add','--cacheinfo','100644',blob,file]);}
 git(['add','--',...files]);git(['diff','--cached','--check',base]);
 const changed=git(['diff','--cached','--name-only',base]).split('\n');if(changed.some(x=>![...files,...Object.keys(sqlFiles)].includes(x)))throw Error('Unexpected scope');
 const diff=git(['diff','--cached','--no-ext-diff',base]);if(/postgres(?:ql)?:\/\/[^\s]+:[^\s]+@|Altoqueperuwk@|eyJ[A-Za-z0-9_-]{60}/.test(diff))throw Error('Potential secret');
 for(const x of changes)if(!sqlFiles['backend/backend_implementacion/'+x.file].includes(x.sql.trimEnd()))throw Error('SQL drift in commit');
 const tree=git(['write-tree']),commit=git(['commit-tree',tree,'-p',base],'fix: serializar match de pago deuda por caja y corregir estado eliminado\n');
 fs.writeFileSync(dir+'/release.diff',diff);fs.writeFileSync(dir+'/git-release.json',JSON.stringify({base,commit,files:changed},null,2));console.log(JSON.stringify({commit,files:changed},null,2));
}
if(process.argv.includes('--validate')){
 const release=JSON.parse(fs.readFileSync(dir+'/git-release.json','utf8')),destination=fs.mkdtempSync(path.join(os.tmpdir(),'atk-match-check-'));const tar=path.join(destination,'release.tar');
 git(['archive',release.commit,'--format=tar','--output',tar]);execFileSync('tar',['-xf',tar,'-C',destination]);fs.symlinkSync(root+'/node_modules',path.join(destination,'node_modules'),'junction');
 const tests=['src/lib/rpc-lock-retry.test.ts','src/features/operaciones/efectivizacion/bancaria/utils/bancaria-estado-label.test.ts','src/features/operaciones/efectivizacion/shared/components/virtual-table-body.test.tsx','src/features/operaciones/efectivizacion/shared/hooks/use-virtual-table-rows.test.ts','src/features/operaciones/efectivizacion/bancaria/hooks/use-bancaria-tab-badges.test.ts'];
 const test=spawnSync(process.execPath,[root+'/node_modules/vitest/vitest.mjs','run',...tests],{cwd:destination,encoding:'utf8'});fs.writeFileSync(dir+'/git-test.log',(test.stdout||'')+(test.stderr||''));console.log(test.stdout||'',test.stderr||'');
 const type=spawnSync(process.execPath,[root+'/node_modules/typescript/bin/tsc','--noEmit','-p','tsconfig.app.json'],{cwd:destination,encoding:'utf8'});fs.writeFileSync(dir+'/git-typecheck.log',(type.stdout||'')+(type.stderr||''));console.log(type.stdout||'',type.stderr||'');
 fs.writeFileSync(dir+'/git-validation.json',JSON.stringify({commit:release.commit,test:test.status,types:type.status,destination},null,2));if(test.status||type.status)process.exitCode=1;
}
if(process.argv.includes('--publish')){
 const release=JSON.parse(fs.readFileSync(dir+'/git-release.json','utf8')),validation=JSON.parse(fs.readFileSync(dir+'/git-validation.json','utf8')),deployed=JSON.parse(fs.readFileSync(dir+'/deployed.json','utf8'));
 if(validation.commit!==release.commit||validation.test!==0||validation.types!==0||!deployed.committed)throw Error('Unverified release');
 const remote=git(['ls-remote','origin','refs/heads/develop','refs/heads/main']).split('\n');if(remote.length!==2||remote.some(x=>x.split(/\s/)[0]!==base))throw Error('Remote base changed');
 for(const x of changes)if(!git(['show',release.commit+':backend/backend_implementacion/'+x.file]).includes(x.sql.trimEnd()))throw Error('Deployed SQL differs');
 console.log(git(['push','--atomic','origin',release.commit+':refs/heads/develop',release.commit+':refs/heads/main']));
 const after=git(['ls-remote','origin','refs/heads/develop','refs/heads/main']).split('\n');if(after.length!==2||after.some(x=>x.split(/\s/)[0]!==release.commit))throw Error('Remote verification failed');
 fs.writeFileSync(dir+'/published.json',JSON.stringify({...release,verified:true,at:new Date().toISOString(),branches:['develop','main']},null,2));console.log(JSON.stringify({published:true,commit:release.commit,files:release.files.length}));
}
