# B2-01 — Ficha agregada de colaboradores

Fecha: 2026-10-03. Primera entrega parcial de B2; no declara terminada toda la fase ni el rediseño frontend.

## Objetivo

Preparar las tarjetas de Colaboradores con una consulta principal, conservando la identidad operativa `tb_usuario` y los filtros/permisos actuales. No se reemplaza el CRUD ni se crean usuarios o acciones laborales nuevas.

SQL: `21.compensaciones_asignaciones_cuentas_funciones.sql`.

RPC nueva: `f_get_tb_compensacion_colaborador_ficha(bigint, varchar, bigint, bigint, bigint, date, integer, integer)`.

Parámetros y paginación compatibles con la lectura existente: `p_id`, `p_busqueda`, `p_id_estado`, `p_id_sucursal`, `p_id_cargo`, `p_fecha_referencia`, `p_pagina`, `p_tamano_pagina`. Tamaño limitado a 100 por el contrato base.

## Contrato para frontend

```text
version_contrato: B2_01
fecha_referencia
total / pagina / tamano_pagina / total_paginas
permisos_accion
  puede_crear
  datos_bancarios_enmascarados
items[]
  campos de identidad del contrato actual, incluido id_usuario FK
  asignacion: cargo, sede, plan y vigencia existentes
  jornada: modalidad, horas, días, tolerancia, refrigerio, cruce de medianoche
  compensacion
    estado / es_importe_liquidado=false
    id_plan_version / numero_version / vigencia
    sueldo_regla / sueldo_mensual_referencia
    reglas_referencia[]: concepto, unidad, tarifa, configuración y prioridad
    requiere_revision_excepcion
  cuentas_deposito
    datos_enmascarados=true / total / items[] / principal
  permisos_accion
    puede_ver_ficha / puede_ver_compensacion
    puede_editar_ficha / puede_ver_cuentas_completas=false
```

## Reglas de presentación

- `sueldo_mensual_referencia` solamente para una regla de sueldo `FIJO`. En `POR_DIA`, mostrar su tarifa y unidad desde `sueldo_regla`, sin presentarla como sueldo mensual.
- Solamente versiones `PUBLICADA` vigentes en la fecha consultada. Un borrador no alimenta una ficha vigente.
- Estados explícitos: `SIN_ASIGNACION`, `ASIGNACION_INACTIVA`, `SIN_MATRIZ_PUBLICADA`, `SIN_REGLA_SUELDO`, `REFERENCIA_MATRIZ`, `DATOS_RESTRINGIDOS`.
- Sueldo ausente o restringido es `null`, no cero. La UI debe mostrar “Sin configurar” o “Sin acceso”, no inventar importes.
- La selección de sueldo utiliza el mismo orden del motor: especificidad cargo/sede, prioridad y mayor ID de regla. No se fuerza `SUELDO_BASE` sobre otro concepto de sueldo más específico. Comprobado contra la simulación.
- Las demás reglas de referencia se seleccionan por concepto y especificidad. Son **parámetros de referencia**, no una reproducción de todos los eventos, bonos elegibles o importes finalmente calculados por el motor.
- `es_importe_liquidado=false`: no presentar los montos de esta ficha como pagados, devengados ni saldo definitivo. Esos valores pertenecen al contrato de liquidaciones/cierre.
- `requiere_revision_excepcion=true` identifica una excepción aprobada vigente. No aplica un override inexistente ni oculta el bloqueo `EXCEPCION_NO_IMPLEMENTADA` del motor.
- Cuentas activas y vigentes en la fecha de referencia, siempre enmascaradas. No se incluye el titular ni se expone el número completo. `principal=null` si no hay una principal vigente; no se etiqueta otra cuenta como principal automáticamente.

## Seguridad

- Reutiliza la consulta de colaboradores para filtros/paginación y alcance `GLOBAL`, `SEDE` o `PROPIO`. Los filtros no amplían el alcance.
- Sesión operativa activa y permiso `COLABORADORES/CONSULTAR` obligatorios.
- Datos monetarios requieren también `LIQUIDACIONES/CONSULTAR` con alcance compatible con la ficha; el administrador conserva el alcance global del contexto actual. Sin ese permiso, no se consultan las reglas y se devuelve `DATOS_RESTRINGIDOS`, sin importes/configuraciones.
- Permiso de edición se basa en `COLABORADORES/EDITAR`, excluye `PROPIO` y verifica sede actual si corresponde. La fecha histórica consultada no concede edición sobre una sede que ya no corresponde al usuario.
- Las capacidades son señales para la UI. El backend de cada acción continúa validando su payload, estado y restricciones; no prometen que cualquier modificación vaya a ser aceptada.
- Cuentas completas siguen en el flujo específico existente, con su validación de permisos. Esta RPC no ofrece un parámetro para desactivar la máscara.
- `SECURITY DEFINER`, `search_path=public,auth`; EXECUTE revocado de PUBLIC/anon y concedido a authenticated. No se amplían permisos de otras RPC ni se modifica `tb_usuario`.

