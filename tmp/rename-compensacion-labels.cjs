const fs=require('node:fs');
const edit=(file,transform)=>{const s=fs.readFileSync(file,'utf8');const next=transform(s);if(next!==s)fs.writeFileSync(file,next);};
for(const file of [
 'src/features/compensaciones/shared/compensacion-destinos.ts',
 'src/features/compensaciones/shared/compensaciones-navigation.ts',
 'src/features/compensaciones/atenciones/captacion-info-dialog.tsx',
 'src/features/compensaciones/atenciones/clientes-nuevos-page.tsx',
 'src/features/compensaciones/atenciones/todos-los-registros.test.tsx',
 'src/features/compensaciones/centro-trabajo/centro-trabajo-page.test.tsx',
 'src/features/compensaciones/shared/compensaciones-navigation.test.ts',
])edit(file,s=>s.replaceAll('Registro de Nuevos Clientes','Registro Nuevo'));
for(const file of ['src/features/compensaciones/shared/compensacion-destinos.ts','src/features/compensaciones/evidencias/evidencias-navigation.ts'])edit(file,s=>s.replace('label: "Calificaciones"','label: "Atención Calificada"'));
edit('src/features/compensaciones/shared/compensaciones-navigation.ts',s=>s.replace('[`${root}/calificaciones`, "Calificaciones"]','[`${root}/calificaciones`, "Atención Calificada"]'));
edit('src/components/application/breadcrumb.tsx',s=>s.replace('"/compensaciones/calificaciones": "Calificaciones"','"/compensaciones/calificaciones": "Atención Calificada"').replace('"/compensaciones/atenciones": "Atenciones"','"/compensaciones/atenciones": "Registro Nuevo"'));
edit('src/features/compensaciones/evidencias/calificaciones-page.tsx',s=>s.replace('Verificando acceso a Calificaciones','Verificando acceso a Atención Calificada').replace('title={ownView ? "Mis Calificaciones" : isStoreManager ? "Calificaciones de Mi Sede" : "Calificaciones"}','title="Atención Calificada"').replaceAll('Mis Calificaciones','Mi Atención Calificada').replaceAll('Calificaciones de Mi Sede','Atención Calificada de Mi Sede'));
edit('src/features/compensaciones/evidencias/evidencia-detail-modal.tsx',s=>s.replaceAll('Detalle de Calificación','Detalle de Atención Calificada').replace('Operaciones de Mis Calificaciones','Operaciones de Atención Calificada'));
edit('src/features/atencion/mi-enlace-qr/mi-enlace-qr-page.tsx',s=>s.replace('Mis Calificaciones','Atención Calificada'));
edit('src/features/compensaciones/atenciones/atenciones-page.tsx',s=>s.replace('title={isAdvisor ? "Registro Nuevo y efectivización" : "Atenciones"}','title="Registro Nuevo"'));
edit('src/features/compensaciones/evidencias/calificaciones-page.test.tsx',s=>s.replaceAll('name: "Mis Calificaciones"','name: "Mi Atención Calificada"').replaceAll('name: "Calificaciones de Mi Sede"','name: "Atención Calificada de Mi Sede"').replaceAll('getByRole("heading", { name: "Mi Atención Calificada" })','getByRole("heading", { name: "Atención Calificada" })').replaceAll('getByRole("heading", { name: "Atención Calificada de Mi Sede" })','getByRole("heading", { name: "Atención Calificada" })'));
edit('src/features/compensaciones/shared/compensaciones-navigation.test.ts',s=>s.replace('toEqual(["Asistencia", "Calificaciones"])','toEqual(["Asistencia", "Atención Calificada"])').replace('            items[0],\r\n            { label: "Bonos"','            { ...items[0], label: "Atención Calificada" },\r\n            { label: "Bonos"'));
edit('src/features/compensaciones/evidencias/evidencias-navigation.test.ts',s=>s.replace('toEqual(["Calificaciones",','toEqual(["Atención Calificada",'));
edit('src/features/compensaciones/centro-trabajo/centro-trabajo-page.test.tsx',s=>s.replaceAll('Calificaciones','Atención Calificada'));
edit('src/features/compensaciones/evidencias/evidencia-detail-modal.test.tsx',s=>s.replaceAll('Detalle de Calificación','Detalle de Atención Calificada'));
