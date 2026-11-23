# Guía de Traspaso a Otro Agente

Corte: 12/11/2026. Workspace: `D:/empresa/altoqueperuwk_prod`. Objetivo actual: refinamiento funcional/UI de Compensaciones sobre implementación existente; no reconstruir el módulo ni reiniciar planes ya ejecutados.

## Mensaje inicial listo para copiar

> Continúa Compensaciones en D:/empresa/altoqueperuwk_prod. Lee AGENTS.md y refactorizacion_compensaciones/README.md, 01-reglas-y-flujos.md y 08-cierre-y-pendientes.md. Usa 02 para implementación, 05 para PDF/Legacy y 04/06/mapa-proyecto.json solo para el área solicitada. Respeta la skill compensaciones-ui (hay copia portable en fuentes/). Trabaja sin agentes adicionales por defecto, conserva todos los cambios locales y verifica de manera dirigida. SQL111 tiene instalación de desarrollo documentada; SQL112–115 se instalaron en desarrollo el 12/11; registro/envío y corrección/revisión/descargo/rechazo por consecuencia probados con rollback. Quedan aceptación integral, casos históricos y consolidación económica. Las tres capturas Caza de Errores ya retiraron Evidencia del frontend. No declares integración Pancake, aceptación económica completa ni despliegue productivo sin evidencia. La tarea que debes resolver ahora es: [instrucción del usuario].

## Lectura por necesidad

No explorar ni indexar archivo-historico al iniciar. Solo se reubicaron antecedentes y material auxiliar; los resultados necesarios para pruebas de conciliación y control de versiones de SQL115 permanecen en sus rutas activas. Los scripts que leen respaldos de outputs usan ahora ubicaciones puntuales dentro del archivo; no ejecutarlos para recuperar contexto.

| Necesidad | Archivos |
| --- | --- |
| Qué está decidido y qué falta | 01 y 08. 03 conserva el diario histórico con sus correcciones. |
| Qué conceptos del PDF existen por cargo | 05, transcripción PDF12 y fuentes económicas por rol enlazadas; revisar observación exacta antes de una regla económica. |
| Localizar frontend/RPC/SQL de una opción | 02 y 04. Para dependencias fuera de Compensaciones, 06 y mapa-proyecto.json. |
| Ver qué se probó/instaló | 07 → avance fechado → resultado de ejecución. No ejecutar un instalador para conocer qué hace. |
| Retomar UI | fuentes/compensaciones-ui/SKILL.md y references/patrones-ui.md; componentes piloto del proyecto. |
| Diferencia con Legacy | 05 → referencias puntuales archivadas de Legacy enlazadas en 05. No volver a la UX antigua si hay decisión posterior. |

## Arquitectura y puntos sensibles

Frontend: React 19, Vite 8, Tailwind v4, React Aria/Untitled UI, motion/react, Supabase y Router v7. Entrada `src/main.tsx`; identidad `src/providers/auth-provider.tsx`; navegación/menús y guardas `src/features/compensaciones/shared/`; servicios por área encapsulan RPC. Aplicar tokens semánticos y nombres kebab-case.

El árbol `src/features/compensaciones/` contiene administración, asistencia, atenciones, bonos-descuentos, centro-trabajo, cierres, colaboradores, configuración, evidencias, incidencias, liquidaciones, marketing, pagos, pancake-adjudicacion, reportes, resumen y shared. Revisar 06 para nombres exactos y archivos actuales. QR reutiliza `src/features/atencion/mi-enlace-qr/`; clientes y fuentes usan Operaciones/Pago Deuda, catálogo de clientes y funciones core. El permiso del menú nunca sustituye el control de una RPC.

Backend: tablas/evoluciones base en SQL17–19; funciones base SQL20–34; versiones por rol/tema hasta SQL115, que incorpora dos tablas operativas nuevas en su propio archivo. La última definición textual no prueba la firma/ACL instalada; revisar informe y resultado fechado. Alta/envío de Caza siguen en114, corrección/expediente/revisión/descargo/seguimiento en115. No aplicar SQL97/111/112/85 completos sobre las funciones actuales. SQL113 conserva rutas/permisos de captura, sin tarifas. Finanzas conserva sus delegados y snapshots de SQL98.

Los scripts pueden instalar funciones, mutar datos de fixtures o conectar a otros entornos según su contenido. Revisar archivo y flags antes de ejecutar; no usar scripts cuyo nombre incluya prod para tareas de desarrollo. No transcribir credenciales, tokens, datos personales, capturas o volcados en mensajes o documentación.

## Cómo continuar una tarea concreta

