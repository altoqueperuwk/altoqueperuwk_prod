# Registro de Clientes

Actualizado: 02/11/2026. **Plan de implementación pendiente; no acredita despliegue ni cambios ejecutados.**

[Índice vigente](README.md) · [Contrato transversal](00-contrato-transversal.md) · [Planes por rol](roles/README.md)

## Flujo Objetivo

Captura cliente nuevo y sigue operación pagada dentro del plazo; sin duplicar maestro ni atribuir al gestor bancario el captador. Pago Deuda solo al completar comisión.

Definición completa: [C08 — Registro Nuevo y Efectivización](27-matriz-conceptos-y-responsables.md#c08). Registro: Colaborador registra cliente; sistema sigue la operación. Revisión: Jefe no implicado; Administrador si afecta al jefe o beneficia al revisor.

Conservar operación, cliente y evidencia como fuentes. La [card](25-centro-de-trabajo.md) y el menú abren la misma página. Aplicar tarifas por cargo y reversas sin duplicar pagos; consultas no escriben ni consolidan un beneficio sin condiciones válidas.

## Verificación

- [ ] Identidad/atribución y novedad real; permisos de sesión/ámbito.
- [ ] Operación válida, límite temporal, pago final, reversa, edición y duplicados cuando correspondan.
- [ ] Evidencia requerida y decisión independiente; pendiente no equivale a pago.
- [ ] Datos originales e historial preservados; no reconstrucción de eventos con datos ficticios.
- [ ] Pendiente específico resuelto o efecto dependiente mantenido en revisión: Atribución por cargo, reversas y solapamiento con TikTok/Referido.
