# 06 · Ola 2 · Integración y QA

Empieza cuando todos los carriles de la Ola 1 entregaron informe y pasaron revisión. Es secuencial por lotes y **con el usuario** para lo visual.

## 1. Integración técnica (orquestador)

- `npx tsc --noEmit` global.
- `npx vitest run src/features/compensaciones src/components` completo; comparar con la línea base de Ola 0. Los fallos nuevos se asignan al carril dueño. Los timeouts se repiten por archivo antes de declararlos fallo.
- `npx prettier --check` de los archivos tocados (`git status` frente a `estado-inicial.txt`).
- `npm run build` una vez (detecta imports rotos que `tsc` no vea).
- Barrido estático de regresión del estándar:
  - cero `addToast`, `useToast`, `InlineAlert` y `role="alert"` sueltos en `src/features/compensaciones` (salvo confirmaciones de decisión);
  - cero `Badge`/`BadgeWithDot`/`pill-color` en celdas de estado;
  - cero colores crudos (`text-gray-600`, `bg-blue-700`, hex);
  - cero `<table>` propias sin justificación;
  - cero textos del vocabulario viejo ("Estado bono", "Esperando operación", "Sin confirmar").
- Comprobar que **ningún archivo de `/operaciones/*` cambió** (`git status` frente a la foto inicial).

## 2. Matriz de perfiles (QA)

El usuario inicia sesión con cada perfil y avisa; el agente no pide contraseñas. Probar cada ruta con los perfiles que la ven:

| Ruta | ATC | Jefe | Admin |
| --- | --- | --- | --- |
| Registro Nuevo / TikTok | ✔ registrar | ✔ registrar propios | ✔ lectura y aprobar |
| Referidos / Llamadas | ✔ | ✔ | ✔ revisar |
| Tarjetas Erróneas | ✔ | ✖ (no debe verse ni abrir) | ✔ |
| Atención Calificada | ✔ | ✔ | ✔ |
| Chats por DNI | ✔ | ✖ | ✔ certificar |
| SafetyPay / Innovación | ✔ | ✔ | ✔ revisar / fijar importe |
| Dashboard / Centro | ✔ | ✔ (pestañas, Liderazgo) | ✔ |
| Asistencia | ✔ | ✔ justificación | ✔ |
| Colaboradores | ✖ | ✔ solo tabla | ✔ ficha completa |
| Incidencias del equipo + 3 Caza de Errores | recibe | ✔ registrar, conformidad/descargo | ✔ aprobar |

Para cada celda ✔: carga sin errores, acciones permitidas funcionan, **acciones no permitidas no aparecen**; para ✖: la ruta redirige o muestra acceso denegado y no aparece en menú ni Centro.

## 3. Revisión visual (QA + usuario)

- 1280 px y 1024 px, claro y oscuro: sin desbordes, sin badges partidos, cabecera de tabla legible.
- Identidad (D1): marino/dorado consistente; el dorado nunca como texto sobre blanco; foco visible; contraste del check sobre dorado.
- Avisos: provocar `success`, `validation` y `error` por ruta (sin guardar datos reales; usar rutas de validación o datos de prueba autorizados).
- Teclado: Tab y Esc en modales, foco inicial en el diálogo.
- Consola del navegador sin errores nuevos.

## 4. Accesibilidad mínima

- Avisos `role="alert"`/`status` correctos; X de cierre con `aria-label`.
- Tablas con `<th>` y encabezados; badges con texto (no solo color).
- Estados: nunca solo color; siempre texto.

## 5. Cierre

- Actualizar [08-seguimiento.md](08-seguimiento.md) con ✅ por ruta y perfil.
- Marcar en `estandar-ui/08-inventario-rutas.md` el estado de cada ruta.
- Informe final `informes/cierre.md` (máx. 1 página): qué cambió, qué quedó, decisiones pendientes, qué se verificó de verdad frente a qué solo pasó pruebas.
- **No commit.** Preguntar al usuario por el siguiente paso (commit, Ola 3).

## 6. Ola 3 · Refinación conjunta

Sesión con el usuario, ruta por ruta, mirando la pantalla. Se anota cada ajuste en el informe de la ruta; los ajustes menores los hace el orquestador; los de más de ~30 minutos vuelven a un carril.