1. Leer la instrucción más reciente y la decisión vigente correspondiente. Conservar la jerarquía trabajador → jefe inmediato → Administración, alcance por sede/vigencia y resolución independiente.
2. Resolver página/formulario/servicio/imports desde el mapa; leer solo sus dependencias relevantes. `mapa-proyecto.json` incluye consumidores RPC, definiciones, imports locales y hashes sin contenidos de archivos secretos.
3. Si cambia SQL, revisar firma real y delegados. Seguir AGENTS: evolución de tabla debajo de su creación, tabla → funciones → consulta DROP final y resumen de funciones. No ejecutar el DROP generado como si fuera instalación.
4. Aplicar cambio acotado sin revertir archivos previos. Hay muchos archivos modificados y sin seguimiento; un commit de base no representa toda la implementación actual.
5. Verificar según riesgo. Estilos simples no necesitan pruebas que repitan clases; negocio exige controles de autorización, versiones, estados, idempotencia y fuentes. Las pruebas de fixtures no certifican producción.
6. Entregar resultado y límites reales; registrar avance/instalación solo cuando ocurrió y regenerar los mapas que correspondan.

## Comandos de referencia

```powershell
# Servicio frontend (comprobar primero si existe instancia)
npm run dev

# Compilación TypeScript + Vite
npm run build

# Ejemplo de pruebas dirigidas: sustituir por el archivo pertinente
npx vitest run src/features/compensaciones/incidencias/incidencias.service.test.ts

# Regeneración documental, sin conexión a BD
node refactorizacion_compensaciones/contexto-actual/generar-inventario.cjs
node refactorizacion_compensaciones/contexto-actual/generar-cobertura.cjs
node refactorizacion_compensaciones/contexto-actual/generar-mapa-proyecto.cjs
node refactorizacion_compensaciones/contexto-actual/verificar-dossier.cjs
```

`npm test` sin alcance puede recoger suites/artefactos ajenos; consultar configuración y avances antes de lanzar regresiones globales. No ejecutar pruebas SQL, reset global ni scripts --apply como parte de una simple actualización de documentos. El estado del servidor Vite, la sesión del navegador y el rol conectado se verifican de nuevo cuando una tarea los necesite.

## Información que no debe perderse en una compactación

- Objetivo del usuario y correcciones más recientes; implementado local vs instalado en desarrollo vs verificado vs producción.
- Archivos realmente tocados y pruebas realmente ejecutadas en la entrega; no volver a contar resultados históricos como nuevos.
- SQL112–114 instalados solo en desarrollo, registro/envío verificados, aceptación económica abierta, PDF12/decisiones posteriores sobre antecedentes de ESQUEMA9, fuente Pancake no confirmada y aceptación económica/productiva abierta.
- Checkboxes de tres rutas apilados e integrados; Evidencia retirada; Error Registro conserva selector del dato específico. CCI no se muestra en ficha. Usuario vinculado no se cambia al editar.
- No abrir flujo de aprobación al trabajador por copiar el diseño. Administración decide por consecuencia; una comisión y una penalidad no se compensan ni fusionan automáticamente.

Este dossier y sus fuentes están dentro del proyecto. La copia de la skill registra el estado del corte; si se actualiza la instalada, sincronizar el snapshot y su manifest. No es necesario llevar node_modules, dist, secretos ni resultados brutos para comprender el estado; los índices conservan sus ubicaciones de evidencia.

## Preferencia de login y fixtures persistentes

Para futuras pruebas con otro perfil, el usuario realiza el login. Pedirle que inicie sesión y esperar su aviso antes de continuar con el navegador; no solicitar contraseñas ni buscar credenciales. Regla guardada en AGENTS.md. Actualmente hay seis hallazgos de PRUEBA persistentes contra atc_ivonne, pendientes, con prefijo QA_IVONNE_HALLAZGOS_20261112:. Son fixtures solicitados para revisar los datatables; no borrarlos/anularlos por iniciativa del agente. Ver 08 para IDs, script y resultado.


## 12/11 — Seguimiento y Expedientes de Jefatura (SQL115)

Última entrega: [avance SQL115](../avances/jefatura-seguimiento-expedientes-20261112.md); SQL115 instalado en desarrollo. Conserva alta/envío114 y usa115 para corrección/expediente/descargo/revisión/seguimiento. No repetir instalación de versiones anteriores completas.

Continuar desde los límites de08: control diario manual auditado; margen/Pancake/candado económico mensual y aceptación integral pendientes. Se verificaron102 pruebas frontend,17 grupos RPC con rollback y DOM de Jefatura. Los fixtures persistentes de Ivonne siguen pendientes sin decisiones reales. El usuario inició sesión con Jefatura para la revisión; no asumir que seguirá igual en otra sesión. Pedir al usuario que cambie de cuenta cuando sea necesario.
