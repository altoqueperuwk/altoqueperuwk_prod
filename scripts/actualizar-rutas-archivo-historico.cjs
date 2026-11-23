// Ajusta referencias activas tras el traslado. No lee documentos archivados ni ejecuta SQL.
const fs=require('node:fs');
const path=require('node:path');
const crypto=require('node:crypto');
const root=path.resolve(__dirname,'..');
const archive='archivo-historico';
const manifest=JSON.parse(fs.readFileSync(path.join(root,archive,'manifiesto.json'),'utf8').replace(/^\uFEFF/,''));
const moves=manifest.movimientos.map(m=>({from:m.origen,to:m.destino})).sort((a,b)=>b.from.length-a.from.length);
const slash=p=>p.split(path.sep).join('/');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');
const ignored=new Set([archive,'node_modules','.git','dist','.temp','tmp','fuentes']);
const generated=new Set(['04-inventario-generado.md','05-cobertura-pdf-legacy.md','06-mapa-proyecto-generado.md','07-fuentes-y-evidencias-generado.md']);
function walk(folder){return fs.readdirSync(folder,{withFileTypes:true}).flatMap(entry=>{
    if(ignored.has(entry.name)||entry.isSymbolicLink()||/^\.env/.test(entry.name))return [];
    const p=path.join(folder,entry.name);
    return entry.isDirectory()?walk(p):entry.isFile()&&!generated.has(entry.name)&&/\.(md|cjs|mjs|tsx?|jsx?|html)$/.test(entry.name)?[p]:[];
});}
const remap=relative=>moves.find(m=>relative===m.from||relative.startsWith(m.from+'/'));
const pattern=new RegExp('(?<![A-Za-z0-9_-])('+moves.filter(m=>!m.from.endsWith('.xlsx')).map(m=>m.from.replace(/[.*+?^${}()|[\]\\]/g,'\\$&')).join('|')+')(?=[/\\\\])','g');
const changes=[];
for(const file of walk(root)){
    const bytes=fs.readFileSync(file);let text=bytes.toString('utf8');
    // Solo prefijos de rutas con separador. No modificar identificadores archivo-historico/output/outputs.
    text=text.replace(/archivo-historico\/(outputs?)(?![\w/\\-])/g,'$1');
    if(file.endsWith('.md'))text=text.replace(/(!?\[[^\]\n]*\]\()(<[^>\n]+>|[^)\n]+)(\))/g,(all,start,raw,end)=>{
        const target=raw.replace(/^<|>$/g,'');
        if(/^(?:[a-z]+:|#)/i.test(target))return all;
        const parts=target.match(/^([^#?]*)([\s\S]*)$/);let decoded;
        try{decoded=decodeURIComponent(parts[1]);}catch{return all;}
        const resolved=path.resolve(path.dirname(file),decoded);
        const relative=slash(path.relative(root,resolved));const move=remap(relative);
        if(!move)return all;
        const updated=path.join(root,move.to+relative.slice(move.from.length));
        const link=slash(path.relative(path.dirname(file),updated)).split('/').map(part=>encodeURIComponent(part).replace(/\(/g,'%28').replace(/\)/g,'%29')).join('/')+parts[2];
        return start+link+end;
    });
    text=text.replace(pattern,(match,from,offset,whole)=>{
        // No insertar el prefijo de nuevo en enlaces ya corregidos.
        if(whole.slice(Math.max(0,offset-archive.length-1),offset).replaceAll('\\','/')===archive+'/')return match;
        return moves.find(m=>m.from===from).to;
    });
    if(text!==bytes.toString('utf8')){fs.writeFileSync(file,text);changes.push({archivo:slash(path.relative(root,file)),sha256_antes:sha(bytes),sha256_despues:sha(Buffer.from(text))});}
}
const previousFile=path.join(root,archive,'rutas-actualizadas.json');
const previous=fs.existsSync(previousFile)?JSON.parse(fs.readFileSync(previousFile,'utf8')):[];
fs.writeFileSync(previousFile,JSON.stringify([...previous,...changes],null,2)+'\n');
console.log(JSON.stringify({archivosActualizados:changes.length,tipos:[...new Set(changes.map(c=>path.extname(c.archivo)))],sqlModificado:false}));
