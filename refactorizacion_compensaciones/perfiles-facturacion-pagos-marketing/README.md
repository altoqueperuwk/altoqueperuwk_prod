# Perfiles Facturación, Pagos y Marketing · definición de alto nivel

Estado: **definición para cerrar; nada de esto está implementado ni orquestado.** Fecha: 19/11/2026.
Alcance de este paquete: ordenar lo que ya existe, lo que dice el Esquema 12 y el legacy, y dejar por perfil lo que falta decidir. Cuando todo esté cerrado se orquesta como se hizo con ATC y Jefe (`../orquestacion-atc-jefe/`).

| Carpeta | Perfil (rol) | Cargos |
|---|---|---|
| [facturacion/](facturacion/) | Facturación (5) | Facturación (sueldo S/ 1,500) |
| [pagos/](pagos/) | Pagos (2) | Jefe Superior (3,000), Operador Alta Demanda (2,500), Encargada Cartera Media (2,000 ×2), Asistente Virtual (1,500) |
| [marketing/](marketing/) | Marketing (6) | Diseño y Marketing (sueldo S/ 1,500) |

Cada carpeta tiene tres archivos (Pagos suma uno más, `04-volumen-actividad.md`): `01-estado-actual.md` (lo que ya tiene el sistema), `02-definicion.md` (opciones, qué comparte, qué es nuevo, definiciones propuestas) y `03-pendientes.md` (lo que no se puede cerrar sin decisión del usuario).

## Fuentes usadas

| Fuente | Cómo se usó |
|---|---|
| Esquema 12 (`ESQUEMA_12_v1.md`, secciones 3 a 6) | Conceptos, montos y reglas por área |
| Sistema (desarrollo) | Menú real de cada perfil, pantallas, catálogo por rol (`f_private_compensacion_mis_bonos_catalogo`), políticas de ruta (`shared/*-route-policy.ts`) |
| Sesión de cada perfil en desarrollo | Solo lectura: menú, Dashboard y pantallas propias. No se creó ni cambió nada |
| `/operaciones/bcp` (perfil Pagos) | Solo lectura, para entender la actividad y el volumen de Pagos |
| Legacy (atkportal.app) | Ver `../estandar-ui/columnas/legacy-atkportal-columnas.md`. El legacy **no tiene perfiles de Facturación, Pagos ni Marketing** con bonos propios; solo se rescatan Auditoría de pagos, Reportes de penalidad, Safetypay, Cierre mensual y Sueldos |

## Lo que comparten los tres con ATC y Jefe

| Opción | Facturación | Pagos | Marketing | Nota |
|---|:-:|:-:|:-:|---|
| Centro de Trabajo, Dashboard | ✅ | ✅ | ✅ | Dashboard solo informativo, con columna Origen y flecha "Ver en…" |
| Asistencia | ✅ | ✅ | ✅ | Tardanza: Marketing no tiene en el esquema; Asistente Virtual no aplica |
| Puntualidad y Disciplina | ✅ | ✅ | ❌ en menú | Marketing recibe el bono pero no tiene la opción en su menú |
| Propuesta de Innovación | ✅ | ✅ | ✅ | Igual en todas las áreas (S/ 50) |
| Referido | ✅ | ✅ | ✅ | 0.40 % sujeto al 1 % de efectivización |
| TikTok Live | ❌ | ✅ | ✅ | Comisión distinta por área (Pagos y Marketing S/ 1.00) |
| Auditoría de Pagos | ✅ | ✅ | ❌ | Facturación reporta errores; Pagos consulta |
| Registro Nuevo | ❌ | ✅ | ❌ | Pagos: "Auditar nuevos registros" |
| Mis Bonos y Penalidades | ✅ | ❌ | ❌ | Duplica al Dashboard; ver decisiones |
| Uniforme e Indisciplina | solo penalidad | solo penalidad | solo penalidad | Se registran desde Incidencias; no hay opción propia para estos perfiles |

## Hallazgos transversales (vistos en pantalla)

1. **Dashboard con "Origen" vacío.** La columna Origen solo conoce los conceptos de ATC y Jefe; en estos tres perfiles todas las filas dirían "—". Hay que completar el mapa cuando se definan sus rutas (propuesta en cada `02-definicion.md`).
2. **Estados que no son de aprobación.** Auditoría de Pagos, Campañas y Alerta Temprana mezclan "Estado", "Estado de validación" y la opción "Liquidado" en el filtro de Estado. Según la regla acordada, la acción usa solo Pendiente, Aprobado y Rechazado; Liquidado es un estado de pago, no de aprobación.
3. **Filtros de Estado con "Pendiente" y "Rechazado" repetidos** en Campañas y Alerta Temprana.
4. **Palabra "Importe"** aún en Control de Pagos ("Importe pendiente de conciliación"); el estándar es **Monto**.
5. **Facturación ve dos veces lo mismo:** Dashboard y "Mis Bonos y Penalidades".

## Decisiones que cruzan los tres perfiles

Ver cada `03-pendientes.md`. Las comunes: (a) si "Mis Bonos y Penalidades" se retira para Facturación, (b) si "Puntualidad y Disciplina" se agrega al menú de Marketing, (c) cómo se agrupa el menú de cada perfil (ya existe el patrón de ATC y Jefe), (d) qué estados mostrar en las acciones de cada opción.
