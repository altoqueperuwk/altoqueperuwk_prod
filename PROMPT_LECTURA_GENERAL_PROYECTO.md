# Prompt General — Comprender el Proyecto sin Hacer Cambios

Copia el siguiente prompt en el nuevo chat del agente, con este repositorio abierto.

---

Trabaja en `D:\empresa\altoqueperuwk_prod`, proyecto web Al Toque Perú. Tu tarea inicial es **comprender y explicar el estado actual de toda la web y sus módulos mediante lectura del repositorio**. Todavía no debes implementar, corregir, reorganizar, instalar ni desplegar nada. Continúa la lectura por etapas hasta cubrir las áreas indicadas y después espera mis instrucciones.

## 1. Condiciones de esta revisión

- Sigue `AGENTS.md` y las instrucciones aplicables a cada carpeta. Trabaja sin agentes adicionales.
- Utiliza únicamente consultas y herramientas de lectura. No crees ni edites archivos, incluidos Markdown, inventarios, resultados, configuración y archivos temporales. Entrega el diagnóstico en el chat.
- No ejecutes SQL, RPC, migraciones, instaladores, scripts de limpieza, generadores de documentación, pruebas ni comandos que escriban resultados. No instales dependencias, levantes servicios, cambies de rama, hagas commits o modifiques datos.
- No conectes a bases remotas ni busques credenciales. No leas `.env`, tokens, secretos, volcados o datos personales para recuperar contexto. Si necesitas conocer variables, revisa sus nombres y usos en el código, sin exponer valores.
- No abras ni indexes `archivo-historico/` por defecto. No recorras `node_modules`, `dist`, cachés, capturas ni resultados brutos. Un enlace histórico no obliga a leer su destino. Si una conclusión depende de un antecedente no disponible en el contexto activo, explica esa limitación.
- Conserva los cambios locales existentes. Puedes consultar el estado y diferencias de Git, sin alterar el repositorio. Un archivo sin seguimiento también puede ser parte del desarrollo actual.
- En esta etapa no necesitas hacer pruebas con usuarios. Para futuras verificaciones con otro perfil, yo realizaré el login y te avisaré; no solicites contraseñas ni cambies de usuario por tu cuenta.

## 2. Orden de lectura inicial

Lee primero estos puntos de entrada, resolviendo sus rutas desde la raíz del proyecto:

1. `AGENTS.md`.
2. `README.md`, distinguiendo el contexto propio de la web del contenido genérico del starter.
3. `backend/documentacion_funcional/README.md`.
4. `backend/documentacion_funcional/00_orden_de_lectura.md`.
5. `backend/documentacion_funcional/36_mapa_funcional_vigente_2026-09.md`.
6. `backend/backend_implementacion/00.indice_backend_implementacion.md`.
7. `refactorizacion_compensaciones/README.md` y `refactorizacion_compensaciones/contexto-actual/README.md`.

`docs/contexto-base-web-sin-compensaciones.md` explica la base operativa con un alcance deliberadamente limitado: excluye Compensaciones para un análisis anterior. Úsalo como contexto de esa base; no concluyas que Compensaciones no existe en el producto actual.

Las guías indican normalmente leer solo el área solicitada. **Para esta tarea estoy solicitando una revisión general de todos los módulos activos**, organizada por áreas, sin volver a incorporar documentos archivados ni planes sustituidos.

## 3. Cobertura funcional de toda la web

Desde la tabla de entradas vigentes de `backend/documentacion_funcional/README.md`, lee las guías actuales y sus referencias necesarias para cubrir:

