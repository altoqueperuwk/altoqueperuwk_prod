# Orquestación · Refactorización global de Compensaciones (perfiles ATC y Jefe de Sede)

Creado: 17/11/2026. Estado: **plan listo para orquestar; nada de este plan está ejecutado.**

## Para qué sirve

La lógica y la implementación de las opciones de **Atención al Cliente (ATC)** y **Jefe de Sede** están cerradas (ver `contexto-actual/01-reglas-y-flujos.md`, `08-cierre-y-pendientes.md` y `plan-trabajo/01-jefe-de-tienda-y-atc.md`). Lo que falta es refactorizarlas **de una sola vez** a nivel de frontend y, solo donde haga falta, de backend, para que todo el módulo Compensaciones quede con un estándar único: avisos, estados, tablas, filtros, modales e identidad (marino/dorado).

Este paquete define **quién hace qué, en qué orden y sin pisarse**, para que un agente orquestador lance agentes en paralelo y la refactorización termine en horas, no en semanas.

## Qué se refactoriza y qué NO

| Se refactoriza | No se toca |
| --- | --- |
| Presentación: avisos, estados, tablas, filtros, modales, identidad | Reglas de negocio, tarifas, cálculos económicos, permisos |
| Estructura de código: páginas gigantes → piezas reutilizables, duplicados, código muerto | Contratos RPC existentes (nombres, parámetros, retorno) salvo ticket de backend aprobado |
| Backend **solo** si un ticket lo exige (búsquedas, normalización de salida, bloqueos conocidos) | Cualquier cosa bajo `/operaciones/*` y sus funciones SQL |
| Pruebas desactualizadas | Datos de prueba persistentes de Ivonne (`QA_IVONNE_HALLAZGOS_20261112:`) |

## Cómo está organizado este paquete

| Archivo | Contenido |
| --- | --- |
| [00-alcance-y-contrato.md](00-alcance-y-contrato.md) | Perfiles, rutas, reglas cerradas intocables, definición de "terminado" |
| [01-matriz-rutas-perfil.md](01-matriz-rutas-perfil.md) | Cada ruta de ATC y Jefe: componente, servicio, carril de agente, riesgo |
| [02-arquitectura-orquestacion.md](02-arquitectura-orquestacion.md) | Agentes, olas, propiedad de archivos, protocolo de trabajo y de merge |
| [03-ola-0-fundaciones.md](03-ola-0-fundaciones.md) | Qué se congela y qué se decide antes de paralelizar |
| [04-ola-1-carriles-frontend.md](04-ola-1-carriles-frontend.md) | Un prompt por carril de frontend |
| [05-backend.md](05-backend.md) | Carril de backend: tickets permitidos y reglas SQL |
| [06-ola-2-integracion-qa.md](06-ola-2-integracion-qa.md) | Integración, matriz de perfiles, identidad, cierre |
| [07-prompts-orquestador-y-agentes.md](07-prompts-orquestador-y-agentes.md) | Prompts listos para pegar: orquestador, agente de carril, backend, QA, revisor |
| [08-seguimiento.md](08-seguimiento.md) | Tablero a rellenar durante la ejecución |
| [09-decisiones-pendientes.md](09-decisiones-pendientes.md) | Decisiones que necesita el usuario, con recomendación |

Este paquete **complementa** a `estandar-ui/` (que define el estándar y ya se aplicó a 31 de 34 rutas con la paleta anterior). `estandar-ui/00-contexto-maestro.md` sigue siendo el contexto obligatorio de todo agente.

## Cómo arrancar

1. Resolver las decisiones de [09-decisiones-pendientes.md](09-decisiones-pendientes.md) (5 minutos; todas traen recomendación).
2. Pegar al orquestador el prompt de [07](07-prompts-orquestador-y-agentes.md) sección 1.
3. El orquestador ejecuta Ola 0 → Ola 1 (carriles en paralelo) → Ola 2 y reporta en [08-seguimiento.md](08-seguimiento.md).

## Reglas de seguridad (todas las olas, todos los agentes)

- Solo base de datos **de desarrollo**; nunca producción. Todo SQL: archivo numerado nuevo (siguiente libre: **132**), prueba con rollback y `--apply` solo tras confirmar con el usuario.
- **Sin commit ni push** hasta que el usuario lo pida.
- **Nada bajo `/operaciones/*`.** Portal legacy `https://atkportal.app` solo para mirar.
- Sin credenciales ni datos personales en archivos o informes. Para probar otro perfil: pedir al usuario que inicie sesión y esperar su aviso.
- Respuestas al usuario: cortas, en español.
