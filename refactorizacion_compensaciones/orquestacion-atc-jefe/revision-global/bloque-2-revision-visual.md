# Revisión global · Bloque 2 · Revisión en pantalla por ruta y perfil (18/11/2026)

Método: sesión real en `http://localhost:5173` con ATC, Jefe de sede y Administrador de desarrollo; por ruta se midió en el DOM (no solo código): identidad `atk-brand`, títulos con línea, botón Actualizar, color de Limpiar, campos de filtro separados, tablas y acceso (403/redirección). Capturas de apoyo: Calificaciones (ATC), Propuesta de Innovación (ATC), SafetyPay (Admin). **No se probó modo claro, 1024 px ni acciones de guardado/aprobación.**

## Matriz
| Opción | ATC | Jefe | Admin |
| --- | --- | --- | --- |
| 01 Registro Nuevo | ✔ | ✔ | ✔ (solo lectura) |
| 02 TikTok Live | ✔ (Limpiar primario: excepción) | ✔ | ✔ |
| 03 Referidos | ✔ | ✔ | ✔ |
| 04 Llamadas | ✔ | ✔ | ✔ |
| 05 Tarjetas Erróneas | ✔ | 403 ✔ (retirada) | ✔ |
| 06 Atención Calificada | ✔ | ✔ | ✔ |
| 07 Chats por DNI | ✔ (sin filtros visibles) | 403 ✔ | ✔ |
| 08 SafetyPay | ✔ | ✔ | ✖ vista genérica |
| 09 Propuesta de Innovación | ✔ | ✔ | ✔ |
| 10 Dashboard | ✔ | ✔ (4 pestañas) | ✔ |
| 11 Centro de Trabajo | ✔ 10 accesos | ✔ 11 accesos, sin Mal Flujo/Conversación/Error | no aplica |
| 12 Asistencia | ✔ | ✔ | ✖ "Importar Asistencia" sin línea, Limpiar primario |
| 13 Colaboradores | 403 ✔ | ✔ | ✔ pero "Nuevo Colaborador" sin línea (revisar) |
| 14 Incidencias | 403 (ver nota) | ✔ unificada; Mal Flujo redirige | vista "Reportes de Penalidad" |

En todas las rutas revisadas: `atk-brand` activo, cero botones Actualizar (salvo Admin SafetyPay), Limpiar secundario, DNI / Nombre Cliente / Nombre o DNI Colaborador separados donde aplica, tabla única.

## Brechas del Bloque 2
1. **SafetyPay vista Administrador** (`evidencias-page.tsx`): botón Actualizar, Limpiar primario, campo etiquetado "Buscar*" y cabeceras sin línea medida. Es la misma brecha del Bloque 1.
2. **Asistencia Administrador**: panel "Importar Asistencia" sin cabecera con línea y un Limpiar en primario.
3. **Colaboradores Administrador**: bloque "Nuevo Colaborador" sin línea medida (el seguimiento dice que se arregló; confirmar en pantalla).
4. **Chats por DNI (ATC)**: no hay campos de filtro visibles (0 inputs); confirmar si es intencional por el mes sin Pancake.
5. **Incidencias, ATC**: `/compensaciones/incidencias` da 403, aunque la matriz dice "ATC recibe". Confirmar si se recibe por otra vía (bandeja/Dashboard).
6. **Admin ve páginas distintas** en SafetyPay ("Cumplimiento de meta de sede SafetyPay") e Incidencias ("Reportes de Penalidad"): fuera del modelo de atenciones.
7. Propuesta de Innovación: la medición marca "Registrar Propuesta…" sin línea pero en pantalla sí se ve (falso positivo).

## No cubierto
Modo claro, 1024 px, modales de información, estados con filas reales, envío/aprobación y rutas administrativas fuera de las 14 opciones.
