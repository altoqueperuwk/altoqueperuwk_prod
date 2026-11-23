# 01 · Sistema de avisos único

Lee primero `00-contexto-maestro.md` (secciones 3, 9 y 10).

## Objetivo

Que **todo** aviso de Compensaciones salga con el formato de `ValidationAlert` (título fijo por tipo, una oración corrida, barra de autocierre), sin toasts clásicos ni cajas `InlineAlert` en las pantallas migradas.

## Tareas

1. **Inventario.** Busca en `src/features/compensaciones` todo uso de `useToast`, `addToast`, `InlineAlert`, `<p role="alert"`, `role="alert"` y `ValidationAlert`. Entrega una tabla: archivo, línea, mensaje, cuándo aparece, tipo propuesto (error / validation / notice / success / info).
2. **Clasificar** cada mensaje con la tabla de tipos del contexto maestro. Criterio: ¿falló el sistema? → `error`. ¿el usuario escribió mal o falta algo? → `validation`. ¿acción terminada? → `success`. ¿información de atención? → `notice`. ¿dato útil? → `info`.
3. **Reescribir el texto** de cada mensaje como una oración corrida, en español, máx. ~20 palabras.
4. **Migrar** pantalla por pantalla: envolver la página en `<AlertProvider>`, reemplazar por `const notify = useAlert()`, eliminar estados `error` locales que solo existían para pintar la caja. Si hay diálogos hijos (revisión, adjuntos), que usen también `useAlert()` en lugar de recibir `error` por props.
5. **Consolidar** `alert-center.tsx`: si hace falta un caso nuevo (p. ej. dos avisos simultáneos), extenderlo ahí, no crear otro mecanismo. Mantener el fallback a toast fuera de `AlertProvider` mientras queden pantallas sin migrar; retirarlo solo cuando el inventario llegue a cero.
6. **Pruebas:** actualizar las que dependían de toasts o cajas. Patrones: `screen.findByRole("alert", { hidden: true })` cuando hay modal abierto; `waitFor` para la salida animada.

## Criterios de aceptación

- Cero usos de `addToast`/`InlineAlert` en las pantallas migradas.
- Cada aviso tiene el título correcto de su tipo y un texto de una oración.
- `tsc` limpio y pruebas de la carpeta migrada en verde.
- Verificado en el navegador provocando al menos un `success`, un `validation` y un `error` por pantalla.

## No hacer

No agregar prop `title`. No usar listas con viñetas. No cambiar duraciones por pantalla salvo caso justificado (`duration` opcional, como el "ya existe" de 8 s).
