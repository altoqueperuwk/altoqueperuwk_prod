# AGENTS.md — Al Toque Peru

## Archivo histórico

`archivo-historico/` conserva antecedentes y respaldos reubicados. No leer, explorar ni indexar esa carpeta por defecto al continuar el proyecto. Abrir solo un archivo concreto si el usuario lo solicita o una dependencia activa requiere esa referencia exacta. Su contenido no sustituye instrucciones ni decisiones vigentes; no ejecutar SQL o scripts archivados para retomar una tarea. Consultar el contexto activo indicado a continuación.

## Continuidad de Compensaciones

Para retomar Compensaciones en un chat nuevo, comenzar por `refactorizacion_compensaciones/README.md`. Contiene reglas vigentes, mapa técnico, estado y un inventario regenerable de archivos/RPC/funciones SQL. Leer el inventario solo para el área solicitada; los documentos antiguos conservan decisiones históricas que pueden haber sido sustituidas. Preferencia del usuario: sin agentes adicionales por defecto y con lecturas/verificaciones dirigidas.

Pruebas con cambio de usuario: el usuario autorizó al agente a iniciar sesión en el entorno local de desarrollo con las cuentas proporcionadas explícitamente en la conversación. No guardar contraseñas ni copiar credenciales a archivos, informes o mensajes; no buscarlas en otras fuentes. Si falta una cuenta necesaria, documentar el límite de cobertura sin ampliar permisos.

## Backend

Autorización vigente del usuario (18/11/2026): instalar los cambios SQL de la tarea en desarrollo después de prepararlos y verificarlos con ROLLBACK, sin volver a pedir aprobación por cada archivo. Verificar el entorno con la guarda de desarrollo y comprobar cuerpo/ACL tras instalar. Esta autorización no incluye producción ni ejecutar scripts históricos o cambios ajenos a la tarea.

### Regla 1 — DROP FUNCTION después de modificar SQL

Cada vez que se modifique una función SQL en `backend_implementacion/`, incluir al final del archivo:

```sql
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_xxx', 'f_yyy')
ORDER BY n.nspname, p.proname;
```

Usar `IN (...)` solo con las funciones realmente afectadas.

### Regla 2 — Resumen de cambios al actualizar .sql

Al finalizar cambios en archivos `.sql`, entregar resumen con este formato exacto:

```
[nombre_archivo1.sql](ruta/al/archivo1.sql)
- nombre_funcion_1
- nombre_funcion_2
Resumen corto informando cambios de cada función. Si hay ALTER TABLE, DROP COLUMN, DROP FUNCTION, etc., mencionarlo.

[nombre_archivo2.sql](ruta/al/archivo2.sql)
- nombre_funcion_1
Resumen corto informando cambios.
```

Ejemplo:

```
[11.operaciones_asistidas_pos_linkpago.sql](backend/backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql)
- f_post_tb_operacion_asistida
Se agregó ::bigint a COALESCE(p_monto_deposito_cliente, 0) y a 0 en la llamada a f_get_tb_operacion_calculo_comision_servicio, y ::bigint a COALESCE(p_monto_deposito_cliente, 0) en la llamada a f_get_tb_operacion_calculo_comision_banco_ingreso, para corregir type mismatch numeric→bigint.
```

### Regla 3 — ALTER TABLE / DROP COLUMN

- Los cambios estructurales sobre una tabla (`ALTER TABLE`, `DROP COLUMN`) deben escribirse **debajo del script de creación de esa misma tabla**, en el mismo archivo `.sql`.
- No dispersar estos cambios en otros archivos.
- La evolución de la tabla debe quedar trazable en un solo lugar.

### Regla 4 — Orden: tabla → funciones → DROP

Al modificar tabla + funciones:
1. Actualización de la tabla en su archivo
2. Funciones actualizadas
3. Consulta `DROP FUNCTION IF EXISTS ...` al final

---

## Frontend

### Convenciones de código

- **Nombres de archivo**: kebab-case (`data-table.tsx`, `auth-provider.tsx`)
- **Imports React Aria**: prefijo `Aria*` (`import { Button as AriaButton }`)
- **Colores**: tokens semánticos (`text-primary`, `bg-primary`, `border-secondary`). **NUNCA** raw tailwind colors (`text-gray-900`)
- **Componentes visuales**: Untitled UI React (CLI-scaffolded)

### Patrón de módulos administrativos

```
features/sistema/<modulo>/
  <modulo>-page.tsx       → FilterBar + DataTable + Popup + HistoryDrawer
  <modulo>-popup.tsx      → Modal Nuevo/Editar
  <modulo>-history-drawer.tsx → Panel lateral de historial
```

### Componentes compartidos

| Componente | Ruta | Uso |
|-----------|------|-----|
| `FilterBar` | `components/shared/filter-bar.tsx` | Nombre + Estado + Buscar + Limpiar + Nuevo |
| `DataTable` | `components/shared/data-table.tsx` | Tabla con inline estado, paginación, motion |

### DataTable props clave

