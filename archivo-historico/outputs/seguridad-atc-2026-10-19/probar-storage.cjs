// Pruebas HTTP reales: no se guardan sesiones, claves, URLs firmadas ni bytes de imágenes.
const fs=require('node:fs');const path=require('node:path');
const {createClient}=require('@supabase/supabase-js');
const {connection,root}=require('../../refactorizacion_compensaciones/scripts/db-development.cjs');
const env={};for(const file of ['.env.example','.env','.env.local']){const p=path.join(root,file);if(fs.existsSync(p))for(const line of fs.readFileSync(p,'utf8').split(/\r?\n/)){const m=line.match(/^\s*(\w+)\s*=\s*(.*?)\s*$/);if(m)env[m[1]]=m[2].replace(/^(['"])(.*)\1$/,'$2')}}
const db=connection(process.argv[2]);const report={environment:'development',checks:[],limitations:['Las URLs firmadas son enlaces portadores válidos 15 minutos; no se prueba la reutilización de un enlace voluntariamente compartido. No se suben ni borran objetos.']};
(async()=>{await db.connect();const clients=[];try{
 const users=(await db.query('SELECT id,username,email,password FROM tb_usuario WHERE id IN(24,30) ORDER BY id')).rows;
 const images=(await db.query("SELECT e.id_usuario_registra,x->>'path' path FROM tb_compensacion_evento e CROSS JOIN LATERAL jsonb_array_elements(e.evidencia) x WHERE x->>'bucket'='compensaciones-tiktok-live'")).rows;
 for(const u of users){
  const client=createClient(env.VITE_SUPABASE_URL,env.VITE_SUPABASE_PUBLISHABLE_KEY,{auth:{persistSession:false,autoRefreshToken:false}});clients.push(client);
  const auth=await client.auth.signInWithPassword({email:u.email,password:u.password});if(auth.error)throw Error(u.username+': '+auth.error.message);
  for(const image of images){
   const own=Number(image.id_usuario_registra)===Number(u.id);const signed=await client.storage.from('compensaciones-tiktok-live').createSignedUrl(image.path,60);
   report.checks.push({actor:u.username,name:own?'Firma evidencia propia':'Firma evidencia ajena',passed:own?!signed.error:!!signed.error,detail:signed.error?.message||'URL emitida (no se registra)'});
   if(own&&signed.data?.signedUrl){const response=await fetch(signed.data.signedUrl);report.checks.push({actor:u.username,name:'Descarga HTTP propia',passed:response.ok&&response.headers.get('content-type')?.startsWith('image/'),status:response.status});await response.arrayBuffer();}
   const download=await client.storage.from('compensaciones-tiktok-live').download(image.path);
   report.checks.push({actor:u.username,name:own?'Descarga autenticada propia':'Descarga autenticada ajena',passed:own?!download.error:!!download.error,detail:download.error?.message||'Imagen recibida sin guardar bytes'});
  }
  const admin=await client.rpc('f_get_tb_usuario');
  report.checks.push({actor:u.username,name:'API usuarios administrativos',passed:!!admin.error,detail:admin.error?.message||`${admin.data?.length} usuarios expuestos; valores omitidos`});
 }
 fs.writeFileSync(__dirname+'/storage-resultados.json',JSON.stringify(report,null,2));console.log(JSON.stringify(report,null,2));
}finally{for(const client of clients)await client.auth.signOut({scope:'local'});await db.end()}})().catch(e=>{console.error(e.message);process.exitCode=1});
