# 02 · Arquitectura de orquestación

## 1. Por qué se demoró y cómo se evita

Causas observadas: un solo agente trabajando ruta por ruta, informes largos por cada paso, esperar aprobación de cambios ya decididos y verificación completa repetida. Este plan lo resuelve con: **paralelismo por carriles**, **cero preguntas por lo ya decidido**, **un informe corto por carril** y **verificación en dos niveles** (rápida por carril, completa por ola).

## 2. Agentes

| Agente | Cantidad | Misión | Escribe en |
| --- | --- | --- | --- |
| **Orquestador** | 1 | Congela fundaciones, lanza carriles, resuelve conflictos, integra, mantiene [08-seguimiento.md](08-seguimiento.md) | `shared/*` y archivos compartidos; documentos |
| **Agente de carril** (C1…C8) | hasta 8 en paralelo | Refactoriza las rutas de su carril con el estándar | Solo sus archivos propios (matriz 01) |
| **Agente de backend** (B) | 1 | Ejecuta tickets SQL aprobados | `backend/backend_implementacion/13x+*.sql`, scripts temporales |
| **Agente QA** | 1–2 | Matriz de perfiles, responsive, accesibilidad, identidad | Pruebas y capturas |
| **Agente revisor** | 1 | Revisa el diff de cada carril contra el contrato antes de integrar | Solo informes |

Subagentes de **solo lectura** (inventarios, búsquedas, mapas de pruebas) pueden lanzarse sin límite razonable. Los que **escriben** respetan propiedad de archivos.

Si el entorno no permite subagentes: abrir una sesión por carril, todas sobre **el mismo árbol de trabajo** y con el mismo `00-contexto-maestro.md`.

> **No usar `git worktree` ni ramas por carril.** El árbol actual tiene cientos de cambios sin commit (componentes compartidos, SQL, el estándar ya aplicado) que un worktree, que nace del último commit, no incluiría; además el proyecto prohíbe commit hasta que el usuario lo pida. El aislamiento se logra con **propiedad estricta de archivos** (matriz 01) y con las reglas de §4 y §5.

## 3. Olas

```
Ola 0  Fundaciones      (orquestador, secuencial, ~1 sesión corta)
Ola 1  Carriles C1..C8 + B   (paralelo, independientes)
Ola 2  Integración y QA      (secuencial por lotes, con el usuario)
Ola 3  Refinación conjunta   (usuario + orquestador, ruta por ruta)
```

- **Ola 0** termina cuando los archivos compartidos quedan **congelados** (§4) y el usuario resolvió D1–D4 de [09](09-decisiones-pendientes.md).
- **Ola 1**: cada carril es independiente; no esperan entre sí. Condición de salida del carril: criterios de "terminado" (00 §4) + informe + revisión.
- **Ola 2** solo empieza cuando todos los carriles integran. Ver [06](06-ola-2-integracion-qa.md).
- **Ola 3**: "refinación conjunta" que mencionó el usuario: ajustes visuales y de textos viendo cada pantalla con el usuario. No se anticipa en Ola 1.

## 4. Archivos congelados durante Ola 1

Solo el orquestador puede editarlos. Un carril que los necesite usa el protocolo de §5.

- `src/components/shared/data-table.tsx`, `status-badge.tsx`, `validation-alert.tsx`, `alert-center.tsx`, `filter-bar.tsx`
- `src/components/application/date-picker/month-picker.tsx`
- `src/components/base/**` (badges, button, input…)
- `src/features/compensaciones/shared/compensacion-estados.ts`, `compensacion-formato.ts`, `compensacion-cells.tsx`, `compensacion-info-dialog.tsx`, `compensacion-dialog-chrome.tsx`, `compensacion-surface.tsx`, `compensacion-table-styles.ts`
- Políticas de ruta (`atc-route-policy.ts`, `jefatura-route-policy.ts`, `*-route-policy.ts`, `compensacion-perfil.ts`)
- `src/styles/atk-brand.css`, `src/hooks/use-atk-brand.ts` (excepción: los edita el carril C8, único dueño)
- `src/features/compensaciones/shared/compensaciones-navigation.ts`, `compensacion-destinos.ts` y `breadcrumb.tsx` (los edita C8)
- `package.json`, lockfile, configuración de Vite/TS

## 5. Protocolo de cambios en compartidos

1. El carril crea `orquestacion-atc-jefe/pedidos/<carril>-<n>.md` con: archivo, cambio exacto, motivo y qué pantallas de su carril lo necesitan.
2. El orquestador agrupa pedidos (varios carriles piden lo mismo con frecuencia), edita, corre `tsc` y la prueba de `src/components`, y avisa a los carriles que continúen.
3. Mientras tanto el carril sigue con otra ruta; no se queda esperando.
4. Si el cambio rompe a otro carril, el orquestador lo revierte y propone variante opt-in (nueva prop con valor por defecto que conserva el comportamiento).

## 6. Reglas de velocidad

- **Sin informe previo** para cambios ya decididos (avisos, badges del diccionario, celdas estándar, placeholders, X de cierre, `StatusBadge`). Preguntar solo si aparece un estado, columna, texto de regla o decisión visual **nuevos**.
- **Un informe por carril** (máx. media página). Sin un archivo de verificación por paso.
- **Verificación rápida durante el trabajo**: `npx tsc --noEmit` y `npx vitest run <carpeta del carril>`.
- **Verificación completa** (barrido de `src/components`, Prettier global, revisión en navegador) una vez por carril al final y una vez por ola en integración.
- No releer lo ya leído; no re-explorar el repositorio por cada ruta. Leer `estandar-ui/00-contexto-maestro.md` una vez.
- **Límite de tiempo**: si una ruta no avanza en 15 minutos, anotar `bloqueado: motivo` en el seguimiento y pasar a la siguiente. No quedarse atascado.
- Pruebas flojas (timeouts bajo carga): repetir el archivo solo antes de declararlo fallo.

## 7. Formato de entrega de un carril (handoff)

Archivo `informes/<carril>.md`:

```
# Carril <id> · <nombre>
Rutas: ...   Perfiles probados: ...
Cambios: (5-10 líneas, archivos principales)
Verificado de verdad: (pruebas ejecutadas con resultado; pantalla vista en navegador con qué perfil)
No verificado / límites: ...
Pedidos a compartidos: (lista)
Decisiones para el usuario: ...
```

El revisor lo contrasta con el diff (`git diff` limitado a los archivos del carril).

## 8. Integración

- Todos los carriles escriben directamente en el árbol de trabajo, **solo en sus archivos propios**. No hay merge de ramas: la integración es continua y la comprobación es `tsc`.
- El orquestador corre `npx tsc --noEmit` cada vez que un carril termina una ruta y, al cerrar cada carril, `npx vitest run src/components <carpeta del carril>`. Si un carril rompe el `tsc` global por culpa de otro, se detiene solo ese carril hasta que el dueño corrija.
- Antes de lanzar la Ola 1, el orquestador guarda una foto del estado: `git status --short > orquestacion-atc-jefe/estado-inicial.txt` y `git diff --stat > orquestacion-atc-jefe/diff-inicial.txt`, para poder acotar después qué cambió cada carril. Opcionalmente, con permiso del usuario, una rama de respaldo con `git stash create`; nunca commit.
- Conflictos de propiedad (dos carriles tocaron el mismo archivo): el dueño según la matriz prevalece; el otro rehace su parte mínima.
- El commit final lo decide el usuario.
