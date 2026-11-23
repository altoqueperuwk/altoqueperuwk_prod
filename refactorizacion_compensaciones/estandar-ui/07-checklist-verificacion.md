# 07 · Checklist de verificación (cerrar cada prompt con esto)

## Automático

```bash
npx tsc --noEmit
npx prettier --write <archivos tocados>
npx vitest run src/features/compensaciones/<carpeta>
npx vitest run src/components
```

- Sin errores de tipos.
- Pruebas en verde. Si falla una de las ya conocidas (`cliente-autocompletar`, `liderazgo-page`, `safetypay-meta-page`, por timeout), confirmar que falla también sin tus cambios (`git stash` solo para comprobar, luego restaurar) y decirlo en el informe.
- Ninguna prueba depende ya de toasts, `InlineAlert` o textos de estado viejos.

## Visual (navegador en `http://localhost:5173{RUTA}`)

- [ ] Avisos: provocar `success`, `validation` y `error`. Título correcto, una oración, barra de autocierre visible, cierre con la X.
- [ ] Estados: solo los textos del diccionario; verde/ámbar/rojo/gris con el significado acordado; sin negritas; sin cortes de palabra.
- [ ] Tabla: cifras a la derecha, resto a la izquierda; nombres bien escritos; "Vence" rojo si < 24 h; línea dorada al pasar el cursor (si la identidad está activa).
- [ ] Filtros: placeholders correctos; "Periodo nov. 2026" con "Periodo" en peso normal; "Limpiar" restablece.
- [ ] Modales: X pequeña arriba a la derecha, sin botón grande de cerrar si es informativo; Esc cierra.
- [ ] Responsive: 1280 px y 1024 px sin desbordes.
- [ ] Modo claro y oscuro legibles (contraste del dorado respetado).
- [ ] Consola del navegador sin errores nuevos.

## Seguridad y alcance

- [ ] `git status`: ningún archivo bajo `src/**/operaciones*` ni `/operaciones/*` modificado.
- [ ] Sin SQL ejecutado fuera de la base de desarrollo; todo SQL nuevo con instalación + reversa y prueba con rollback.
- [ ] Sin credenciales ni identificadores personales en archivos o informes.
- [ ] **Sin commit** hasta que el usuario lo pida.

## Informe

Máx. 12 líneas: qué cambió, qué no se migró y por qué, decisiones pendientes del usuario, y qué verificaste de verdad frente a qué solo corriste en pruebas.
