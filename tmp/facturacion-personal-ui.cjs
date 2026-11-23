const fs=require('node:fs');
for(const file of ['asistencia/asistencia-page.tsx','colaboradores/colaboradores-page.tsx','evidencias/puntualidad-page.tsx']){
 const p='src/features/compensaciones/'+file;let s=fs.readFileSync(p,'utf8');
 s=s.replace(/const \{ ([^}]*?)isAdvisor([^}]*?) \} = useCompensacionPerfil\(\);/,(_m,a,b)=>`const { ${a}isAdvisor: isAtc, isFacturacion${b} } = useCompensacionPerfil();\n    const isAdvisor = isAtc || isFacturacion;`);
 fs.writeFileSync(p,s);
}
