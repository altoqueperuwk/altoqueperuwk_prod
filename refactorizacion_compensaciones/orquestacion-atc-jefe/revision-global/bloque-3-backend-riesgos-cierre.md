# Revisión global · Bloque 3 · Backend/SQL, riesgos y cierre (18/11/2026)

## 1. SQL 131 a 136 (solo lectura, sin cambios)
| SQL | Función | Escribe datos | ACL (PUBLIC/anon fuera) | SECURITY DEFINER + search_path | Instalada en desarrollo | Estructura del archivo |
| --- | --- | --- | --- | --- | --- | --- |
| 131 | `f_get_compensacion_equipo_incidencias` | no | ✔ (verificado en la BD) | ✔ | ✔ | ✖ sin `BEGIN/COMMIT`; cabecera obsoleta "instalar solo tras confirmar" |
| 132 | `f_get_compensacion_referidos_filtrados` (12 args) | no | ✔ | ✔ | ✔ | ✔ |
| 133 | `f_get_compensacion_llamadas_filtradas` (14) | no | ✔ | ✔ | ✔ | ✔ |
| 134 | `f_get_compensacion_tarjetas_filtradas` (14) | no | ✔ | ✔ | ✔ | ✔ |
| 135 | `f_get_compensacion_calificaciones_filtradas` (12) | no | ✔ | ✔ | ✔ | ✔ |
| 136 | `f_get_compensacion_atc_safetypay_panel_filtros` (11) | no | ✔ | ✔ | ✔ | ✔ |

Comprobación directa contra la BD de desarrollo con una transacción `READ ONLY` + `ROLLBACK` (la guarda de entorno confirmó "desarrollo"): las 6 funciones existen, son `SECURITY DEFINER`, con `search_path` fijo y solo `authenticated` y `service_role` con EXECUTE (sin `anon` ni PUBLIC). Cada nombre tiene una única firma vigente.
Alcance de los SQL: solo filtros de lectura (nombre cliente, DNI, colaborador) y métricas; sin INSERT/UPDATE/DELETE, sin cambios de montos, plazos ni permisos.

## 2. Hallazgos de backend
1. **Índice incompleto:** `00.indice_backend_implementacion.md` documenta 128-130, 135 y 136, pero **no 127, 131, 132, 133 ni 134**.
2. **131** no sigue el formato de AGENTS.md (sin `BEGIN/COMMIT`) y su cabecera dice que se instala "tras confirmar", ya falso.
3. **Firmas reemplazadas:** en 132-135 solo queda la firma ampliada (los parámetros nuevos tienen `DEFAULT`). Hay que comprobar que ningún consumidor use la firma anterior sin los nuevos parámetros ni dependa del orden posicional; las pruebas de frontend pasan, pero no hay barrido de `.rpc(` documentado.
4. **Informes de backend incompletos:** falta `informe-backend.md` de 01 Registro Nuevo; 07, 09, 12 y 14 no traen el checklist B-a a B-e con ✔/N/A; 12 solo dice "Sin backend". 02 mantiene un ✖ (RPC no re-ejecutados con ROLLBACK). 08 tiene un ✖ (prueba `safetypay-panel-seguridad.test.mjs` sin arrancar por PGlite ausente).
5. **B4 (Uniforme/Indisciplina, D3):** sigue ⛔; SQL126 sin instalar, como estaba decidido. **B1, B3, B5, B7:** sin ejecutar ni descartar en el seguimiento.

## 3. Conflicto de reglas del proyecto (riesgo alto para futuros agentes)
`AGENTS.md` aún describe el diseño **en capas** ("cabecera con `bg-secondary` y contenido frontal con `bg-primary`… esquinas superpuestas", "paneles de dos capas") y el vocabulario viejo ("En Seguimiento"). Contradice lo implementado y definido (cabecera con línea, vocabulario "En espera/Elegible/No cumple"). Si no se corrige, el siguiente agente revertirá el estándar. La nota de autorización del 18/11 (instalar SQL de la tarea en desarrollo, iniciar sesión con las cuentas dadas, sin guardar credenciales) sí se registró correctamente.

## 4. Arrastre del árbol de trabajo
`git status`: ~660 cambios sin commit. En `backend/backend_implementacion` hay 28 SQL antiguos modificados (solo el fin de línea explica parte; 01, 28 y 29 tienen diffs reales de cientos de líneas) y 103 archivos sin seguimiento. No se pudo atribuir a esta ejecución (el estado ya venía modificado al inicio), pero **antes de commitear hay que separar** lo que corresponde a Compensaciones de lo de Operaciones/Reportes/Sistema.

## 5. Estado de cierre global
- Ola 2: todas las tareas siguen ⬜ en `08-seguimiento.md` (build, vitest vs línea base, matriz de perfiles, accesibilidad, informe de cierre).
- Ninguna opción ✅ (todas 🔄). 8 pruebas rotas (Bloque 1). Sin `npm run build` ejecutado en esta revisión.
- Revisor independiente y QA nunca se lanzaron como agentes separados.

## 6. Lista consolidada para cerrar (Bloques 1 a 3)
1. Pruebas: arreglar `referido-bcp`, `bandejas-operativas`, `actividad-session` (0 fallos).
2. Vista Administrador: SafetyPay (Actualizar/Buscar/Limpiar), Asistencia ("Importar Asistencia"), Colaboradores ("Nuevo Colaborador").
3. `caza-errores-option-page.tsx` y `cuentas-deposito-dialog.tsx` (Buscar, `role="alert"`).
4. D4: eliminar o justificar `LegacyAtencionesPage`, `incidencia-popup.tsx` y pruebas viejas; dividir 5 archivos > 500 líneas.
5. Aclarar Chats por DNI (ATC) sin filtros e Incidencias 403 para ATC.
6. Backend: documentar 127/131-134 en el índice, normalizar 131, barrido `.rpc(` de firmas reemplazadas, checklist B-a..B-e en 01/07/09/12/14.
7. Actualizar `AGENTS.md` al estándar vigente (cabecera con línea, vocabulario nuevo).
8. Informes faltantes: 01, `informes/paso-0.md`; capturas faltantes de 01 y 06-14; actualizar `08-seguimiento.md`.
9. Ola 2: tsc, vitest completo, `npm run build`, modo claro 1280/1024, accesibilidad mínima, matriz de perfiles, informe de cierre.
