# B02 — Prorrateo y asistencia virtual

Fecha: 2026-10-03. Estado: **aplicado en desarrollo**, sin despliegue en producción.

## Cambios reales

### Archivo 30 — Motor

- Nuevo helper `f_private_compensacion_dias_laborables(date, date, smallint[])`: cuenta fechas programadas por días ISO de la jornada. Usa timestamps sin zona para que el calendario no cambie con la zona horaria de sesión. `SECURITY DEFINER`, `search_path=pg_catalog`, sin ejecución para `PUBLIC`, `anon` ni `authenticated`.
- `f_private_compensacion_liquidacion_simular(bigint, bigint)` acepta `DIAS_LABORABLES` para sueldo `FIJO`.
- Fórmula beta: `sueldo mensual / días programados del mes × días pagables programados del tramo`.
- Pagables presenciales: `COMPLETO`, `JUSTIFICADO`, `VACACIONES`, `LICENCIA`, únicamente en días del calendario asignado. `AUSENTE` queda registrado pero no suma sueldo; una jornada sin registro bloquea el cálculo.
- El denominador es el mes completo bajo la jornada de ese tramo, no solo los días desde el ingreso. Así se prorratean altas/cese sin pagar un mes completo por un tramo parcial.
- Una marcación dominical fuera de calendario no infla el sueldo ni sustituye una jornada programada ausente del registro.
- Se agregan métricas de calendario/pagables al resultado y al origen del detalle, sin alterar firmas RPC.
- Se conservan los modos anteriores `DIAS_CALENDARIO` y `DIAS_PAGABLES`. No se cambia automáticamente una regla publicada a otro modo.
- Virtual `ASISTENTE_VIRTUAL_PAGOS`: días pagables derivados del calendario, no del huellero; sin bloqueo por jornadas faltantes y sin cargos automáticos por minutos de asistencia. No genera marcaciones ficticias ni atribuye horas extra ficticias.

El sueldo part-time procede de su regla configurada. No se divide automáticamente a la mitad por usar un turno de cuatro horas. El refrigerio confirmado de una hora no se modifica.

### Archivo 25 — Huellero

`f_private_asistencia_consolidar_carga(bigint, bigint)` excluye asignaciones con el cargo virtual. Antes podía crear jornadas `AUSENTE` para un perfil que el cliente confirmó que no marca. No elimina ni modifica registros virtuales anteriores.

### Archivo 17 — Configuración del borrador

- Las referencias fuente de las ocho reglas de sueldo en las semillas ahora indican ESQUEMA 12; los montos no cambian.
- Nuevo bloque aislado `DO $refactor_b02_prorrateo$`: actualiza siete reglas de sueldo presencial a `DIAS_LABORABLES`, con marca `inferencia_beta=B02_DIAS_LABORABLES`.
- Alcance: `PLAN_COMPENSACIONES_GENERAL`, versión 1 en `BORRADOR`, concepto `SUELDO_BASE`, tipo `FIJO`, cargos enumerados, fuente ESQUEMA 12 y modo anterior calendario.
- No afecta otra versión/plan, una matriz publicada/retirada ni una versión usada en tramos de liquidación.
- Virtual conserva S/1,500 y `DIAS_CALENDARIO`; no se modifica ningún bono en este bloque.
- Es idempotente. En una instalación nueva admite que las tablas del archivo 19 todavía no existan.
- En una base existente se ejecuta **solo el bloque aislado**, después del motor actualizado. No reejecutar las semillas completas para este refactor.

No se ejecutó `ALTER TABLE`, `DROP COLUMN` ni un DROP de funciones. No se modificó `tb_usuario`, ni código del frontend, ni los SQL ajenos a Compensaciones.

## Inferencia y límites

El prorrateo por calendario laboral es la decisión beta del levantamiento, **no un mandato legal ni una nueva confirmación del cliente**. No cambia el sueldo mensual de un mes completamente pagable.

Este bloque no implementa todavía exclusión automática de feriados, sobretiempo 25%/35%, vacaciones especiales, ni excepciones salariales individuales. El calendario actual usa `dias_semana`; estos pendientes deben cerrarse antes de declarar B1 completo. Tampoco se cambia el descanso virtual jueves ni se infiere un calendario adicional distinto al asignado.

No se publicaron reglas ni se abrieron periodos automáticamente. El encargado sigue controlando la publicación y la ficha de los colaboradores.

## Pruebas y evidencias

