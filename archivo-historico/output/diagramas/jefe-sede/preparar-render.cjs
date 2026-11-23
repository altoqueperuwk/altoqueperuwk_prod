// El renderizador ya es compartido por ATC y Jefatura. No extraer ni
// sobrescribirlo desde un generador de perfil: perdería las conexiones v2.
const assert=require('node:assert/strict');
assert.equal(typeof require('../render-flujos.cjs'),'function');
console.log('Renderizador compartido verificado. Ejecutar generar-diagramas.cjs para regenerar Jefatura.');