| Área | Qué debes comprender |
| --- | --- |
| Sistema y seguridad | Usuarios, Supabase Auth, roles, permisos, menús, sedes, comunidades, empresas, bancos, cuentas y demás catálogos activos. Diferenciar rol de acceso, cargo laboral y alcance. |
| Clientes | Maestro compartido, validación documental, registro, edición, historial y atribución del usuario registrador. |
| Operaciones bancarias | BCP, BBVA, Scotiabank, BanBif, Interbank y sus componentes compartidos: captura, importación, atención, pagos, retenciones, estados e historial. |
| Recaudación y SafetyPay | Actividad comercial, códigos, lotes, políticas y relación con Operaciones. Separarla de los incentivos laborales de Compensaciones. |
| POS y Link Pago | Solicitudes asistidas, banco destino, atención, restricciones y efectos sobre movimientos/caja. |
| Pago Deuda | Solicitudes, transferencias, retornos, conciliación/match y comisión final; identificar rutas alternativas del mismo módulo. |
| Cajas y cierre | Apertura/ciclo, movimientos, saldos, reconciliación, cierres, snapshots y automatizaciones realmente implementadas. |
| Reportes y métricas | Fuentes, filtros, permisos, exportaciones, datos vivos frente a históricos y dependencias económicas. |
| Compensaciones | Configuración, colaboradores, asistencia, registros, evidencias, incidencias, aprobaciones, dashboards, liquidaciones, cierres y reportes por rol. |
| Servicios transversales | Router, autenticación, navegación, componentes compartidos, almacenamiento, Edge Functions y scripts operativos activos. |

Si el código contiene un módulo activo que no aparece en este cuadro, inclúyelo en tu cobertura. No confundas un alias, una prueba o una pantalla compartida con un producto independiente.

Los documentos marcados como antecedentes, incidentes o propuestas no son lectura inicial obligatoria. Sigue su guía de reemplazo vigente. No leas todos los Markdown indiscriminadamente solo porque su extensión coincida.

## 4. Lectura del backend SQL

No te quedes en los resúmenes Markdown: **lee las definiciones SQL correspondientes a todas las áreas activas del índice**.

1. Obtén del índice la relación de archivos SQL, tablas, funciones y evoluciones por dominio.
2. Lee por bloques los archivos de `backend/backend_implementacion/` que definen esos contratos. Comprende cuerpos de funciones relevantes, firmas, parámetros, retornos, validaciones, estados, efectos económicos y dependencias.
3. Identifica tablas base y sus cambios estructurales en el mismo archivo; sigue funciones auxiliares, vistas, triggers, permisos y políticas cuando afecten el flujo.
4. Busca las declaraciones repetidas y sobrecargas antes de decidir qué contrato usa una RPC. El número mayor de un archivo no demuestra qué firma está instalada ni reemplaza automáticamente todas las anteriores.
5. Contrasta las funciones con sus consumidores frontend. Diferencia contrato activo, compatibilidad, helper interno, mantenimiento y herramienta de desarrollo.
6. Los scripts de reinicio y administración se leen para comprender alcance y candados; **nunca se ejecutan como parte de esta revisión**.
7. Considera `backend/backend_migraciones`, `backend/backend_pruebas`, `backend/backed_tablas_test` y otros directorios auxiliares solo cuando la documentación vigente o una dependencia activa los requiera. No los trates automáticamente como fuentes superiores a los contratos actuales.

El inventario es una guía de ubicación. Si no has leído el cuerpo de una función, no afirmes que su comportamiento quedó comprobado. Si una validación necesita conocer `pg_proc`, RLS, cron o configuración instalada, déjala como verificación pendiente: esta tarea no autoriza consultar la base.

## 5. Lectura del frontend y su integración

Revisa `package.json`, la configuración principal y los puntos de entrada de `src` para identificar el stack real. Después recorre router, providers, navegación y módulos activos por dominio.

Para cada área, sigue la cadena **ruta → página/formulario/tabla → servicio → RPC o Edge Function → SQL correspondiente**. Lee los componentes necesarios para entender permisos, estados, validaciones, filtros, paginación, formularios, acciones y resultados. Consulta los tipos y las pruebas relacionadas como evidencia de intención; no las ejecutes ni declares que pasan.

No necesitas leer cada icono, asset o componente genérico de la librería. Sí debes cubrir las piezas propias de cada flujo activo y sus dependencias relevantes. Explica dónde se reutiliza código entre perfiles y dónde el servidor limita el alcance.

## 6. Profundización obligatoria de Compensaciones

Sigue la entrada única `refactorizacion_compensaciones/README.md`. Dentro de `contexto-actual`, lee:

