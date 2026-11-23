# 05 · Carril de backend (B)

Un solo agente de backend, para que la numeración SQL y las pruebas no colisionen. **Siguiente número libre: 132.** El backend se toca **solo con ticket** y **solo si el frontend no puede resolverlo con lo que ya devuelve el servidor**.

## 1. Principio

La refactorización es de presentación. Un cambio de backend es la excepción y debe cumplir las tres condiciones:

1. No cambia reglas de negocio, tarifas, cálculos ni permisos.
2. No rompe el contrato RPC actual (misma firma o sobrecarga nueva; nunca renombrar ni borrar columnas de salida usadas).
3. Mejora algo que el estándar necesita y que el cliente no puede hacer (búsqueda, normalización, paginación, vocabulario).

## 2. Reglas SQL (AGENTS.md y evidencia del proyecto)

- Archivo nuevo `backend/backend_implementacion/13x.compensaciones_<tema>.sql`, comienza con `BEGIN;`, termina con `COMMIT;` y un `SELECT 'DROP FUNCTION IF EXISTS …'` informativo con solo las funciones afectadas.
- `SECURITY DEFINER`, `SET search_path=pg_catalog,public`, mismas ACL que la versión anterior (`REVOKE ALL … FROM PUBLIC,anon` y `GRANT EXECUTE … TO authenticated` cuando corresponda). Antes de reemplazar una función repetida, leer su **definición y ACL vigentes** (puede haber varias versiones en archivos distintos).
- Autorización por la compuerta de contexto de Compensaciones (`f_private_compensacion_contexto` o la usada por la función), nunca confiar en parámetros del cliente.
- Solo **desarrollo**, con las herramientas `pg` de una carpeta temporal y la guarda de identidad de `refactorizacion_compensaciones/scripts/db-development.cjs`. Flujo: instalar dentro de transacción, probar, `ROLLBACK`; con `--apply` solo tras confirmar con el usuario.
- Pruebas con **ROLLBACK** como los ATC y Jefe reales de desarrollo; no dejar datos de prueba (excepto los fixtures de Ivonne, que no se tocan).
- Notificar `NOTIFY pgrst,'reload schema'` si cambia una firma.
- Resumen al terminar: formato exacto de AGENTS.md (archivo, funciones, cambios; mencionar ALTER/DROP).
- **Nada de `/operaciones/*`.**

## 3. Tickets candidatos (a confirmar con los inventarios de Ola 0)

| # | Ticket | Carril que lo pide | Alcance | Prioridad |
| --- | --- | --- | --- | --- |
| B1 | Vocabulario de estados en tarjetas/filtros de Registro Nuevo | C1 | Si el front puede mapear claves a etiquetas, **no hay ticket**. Solo si el RPC devuelve etiquetas en texto: devolver claves estables además de la etiqueta. | Baja |
| B2 | Búsqueda por **nombre o DNI** de colaborador en los listados que aún no la tienen | C5, C6, C7 | Patrón SQL127–131: coincidencia parcial por nombre **o** igualdad exacta de `numero_documento`. Ya hecho: Registro Nuevo, Referidos, Llamadas, Tarjetas, Incidencias del equipo. Revisar Calificaciones, Chats por DNI, SafetyPay, Colaboradores, Asistencia. | Media |
| B3 | Normalización de `tipo_servicio` en salidas de lectura de Compensaciones | C1, C2, C7 | Devolver también `servicio_etiqueta` normalizada **sin tocar `tb_operacion_proceso`**; el front ya normaliza con `serviceLabel`, así que es opcional. | Baja |
| B4 | **Uniforme e Indisciplina del Jefe** (SQL110 bloquea; SQL126 sin instalar) | C7 | **Bloqueado por decisión D3.** No tocar hasta que el usuario decida. | — |
| B5 | Paginación/filtros del lado del servidor donde el front filtre en memoria | todos | Solo si el inventario encuentra listas completas filtradas en cliente. | Media |
| B6 | Totales para KPI que hoy se calculan en el cliente | C1, C5 | Los KPI deben salir del servidor (no sumar páginas en el cliente). Ticket por RPC afectada. | Media |
| B7 | Limpieza de sobrecargas/funciones SQL obsoletas | B | Listar funciones sin consumidores (`04-inventario-generado.md` + grep de `.rpc(`). **Solo informe**: no borrar nada sin aprobación. | Baja |

El orquestador añade aquí los tickets que salgan de los inventarios y marca cada uno **aprobado / descartado** con el usuario antes de que B lo ejecute.

## 4. Flujo de un ticket

1. Orquestador lo describe: función(es), motivo, contrato esperado, perfiles afectados.
2. B lee definición y ACL vigentes y propone el SQL.
3. Prueba con rollback (ATC, Jefe, Administrador, un perfil no autorizado) y regresión de las funciones vecinas.
4. Informa al orquestador; `--apply` en desarrollo lo ejecuta B tras ROLLBACK exitoso, sin pedir aprobación (producción: nunca).
5. Instala solo en desarrollo; verifica cuerpo y ACL **después** del COMMIT.
6. Actualiza el carril solicitante con el nuevo contrato (campos añadidos, nada eliminado).
7. Registra en `informes/backend.md` y en el seguimiento.

## 5. Qué NO es un ticket de backend

Cambiar montos, porcentajes, tolerancias, plazos de 168 h, topes de S/ 400, tramos 30/60/90, permisos por perfil, estados del flujo de aprobación o períodos. Cualquier cosa así se **detiene y se consulta al usuario**.
