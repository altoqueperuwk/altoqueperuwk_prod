# Orquestación · Perfil Pagos (rol 2)

Creado: 19/11/2026. Estado: **plan listo para orquestar; nada de este plan está ejecutado.**
Segundo paquete hermano de [../orquestacion-facturacion/](../orquestacion-facturacion/) (ya ejecutado): reutiliza su protocolo, sus componentes ya compartidos y sus lecciones.

## Para qué sirve

Implementar lo cerrado en [../perfiles-facturacion-pagos-marketing/pagos/](../perfiles-facturacion-pagos-marketing/pagos/): Dashboard informativo con Origen, menú con Puntualidad e Incidencias de lectura, Control de Pagos con sección **Actividad** (volumen leído de Operaciones, solo informa) y vista de lectura del **Jefe Superior**, y vocabulario Monto/estados homologado.

## Qué cambia y qué no

| Se implementa | No se toca |
| --- | --- |
| Política de rutas y menú de Pagos (agregar Puntualidad e Incidencias de lectura; retirar Mis Bonos de la política) | Reglas de negocio, tarifas, cálculos, permisos del servidor |
| Mapa de Origen de los 10 conceptos que faltan | Contratos RPC existentes |
| Control de Pagos: Actividad, vista del Jefe Superior, "Monto" en lugar de "Importe" | Cualquier cosa bajo `/operaciones/*` (solo se **lee** `tb_operacion_proceso`) |
| Auditoría de Pagos y Abandono Comercial (Pagos): estados y columnas del glosario | Reasignar carteras (sigue en Operaciones) |
| Incidencias en solo lectura para Pagos | Páginas de otros perfiles, salvo verificar que no se rompen |
| SQL 140: función de lectura de actividad | Bono por volumen (decidido: solo informa) |

## Archivos del paquete

| Archivo | Contenido |
| --- | --- |
| [00-alcance-y-contrato.md](00-alcance-y-contrato.md) | Perfil, menú objetivo, reglas cerradas, "terminado" |
| [01-matriz-rutas-perfil.md](01-matriz-rutas-perfil.md) | Cada ruta: archivos, tamaño, perfiles que la comparten, carril |
| [02-arquitectura-orquestacion.md](02-arquitectura-orquestacion.md) | Agentes, olas, propiedad, protocolo (delta frente a Facturación) |
| [03-ola-0-fundaciones.md](03-ola-0-fundaciones.md) | Cambios compartidos del orquestador |
| [04-ola-1-carriles.md](04-ola-1-carriles.md) | Carriles A, B, C y D (backend) con tareas verificables |
| [05-backend.md](05-backend.md) | SQL 140 Actividad: contrato, pruebas y datos de prueba |
| [06-ola-2-integracion-qa.md](06-ola-2-integracion-qa.md) | Matriz de perfiles, QA y cierre |
| [07-prompts-orquestador-y-agentes.md](07-prompts-orquestador-y-agentes.md) | Prompts listos para pegar |
| [08-seguimiento.md](08-seguimiento.md) | Tablero |
| [09-decisiones.md](09-decisiones.md) | Decisiones del usuario y abiertas |

## Cómo arrancar

1. Leer [09-decisiones.md](09-decisiones.md) (hay 3 confirmaciones pendientes; ninguna bloquea la Ola 0).
2. Pegar al orquestador el prompt de [07](07-prompts-orquestador-y-agentes.md) sección 1.
3. Ola 0 → Ola 1 (A, B, C en paralelo; D antes de A3) → Ola 2 → Ola 3.

## Reglas de seguridad (todas las olas)

- Solo base de datos **de desarrollo**. Los SQL nuevos se instalan directamente en desarrollo tras validar con ROLLBACK (indicación permanente del usuario). Siguiente número libre: **140**.
- **Sin commit ni push** hasta que el usuario lo pida. No `git worktree` ni ramas por carril.
- **Nada bajo `/operaciones/*`.** Se lee `tb_operacion_proceso`; no se escribe ni se cambia su estructura.
- Credenciales de desarrollo: el usuario las entregó en el chat y el navegador integrado inicia sesión por el formulario. Nunca se escriben en archivos ni informes.
- Respuestas al usuario: cortas, en español.
- Contexto obligatorio de todo agente: `../estandar-ui/00-contexto-maestro.md`, `../estandar-ui/definicion-estados-esquema-12.md`, `../estandar-ui/columnas/00-glosario-columnas.md`, `../estandar-ui/dashboard-origen-registros.md` (sección "Decisión final") y `../orquestacion-facturacion/informes/cierre.md` (lecciones).
