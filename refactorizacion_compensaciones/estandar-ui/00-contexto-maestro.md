# 00 · Contexto maestro (leer completo antes de cualquier prompt)

Proyecto: `D:\empresa\altoqueperuwk_prod` (Al Toque Perú). React 19 + Vite + Tailwind v4 + Untitled UI + React Aria + Supabase. Lee también `CLAUDE.md` (nombres en kebab-case, imports de react-aria con prefijo `Aria`, colores solo con tokens semánticos como `text-primary`, `bg-secondary`, nunca `text-gray-900`).

## 1. Qué es el piloto

`/compensaciones/atenciones` ("Registro Nuevo") se rediseñó como referencia. Archivos clave:

- `src/features/compensaciones/atenciones/clientes-nuevos-page.tsx` (tabla, filtros, tarjetas, formulario inline)
- `src/features/compensaciones/atenciones/cliente-nuevo-form.tsx` (formulario con validación)
- `src/features/compensaciones/atenciones/captacion-info-dialog.tsx` (modal informativo)
- `src/features/compensaciones/atenciones/captacion-revision-dialog.tsx`, `captacion-adjunto-dialog.tsx`
- `src/components/shared/validation-alert.tsx`, `alert-center.tsx`, `status-badge.tsx`, `data-table.tsx`
- `src/components/application/date-picker/month-picker.tsx`
- `src/hooks/use-atk-brand.ts`, `src/styles/atk-brand.css`

## 2. Identidad "atk-brand"

- Marino `#03204A` y dorado `#E7BA3A`. Se activa con la clase `atk-brand` en `<html>` mediante `useAtkBrand()` (se llama en la página raíz de la ruta, p. ej. `AtencionesPage`). Los tokens están en `src/styles/atk-brand.css` y reemplazan la escala `--color-brand-*` y los neutros con tinte marino. Ningún componente cambia: solo se usan tokens.
- Contraste: el dorado **nunca** es texto sobre blanco; el texto de marca usa dorado oscuro y el texto sobre dorado usa marino.
- Atenciones activa la identidad del piloto. El 17/11/2026 el usuario aprobó activarla también **solo en Referidos**; `ReferidosPage` llama `useAtkBrand()` y la retira al desmontarse. La navegación real hacia Llamadas comprobó que esa ruta conserva su paleta anterior. Cualquier extensión adicional requiere aprobación por ruta.
- Pendiente conocido: contraste del check de checkbox/radio sobre dorado.

## 3. Sistema de avisos

Componentes: `ValidationAlert` (portal arriba al centro, `motion/react`, barra de autocierre visible) y `AlertProvider`/`useAlert` (`alert-center.tsx`).

Tipos fijos (el **título lo fija el tipo**; no existe prop `title`):

| Tipo         | Título           | Icono         | Cierre | Rol ARIA | Uso                                                      |
| ------------ | ---------------- | ------------- | ------ | -------- | -------------------------------------------------------- |
| `error`      | Error            | AlertCircle   | 8 s    | alert    | Falló algo del sistema o del servidor                    |
| `validation` | Revisa los datos | AlertTriangle | 8 s    | alert    | Datos del usuario incorrectos o incompletos; "ya existe" |
| `notice`     | Aviso            | InfoCircle    | 6 s    | status   | Información que requiere atención sin ser error          |
| `success`    | Listo            | CheckCircle   | 3 s    | status   | Acción completada                                        |
| `info`       | Dato             | Lightbulb02   | 5 s    | status   | Dato útil, no urgente                                    |

Reglas de texto:

- **Una sola oración corrida**, que el usuario lea de una vez. Nada de viñetas ni listas. Ej.: "El documento necesita 8 dígitos, el nombre, al menos 3 letras y el Whatsapp, 9 dígitos."
- Sentence case, termina en punto, sin "por favor", sin "exitosamente", sin "!".
- Errores del servidor: mostrar el mensaje que llega; si no hay, "No se pudo completar la solicitud".
- Éxito: decir qué pasó y, si aplica, qué sigue ("Cliente registrado. Se evaluará su primera operación pagada dentro de siete días.").

API:

