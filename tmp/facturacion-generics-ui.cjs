const fs=require('node:fs');
for(const file of ['evidencias/evidencia-popup.tsx','evidencias/evidencia-detail-modal.tsx','incidencias/incidencia-detail-modal.tsx']){
 const p='src/features/compensaciones/'+file;let s=fs.readFileSync(p,'utf8');
 s=s.replace(/const \{ isAdvisor, ([^}]+) \} = useCompensacionPerfil\(\);/,(_m,rest)=>`const { isAdvisor: isAtc, isFacturacion, ${rest} } = useCompensacionPerfil();\n    const isAdvisor = isAtc || isFacturacion;`);
 fs.writeFileSync(p,s);
}
let p='src/features/compensaciones/evidencias/evidencias-page.tsx',s=fs.readFileSync(p,'utf8');
s=s.replace('const { isAdvisor, isStoreManager, userId } = useCompensacionPerfil();','const { isAdvisor: isAtc, isFacturacion, isStoreManager, userId } = useCompensacionPerfil();\n    const isAdvisor = isAtc || isFacturacion;');fs.writeFileSync(p,s);
p='src/features/compensaciones/bonos-descuentos/bonos-descuentos-page.tsx';s=fs.readFileSync(p,'utf8').replace('const { isAdvisor, isStoreManager, isResolving }','const { isAdvisor, isFacturacion, isStoreManager, isResolving }').replace('isAdvisor || isStoreManager ?','isAdvisor || isFacturacion || isStoreManager ?');fs.writeFileSync(p,s);
p='src/features/compensaciones/incidencias/incidencia-popup.tsx';s=fs.readFileSync(p,'utf8').replace('const { isStoreManager }','const { isStoreManager, isFacturacion }').replace('if (isStoreManager && inline)','if ((isStoreManager || isFacturacion) && inline)');fs.writeFileSync(p,s);
