# Prompt — Preparar Acceso y Ejecución SQL en Desarrollo

Copia el siguiente prompt en el agente que continuará el proyecto.

---

Trabaja en `D:\empresa\altoqueperuwk_prod`. Necesito que prepares y verifiques tu capacidad para validar e instalar cambios SQL **exclusivamente en la base de desarrollo de Al Toque Perú**.

En este proyecto, «compilar SQL» significa enviar a PostgreSQL las definiciones concretas necesarias y verificar sus contratos; no ejecutar todos los archivos del backend. Esta tarea autoriza preparar las herramientas locales y comprobar la conexión con consultas de lectura. **Todavía no autoriza instalar funciones, cambiar tablas, permisos o datos de negocio.**

## 1. Leer el procedimiento real del proyecto

Lee `AGENTS.md` y estos archivos:

- `backend/documentacion_funcional/verificacion-y-despliegue-vigentes.md`.
- `backend/backend_implementacion/00.indice_backend_implementacion.md`, en las secciones de dependencias e instalación.
- `refactorizacion_compensaciones/scripts/db-development.cjs`.
- Un ejecutor activo del área que utilizaremos, sin ejecutarlo. Para comprender el patrón de instalación selectiva puedes consultar `scripts/colaborador-edicion-development.cjs`.

No explores `archivo-historico/`. No uses un instalador antiguo como receta universal. Respeta los cambios locales y trabaja sin agentes adicionales.

## 2. Identificar herramientas y configuración disponibles

Comprueba si ya existe un cliente utilizable: `psql` o Node.js con el paquete `pg`. Revisa las dependencias y herramientas locales antes de instalar nada. No asumas que siguen existiendo las rutas temporales absolutas de `pg` que algunos ejecutores conservan.

El helper actual `db-development.cjs` recibe la ruta del módulo `pg`, carga internamente configuración desde `.env.example` y exige `DATABASE_ENVIRONMENT=development`. Confirma que el código actual conserva ese comportamiento antes de utilizarlo.

No imprimas ni copies el contenido de archivos de entorno, cadenas de conexión, contraseñas, tokens o claves. Puedes utilizar internamente la configuración de conexión ya prevista por el proyecto, sin mostrar sus valores. Un archivo llamado `.env.example` no garantiza que carezca de secretos.

No sustituyas credenciales PostgreSQL por claves públicas o `service_role` de Supabase. No recorras archivos personales, historial del shell o carpetas ajenas buscando acceso. Si la configuración necesaria falta, informa qué mecanismo o nombres de variables faltan; no solicites contraseñas en el chat.

Reutiliza las herramientas existentes. Si hace falta una dependencia nueva, procura un entorno local aislado de herramientas, sin alterar `package.json` ni el lockfile de la aplicación solo para habilitar esta tarea. No cambies la configuración de conexión o TLS silenciosamente para conseguir acceso.

## 3. Verificar que el destino es desarrollo

No basta con el nombre del script ni con `DATABASE_ENVIRONMENT=development`.

1. Identifica en los ejecutores vigentes las guardas de destino ya aprobadas: proyecto esperado, identidad de base y, cuando exista, `system_identifier`.
2. No inventes esos valores ni reemplaces los esperados por los obtenidos de la conexión que estás intentando validar.
3. Abre la conexión con límites de espera y realiza únicamente consultas de identificación y catálogo en una transacción de solo lectura. Puedes consultar versión PostgreSQL, base/usuario actuales y las identidades necesarias para contrastar las guardas, sin publicar información sensible.
4. Si la consulta a `pg_control_system()` no está autorizada, no amplíes privilegios. Utiliza otra comprobación independiente y confiable ya documentada para ese entorno; si no existe, declara el destino pendiente de verificar.
5. Si el destino no coincide con el desarrollo esperado, cierra la conexión y detente. No pruebes otro entorno por conveniencia.
6. Cierra la transacción y conexión aunque ocurra un error. No dejes sesiones ni transacciones abiertas.

Registra solo el resultado de la comprobación, no los secretos. No afirmes «desarrollo verificado» usando únicamente una etiqueta local.

## 4. Dejar preparado el procedimiento para futuros cambios

Define qué herramienta y mecanismo de conexión vas a utilizar. Puedes preparar un ejecutor local reutilizable si hace falta, pero debe bloquear escrituras por defecto y exigir un modo explícito para aplicar un cambio que yo haya solicitado. No guardes credenciales en código ni en resultados versionables.

No ejecutes durante esta configuración los scripts `--apply`, `--apply-development`, limpiezas, migraciones, semillas o pruebas que escriban, aunque prometan rollback. La comprobación inicial de conexión debe ser de lectura.

Cuando después te solicite un cambio SQL concreto, utiliza este procedimiento:

- Identificar las firmas, sobrecargas, cuerpos, dependencias y permisos realmente instalados antes de elegir el parche.
- Leer el archivo fuente actual y sus evoluciones. No instalar SQL17–115 completos ni asumir que la numeración define el orden de despliegue.
- Preparar una selección explícita de sentencias. No extraer funciones con una expresión regular genérica que pueda cortar cuerpos, comentarios o delimitadores dollar-quoted; revisar la extracción y sus límites.
- Mantener cambios estructurales debajo de la creación de su tabla, en el mismo archivo, según AGENTS.md. Respetar tabla → funciones → consulta informativa DROP final.
- Usar una transacción cuando las sentencias lo permitan, con timeout y reversión ante errores. Si una sentencia no admite transacción, tratarla por separado y explicar el efecto antes de ejecutarla dentro de la autorización vigente.
- Conservar autorización, ACL, propietario y `search_path` cuando corresponda. No conceder permisos globales para corregir una llamada ni eliminar funciones en cascada para resolver dependencias.
- La consulta final exigida por AGENTS.md **genera texto DROP**; no autoriza a ejecutar ese texto. Un cambio de firma o retorno necesita revisar consumidores y dependencias antes de decidir cómo instalarlo.
- Verificar después las definiciones, firmas y permisos del alcance instalado. PostgreSQL puede diferir validaciones hasta la ejecución, especialmente con SQL dinámico: crear una función correctamente no demuestra que sus caminos funcionen.
- Realizar las pruebas dirigidas que el cambio requiera, preservando fixtures persistentes, con rollback cuando corresponda. Separar prueba revertida de instalación confirmada.
- Registrar entorno verificado, fecha de Lima, funciones/tablas afectadas, resultado y si hubo rollback o commit, sin datos sensibles. Entregar el resumen SQL con el formato exacto de AGENTS.md.

Estos pasos describen el procedimiento futuro; no constituyen permiso para desplegar cambios de negocio durante esta configuración.

## 5. Resultado de esta tarea

Continúa autónomamente con las comprobaciones de lectura que puedas realizar y entrega un resumen breve:

| Punto | Resultado |
| --- | --- |
| Cliente SQL disponible | Herramienta y forma de invocación, sin secretos. |
| Configuración existente | Mecanismo utilizado o requisito faltante. |
| Conexión PostgreSQL | Verificada o bloqueo concreto. |
| Destino de desarrollo | Guardas contrastadas y resultado, sin credenciales. |
| Preparación local | Archivos/herramientas preparados, si hubo alguno. |
| Cambios en la base | Debe indicar ninguno durante esta configuración. |
| Próximo paso | Listo para un archivo/función solicitado o requisito pendiente. |

Si no consigues verificar la conexión o la identidad del destino, dilo expresamente. No lo presentes como acceso configurado y no amplíes la tarea a otros ambientes. Espera mi solicitud concreta antes de instalar SQL.