```tsx
const notify = useAlert(); // fuera de AlertProvider cae al toast clásico
notify("success", "Cliente registrado.");
notify("error", message(cause));
notify("validation", null); // null cierra el aviso visible
```

Envolver la pantalla en `<AlertProvider>` dentro de su componente de página. Un `ValidationAlert` suelto solo se usa cuando el aviso es local a un formulario (ver `cliente-nuevo-form.tsx`).

Decisión del usuario durante el prompt 01 (16/11/2026): los avisos simultáneos se muestran por turnos, con errores primero. El centro prioriza `error`, después `validation` y conserva el orden de llegada de los demás tipos. No duplica el mismo mensaje mientras sigue pendiente. Cerrar o completar el autocierre muestra el siguiente. El envoltorio `withAlertProvider` coloca el proveedor dentro de cada página; `AlertMessage` lleva estados declarativos al mismo centro sin eliminar controles de reintento ni condiciones de negocio.

Eliminar de las pantallas migradas: `InlineAlert` para errores y mensajes, `useToast().addToast`, `<p role="alert">` sueltos.

## 4. Estados y badges (estándar global)

Actualización aprobada por el usuario el 17/11/2026: distinguir etapas conforme al [diccionario aprobado](02-propuesta-diccionario.md). El código central está en `src/features/compensaciones/shared/compensacion-estados.ts`; `CompensacionEstado` usa el `StatusBadge` existente. Por aprobar, En revisión, Pago parcial y Pagado conservan significados distintos. Atribuciones: Válida verde y Liberada gris, con explicación de reutilización en tooltip. El dominio evita confundir una corrección con aprobación o pago. La revisión visual por ruta y perfil no se considera completada por las pruebas del banco compartido.

`StatusBadge` (`src/components/shared/status-badge.tsx`) = `Badge type="color" size="sm"`: rectángulo de esquinas suaves (no píldora), **peso normal (sin negrita)**, `whitespace-nowrap`. Tonos:

| Tono            | Significa                    | Palabras permitidas                            |
| --------------- | ---------------------------- | ---------------------------------------------- |
| success (verde) | Terminó bien                 | Pagado, Aprobado, montos de comisión pagable   |
| warning (ámbar) | Falta algo / hay que decidir | Pendiente, Por aprobar, En revisión            |
| error (rojo)    | Terminó mal                  | Rechazado, No cumple                           |
| gray            | Dato neutro o aún no empieza | Canal, tipo de servicio, "Pendiente" sin monto |

Regla de oro: **color solo para estados; gris neutro para datos**. Rojo solo significa rechazo o incumplimiento.

Vocabulario mínimo decidido para Registro Nuevo (modelo para otras pantallas):

- Estado operación: vacío (sin operación) · `Pendiente` · `Pagado`. Cualquier otro texto crudo ("Pendiente comisión", etc.) se muestra como `Pendiente`.
- Aprobación: solo `Por aprobar` · `Aprobado` · `Rechazado`. Nunca "—". Los valores internos NO_ELEGIBLE, REQUIERE_REVISION o nulo se muestran como `Por aprobar`; el motivo va en el tooltip.
- Comisión: monto en badge verde; sin monto, badge gris `Pendiente` (o `No aplica` si fue rechazada).
- Operación: código en texto + tipo de servicio en badge gris; sin operación, badge gris `Pendiente`.
- Canal: badge gris (General, TikTok LIVE, Referido).
- Se eliminó la columna "Estado bono": la columna Comisión ya lo comunica.

Normalización de datos que llegan sucios: el tipo de servicio viene como `Efectivizacion`, `EFECTIVIZACION`, `POS`… sin tildes. Se muestra con `serviceLabel` (mapa de nombres conocidos: Efectivización, POS, Link de pago, Link web, Pago de deuda; si no está, primera letra mayúscula). No tocar el dato en origen cuando pertenece a `/operaciones`.

## 5. Tablas

`src/components/shared/data-table.tsx` tiene opciones nuevas:

- `ColumnDef.align: "right"` (aplica a `th` y `td`) → solo para **cifras** (Monto operado). Badges y textos van a la izquierda.
- `rowAccent` → línea dorada de 2 px a la izquierda al pasar el cursor.
- `density="compact"`, `wrapText`.

