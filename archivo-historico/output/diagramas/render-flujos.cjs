const fs=require('node:fs'); const path=require('node:path');
module.exports=function({dir,pages,roles,filename,profile='Jefe de Sede',pagePrefix='jefe'}){
const esc=s=>String(s).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
const xmlPages=[], svgs=[];
for(let index=0;index<pages.length;index++){
 const p=pages[index], maxRow=Math.max(...p.nodes.map(n=>n[4])), width=1520, footerY=370+(maxRow+1)*145, height=footerY+140;
 const cells=['<mxCell id="0"/>','<mxCell id="1" parent="0"/>'];
 const svg=[`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${width} ${height}" role="group" aria-label="${esc(p.name)}"><defs><marker id="arrow-${index}" markerWidth="8" markerHeight="8" refX="7" refY="4" orient="auto"><path d="M0,0 L8,4 L0,8 Z" fill="#475569"/></marker></defs><rect width="100%" height="100%" fill="white"/>`];
 const add=(id,value,x,y,w,h,style)=>cells.push(`<mxCell id="${id}" value="${esc(value)}" style="${style}" vertex="1" parent="1"><mxGeometry x="${x}" y="${y}" width="${w}" height="${h}" as="geometry"/></mxCell>`);
 function text(id,lines,x,y,w,h,size=16,color='#0F172A',bold=false){
  add(id,lines.join('<br>'),x,y,w,h,`text;html=1;whiteSpace=wrap;align=left;verticalAlign=middle;fontFamily=Helvetica;fontSize=${size};fontColor=${color};fontStyle=${bold?1:0};`);
  lines.forEach((line,k)=>svg.push(`<text x="${x+3}" y="${y+size+4+k*(size+5)}" font-family="Arial,sans-serif" font-size="${size}" font-weight="${bold?'700':'400'}" fill="${color}">${esc(line)}</text>`));
 }
 text('title',[p.name],50,20,1420,42,30,'#0F172A',true);
 text('route',[p.route],50,72,1420,28,16,'#475569');
 text('pdf',[p.pdf],50,105,1420,36,16,'#334155');
 text('actor-legend',['Color punteado: actor → primer paso. El título y color de cada caja identifican sus demás intervenciones.'],50,140,1420,22,12,'#475569');
 const aw=1420/p.actors.length;
 const actorPositions=new Map();
 p.actors.forEach((r,i)=>{
  const [label,fill,stroke]=roles[r],cellX=50+aw*i,cx=cellX+25,y=180;
  actorPositions.set(r,{x:cx+18,y:y+25,index:i});
  add('actor-'+r,'',cx-20,y,40,62,`shape=umlActor;html=1;fillColor=${fill};strokeColor=${stroke};strokeWidth=2;`);
  svg.push(`<g class="actor-control" data-role="${r}" data-label="${esc(label)}" data-color="${stroke}" role="button" tabindex="0" aria-label="Resaltar ${esc(label)}" aria-pressed="false"><rect class="actor-hit" x="${cellX}" y="${y-8}" width="${aw-6}" height="82" rx="10" fill="transparent" stroke="transparent"/><g fill="none" stroke="${stroke}" stroke-width="2"><circle cx="${cx}" cy="${y+9}" r="9"/><path d="M${cx},${y+18}v27m-18,-20h36m-18,20l-16,17m16,-17l16,17"/></g>`);
  add('actor-label-'+r,label,cellX+58,y,aw-65,65,`text;html=1;whiteSpace=wrap;fontSize=14;fontStyle=1;fontColor=${stroke};align=left;verticalAlign=middle;`);
  const chunks=wrap(label,Math.max(14,Math.floor((aw-65)/7.3))); chunks.forEach((line,k)=>svg.push(`<text x="${cellX+61}" y="${y+20+k*18}" font-family="Arial,sans-serif" font-size="14" font-weight="700" fill="${stroke}">${esc(line)}</text>`));
  svg.push('</g>');
 });
 const boxes=new Map();
 p.nodes.forEach(([id,r,label,col,row,type])=>{
  const x=50+col*370,y=350+row*145,w=300,h=100;
  boxes.set(id,{x,y,w,h,r,label,type});
 });
 const edgeLayer=[];
 // Una asociación real por actor conecta la figura UML con su primer paso.
 // Las tareas posteriores siguen identificadas por el mismo actor/color sin
 // añadir docenas de líneas largas que tapen las decisiones del proceso.
 const actorEdges=[];
 p.actors.forEach((r,i)=>{
  const owned=[...boxes.entries()].filter(([,b])=>b.r===r).sort((a,b)=>a[1].y-b[1].y||a[1].x-b[1].x);
  if(!owned.length) throw Error(p.name+': actor sin intervención '+r);
  const [target,b]=owned[0],from=actorPositions.get(r),stroke=roles[r][2],busY=275+i*7;
  // Carriles entre columnas: no atraviesan cajas ni nombres de actores.
  const track=b.x>1100?b.x-63+i*7:b.x+b.w+7+i*7;
  const actorEntryX=b.type==='decision'?0.5:0.18;
  const end=[b.x+b.w*actorEntryX,b.y],points=[[from.x+9,from.y],[from.x+9,busY],[track,busY],[track,b.y-18],[end[0],b.y-18]];
  const marker=`actor-arrow-${index}-${r}`;
  svg.push(`<defs><marker id="${marker}" markerWidth="9" markerHeight="9" refX="8" refY="4.5" orient="auto"><path d="M1,1 L8,4.5 L1,8" fill="none" stroke="${stroke}" stroke-width="1.5"/></marker></defs>`);
  cells.push(`<mxCell id="actor-link-${r}" value="" style="edgeStyle=orthogonalEdgeStyle;rounded=0;html=1;endArrow=open;endFill=0;strokeWidth=2;strokeColor=${stroke};dashed=1;dashPattern=1 3;exitX=0.95;exitY=0.403225806;exitPerimeter=0;entryX=${actorEntryX};entryY=0;" edge="1" parent="1" source="actor-${r}" target="${target}"><mxGeometry relative="1" as="geometry"><Array as="points">${points.map(([x,y])=>`<mxPoint x="${x}" y="${y}"/>`).join('')}</Array></mxGeometry></mxCell>`);
  actorEdges.push(`<polyline class="actor-edge" data-role="${r}" data-actor="${r}" data-target="${target}" points="${[[from.x,from.y],...points,end].map(v=>v.join(',')).join(' ')}" fill="none" stroke="${stroke}" stroke-width="2" stroke-dasharray="2 5" marker-end="url(#${marker})"/>`);
 });
 p.edges.forEach(([from,to,label='',mode=''],i)=>{
  const a=boxes.get(from),b=boxes.get(to); if(!a||!b) throw Error(p.name+': missing node '+from+'/'+to);
  let start,end,points=[];
  if(a.y===b.y){const forward=b.x>a.x;start=[forward?a.x+a.w:a.x,a.y+a.h/2];end=[forward?b.x:b.x+b.w,b.y+b.h/2];}
  else if(a.x===b.x){const down=b.y>a.y;start=[a.x+a.w/2,down?a.y+a.h:a.y];end=[b.x+b.w/2,down?b.y:b.y+b.h];if(Math.abs(a.y-b.y)>150){const track=a.x>1100?a.x-35:a.x+a.w+35,out=start[1]+(down?20:-20),incoming=end[1]+(down?-20:20);points=[[start[0],out],[track,out],[track,incoming],[end[0],incoming]];}}
  else {const down=b.y>a.y;start=[a.x+a.w/2,down?a.y+a.h:a.y];end=[b.x+b.w/2,down?b.y:b.y+b.h];if(Math.abs(a.y-b.y)>150){const track=a.x>1100?a.x-35:a.x+a.w+35,out=start[1]+(down?20:-20),incoming=end[1]+(down?-20:20);points=[[start[0],out],[track,out],[track,incoming],[end[0],incoming]];}else{const mid=down?end[1]-23:start[1]-23;points=[[start[0],mid],[end[0],mid]];}}
  const geom=points.length?`<Array as="points">${points.map(([x,y])=>`<mxPoint x="${x}" y="${y}"/>`).join('')}</Array>`:'';
  const sx=(start[0]-a.x)/a.w,sy=(start[1]-a.y)/a.h,tx=(end[0]-b.x)/b.w,ty=(end[1]-b.y)/b.h;
  const labelOffset=label&&a.y===b.y?'<mxPoint x="0" y="-65" as="offset"/>':'';
  cells.push(`<mxCell id="edge-${i}" value="${esc(label)}" style="edgeStyle=orthogonalEdgeStyle;rounded=0;html=1;endArrow=block;endFill=1;strokeWidth=1.8;strokeColor=#475569;fontSize=13;fontColor=#334155;labelBackgroundColor=#FFFFFF;${mode==='dashed'?'dashed=1;':''}exitX=${sx};exitY=${sy};entryX=${tx};entryY=${ty};" edge="1" parent="1" source="${from}" target="${to}"><mxGeometry relative="1" as="geometry">${geom}${labelOffset}</mxGeometry></mxCell>`);
  const full=[start,...points,end]; edgeLayer.push(`<g class="flow-edge" data-source="${from}" data-target="${to}"><polyline points="${full.map(v=>v.join(',')).join(' ')}" fill="none" stroke="#475569" stroke-width="1.8" ${mode==='dashed'?'stroke-dasharray="6 4"':''} marker-end="url(#arrow-${index})"/>`);
  if(label){const m=full[Math.floor((full.length-1)/2)],next=full[Math.floor((full.length-1)/2)+1]||m,lx=(m[0]+next[0])/2,ly=a.y===b.y?a.y-15:(m[1]+next[1])/2-3;edgeLayer.push(`<g><rect x="${lx-label.length*3.4-4}" y="${ly-14}" width="${label.length*6.8+8}" height="19" fill="white"/><text x="${lx}" y="${ly}" text-anchor="middle" font-family="Arial,sans-serif" font-size="13" fill="#334155">${esc(label)}</text></g>`);}
  edgeLayer.push('</g>');
 });
 svg.push(...actorEdges,...edgeLayer);
 for(const [id,b] of boxes){
  const [role,fill,stroke]=roles[b.r],value=`<b>${role}</b><br>${esc(b.label)}`;
  add(id,value,b.x,b.y,b.w,b.h,`${b.type==='decision'?'rhombus;':b.type==='start'||b.type==='end'?'rounded=1;arcSize=50;':'rounded=1;arcSize=12;'}whiteSpace=wrap;html=1;fontFamily=Helvetica;fontSize=15;fillColor=${fill};strokeColor=${stroke};strokeWidth=1.6;align=center;verticalAlign=middle;spacing=10;`);
  svg.push(`<g class="flow-node" data-node-id="${id}" data-role="${b.r}">`);
  if(b.type==='decision')svg.push(`<polygon points="${b.x+b.w/2},${b.y} ${b.x+b.w},${b.y+b.h/2} ${b.x+b.w/2},${b.y+b.h} ${b.x},${b.y+b.h/2}" fill="${fill}" stroke="${stroke}" stroke-width="1.6"/>`);
  else svg.push(`<rect x="${b.x}" y="${b.y}" width="${b.w}" height="${b.h}" rx="${b.type==='start'||b.type==='end'?30:12}" fill="${fill}" stroke="${stroke}" stroke-width="1.6"/>`);
  const lines=[role,...wrap(b.label,b.type==='decision'?27:36)]; const yy=b.y+(b.h-lines.length*18)/2+14;
  lines.forEach((line,k)=>svg.push(`<text x="${b.x+b.w/2}" y="${yy+k*18}" text-anchor="middle" font-family="Arial,sans-serif" font-size="${k===0?13:15}" font-weight="${k===0?700:400}" fill="#0F172A">${esc(line)}</text>`));
  svg.push('</g>');
 }
 const noteLines=p.notes.flatMap(t=>wrap('• '+t,165));
 text('notes',noteLines,50,footerY,1420,Math.max(130,noteLines.length*22),15,'#334155');
 const finalHeight=Math.max(height,footerY+noteLines.length*22+45);
 svg[0]=svg[0].replace(`0 0 ${width} ${height}`,`0 0 ${width} ${finalHeight}`);svg.push('</svg>');
 const svgString=svg.join('\n'); fs.writeFileSync(path.join(dir,`pagina-${String(index+1).padStart(2,'0')}.svg`),svgString);
 svgs.push(svgString);
 xmlPages.push(`<diagram id="${pagePrefix}-${index+1}" name="${esc(p.name)}"><mxGraphModel dx="1520" dy="${finalHeight}" grid="1" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="1520" pageHeight="${finalHeight}" math="0" shadow="0"><root>${cells.join('\n')}</root></mxGraphModel></diagram>`);
 const ids=new Set(p.nodes.map(n=>n[0])); if(ids.size!==p.nodes.length)throw Error('Duplicate node');
 const connected=new Set(p.edges.flatMap(e=>e.slice(0,2)));for(const id of ids)if(!connected.has(id))throw Error(p.name+': disconnected '+id);
}
function wrap(s,n){const result=[];let line='';for(const word of s.split(/\s+/)){if((line+' '+word).trim().length>n&&line){result.push(line);line=word;}else line=(line+' '+word).trim();}if(line)result.push(line);return result;}
const xml=`<?xml version="1.0" encoding="UTF-8"?>\n<mxfile host="app.diagrams.net" modified="${new Date().toISOString()}" agent="Al Toque Peru — documentación ${esc(profile)}" type="device">${xmlPages.join('\n')}</mxfile>`;
fs.writeFileSync(path.join(dir,filename),xml);
const html=require('./guia-actores.cjs')({profile,filename,pages,svgs,esc});
fs.writeFileSync(path.join(dir,'vista-previa.html'),html);

return {pages:pages.length,nodes:pages.reduce((n,p)=>n+p.nodes.length,0),edges:pages.reduce((n,p)=>n+p.edges.length,0),actorConnections:pages.reduce((n,p)=>n+p.actors.length,0)};
};
