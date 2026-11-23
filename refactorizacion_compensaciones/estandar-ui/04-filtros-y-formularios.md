# 04 · Filtros, periodo y formularios

Lee primero `00-contexto-maestro.md` (secciones 6, 7 y 10).

## Objetivo

Filtros y formularios con las mismas etiquetas, placeholders y validación en todas las rutas.

## Tareas

1. **Barra de filtros estándar.** Crear (o ajustar `src/components/shared/filter-bar.tsx` si encaja; hoy está pensado para catálogos con "Nuevo") un componente `CompensacionFiltros` con:
   - Título "Filtros de Búsqueda" (como en Registro Nuevo).
   - Slots para inputs de texto con placeholder real, `Select` de estado, `CompensacionDatePicker` (Desde / Hasta), `MonthPicker` (Periodo) y botón "Limpiar".
   - Comportamiento: filtra al escribir con retardo corto, sin botón "Buscar" salvo que la consulta sea costosa.
2. **Placeholders:** texto concreto, sin repetir la etiqueta ("Nombre o DNI Colaborador", "Nombre Cliente", "DNI"). Los selects de estado empiezan en "Todos los estados".
3. **Periodo:** usar `MonthPicker hideLabel label="Periodo" allowAllMonths={false}`; resultado visible "Periodo nov. 2026", con "Periodo" en peso normal. Mantener el mes actual (hora de Lima) como valor inicial.
4. **Búsqueda por nombre o DNI** en filtros de colaborador: si la pantalla filtra en SQL, seguir el patrón de `backend/backend_implementacion/127.compensaciones_registro_nuevo_filtros_separados.sql` (coincidencia parcial por nombre **o** igualdad exacta de `numero_documento`). Cualquier SQL nuevo: archivo numerado nuevo en `backend/backend_implementacion/`, probado con script de instalación + reversa en la base de **desarrollo** (transacción con rollback; `--apply` solo al confirmar), nunca producción.
5. **Formularios.** Aplicar el patrón de `cliente-nuevo-form.tsx`:
   - Al guardar, juntar los problemas en **una oración** y notificar tono `validation` (ver `01-avisos.md`).
   - `isInvalid` en campos solo tras el primer intento.
   - Normalizar entradas (solo dígitos en documentos y celulares, longitud máxima).
   - Evitar doble envío (`lock` ref) y deshabilitar mientras guarda.
   - Mensajes de disponibilidad/duplicado como avisos, no como cajas.
6. **Pruebas:** tests de la oración de validación (varios problemas a la vez → una sola oración con comas y "y") y del placeholder/periodo mostrado.

## Criterios de aceptación

- Misma estructura de filtros en cada pantalla migrada.
- Ningún mensaje de validación en forma de lista.
- Filtro de colaborador encuentra por nombre y por DNI.

## No hacer

No cambiar reglas de negocio ni permisos. No ejecutar SQL en producción. Si falta una función SQL (p. ej. `126` para Uniforme/Indisciplina de Jefe, bloqueada hoy por `110`), solo documentar el bloqueo.
