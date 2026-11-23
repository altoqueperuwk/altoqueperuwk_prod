# 02 · Arquitectura de orquestación

## 1. Agentes

| Agente | Cantidad | Misión | Escribe en |
| --- | --- | --- | --- |
| **Orquestador** | 1 | Ola 0, lanza carriles, resuelve pedidos a compartidos, integra, mantiene [08](08-seguimiento.md) | Archivos compartidos y documentos |
| **Carril A** | 1 | Auditoría de Pagos | Sus archivos (matriz 01) |
| **Carril B** | 1 | Opciones personales: Asistencia, Mi ficha, Referidos, Puntualidad, Innovación, Incidencias de lectura | Sus archivos |
| **Carril C** | 1 | Dashboard, Centro de Trabajo y accesos del perfil | Sus archivos |
| **QA** | 1 | Matriz de perfiles y navegador (Ola 2) | Pruebas e informes |
| **Revisor** | 1 | Contrasta cada informe con el diff antes de integrar | Solo informes |

Subagentes de solo lectura (inventarios, búsquedas) sin límite razonable. Si el entorno no permite subagentes: una sesión por carril sobre el mismo árbol.

## 2. Olas

```
Ola 0  Fundaciones   (orquestador, secuencial, 1 sesión corta)
Ola 1  Carriles A, B, C  (paralelo, independientes)
Ola 2  Integración y QA  (secuencial, con el usuario)
Ola 3  Refinación conjunta (usuario + orquestador, pantalla por pantalla)
```

Ola 0 termina cuando los archivos compartidos quedan congelados y `tsc` está limpio. Ola 2 empieza cuando A, B y C integran.

## 3. Por qué solo tres carriles

El trabajo propio de Facturación son unas 3,000 líneas de código en 9 rutas, y varias páginas ya fueron estandarizadas (ver `../estandar-ui/08-inventario-rutas.md`). Más carriles solo generarían conflictos en páginas compartidas.

## 4. Archivos congelados durante la Ola 1 (solo el orquestador)

- `src/components/shared/data-table.tsx`, `status-badge.tsx`, `alert-center.tsx`, `filter-bar.tsx`; `src/components/base/**`
- `shared/compensacion-estados.ts`, `compensacion-estado.tsx`, `compensacion-data-table.tsx`, `compensacion-cells.tsx`, `compensacion-formato.ts`, `compensacion-info-dialog.tsx`, `compensacion-dialog-chrome.tsx`, `compensacion-surface.tsx`, `compensacion-tipo.ts`, `compensacion-origen.ts`
- Políticas de ruta (`*-route-policy.ts`), `compensacion-perfil.ts`, `compensaciones-navigation.ts`, `compensacion-destinos.ts`, `breadcrumb.tsx`
- `bonos-descuentos/bonos-descuentos-page.tsx`, `resumen/compensaciones-resumen-page.tsx`
- `package.json`, lockfile, configuración de Vite/TS

## 5. Protocolo de cambios en compartidos

1. El carril crea `pedidos/<carril>-<n>.md`: archivo, cambio exacto, motivo y qué pantalla lo necesita.
2. El orquestador agrupa, edita, corre `tsc` y la prueba de `src/components`, y avisa.
3. El carril sigue con otra tarea mientras tanto.
4. Si el cambio rompe a otro perfil, se revierte y se propone variante opt-in (prop nueva con valor por defecto que conserva el comportamiento).

## 6. Reglas de velocidad

- Sin informe previo para cambios ya decididos. Preguntar solo si aparece un estado, columna, texto de regla o decisión de negocio nuevo.
- Un informe por carril (media página).
- Verificación rápida: `npx tsc --noEmit -p tsconfig.app.json` y `npx vitest run <carpeta>`. Completa una vez por carril y una por ola.
- Si una tarea no avanza en 15 minutos: `bloqueado: motivo` en el seguimiento y pasar a la siguiente.
- Pruebas flojas por timeout bajo carga: repetir el archivo solo antes de declararlo fallo.

## 7. Entrega de un carril

```
# Carril <id> · <nombre>
Rutas: ...   Perfiles probados: ...
Cambios: (5-10 líneas, archivos principales)
Verificado de verdad: (pruebas con resultado; pantalla vista con qué perfil)
No verificado / límites: ...
Pedidos a compartidos: ...
Decisiones para el usuario: ...
```

## 8. Integración

- Todos escriben en el árbol de trabajo, solo en sus archivos. No hay merge de ramas. Antes de la Ola 1 el orquestador guarda `git status --short > estado-inicial.txt` y `git diff --stat > diff-inicial.txt`.
- `tsc` tras cada tarea terminada; `vitest` de la carpeta al cerrar el carril.
- Conflicto de propiedad: prevalece el dueño de la matriz.
- El commit lo decide el usuario.
