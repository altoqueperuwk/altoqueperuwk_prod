# 06 · Ola 2 · Integración y QA (orquestador)

## 1. Verificación técnica

- `npx tsc --noEmit -p tsconfig.app.json`
- `npx vitest run src/features/compensaciones src/components --testTimeout=30000 --maxWorkers=3`
- Prettier solo sobre archivos más nuevos que `estado-inicial.txt` (la lista completa excede la línea de comandos).

## 2. Matriz de perfiles (navegador, desarrollo; el orquestador inicia sesión por el formulario)

| Perfil | Qué se mira |
| --- | --- |
| **Marketing** (con datos) | Las 11 rutas del menú cargan; `mis-bonos-descuentos` redirige al Dashboard; `evidencias`, `liquidaciones`, `/sistema` y `/reportes` dan 403; Dashboard con Origen y flecha de los 9 conceptos; Video Viral y Recuperación separadas con estados Pendiente/Aprobado/Rechazado; Alerta Temprana con contrapartida; Incidencias solo lectura con lo propio; Puntualidad vista personal; Asistencia sin Tardanza |
| Jefe de Sede | Revisa Recuperación y Alerta Temprana sin regresión; Incidencias con formulario |
| Administrador | Ve y gestiona Campañas y Alerta como antes; Incidencias y Auditoría sin cambios |
| ATC, Facturación, Pagos | Menú, Dashboard e Incidencias sin cambios; la penalidad ligada a Alerta Temprana aparece en el Dashboard del ATC cuando se aprueba |

## 3. Visual

1366 px sin desborde ni scroll interno (medir `scrollWidth` de cada tabla); modo oscuro; filtros sin etiquetas repetidas; sin "Importe", "Estado de validación" ni "Liquidado" en pantallas de Marketing.

## 4. Cierre

`informes/cierre.md` con resultados, hallazgos, datos de prueba cargados (y cómo limpiarlos) y lo que no se pudo ver. Actualizar [08](08-seguimiento.md). Sin commit: el usuario decide.
