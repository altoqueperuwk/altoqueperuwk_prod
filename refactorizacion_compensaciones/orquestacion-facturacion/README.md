# Orquestación · Perfil Facturación (rol 5)

Creado: 19/11/2026. Estado: **plan listo para orquestar; nada de este plan está ejecutado.**
Primero de tres paquetes hermanos (Pagos y Marketing se crearán después con la misma estructura y reutilizando la Ola 0 y el protocolo).

## Para qué sirve

Implementar lo que se cerró en [../perfiles-facturacion-pagos-marketing/facturacion/](../perfiles-facturacion-pagos-marketing/facturacion/): menú más corto, Dashboard informativo con Origen, Auditoría de Pagos con solo tres estados y vistas propias del perfil limpias. Define quién hace qué, en qué orden y sin pisarse.

## Qué cambia y qué no

| Se implementa | No se toca |
| --- | --- |
| Política de rutas y menú de Facturación | Reglas de negocio, tarifas, cálculos, permisos del servidor |
| Mapa de Origen y validador de los conceptos de Facturación | Contratos RPC existentes |
| Auditoría de Pagos: estados Pendiente/Aprobado/Rechazado, marca de liquidación, columnas del glosario | Cualquier cosa bajo `/operaciones/*` |
| Retiro de la vista antigua `vista=responsabilidades` (FacturacionPage) | Páginas de otros perfiles, salvo para verificar que no se rompen |

## Archivos del paquete

| Archivo | Contenido |
| --- | --- |
| [00-alcance-y-contrato.md](00-alcance-y-contrato.md) | Perfil, rutas, reglas cerradas, definición de "terminado" |
| [01-matriz-rutas-perfil.md](01-matriz-rutas-perfil.md) | Cada ruta: archivos, tamaño, perfiles que la comparten, carril |
| [02-arquitectura-orquestacion.md](02-arquitectura-orquestacion.md) | Agentes, olas, propiedad de archivos, protocolo |
| [03-ola-0-fundaciones.md](03-ola-0-fundaciones.md) | Cambios compartidos que hace el orquestador primero |
| [04-ola-1-carriles-frontend.md](04-ola-1-carriles-frontend.md) | Carriles A, B y C con tareas verificables |
| [05-backend.md](05-backend.md) | Sin SQL previsto; condiciones para abrir un ticket |
| [06-ola-2-integracion-qa.md](06-ola-2-integracion-qa.md) | Matriz de perfiles, QA y cierre |
| [07-prompts-orquestador-y-agentes.md](07-prompts-orquestador-y-agentes.md) | Prompts listos para pegar |
| [08-seguimiento.md](08-seguimiento.md) | Tablero a rellenar durante la ejecución |
| [09-decisiones.md](09-decisiones.md) | Registro de decisiones del usuario |

## Cómo arrancar

1. Leer [09-decisiones.md](09-decisiones.md): todas están resueltas.
2. Pegar al orquestador el prompt de [07](07-prompts-orquestador-y-agentes.md) sección 1.
3. Ola 0 → Ola 1 (carriles A, B, C en paralelo) → Ola 2. El orquestador reporta en [08](08-seguimiento.md).

## Reglas de seguridad (todas las olas, todos los agentes)

- Solo base de datos **de desarrollo**. Todo SQL: archivo numerado nuevo (siguiente libre: **139**; el 139 anterior se descartó), prueba con ROLLBACK y `--apply` solo tras confirmar con el usuario.
- **Sin commit ni push** hasta que el usuario lo pida. El árbol tiene cientos de cambios sin commit: **no usar `git worktree` ni ramas por carril**.
- **Nada bajo `/operaciones/*`.** Legacy `https://atkportal.app` solo para mirar.
- Sin credenciales ni datos personales en archivos o informes. Para probar el perfil Facturación, pedir al usuario que inicie sesión o que entregue las credenciales de desarrollo en el chat.
- Respuestas al usuario: cortas, en español.
- Contexto obligatorio de todo agente, leído una vez: `../estandar-ui/00-contexto-maestro.md`, `../estandar-ui/definicion-estados-esquema-12.md`, `../estandar-ui/columnas/00-glosario-columnas.md` y `../estandar-ui/dashboard-origen-registros.md` (sección "Decisión final").