## Aplicación reproducible

[aplicar-b2-01.cjs](scripts/aplicar-b2-01.cjs) compila exclusivamente la nueva función y sus ACL; exige desarrollo, genera respaldo y reversión antes del DDL, y termina en ROLLBACK si fallan las pruebas. No reejecuta todo el archivo 21.

```powershell
node refactorizacion_compensaciones/scripts/aplicar-b2-01.cjs <ruta_pg>
node refactorizacion_compensaciones/scripts/aplicar-b2-01.cjs <ruta_pg> --apply-development
node refactorizacion_compensaciones/scripts/validar-base.cjs <ruta_pg>
```

El script admite una función inexistente, la definición actual idéntica o el hash conocido de la primera entrega B2-01 de este mismo desarrollo. Ante una definición ajena, se detiene. Usa JIT desactivado solamente en la transacción de prueba, no en el servidor ni en la función productiva.

[pruebas-b2-01.cjs](scripts/pruebas-b2-01.cjs) incluye regresión B02 más filtros, paginación, borradores, elección de regla específica, coherencia del sueldo con motor, tarifa diaria, excepción vigente, máscaras, vencimiento de cuentas, permisos y aislamiento por sede/propio y por alcance financiero.

Los fixtures, permisos temporales y claims se revierten; no se alteran los usuarios ni sus credenciales. Los reportes no guardan identidades/credenciales de usuarios reales. Las secuencias de tablas/historiales pueden consumir valores aunque las filas se reviertan; no se reinician.

## Migración futura

1. Obtener autorización explícita y respaldo **del destino productivo**. Confirmar los SQL 17–20 y dependencias de 21 existentes.
2. Comparar el inventario: si la función ya existe con otra firma/cuerpo, detener y revisar. No sobrescribirla por su nombre.
3. Crear/reemplazar únicamente esta definición y aplicar REVOKE/GRANT dentro de una transacción. No hay `ALTER TABLE` ni cambios de firmas de RPC anteriores.
4. Probar filtros/permisos en ensayo, incluyendo un usuario con acceso a colaboradores pero sin acceso financiero y otro con alcances distintos por recurso.
5. Conectar frontend durante F1/F2 mediante un adaptador de este DTO. No eliminar la RPC anterior hasta validar consumidores; este bloque no cambia los servicios frontend.
6. Guardar resultado y hashes del destino. Para revertir, restaurar la función/ACL del respaldo productivo o eliminar únicamente la nueva firma si no tiene consumidores. No usar `CASCADE`.

Los rollback de desarrollo no son scripts universales de producción. El primero elimina la fachada nueva; el segundo restaura su versión inicial, no deshace todo B2-01. Respetar el orden y comprobar cambios posteriores.

## Pendientes B2

- Consumidor/adaptador frontend y tarjetas visuales.
- Historial laboral y acciones de renuncia/inactivación presentadas en un flujo simple.
- Cabecera, estados separados, historial y resolución por lote en Asistencia.
- Resumen operativo agregado con metas y pendientes navegables.
- Rendimiento con volumen real y validación del conjunto de esos contratos.

## Estado y evidencia

**Aplicado y confirmado exclusivamente en desarrollo.** Frontend y producción no se modifican en esta entrega.

- [Ensayo inicial](ejecuciones/B2-01-2026-10-03T14-40-52-401Z/resultado.json): 57 comprobaciones, ROLLBACK.
- [Primera aplicación](ejecuciones/B2-01-2026-10-03T14-43-49-742Z/resultado.json): 61 comprobaciones, COMMIT. Añadió la separación de permisos financieros. [Rollback de todo B2-01](ejecuciones/B2-01-2026-10-03T14-43-49-742Z/rollback.sql), sujeto a comprobar consumidores.
- [Aplicación final](ejecuciones/B2-01-2026-10-03T14-47-12-354Z/resultado.json): **63 comprobaciones aprobadas**, COMMIT. Ajustó la selección de sueldo al mismo orden del motor y agregó advertencia de excepción vigente. [Respaldo de la primera definición](ejecuciones/B2-01-2026-10-03T14-47-12-354Z/baseline.json) y [reversión de ese ajuste](ejecuciones/B2-01-2026-10-03T14-47-12-354Z/rollback.sql).
- [Diagnóstico posterior](ejecuciones/B0-2026-10-03T14-50-13-053Z/resultado.json): **47 consultas, cero errores y cero advertencias**; 141 funciones inventariadas.
- Consulta independiente posterior `READ ONLY`: cero colaboradores, asignaciones, cuentas de pago, excepciones, jornadas, periodos, liquidaciones y cierres. No quedaron fixtures.

No se publicó una matriz ni se generó un pago/cierre. Los importes de ejemplo usados en las pruebas no se ingresaron a fichas reales. No se ejecutó `npm run build`.
