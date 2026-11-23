# ATC — Orquestación 1 de 3

Fecha: 02/11/2026. Estado: implementación local verificada; sin despliegue a producción ni instalación SQL en esta ejecución.

[Tres bloques y siguientes pasos](../../archivo-historico/compensaciones/plan-implementacion-20261031/roles/atc-tres-bloques.md)

## Implementado

- Centro de Trabajo en `/compensaciones/resumen?vista=centro`, con buscador por nombre/tarea, grupos de registro/consulta, iconos Untitled UI, estados de carga/error/vacío y cards responsive.
- Destinos limitados por rutas del servidor y política del perfil; no se consulta cada módulo para construir las cards ni se muestran contadores de pendientes ficticios.
- Acceso lateral derivado de Dashboard y botón desde Dashboard personal. Ambos usan el recurso autorizado `/compensaciones/resumen`; el guard no permite entrar con permisos de otra opción.
- Catálogo de etiquetas compartido con el menú. Registro de Clientes sustituye el nombre «Todos los Registros» para Atenciones. Breadcrumb distingue Centro de Trabajo y Dashboard.
- Asistencia personal deja de consultar solo pendientes: muestra estado y resultado de revisión de solicitudes, sin checkboxes ni botones de aprobación/rechazo. Una solicitud resuelta sin motivo informado no se muestra como pendiente.
- La bandeja no personal continúa consultando pendientes. No se modificaron adjudicación, descuentos, importes, equipos ni permisos en la base.

## Verificación

- `npm run build`: correcto; Vite mantiene advertencia de tamaño de chunks, sin bloqueo de compilación.
- `npx tsc -b` tras añadir las pruebas: correcto.
- Pruebas dirigidas: **95 pruebas correctas en 9 archivos** (Vitest). Cubren catálogo, menú por perfiles, guard de ruta, Centro de Trabajo, selección de vista, Asistencia, lectura personal de solicitudes, Dashboard económico y router. No equivalen a pruebas de base de datos.
- DOM/navegador local: breadcrumb, menú, cards y composición revisados con la sesión existente de **Administrador**. No se cambió de usuario ni se usaron credenciales para simular ATC.
- Ancho móvil de 390 px: contenido/documento de 390 px, cards de 310 px; sin desborde horizontal en el centro. Se restauró el viewport.
- Restricción ATC probada con mocks: no cards no asignadas, no Sueldos/capturas de sanciones, sin autoaprobación, enlaces retirados durante carga/error o cambio de permisos.
- Revisado el código de `f_get_tb_asistencia_solicitud`: estado nulo permite consultar decisiones y el alcance PROPIO exige colaborador autenticado. Revisado también el servicio que envía estado nulo. No se ejecutó una nueva instalación de la función ni se certificó su versión remota.

## Pendiente

- Bloques 2 y 3 del plan de tres partes, incluidas las pruebas reales de pago, Pago Deuda final, vencimiento y reversa.
- TikTok Live conserva temporalmente la política/alias anterior para ATC. Su destino independiente se aborda en bloque 2; la card no fuerza permisos para eludir esa política.
- Sesión ATC real para aceptación visual y RPC, además de tema claro y teclado integrado en las demás pantallas.
- Pancake/fuentes externas y acuerdos de negocio pendientes permanecen declarados; no se da ATC completo por tener navegación visible.
