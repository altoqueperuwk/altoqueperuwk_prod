# Opciones: una carpeta por ruta, con prompts de frontend y backend

Creado 18/11/2026. Cada opción de Compensaciones de ATC y Jefe de Sede tiene su carpeta con:
- `README.md`: ficha (ruta, perfiles, archivos, reglas cerradas).
- `prompt-frontend.md`: prompt autónomo de refactorización visual.
- `prompt-backend.md`: prompt de revisión/tickets de backend (puede cerrar con "Sin backend").

Base compartida (leída una vez por el agente): [00-comun/frontend-base.md](00-comun/frontend-base.md) y [00-comun/backend-base.md](00-comun/backend-base.md).

| # | Carpeta | Ruta | Perfiles | Carril |
| --- | --- | --- | --- | --- |
| 01 | [01-registro-nuevo](01-registro-nuevo/README.md) | `/compensaciones/atenciones` | ATC, Jefe, Admin (solo lectura) | C1 |
| 02 | [02-tiktok-live](02-tiktok-live/README.md) | `/compensaciones/otros-bonos/tiktok_live` | ATC, Jefe, Admin | C1 |
| 03 | [03-referidos](03-referidos/README.md) | `/compensaciones/referidos` | ATC, Jefe, Admin | C2 |
| 04 | [04-llamadas](04-llamadas/README.md) | `/compensaciones/llamadas` | ATC, Jefe, Admin | C2 |
| 05 | [05-tarjetas-erroneas](05-tarjetas-erroneas/README.md) | `/compensaciones/tarjetas-erroneas` | ATC, Admin (RETIRADA para Jefe) | C2 |
| 06 | [06-atencion-calificada](06-atencion-calificada/README.md) | `/compensaciones/calificaciones` | ATC, Jefe, Admin | C3 |
| 07 | [07-chats-por-dni](07-chats-por-dni/README.md) | `/compensaciones/chats-dni` | ATC, Admin (no Jefe) | C3 |
| 08 | [08-safetypay-meta-sede](08-safetypay-meta-sede/README.md) | `/compensaciones/otros-bonos/meta_sede_safetypay` | ATC, Jefe, Admin | C4 |
| 09 | [09-propuesta-innovacion](09-propuesta-innovacion/README.md) | `/compensaciones/otros-bonos/propuesta_innovacion` | ATC, Jefe, Admin | C4 |
| 10 | [10-dashboard](10-dashboard/README.md) | `/compensaciones/resumen` | ATC, Jefe, Admin | C5 |
| 11 | [11-centro-de-trabajo](11-centro-de-trabajo/README.md) | `/compensaciones/resumen?vista=centro` | ATC, Jefe | C5/C8 |
| 12 | [12-asistencia](12-asistencia/README.md) | `/compensaciones/asistencia` | ATC, Jefe, Admin | C6 |
| 13 | [13-colaboradores](13-colaboradores/README.md) | `/compensaciones/colaboradores` | Jefe, Admin (no ATC) | C6 |
| 14 | [14-incidencias-del-equipo](14-incidencias-del-equipo/README.md) | `/compensaciones/incidencias` | Jefe, Admin; ATC recibe | C7 |

## Opciones compartidas ATC y Jefe
Registro Nuevo, TikTok Live, Referidos, Llamadas, Atención Calificada, SafetyPay, Propuesta de Innovación, Dashboard, Centro de Trabajo, Asistencia: la misma página sirve a ambos; se prueba con cada perfil (el servidor decide el alcance). Solo ATC: Tarjetas Erróneas, Chats por DNI. Solo Jefe: Colaboradores e Incidencias del equipo (esta última absorbe Mal Flujo, Conversación al Aire y Error en Registro: son tipos del formulario unificado).

## Cierre por opción
Al terminar una opción: informe + capturas + marca en [../08-seguimiento.md](../08-seguimiento.md). El usuario la cierra viendo la pantalla.