Reglas de celdas:

- Nombres: `titleCase` **solo si llegan todo en mayúsculas**; el original queda en `title` (tooltip nativo). No tocar nombres ya bien escritos ni siglas (LIVE).
- Fecha de vencimiento: texto rojo (`text-error-primary`) si faltan menos de 24 h.
- Ninguna columna inventa colores; todo estado pasa por `StatusBadge`.
- Acciones: iconos con tooltip.
- Decisión aprobada el 17/11/2026: scroll dentro de la tabla, altura máxima y cabecera fija. `CompensacionDataTable` aplica estas opciones (60vh y ancho mínimo por columna) sin cambiar los valores predeterminados del `DataTable` global. La revisión visual por ruta sigue pendiente.

## 6. Filtros

- Placeholders reales, sin etiqueta repetida: "DNI", "Nombre Cliente", "Nombre o DNI Colaborador".
- `MonthPicker` con `hideLabel`: el botón muestra `Periodo` en peso normal (color `text-tertiary`) seguido de mes corto y año en el peso del botón: "Periodo nov. 2026". El `aria-label` conserva la forma larga. Lo mismo para "Desde 1 nov. 2026" / "Hasta 30 nov. 2026" (`CompensacionDatePicker hideLabel`).
- Filtro de colaborador por nombre **o** DNI exacto (SQL `127.compensaciones_registro_nuevo_filtros_separados.sql`: parámetros `p_nombre_cliente` y `p_colaborador`; el DNI se compara con `tb_compensacion_colaborador.numero_documento`).
- Evoluciones instaladas solo en desarrollo, tras confirmación del usuario el 17/11/2026: SQL128 aplica documentos exactos en Referidos; SQL129 los aplica solo a filas LLAMADA del lector de eventos. Conservan nombres parciales, permisos y cálculos. SQL129 mantiene las búsquedas anteriores de las otras categorías; no asumir que ya se migraron.
- Tarjetas Erróneas: frontend verificado con Atención al Cliente. SQL130 extiende los dos predicados exactos de SQL129 a Tarjetas; pasó 24 casos sintéticos y reversa con ROLLBACK. Instalado solo en desarrollo tras confirmación explícita y comprobado desde otra conexión de solo lectura. Ver `06-tarjetas-verificacion.md`.
- TikTok Live: usa directamente `ClientesNuevosPage tiktok`; se verificó con Atención al Cliente a 1280/1024 px en ambos temas. Mantiene paleta/columnas y SQL127 instalado, confirmado por metadatos de solo lectura. Su validación identifica la captura faltante y Limpiar usa el estilo primario; no se alteraron requisitos. Ver `06-tiktok-verificacion.md`.
- Los selectores generales de estado comienzan en «Todos los estados»; sus valores enviados al servidor se conservan. El diccionario del paso 02 adapta el texto por dominio sin convertir aprobación en pago. Las tarjetas conservan las métricas de negocio existentes.
- Decisión aprobada el 17/11/2026: consulta mensual en la interfaz, sin «Todo el tiempo» ni «Todos los meses». Los selectores mensuales usan `allowAllMonths={false}`. No se eliminaron capacidades del servidor ni se impuso un periodo mensual a catálogos o consultas de vigencia diaria.
- Búsqueda automática con retardo breve y cancelación al limpiar; Actualizar conserva la consulta manual inmediata. La búsqueda de una operación para adjuntarla o registrarla mantiene su flujo específico.

## 7. Formularios

- Validación al guardar: construir **una oración** con los problemas ("el documento necesita 8 dígitos, el nombre, al menos 3 letras y el Whatsapp, 9 dígitos"), capitalizar y terminar en punto; tono `validation`. Marcar campos con `isInvalid` solo tras el primer intento (`attempted`).
- "El cliente ya existe, revisa el documento." (`validation`, 8 s). Disponible: "El cliente es apto para registrar." (`success`, 3 s).
- Los componentes de formulario siguen siendo los de Untitled UI (`Input`, `Select`, `Button`).

## 8. Modales

