# Área de Pagos: Bloque 1 — Accesos y Resultados Propios

03/11/2026, America/Lima. **Implementado, instalado y verificado en desarrollo. Producción no modificada.**

## Resultado

Se incorporó el perfil personal de Área de Pagos (rol 2) y se separó del tratamiento general de Administración. El rol no fija una tarifa: el servidor valida una asignación laboral activa, única y vigente entre Jefe Superior, Operador de Alta Demanda, Encargado de Cartera Media y Asistente Virtual de Pagos.

`bcp_uno` se verificó con el cargo **Operador de Alta Demanda**, sede Lince. Los accesos de menú que asignó el usuario se conservaron sin modificar filas de permisos. La navegación devuelve exclusivamente rutas personales listas para el bloque 1, además de las rutas externas a Compensaciones ya autorizadas. No concede bancos nuevos ni expande por coincidencia de nombres de menú.

## Frontend

- **Dashboard:** abre resultados propios, también si la URL conserva `vista=responsabilidades`. No carga el resumen global ni responsabilidades de Jefatura/Facturación. Muestra Cargo Vigente desde el servidor, sin sueldo ni selector de otras personas.
- **Centro de Trabajo:** intersección de permisos reales y política del bloque. En la sesión revisada muestra Dashboard y Asistencia. No fabrica capturas, supervisión o gestión de sueldos por compartir sede.
- **Asistencia:** Mi Asistencia, marcaciones y Mis Solicitudes. Puede pedir una corrección propia; no importa Excel, consulta cargas globales, modifica jornadas ajenas ni resuelve solicitudes.
- **Navegación:** mismos nombres transversales, iconos Untitled UI y componentes existentes de Compensaciones. El alias Mis Bonos y Descuentos conduce a Dashboard y exige su permiso canónico.
- **Rutas:** Administración, Sueldos, Cierre Mensual, supervisión laboral y capturas de los bloques posteriores quedan fuera de este bloque incluso si existe una asignación antigua. Las rutas operativas externas conservan su autorización independiente. No se añade automáticamente un enlace de métricas bancarias por el mero nombre del grupo Reportes.

## Servidor

SQL88 incorpora seis funciones, dos nuevas y cuatro actualizadas. No hay ALTER TABLE, DROP COLUMN, tarifas, incidencias o pagos nuevos. La consulta DROP generadora queda al final; no ejecuta eliminaciones.

1. `f_private_compensacion_pagos_perfil`: comprueba sesión/usuario activo, colaborador activo sin cese, cargo válido y asignación actual única. Solo devuelve código/nombre del cargo y vigencia, sin datos salariales. Helper privado sin EXECUTE de clientes.
2. `f_private_compensacion_pagos_ruta_permitida`: acota las rutas de Compensaciones del bloque y excluye Sistema. No autoriza otras rutas por sí sola.
3. `f_private_compensacion_contexto`: Pagos consulta Resumen/Mis Bonos/Asistencia propios; únicamente registra solicitudes de asistencia propias. Sin editar, revisar, aprobar, pagar, cerrar o configurar. MIS_BONOS exige permiso exacto del Dashboard.
4. `f_private_compensacion_mis_bonos_catalogo(bigint)`: añade la clasificación de conceptos de Pagos, con las fuentes existentes de penalidades agrupadas por tipo. No calcula ni fija importes. Conserva la sobrecarga sin argumentos y los catálogos de los demás roles.
5. `f_private_compensacion_mis_bonos_datos`: admite Pagos con cargo válido, consulta el motor propio sin depender de la cola/cache de ATC y conserva detalles guardados cuando ya existe una liquidación aprobada/parcialmente pagada/pagada. Proyecta campos mínimos, sin salarios ni snapshots completos. Las advertencias propias se presentan sin contenido de otros colaboradores.
6. `f_get_tb_navegacion_x_usuario`: aplica a Pagos la lectura por ID/ruta exactos, sin expansión por nombres compartidos ni asignación implícita. No permite consultar el menú de otra sesión.

Los conceptos pueden aparecer en el catálogo sin que exista todavía un hecho acreditado para el periodo. Una información incompleta permanece en revisión; no se convierte en S/ 0.00 definitivo ni en pago confirmado.

## Pruebas e Instalación

- SQL: `backend/backend_implementacion/88.compensaciones_pagos_accesos_personales.sql`.
- Generador: `scripts/prepare-pagos-bloque-1.cjs`, desde definiciones anteriores a SQL88 obtenidas por `scripts/pagos-bloque-1-inspect.cjs`. No regenerar sobre definiciones ya parcheadas; el generador lo rechaza. El respaldo de instalación conserva las definiciones anteriores y ACL.
- Ejecutor: `scripts/pagos-bloque-1-development.cjs`. Sin parámetros verifica en transacción revertida; `--apply` instala únicamente SQL88 después de las pruebas. Conexión limitada al proyecto de desarrollo.
- Instalación: `ejecuciones/pagos-bloque-1-sql88-2026-11-03T14-29-26-468Z/resultado.json`. Cinco escenarios agrupados: navegación y permisos; cuatro cargos y catálogo; asistencia propia/solicitudes y bloqueos administrativos; vigencia/revocación; compatibilidad ATC y reversión de fixtures.
- Las jornadas, solicitudes y cambios sintéticos de cargo/permiso se revirtieron. No se persistieron liquidaciones ni pagos. No se cambiaron asignaciones reales o permisos de menú.
- Pruebas focalizadas: **90 aprobadas, cero fallos**, `tmp/pagos-bloque-1-targeted.json`.
- Regresión Compensaciones: **1.005 aprobadas, 14 omitidas, cero fallos**, `tmp/pagos-bloque-1-regression.json`. Las omitidas no se consideran verificadas.
- TypeScript y compilación Vite aprobados. Permanece el aviso existente sobre tamaño de chunks.

## DOM Real

Capturas y snapshots en `capturas/pagos-bloque-1-20261103/`:

- `dashboard`: identidad de cargo Operador de Alta Demanda, vista personal y aviso de información incompleta en noviembre.
- `asistencia`: Mi Asistencia y Mis Solicitudes, sin carga o aprobación administrativa. No había marcaciones en noviembre; la capacidad de solicitar una corrección se probó con RPC y fixtures revertidos.
- `centro`: dos accesos personales autorizados.
- `acceso-denegado`: Administración por URL directa devuelve 403.

Se utilizó el navegador integrado en una pestaña de validación con la misma sesión de `bcp_uno`. No se usó la pantalla completa del equipo ni se enviaron formularios de negocio durante la inspección. La sesión queda en el Centro de Trabajo.

## Pendiente para los Bloques 2 y 3

Capturas e intervención operativa de Pagos; detecciones y trazabilidad con fuentes; cierre/vouchers/cuadre; atribución y consecuencias económicas; pruebas integrales de liquidación/pago/reversa. Esas opciones no se dan por implementadas al asignarles un permiso.

La clasificación económica de esta entrega no confirma nuevas reglas de uniforme, indisciplina, tiempos de vouchers o bases porcentuales. La decisión de primer hecho de Facturación no se trasladó a Pagos. Quedan revisión específica en ancho móvil, teclado y ambos temas, así como producción, para el cierre integral del rol.
