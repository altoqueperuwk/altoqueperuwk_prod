# 25. Centro de Trabajo

Actualizado: 02/11/2026. **Plan de implementación pendiente; no acredita despliegue ni cambios ejecutados.**

[Índice vigente](README.md) · [Contrato transversal](00-contrato-transversal.md) · [Planes por rol](roles/README.md)

## Objetivo

Entrada adicional de accesos rápidos. Cada opción específica permanece en el menú lateral; no son formularios o casos duplicados. Card y menú usan el mismo identificador de destino y el mismo guard de ruta/servidor.

## Experiencia

- Grupos: Registrar Actividad, Registrar Incidencia/Hallazgo, Revisar Pendientes, Consultar Resultados y Gestión/Configuración cuando el perfil lo permita. Asistencia puede mantener su grupo propio.
- Card con nombre transversal, descripción de una tarea, icono Untitled UI y contador pertinente. No presentar 40 cards a todos; incluir únicamente destinos autorizados y del alcance funcional real del usuario.
- Layout responsive con anchos legibles. Activar con teclado, foco visible, etiqueta accesible y estados de carga/error/vacío. El contador pendiente nunca equivale a sanción confirmada.
- No mostrar otra card que navegue al propio Centro de Trabajo. Acceso desde el menú y, si se decide al implementar, desde inicio, sin asumir cambio automático de home.
- No selector global de tipos para registrar uniforme, chat o descuadre: la card abre su página con concepto predefinido y campos pertinentes.

## Implementación Propuesta

1. Un catálogo compartido describe destino, concepto/familia, grupo, etiqueta, icono y permiso. Sidebar y cards consumen ese catálogo sin duplicar nombres por rol.
2. Resolver autorización real en servidor y aplicar el mismo ámbito al destino, contador, detalle, exportación y mutación. Ocultar card no sustituye control de acceso por URL/RPC.
3. Agregar contadores en una consulta agrupada/autorizada o reutilizar un contrato equivalente; evitar una RPC por card, cargas de todas las tablas y consultas que escriban para calcular.
4. Si un conteo falla, mostrar dato no disponible con reintento. No devolver ceros inventados ni información de casos ajenos.
5. Mantener rutas existentes mediante alias controlados. Las nuevas rutas exactas se definirán con el catálogo, no se presentan aquí como implementadas.

## Aceptación

- [ ] Mismo usuario: card y menú llegan a idéntica ruta, estado y contexto.
- [ ] Mismo destino negado por URL/RPC tampoco aparece en cards ni expone su conteo.
- [ ] El regreso al centro no registra ni reenvía casos; filtros/selección se conservan cuando corresponda.
- [ ] Escritorio/móvil, teclado y temas claro/oscuro funcionan con Untitled UI y tokens semánticos.
- [ ] Verificar carga agrupada con volumen representativo; no pedir permisos adicionales por conveniencia visual.
