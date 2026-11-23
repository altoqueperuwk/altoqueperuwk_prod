// HTML portátil: la guía funciona sin servidor ni dependencias externas.
module.exports = ({ profile, filename, pages, svgs, esc }) => `<!doctype html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Flujos de ${esc(profile)} · Compensaciones</title>
<style>
*{box-sizing:border-box}body{font-family:Arial,sans-serif;margin:0;background:#f3f4f6;color:#0f172a}
header{position:sticky;top:0;background:#fff;padding:14px 24px;border-bottom:1px solid #cbd5e1;z-index:3;box-shadow:0 2px 8px #0f172a08}
.toolbar,.actors{display:flex;gap:8px;align-items:center;flex-wrap:wrap}.actors{margin-top:10px}
button,select,a{font:inherit;font-size:14px}button,select{padding:9px 12px;border:1px solid #cbd5e1;border-radius:8px;background:#fff;color:#0f172a}select{max-width:100%;min-width:0}
button{cursor:pointer}button:hover{background:#f1f5f9}button[aria-pressed="true"]{background:#ede9fe;border-color:#7c3aed;box-shadow:0 0 0 2px #7c3aed26}
:focus-visible{outline:3px solid #7c3aed;outline-offset:3px}a{color:#5b21b6;margin-left:auto}
small{display:block;margin-top:9px;color:#475569;line-height:1.5}#guide-status{font-size:13px;color:#334155;margin:8px 0 0}
section{margin:20px auto;background:white;max-width:1520px;border:1px solid #ddd;overflow:auto}section[hidden]{display:none}svg{width:100%;min-width:1000px;display:block}
.flow-node,.flow-edge,.actor-edge,.actor-control{transition:opacity .18s,filter .18s}.actor-control{cursor:pointer}.actor-control:hover .actor-hit,.actor-control:focus .actor-hit{stroke:#7c3aed;fill:#ede9fe55}
.actor-control[aria-pressed="true"] .actor-hit{stroke:var(--guide-color);fill:#ede9fe88;stroke-width:2}
.is-muted{opacity:.16}.is-context{opacity:.65}.is-active.flow-node>rect,.is-active.flow-node>polygon{stroke-width:3.5;filter:drop-shadow(0 0 4px var(--guide-color))}
.is-active.flow-edge>polyline{stroke:var(--guide-color);stroke-width:3.5;filter:drop-shadow(0 0 2px var(--guide-color))}.is-active.actor-edge{stroke-width:3;filter:drop-shadow(0 0 2px var(--guide-color))}
@media(prefers-reduced-motion:reduce){.flow-node,.flow-edge,.actor-edge,.actor-control{transition:none}}
@media(max-width:600px){header{padding:12px}a{margin:4px 0}.actors button{font-size:12px;padding:8px}section{margin:12px 0}}
@media print{header{display:none}section[hidden]{display:block}section{break-after:page;border:0;margin:0;overflow:visible}svg{min-width:0;max-height:95vh}.is-muted,.is-context{opacity:1}.is-active{filter:none}.is-active.flow-edge>polyline{stroke:#475569;stroke-width:1.8}.is-active.flow-node>rect,.is-active.flow-node>polygon{stroke-width:1.6;filter:none}.actor-hit{visibility:hidden}}
</style></head><body><header>
<div class="toolbar"><select aria-label="Página del diagrama">${pages.map(p=>`<option>${esc(p.name)}</option>`).join('')}</select><button id="reset" type="button">Ver todo</button><a href="${esc(filename)}" download>Descargar draw.io editable</a></div>
<div class="actors" role="group" aria-label="Actores de esta página"></div>
<p id="guide-status" role="status" aria-live="polite"></p>
<small>Selecciona un actor para iluminar sus actividades y flechas de entrada y salida. Las cajas vecinas conservan el contexto; el resto se atenúa. «Ver todo» o Escape restaura el flujo. En pantallas pequeñas, desliza el diagrama horizontalmente.</small>
</header><main>${svgs.map((svg,i)=>`<section id="pagina-${i+1}" ${i?'hidden':''}>${svg}</section>`).join('')}</main>
<script>
(() => {
 const sections=[...document.querySelectorAll('main section')], select=document.querySelector('select'), actors=document.querySelector('.actors'), status=document.querySelector('#guide-status');
 let current=sections[0];
 function highlight(role){
  const controls=[...current.querySelectorAll('.actor-control')], selected=controls.find(el=>el.dataset.role===role);
  const nodes=[...current.querySelectorAll('.flow-node')], edges=[...current.querySelectorAll('.flow-edge')];
  const owned=new Set(nodes.filter(n=>n.dataset.role===role).map(n=>n.dataset.nodeId)), context=new Set();let count=0;
  current.style.setProperty('--guide-color',selected?.dataset.color||'#7c3aed');
  current.querySelectorAll('.is-active,.is-muted,.is-context').forEach(el=>el.classList.remove('is-active','is-muted','is-context'));
  edges.forEach(edge=>{if(!selected)return;const active=owned.has(edge.dataset.source)||owned.has(edge.dataset.target);edge.classList.add(active?'is-active':'is-muted');if(active){count++;context.add(edge.dataset.source);context.add(edge.dataset.target);}});
  nodes.forEach(n=>{if(selected)n.classList.add(owned.has(n.dataset.nodeId)?'is-active':context.has(n.dataset.nodeId)?'is-context':'is-muted');});
  current.querySelectorAll('.actor-edge').forEach(el=>{if(selected)el.classList.add(el.dataset.role===role?'is-active':'is-muted');});
  controls.forEach(el=>{el.setAttribute('aria-pressed',String(el===selected));if(selected&&el!==selected)el.classList.add('is-muted');});
  actors.querySelectorAll('button').forEach(el=>el.setAttribute('aria-pressed',String(el.dataset.role===selected?.dataset.role)));
  status.textContent=selected?'Mostrando: '+selected.dataset.label+' · '+owned.size+' actividades · '+count+' conexiones del proceso':'Flujo completo. Selecciona un actor para seguir su participación.';
 }
 function page(){
  sections.forEach((section,i)=>section.hidden=i!==select.selectedIndex);current=sections[select.selectedIndex];actors.replaceChildren();
  current.querySelectorAll('.actor-control').forEach(control=>{const button=document.createElement('button');button.type='button';button.textContent=control.dataset.label;button.dataset.role=control.dataset.role;button.setAttribute('aria-pressed','false');button.addEventListener('click',()=>highlight(control.dataset.role));actors.append(button);});highlight(null);
 }
 sections.forEach(section=>section.querySelectorAll('.actor-control').forEach(control=>{control.addEventListener('click',()=>highlight(control.dataset.role));control.addEventListener('keydown',event=>{if(event.key==='Enter'||event.key===' '){event.preventDefault();highlight(control.dataset.role);}});}));
 document.querySelector('#reset').addEventListener('click',()=>highlight(null));select.addEventListener('change',page);document.addEventListener('keydown',event=>{if(event.key==='Escape')highlight(null);});page();
})();
</script></body></html>`;