- Cabecera: `CompensacionDialogHeader` con `onClose` (X pequeña arriba a la derecha). **Sin botón grande "Cerrar" al pie** en modales solo informativos. Pie (`CompensacionDialogFooter`) solo cuando hay acciones reales (Guardar/Cancelar).
- Modal "Información de…" (`captacion-info-dialog.tsx`), estructura a replicar:
    1. "Qué se paga": lista con divisores (`dl`): Concepto, Tipo (badge verde), Monto, Observación. **Todos los valores con el mismo tamaño `text-sm`**, sin negrita.
    2. "Cómo funciona": 3 pasos numerados, frases cortas.
    3. Nota final en recuadro gris.
    4. Sin "Fuente/Esquema" visible.
- Lenguaje para personas sin experiencia técnica: frases de menos de 20 palabras, sin jerga.

## 9. Lenguaje de interfaz

Español, sentence case, directo. Evitar "por favor", "exitosamente", "simplemente". Etiquetas sin punto final; textos de ayuda con punto.

## 10. Trampas ya encontradas (no repetir)

- Scripts de parche escritos con heredoc pierden las barras invertidas de las regex (`\d`, `\s`, `\p{L}`). Tras parchear, **verificar** y preferir la herramienta Edit.
- Archivos CRLF: normalizar y escribir de vuelta con CRLF.
- Un aviso detrás de un modal de React Aria queda `aria-hidden`: en pruebas usar `getByRole("alert", { hidden: true })`; la salida animada requiere `waitFor`.
- `useAlert` debe llamarse **antes** de cualquier efecto que use `notify`.
- Un `ValidationAlert` cuyo `items` cambia en cada render reinicia el temporizador; usar `useMemo` (ya resuelto en `AlertProvider`).
- `titleCase` aplicado a todo rompe nombres mixtos ("Captación por Revisar", "Cliente LIVE"); solo si todo es mayúscula.
- Prettier reordena clases Tailwind: al editar con `Edit`, leer el archivo antes.
- Los tests antiguos buscan textos viejos ("Por Aprobar", "Estado bono", toasts): actualizarlos, no dejarlos fallar.
- Fallas previas no relacionadas (no son regresión): `cliente-autocompletar`, `liderazgo-page`, `safetypay-meta-page` pueden dar timeout.

## 11. Comandos

```bash
npx tsc --noEmit
npx vitest run src/features/compensaciones/<carpeta>
npx vitest run src/components
npx prettier --write <archivos tocados>
```

Servidor de desarrollo: `npm run dev` → http://localhost:5173. Verificar siempre en el navegador la ruta tocada.

## Adenda aprobada: ranking de Colaborador del Mes (17/11/2026)

El usuario aprobó el dominio `rankingMensual`: `SIN_FUENTE` → Sin fuente (gris), `EN_REVISION` → En revisión (ámbar), `SIN_CANDIDATOS` → Sin candidatos (gris), `LISTO` → Listo para adjudicar (verde). Describe preparación del ranking, no pago ni aprobación. Implementado solo en el bloque administrativo Pancake; elegibilidad conserva el diccionario anterior. Ver [verificación](06-colaborador-mes-verificacion.md).

## Puntualidad y Disciplina: alcance verificado (17/11/2026)

Homologada con Administración: KPI y filtros de dos capas, ocho columnas conservadas, nombres normalizados y cifras alineadas. Limpiar restablece mes de Lima, sede, colaborador, estado y página. Mantiene RPC mensual, filtrado/paginación locales, importes y permisos; no se convirtió el selector en un buscador nuevo. 550 pruebas correctas; variantes personales cubiertas con mocks, sin afirmar revisión visual global. Ver [verificación](06-puntualidad-verificacion.md).


## Actualización de ejecución por el usuario

Lotes paralelos por carpetas, componentes compartidos con propietario único; informes de media página, sin reporte previo mecánico. Prettier/componentes/navegador una vez por lote; tsc y Vitest global de Compensaciones al cerrar. Preguntar producto solo ante estado/columna nuevos. FUENTE_INVALIDA aprobado como Fuente inválida (ámbar), implementado en elegibilidad. El agente puede iniciar sesión en localhost con cuentas dadas por el usuario; nunca guardar credenciales.
