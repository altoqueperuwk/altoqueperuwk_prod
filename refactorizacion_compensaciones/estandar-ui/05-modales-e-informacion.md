# 05 · Modales y modal "Información de…"

Lee primero `00-contexto-maestro.md` (secciones 8, 9 y 10).

## Objetivo

Todos los popups de Compensaciones con la misma cabecera y un modal informativo por pantalla que explique, en palabras simples, qué es la pantalla y cómo se gana o se paga.

## Tareas

1. **Cabecera/pie estándar.** Todo diálogo usa `CompensacionDialogHeader` (con `onClose` = X pequeña arriba a la derecha) y, solo si hay acciones, `CompensacionDialogFooter`. Revisar `compensacion-surface.tsx` y retirar títulos duplicados y botones "Cerrar" grandes en modales informativos.
2. **Componente genérico.** Crear `src/features/compensaciones/shared/compensacion-info-dialog.tsx` a partir de `atenciones/captacion-info-dialog.tsx`, con props de datos:

   ```ts
   {
     title: string;                       // "Información de Registro Nuevo"
     resumen: { concepto: string; tipo: { label: string; tone?: StatusTone }; monto?: string; observacion: string }[];
     pasos: string[];                     // 2 a 4 frases cortas
     nota?: string;                       // recuadro gris final
     onClose: () => void;
   }
   ```

   Estructura visual fija: sección "Qué se paga" (lista con divisores, todos los valores `text-sm`, sin negrita, Tipo como `StatusBadge`), sección "Cómo funciona" (pasos numerados) y nota final. Sin "Fuente/Esquema". `captacion-info-dialog.tsx` pasa a ser una llamada con datos.
3. **Contenido por pantalla.** Para cada ruta que tenga botón de información (icono `AlertCircle` junto al título, tooltip "Información de …"), redactar los datos a partir de las reglas vigentes: `refactorizacion_compensaciones/contexto-actual/01-reglas-y-flujos.md`, el dossier de roles en `plan-trabajo/` y el inventario del frontend. **No inventar montos ni plazos**: cada cifra debe salir de una regla documentada o del SQL. Si hay duda, dejar la pregunta en el informe.
4. **Redacción:** frases de menos de 20 palabras, verbos en presente, sin jerga ("elegibilidad automática" → "cumple las condiciones").
5. **Accesibilidad:** el diálogo mantiene `aria-label`/nombre accesible = título; foco inicial en el diálogo; Esc cierra.
6. **Pruebas:** el modal abre por el botón de información, muestra Concepto/Tipo/Monto/Observación y se cierra con el botón "Cerrar" (X) sin hacer peticiones nuevas.

## Criterios de aceptación

- Un único componente de información reutilizado por todas las rutas.
- Cada cifra del modal trazable a una fuente.
- Verificado visualmente: sin pie, X arriba a la derecha, tamaños de letra uniformes.

## No hacer

No agregar modales nuevos donde no había botón de información sin aprobación. No mostrar datos del usuario ni identificadores internos.