```tsx
<DataTable
  columns={columns}        // ColumnDef[] sin id ni estado_nombre
  data={paginatedData}
  page={page}
  totalPages={totalPages}
  pageSize={pageSize}
  onPageChange={setPage}
  onPageSizeChange={handlePageSizeChange}
  inlineEstado={{          // opcional, omite en módulo estado
    idEstadoKey: "id_estado",
    onSave: handleSaveEstado,
  }}
  renderActions={(row) => (
    <Button iconLeading={Edit03} onClick={() => handleEdit(row)} />
    <Button iconLeading={ClockRewind} onClick={() => handleHistory(row.id)} />
  )}
/>
```

### Reglas visuales

- Sidebar: fijo 280px, sin colapso, usuario/logout/tema en footer
- Header: solo breadcrumb
- Tema: script inline en `<head>` con key `ui-theme`, `useLayoutEffect` en ThemeProvider
- Motion: `motion/react`, sin `ease` strings, usar `transition={{ duration: 0.2 }}`
- Paginación: "Página X de Y", selector 20/50/100, centrada en footer de tabla
- No mostrar `id` PK como columna visible

### Consistencia visual en Compensaciones

- Usar Llamadas (`/compensaciones/llamadas`) como referencia de limpieza visual y Atenciones (`/compensaciones/atenciones`) como referencia de paneles. La especificación vigente está en `refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/especificacion-visual-atenciones.md`; Asistencia y Calificaciones siguen siendo referencias de componentes: tablas con `density="compact"`, filtros en `toolbar` y celdas `text-xs`.
- Título principal sin subtítulo. Cada KPI, registro inline y filtro usa una franja de título `bg-secondary` con borde inferior visible y un contenido frontal separado; no superponer capas ni usar esquinas compartidas para simular la línea. Captura frecuente inline con Guardar/Cancelar y Borrador si corresponde. Adjuntar abre un popup de archivos; no dejar dropzones en el registro principal.
- Guía reutilizable: skill `compensaciones-ui`, instalada en `C:/Users/Lenovo/.codex/skills/compensaciones-ui/SKILL.md`. Consultar sus patrones al homologar otras opciones del menú; reutilizar componentes y no ampliar capacidades por rol.
- Títulos de KPI y cabeceras: `text-xs font-medium text-tertiary`. Mantener la jerarquía del título principal y de los diálogos. Usar iniciales de palabras principales en mayúscula: «En Seguimiento», «Registrar Cliente Nuevo», «Filtros de Búsqueda»; conectores «de»/«y» en minúscula.
- Estados económicos y operativos conservan claves del servidor y se muestran con el vocabulario aprobado: «En espera», «Elegible», «No cumple», «Estado operación», «Aprobación» y «Comisión»; no inferir estados en el cliente. Las pills deben envolver texto sin invadir columnas.
- Tipo de compensación (decisión del usuario, 18/11/2026): solo existen **Bono (+)** y **Penalidad (−)**, como en el PDF. «Comisión» es el nombre de un concepto de bono y «Descuento» es el efecto en dinero de una penalidad; no se usan como tipos. Las claves del servidor (`BONO`, `COMISION`, `DESCUENTO`) no cambian: se traducen al mostrar con `shared/compensacion-tipo.ts`. Cuando un total del servidor viene separado (bonos y comisiones), se rotula «Bonos» y «Bonos por Comisión». El Dashboard (`/compensaciones/resumen`) es una sola tabla de registros con columna Tipo; no hay resumen agrupado ni tabla aparte de observaciones.
- Acciones de fila: `ButtonUtility`, iconos Untitled UI, `size="xs"`, `color="tertiary"`, tooltip descriptivo y `compensationTableActionClass` de `features/compensaciones/shared/compensacion-table-styles.ts`.
- En tablas de clientes, separar DNI y Cliente en columnas legibles; DNI sin pill de color y sin saltos entre dígitos. Cuando otro módulo agrupe persona/documento por espacio, usar líneas separadas y documento secundario. Cuando una celda incluya fecha y hora, mostrar `dd/mm/yyyy` y la hora debajo, sin coma.
- Guardar (`Save01`), Cancelar (`XClose`) y Limpiar (`XClose`) llevan iconos Untitled UI. Guardar usa `primary`; Cancelar y Limpiar usan `secondary`. No mostrar botón Actualizar en los filtros homologados; la consulta se ejecuta al cambiar filtros o con la acción primaria definida por la ruta. Capturas frecuentes permanecen inline y las filas se ajustan al tamaño real de los datos.
- Confirmaciones de registro/edición: toast de éxito como Operaciones/Bancos. Aprobar/rechazar actúan directamente sin modal ni nota obligatoria, preservando autorización, versión, auditoría y condiciones económicas del servidor; editar abre formulario y eliminar requiere confirmación. Validación de documento en clientes nuevos: automática al completar DNI/CE, con popup para apto/existente, sin habilitar Guardar con resultados antiguos.
- En filtros por periodo mensual, preseleccionar inicio/fin del mes de Lima y sincronizarlos al cambiar Periodo. Como patrón base, usar filtros separados DNI, Nombre Cliente, Nombre o DNI Colaborador, Estado, Desde, Hasta y Periodo; añadir solo campos propios de la ruta y colocar Limpiar al final con color `secondary`. Mantener filtrado y paginación en servidor, sin Tipo Doc. en filtros.

### Stack

React 19 + Vite 8 + Tailwind CSS v4 + Untitled UI React (React Aria) + Framer Motion v12 (motion/react) + Supabase JS + React Router v7
