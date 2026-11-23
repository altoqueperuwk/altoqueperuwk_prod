# Orquestación · Perfil Marketing (rol 6)

Creado: 19/11/2026. Estado: **plan listo para orquestar; nada de este plan está ejecutado.**
Tercer paquete hermano de [../orquestacion-facturacion/](../orquestacion-facturacion/) y [../orquestacion-pagos/](../orquestacion-pagos/) (ambos ejecutados): reutiliza su protocolo, los componentes ya compartidos y sus lecciones.

## Para qué sirve

Implementar lo cerrado en [../perfiles-facturacion-pagos-marketing/marketing/](../perfiles-facturacion-pagos-marketing/marketing/): Campañas separadas en **Video Viral** y **Recuperación**, Alerta Temprana con un solo estado y su contrapartida visible, menú con Puntualidad e Incidencias de lectura, Origen completo en el Dashboard y vocabulario homologado.

## Qué cambia y qué no

| Se implementa | No se toca |
| --- | --- |
| Política de rutas y menú de Marketing (agregar Puntualidad e Incidencias de lectura; retirar Mis Bonos de la política) | Reglas de negocio, tarifas, cálculos, permisos del servidor |
| Mapa de Origen de los 5 conceptos que faltan | Contratos RPC existentes (salvo lo listado en [05](05-backend.md)) |
| Separar `marketing-capturas-page.tsx` (742 líneas) en Video Viral y Recuperación | Cualquier cosa bajo `/operaciones/*` |
| Un solo estado Pendiente / Aprobado / Rechazado; fuera "Estado de validación" y "Liquidado" | Métricas automáticas de redes sociales (proyecto aparte) |
| Alerta Temprana con contrapartida visible (bono de Marketing y penalidad del asesor enlazados) | Páginas de otros perfiles, salvo verificar que no se rompen |
| Incidencias en solo lectura para Marketing | Tardanza (Marketing no la tiene) |

## Archivos del paquete

| Archivo | Contenido |
| --- | --- |
| [00-alcance-y-contrato.md](00-alcance-y-contrato.md) | Perfil, menú objetivo, reglas cerradas, "terminado" |
| [01-matriz-rutas-perfil.md](01-matriz-rutas-perfil.md) | Cada ruta: archivos, tamaño, perfiles que la comparten, carril |
| [02-arquitectura-orquestacion.md](02-arquitectura-orquestacion.md) | Agentes, olas, propiedad, protocolo |
| [03-ola-0-fundaciones.md](03-ola-0-fundaciones.md) | Cambios compartidos del orquestador |
| [04-ola-1-carriles.md](04-ola-1-carriles.md) | Carriles A, B, C y D (backend) con tareas verificables |
| [05-backend.md](05-backend.md) | Revisión de permisos y validadores; datos de prueba |
| [06-ola-2-integracion-qa.md](06-ola-2-integracion-qa.md) | Matriz de perfiles, QA y cierre |
| [07-prompts-orquestador-y-agentes.md](07-prompts-orquestador-y-agentes.md) | Prompts listos para pegar |
| [08-seguimiento.md](08-seguimiento.md) | Tablero |
| [09-decisiones.md](09-decisiones.md) | Decisiones del usuario y abiertas |

## Cómo arrancar

1. Leer [09-decisiones.md](09-decisiones.md) (3 confirmaciones por defecto; ninguna bloquea la Ola 0).
2. Pegar al orquestador el prompt de [07](07-prompts-orquestador-y-agentes.md) sección 1.
3. Ola 0 → Ola 1 (A, B, C y D en paralelo) → Ola 2 → Ola 3.

## Reglas de seguridad (todas las olas)

- Solo base de datos **de desarrollo**. Los SQL nuevos se instalan directamente en desarrollo tras validar con ROLLBACK (indicación permanente del usuario). Siguiente número libre: **144**.
- **Sin commit ni push** hasta que el usuario lo pida. No `git worktree` ni ramas por carril.
- **Nada bajo `/operaciones/*`.**
- Credenciales de desarrollo: las entregó el usuario en el chat; el orquestador inicia sesión por el formulario del navegador integrado. Nunca se escriben en archivos ni informes. Los subagentes no las reciben: la verificación visual es del orquestador en la Ola 2.
- Datos de prueba persistentes en desarrollo: permitidos si van marcados y con script `--limpiar` (el usuario lo autorizó para Pagos; confirmar de nuevo para Marketing, ver D-3).
- Respuestas al usuario: cortas, en español.
- Contexto obligatorio de todo agente: `../estandar-ui/00-contexto-maestro.md`, `../estandar-ui/definicion-estados-esquema-12.md`, `../estandar-ui/columnas/00-glosario-columnas.md`, `../estandar-ui/dashboard-origen-registros.md` (sección "Decisión final"), `../orquestacion-facturacion/informes/cierre.md` y `../orquestacion-pagos/informes/cierre.md` (lecciones).
