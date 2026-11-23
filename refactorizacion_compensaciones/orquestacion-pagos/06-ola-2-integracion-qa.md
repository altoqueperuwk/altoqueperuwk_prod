# 06 · Ola 2 · Integración y QA (orquestador)

## 1. Verificación técnica

- `npx tsc --noEmit -p tsconfig.app.json`
- `npx vitest run src/features/compensaciones --testTimeout=30000 --maxWorkers=3` y `npx vitest run src/components`
- Prettier solo sobre archivos más nuevos que `estado-inicial.txt`.

## 2. Matriz de perfiles (navegador, desarrollo)

| Perfil | Qué se mira |
| --- | --- |
| **Pagos** (con datos) | Las 14 rutas del menú cargan; `mis-bonos-descuentos` redirige; `evidencias`/`liquidaciones` dan 403; Dashboard con Origen y flecha de los 16 conceptos; Control de Pagos con Actividad; Incidencias solo lectura; Puntualidad abre |
| **Jefe Superior** | Vista de lectura del equipo; sin reasignación |
| **Asistente Virtual** | Sin Tardanza por minuto; ayuda con bono S/ 50 provisional |
| Administrador | Control de Pagos, Auditoría, Incidencias sin cambios |
| ATC, Jefe de Sede, Facturación, Marketing | Menú, Dashboard e Incidencias sin cambios |

## 3. Visual

1366 px sin desborde ni scroll interno; modo oscuro; filtros sin etiquetas repetidas; sin "Importe" en pantallas de Pagos.

## 4. Cierre

`informes/cierre.md` con resultados, hallazgos y datos de prueba cargados. Actualizar [08](08-seguimiento.md). Sin commit: el usuario decide.