- [Diagnóstico base](scripts/validar-base.cjs): ejecuta los scripts SQL existentes en `READ ONLY`, registra las 47 consultas y contratos, sin guardar PII.
- [Despliegue B02](scripts/aplicar-b02.cjs): verifica el baseline de funciones, respalda definiciones/ACL y configuración de sueldo, compila selectivamente, ejecuta pruebas y valida integridad antes del `COMMIT`.
- [Casos funcionales](scripts/pruebas-b02.cjs): calendarios, zona horaria, ausencias, justificados, falta de registro, domingo, alta/cese, turnos part-time, virtual sin huellero, ausencia de descuento virtual y compatibilidad calendario.

Los fixtures usan identidad laboral ficticia en las tablas de Compensaciones y referencian un usuario existente sin modificarlo. Se crean dentro de un `SAVEPOINT` y se revierten antes del `COMMIT`. Los IDs son negativos para no avanzar identidades de las filas ficticias; las pruebas tampoco dejaron filas en sus historiales. La lectura del huellero sobre el virtual no insertó jornadas.

Ejecuciones conservadas:

1. [Ensayo revertido](ejecuciones/B02-2026-10-03T13-34-43-248Z/resultado.json): 30 comprobaciones, sin persistencia.
2. [Primer despliegue](ejecuciones/B02-2026-10-03T13-36-54-505Z/resultado.json): 31 comprobaciones, siete configuraciones actualizadas. El diagnóstico posterior detectó que el helper nuevo no declaraba `SECURITY DEFINER`, exigencia del validador existente.
3. [Ajuste y repetición](ejecuciones/B02-2026-10-03T13-38-42-591Z/resultado.json): 32 comprobaciones; helper corregido, ninguna configuración adicional modificada y validación integral sin errores antes de confirmar.
4. [Diagnóstico final](ejecuciones/B0-2026-10-03T13-40-25-411Z/resultado.json): 47 consultas; cero errores y advertencias.

Los importes de los fixtures (por ejemplo, sueldo S/1,200) son números de prueba, no nuevas configuraciones del cliente. Esta validación no cubre todavía el recorrido autenticado de aprobar/pagar/cerrar.

## Ejecución futura en desarrollo

Requiere Node y el módulo `pg` fuera o dentro del entorno de herramientas. No agrega dependencias del frontend ni requiere `npm run build`.

```powershell
# Ensayo: compila y prueba dentro de una transacción que se revierte.
node refactorizacion_compensaciones/scripts/aplicar-b02.cjs <ruta_pg>

# Aplicar solo en desarrollo, con validación previa al COMMIT.
node refactorizacion_compensaciones/scripts/aplicar-b02.cjs <ruta_pg> --apply-development

# Diagnóstico integral de solo lectura.
node refactorizacion_compensaciones/scripts/validar-base.cjs <ruta_pg>
```

Los scripts exigen `DATABASE_ENVIRONMENT=development` en `.env.example`. No aceptan un modo de producción. El ensayo necesita acceso de escritura dentro de una transacción reversible; no es un diagnóstico `READ ONLY`.

## Migración a producción, pendiente de autorización

Prerrequisitos: tablas de Compensaciones y RPC vigentes; B01 aplicado; roles `anon`/`authenticated`; respaldo propio del destino; diferencias de funciones revisadas. No trasladar los IDs de configuración ni el respaldo de desarrollo a producción.

Orden selectivo dentro de una transacción:

1. Archivo 30: crear helper de calendario y revocar acceso API.
2. Archivo 30: reemplazar el simulador.
3. Archivo 25: reemplazar consolidación con exclusión virtual.
4. Archivo 17: bloque `refactor_b02_prorrateo`, únicamente si hay un borrador beta elegible. Un resultado de cero reglas actualizadas puede ser correcto si la matriz ya está publicada; no forzar la actualización de esa matriz.
5. Verificar permisos, firmas, diagnósticos, fórmula y hashes; confirmar o revertir la transacción.

Para una matriz productiva publicada que necesite el nuevo prorrateo, crear una nueva versión con vigencia explícita mediante el flujo existente. No alterar retroactivamente la versión publicada ni recalcular cierres.

## Reversión en desarrollo

Para deshacer B02 completo se conserva el [rollback del primer despliegue](ejecuciones/B02-2026-10-03T13-36-54-505Z/rollback.sql): restaura las funciones y configuraciones anteriores, y retira el helper nuevo sin `CASCADE`.

El [rollback de la corrección](ejecuciones/B02-2026-10-03T13-38-42-591Z/rollback.sql) vuelve a la primera variante de B02 y al hallazgo de `SECURITY DEFINER`; **no usarlo como reversión completa ni como estado final válido**.

Cualquier rollback posterior debe comparar contra el estado vigente para no sobrescribir cambios nuevos. No hubo recalculación de jornadas/liquidaciones ni snapshots existentes.
