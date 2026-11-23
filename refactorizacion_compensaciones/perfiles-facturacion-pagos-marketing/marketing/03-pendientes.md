# Marketing · decisiones

Estado: **cerrado a nivel de definición** (19/11/2026). Listo para orquestar cuando se defina la ola de los tres perfiles.

## Decididas por el usuario

| # | Tema | Decisión |
|---|---|---|
| 1 | Campañas de Marketing | **Dos entradas de menú:** Video Viral (campaña, video, métricas) y Recuperación (clientes inactivos que vuelven) |
| 2 | Recuperación | Marketing **registra al cliente con evidencia de la campaña**; el sistema verifica los 60 días de inactividad con las operaciones; **valida el Jefe de Tienda** |
| 6 | Alerta Temprana | **Aprueba el Jefe de Tienda.** De su aprobación nacen el bono de Marketing (S/ 0.50) y la penalidad del asesor responsable |
| 4 y 5 | Menú y penalidades | **Se agrega Puntualidad y Disciplina** al menú y **Incidencias de solo lectura** con sus propias incidencias; la flecha de Uniforme e Indisciplina lleva ahí |

## Asumidas con la recomendación

| # | Tema | Decisión asumida |
|---|---|---|
| 3 | Métricas del video | Se cargan a mano con evidencia (como hoy); una API de redes sociales sería un proyecto aparte |
| 7 | TikTok Live | Reutiliza la pantalla compartida con la regla de Marketing (S/ 1.00) |

## Menú resultante de Marketing

| Grupo | Opciones |
|---|---|
| General | Centro de Trabajo, Dashboard |
| Personal | Asistencia, Incidencias (solo lectura) |
| Registros | Referidos, TikTok Live, **Video Viral**, **Recuperación**, Alerta Temprana |
| Bonos | Puntualidad y Disciplina, Propuesta de Innovación |

Las rutas `video_viral` y `recuperacion_cliente` ya están permitidas; la separación en dos entradas es de menú y de página. Agregar Puntualidad e Incidencias de lectura exige ampliar `marketing-route-policy.ts` (y que el permiso exista en el servidor; la política solo restringe, no concede).

## Qué queda para la orquestación

- Frontend: separar la página de Campañas en Video Viral y Recuperación, ajustar menú y política de rutas, completar el mapa de Origen de Marketing, dejar un solo estado (Pendiente, Aprobado, Rechazado) y quitar "Estado de validación", "Liquidado" y opciones repetidas en los filtros, Incidencias de lectura para Marketing.
- Backend: revisar si el permiso de lectura de Incidencias existe para el rol 6; el validador de Recuperación (Jefe de Tienda) y de Alerta Temprana (Jefe de Tienda) pueden requerir ajustar quién revisa en SQL 91–93. Cualquier cambio sería un ticket aparte, en desarrollo y con ROLLBACK.
- Nada de esto está ejecutado.