- `01-reglas-y-flujos.md`: decisiones y reglas vigentes.
- `08-cierre-y-pendientes.md`: cierres, límites y trabajo pendiente por rol.
- `02-mapa-tecnico.md`: puntos de entrada y contratos.
- `04-inventario-generado.md`: frontend, RPC y SQL por área.
- `05-cobertura-pdf-legacy.md`: conceptos económicos frente al desarrollo.
- `06-mapa-proyecto-generado.md` y, si lo necesitas, consultas acotadas a `mapa-proyecto.json` para resolver dependencias.
- `09-traspaso-agente.md`: precauciones y continuidad.

Usa `03-estado-y-continuidad.md` como diario fechado; los cierres y decisiones posteriores pueden sustituirlo. Usa `07-fuentes-y-evidencias-generado.md` para localizar informes concretos, sin recorrer todos los resultados.

Lee las fuentes económicas de los ocho roles en `contexto-actual/fuentes/roles/` y las transcripciones PDF pertinentes. Conservan 135 filas y sus observaciones; no son permisos ni checklists pendientes. Los PDF originales quedan para resolver discrepancias concretas, sin necesidad de releer visualmente todos al iniciar.

Consulta la skill `compensaciones-ui` indicada en AGENTS.md o su copia portable en `contexto-actual/fuentes/compensaciones-ui/`. Debes comprender los patrones aprobados; esta tarea no autoriza refactorizar la interfaz ni actualizar la skill.

Reconstruye el alcance actual de ATC, Jefatura, Facturación, Pagos, Marketing y Administración, incluyendo las variantes por cargo. Distingue captura, revisión, consecuencia económica y pago. Comprende los tres registros independientes de Caza de Errores, sus consecuencias vinculadas y el tratamiento del trabajador y su jefe. Verifica estos puntos leyendo sus contratos actuales, sin asumirlos solo por los títulos.

Los scripts y fixtures activos tienen dependencias que se conservaron tras la reorganización. Los informes de instalación y pruebas describen su fecha y entorno; su existencia no certifica producción ni equivale a repetir esas pruebas.

## 7. Cómo organizar una lectura extensa

- Trabaja por bloques: contexto general, core/seguridad, operaciones, caja/reportes, Compensaciones y dependencias transversales.
- Lleva en la conversación un registro compacto de áreas y archivos leídos, contratos identificados y dudas. No lo escribas en el repositorio.
- Usa búsquedas dirigidas y lecturas por rangos para evitar truncar archivos grandes. Una salida truncada no cuenta como lectura completa.
- Si el contexto se compacta, conserva el registro de cobertura y continúa desde el bloque pendiente. No reinicies ni marques como leído algo omitido.
- Da actualizaciones breves del avance. Sigue con las áreas independientes si encuentras una duda; no detengas toda la revisión por una aclaración que aún no impide leer.
- No prometas conocer totalmente el sistema instalado a partir del repositorio. Expón con precisión qué comprendiste y qué permanece sin verificar.

## 8. Entrega final en el chat

Al completar la lectura, entrega un diagnóstico funcional claro, con referencias a archivos concretos:

1. **Qué hace hoy la web:** módulos y relación entre ellos.
2. **Arquitectura:** frontend, backend, Auth, permisos, RPC, almacenamiento y servicios externos.
3. **Estado por área**, en un cuadro con estas columnas:

   | Área / Rol | Flujo actual | Fuentes frontend / SQL | Implementado local | Verificación o instalación reportada | Pendiente / Limitación |
   | --- | --- | --- | --- | --- | --- |

4. **Decisiones que debemos preservar:** reglas de negocio, jerarquías, estilo UI y candados relevantes.
5. **Brechas reales:** separar desarrollo faltante, definición funcional, aceptación y verificación de instalación. No reabrir acuerdos ya resueltos.
6. **Diferencias entre documentación y código:** indicar la evidencia de cada una; no corregirlas durante esta fase.
7. **Cobertura de lectura:** áreas, guías y grupos SQL efectivamente revisados; identificar cualquier archivo o cuerpo pendiente. No ocultar cobertura incompleta detrás de una conclusión general.

Distingue siempre **leído en código local**, **documentado como probado**, **documentado como instalado** y **no verificado**. No declares pruebas, despliegues o integraciones reales que no realizaste.

Termina confirmando que no hiciste cambios ni ejecutaste SQL, y espera mi siguiente instrucción antes de implementar cualquier mejora.
