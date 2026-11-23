const fs=require('fs'),path=require('path'),crypto=require('crypto'),assert=require('assert');
const dir='backend/documentacion_funcional/auditoria_operaciones_20261119';
const manifest=JSON.parse(fs.readFileSync(dir+'/fuentes-verificadas.json','utf8'));
const docs=fs.readdirSync(dir).filter(f=>f.endsWith('.md'));
const errors=[];let links=0,anchors=0,contracts=0,tables=0;
for(const f of docs){
  const text=fs.readFileSync(dir+'/'+f,'utf8');
  const fences=text.split('\n').filter(l=>/^```/.test(l));
  if(fences.length%2)errors.push(f+': bloque de código sin cierre');
  for(const m of text.matchAll(/\[[^\]]*\]\(([^)]+)\)/g)){
    const target=m[1];if(/^https?:/.test(target))continue;
    const [name,fragment]=target.split('#');
    const resolved=name?path.resolve(dir,name):path.resolve(dir,f);
    links++;
    if(!fs.existsSync(resolved)){errors.push(f+': enlace inexistente '+target);continue;}
    if(fragment?.startsWith('L')){
      const n=Number(fragment.slice(1));
      const max=fs.readFileSync(resolved,'utf8').split('\n').length;
      if(!Number.isInteger(n)||n<1||n>max)errors.push(f+': línea inválida '+target);
    }else if(fragment){
      anchors++;
      if(!fs.readFileSync(resolved,'utf8').includes('id="'+fragment+'"'))errors.push(f+': ancla inexistente '+target);
    }
  }
  if(/undefined|\$\{/.test(text))errors.push(f+': interpolación o valor indefinido');
  if(f.startsWith('02-'))contracts=[...text.matchAll(/\*\*Contrato de entrada exacto:\*\*/g)].length;
  if(f.startsWith('03-'))tables=[...text.matchAll(/^### (?:tb_|v_)/gm)].length;
}
const mutated=Object.entries(manifest.archivos).filter(([f,sha])=>crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex')!==sha).map(([f])=>f);
if(mutated.length)errors.push('Fuentes con cambio desde la generación: '+mutated.join(', '));
assert.equal(docs.length,8,'Siete documentos y README');
assert.equal(contracts,manifest.estadisticas.definiciones,'Una ficha por definición');
const result={fecha:'2026-11-19',tipo:'Verificación estática de documentación; sin ejecutar funciones o pruebas de aplicación',documentos:docs.length,contratos:contracts,estructuras:tables,enlaces:links,anclas:anchors,fuentesSinCambios:Object.keys(manifest.archivos).length,errores:errors};
fs.writeFileSync('outputs/auditoria-operaciones-20261119/verificacion.json',JSON.stringify(result,null,2)+'\n');
console.log(JSON.stringify(result));
if(errors.length)process.exitCode=1;
