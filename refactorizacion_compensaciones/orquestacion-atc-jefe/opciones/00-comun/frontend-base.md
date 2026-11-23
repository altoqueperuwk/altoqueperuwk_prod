# Base común de frontend (todas las opciones)

Reglas que aplica CADA opción. Los prompts de cada carpeta las dan por leídas.

## Reglas innegociables
- Solo desarrollo. Sin commit/push. NADA bajo /operaciones/* (el usuario edita ahí por su cuenta: no tocar). Sin cambiar reglas de negocio, cálculos ni permisos. Sin credenciales en archivos o mensajes.
- Archivos compartidos congelados (ver 02-arquitectura §4): se piden por `pedidos/<carril>-<n>.md`; no esperar, seguir.
- Menú ≠ autorización: no mostrar acciones que el servidor niega al perfil.

## Especificación visual
Copiar al pie de la letra [especificacion-visual-atenciones.md](especificacion-visual-atenciones.md). Abrir `/compensaciones/atenciones` junto a la ruta a refactorizar y comparar.

## Criterio de cierre
La opción termina solo cuando cumple [criterio-de-terminado.md](criterio-de-terminado.md): paridad visual y de datos con `/compensaciones/atenciones`.

## Leer una vez
1. refactorizacion_compensaciones/estandar-ui/00-contexto-maestro.md
2. orquestacion-atc-jefe/00-alcance-y-contrato.md y la fila de la opción en 01-matriz-rutas-perfil.md
3. Patrón: atenciones/clientes-nuevos-page.tsx y evidencias/referidos-page.tsx

## Trabajo en este orden
1. Avisos con useAlert (tipos fijos, una oración).
2. Estados con StatusBadge + diccionario (sin negritas, rectangular, color solo si es estado).
3. Tabla con DataTable + celdas estándar (cabecera fija solo en tablas largas).
4. Filtros estándar y selector de periodo mensual.
5. Modales con X arriba a la derecha (sin botón Cerrar grande); modal de información solo con datos trazables a regla/SQL.
6. Dividir archivos > 500 líneas; eliminar código muerto y duplicado.
7. Actualizar pruebas.

## Regla anti-"solo estructura"
El usuario necesita ver avance. Al terminar la opción es OBLIGATORIO:
- Abrir la ruta en http://localhost:5173 y capturar pantalla (1280 px, claro y oscuro).
- Listar en el informe un "antes → después" VISIBLE (qué cambió en pantalla). Si no hay cambio visible, decirlo expresamente y por qué.
- Distinguir "visto en pantalla" de "pasó tests".

## Verificación
`npx tsc --noEmit` y `npx vitest run <carpeta de la opción>`; `npx prettier --write` de los archivos tocados. Timeouts: repetir el archivo antes de declarar fallo.

## Entrega
`orquestacion-atc-jefe/opciones/<carpeta>/informe.md` (máx. media página): cambios visibles, pruebas con resultado, pantallas vistas y con qué perfil, límites, pedidos y decisiones para el usuario. Marcar la opción en 08-seguimiento.md.
