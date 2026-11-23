# Administración — Bloque 3: Registros y Bonos

04/11/2026, Lima. Implementación instalada exclusivamente en desarrollo. Producción pendiente.

## Entrega

El detalle de evidencia incorpora **Revisión Administrativa**: consulta autorizada de fuentes, estado y motivo de bloqueo. La decisión requiere un comentario de al menos diez caracteres; el servidor revalida permisos, independencia, estado, versión y operación. El contexto se solicita al abrir el detalle, sin una consulta adicional por cada fila.

Las acciones de aprobar/rechazar de Llamadas, Tarjetas y Calificaciones abren ese detalle para Administración. No aprueban instantáneamente desde el icono. Carga/error impiden decidir; el reintento consulta un contexto actualizado y las respuestas tardías de otro expediente se descartan. Guardados duplicados se bloquean en la interfaz y se vuelven a comprobar en servidor.

La fuente operativa y sus referencias se mantienen bloqueadas durante la decisión versionada. Un cambio de operación o el cobro/reversa de comisión invalida la versión abierta. Los flujos especializados conservan sus propias validaciones; no se cambian importes ni reglas por presentar el panel.

## Tratamiento por Opción

| Opción | Tratamiento administrativo |
| --- | --- |
| Registro de Clientes | Conserva motor de primera operación pagada en siete días; no habilita aprobación manual alternativa. |
| TikTok Live | Seguimiento automático con evidencia de registro. No se convierte en premio manual. |
| Calificaciones | Vinculación del mismo cliente; Efectivización pagada o Pago Deuda final con comisión cobrada. Requisitos de estrellas y validez conservados. |
| SafetyPay | Operaciones reales del panel de sede; revisión especializada de meta/chats. No se aplican cuotas de mensajes retiradas del alcance. |
| Referidos | Revisión especializada: primera operación elegible, conversación, atribución y snapshots. Conserva reglas del porcentaje y reversión. |
| Llamadas | Revisión independiente; sustento ausente bloquea aprobación y explica el motivo. |
| Tarjetas Erróneas | Conserva sustento, trazabilidad y revisión independiente. |
| Propuesta de Innovación | Aprobar propuesta mantiene importe cero; la implementación se confirma por su flujo especializado versionado. |
| Marketing | Capturas y revisión especializada de campañas, recuperación y alertas; evidencia y atribución existentes, sin API social ficticia. |

Las nueve opciones reutilizan sus capturas y motores de los bloques anteriores. Esta entrega refuerza revisión y permisos, sin construir formularios económicos duplicados.

## Servidor

Archivo: `backend/backend_implementacion/96.compensaciones_administracion_registros_revision.sql`, posterior a SQL95.

| Función | Cambio |
| --- | --- |
| `f_private_compensacion_contexto` | Permiso exacto de módulos de evidencia/bonos para Administración sin flag superadmin. Catálogo mínimo accesible desde capturas asignadas. |
| `f_private_compensacion_evento_validar_alcance` | Revalida permiso específico, independencia, automatismos y protección de periodos/sueldos, incluso para RPC anteriores. |
| `f_private_compensacion_administracion_revision` | Contexto privado, fuentes, capacidades y huella del expediente; sin salarios, cuentas ni credenciales. |
| `f_get_compensacion_administracion_revision` | Consulta autenticada exclusiva de Administración. |
| `f_post_compensacion_administracion_revision` | Motivo, versión, bloqueos y delegación al flujo de negocio correspondiente. |
| `f_post_tb_compensacion_evento_resolver` | Comprobación final de operación elegible del mismo DNI para Calificaciones. |

No hay tablas nuevas, ALTER TABLE ni DROP ejecutado. La consulta DROP final es informativa y enumera solo las seis funciones afectadas. No se cambiaron permisos reales, tarifas, equipos, expedientes ni decisiones económicas reales.

Proyecto de desarrollo: `ouehhtlrcvcixurgonrb`. SHA256: `729c4569ecc0f32d64e3f65669bd0e57d948f8ce8d3076862405dffffebf0a95`.

## Verificación de Backend

Evidencia: [resultado de instalación](../ejecuciones/administracion-bloque-3-sql96-2026-11-04T11-23-44-018Z/resultado.json).

Ocho grupos de pruebas transaccionales aprobados antes de instalar:

1. Exclusión de roles no administrativos y aprobación bloqueada sin sustento.
2. Autor, beneficiario y responsable no pueden autoaprobar, incluidas RPC genéricas.
3. Acceso conjunto de Evidencias permite consultar, sin conceder decisiones de otra opción.
4. Versiones obsoletas y doble decisión rechazadas; una sola revisión auditada.
5. TikTok automático no admite aprobación manual alternativa.
6. Pago Deuda pendiente de comisión no habilita Calificaciones; cobro y reversa cambian la versión y elegibilidad.
7. Innovación aprobada conserva importe cero hasta implementación.
8. Periodos aprobados bloquean observar/anular desde RPC anteriores.

Usuarios, operaciones, caja, referencias, permisos y expedientes sintéticos se revirtieron antes de instalar funciones. El ejecutor verifica el hash de permisos y ausencia de sus eventos de prueba tras rollback.

## Pruebas de Frontend

Regresión de Compensaciones: 1144 pruebas aprobadas, 14 omitidas, cero fallidas. TypeScript y build Vite aprobados; se conserva el aviso de tamaño del bundle existente. La retirada de un nombre accesible duplicado se verifica además con 32 pruebas dirigidas de revisión, Innovación y acciones aprobadas.

Los archivos `frontend-vitest.json` y `frontend-targeted-vitest.json` en la carpeta de ejecución conservan los resultados. Los contratos de pruebas anteriores se actualizaron para exigir el servicio administrativo versionado; no se flexibilizó el control del servidor.

## DOM y Capturas

DOM con sesión `administrador`: llamada de octubre sin sustento muestra el bloqueo y no ofrece Aprobar; solo permite una decisión independiente compatible con el estado. La apertura desde icono no cambia el expediente.

Temas claro/oscuro y detalle a 390×844 comprobados. Documento de 390 px, diálogo de 366 px dentro del viewport. Tema y ancho originales restaurados. Capturas en la carpeta del resultado SQL96; no se registraron ni aprobaron datos reales durante la revisión.

## Límites y Siguiente Entrega

- La fuente auténtica de Pancake aún no está disponible; no se declara integración ni adjudicación mensual real.
- Los bonos automáticos se alimentan de las fuentes existentes. No se reconstruyen hechos faltantes por inferencia.
- La revisión visual representativa no sustituye la aceptación funcional de cada opción con sus responsables.
- Bloque 4: Incidencias y Auditoría. Bloque 5: Sueldos y Cierre. No se ejecutan como parte del bloque 3.
