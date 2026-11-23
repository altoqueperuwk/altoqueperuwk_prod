# Cierre Mensual

Actualizado: 02/11/2026. **Plan de implementación pendiente; no acredita despliegue ni cambios ejecutados.**

[Índice vigente](README.md) · [Contrato transversal](00-contrato-transversal.md) · [Planes por rol](roles/README.md)

## Destino Vigente

**Proceso salarial administrativo; distinto del cierre bancario diario.**

Cerrar solo con datos y decisiones válidos; snapshot y reapertura/ajuste con motivo. No asumir job instalado ni ejecutar un cierre durante consultas. Archivo independiente queda fuera de esta etapa.

## Trabajo de Implementación

1. Leer el [catálogo de menú y cards](28-menu-y-accesos.md) y el [plan de cada rol](roles/README.md) afectado; no reutilizar su lista de menú anterior como permiso vigente.
2. Contrastar componentes, servicios, firmas RPC y estado instalado antes de cambiar. Reutilizar fuentes operativas; crear solo la información que falta.
3. Implementar nombre transversal, permiso/ámbito y destino compartido entre menú y card. Las rutas técnicas exactas o alias se decidirán sin romper enlaces ni evidencias.
4. Aplicar [contrato común](00-contrato-transversal.md), [caso compartido](26-opciones-especificas-e-incidencias.md) y [responsabilidades por concepto](27-matriz-conceptos-y-responsables.md).
5. Comprobar consultas de lectura, paginación, evidencia privada, idempotencia de mutaciones y revisión competente. Homologar Untitled UI conservando datos y reglas.

## Criterios de Salida

- [ ] Cumple la decisión de mantener/integrar/retirar del menú, sin eliminar datos históricos.
- [ ] Permisos negativos por URL, RPC, exportación y evidencia; sin autoaprobación ni ampliación por card.
- [ ] Misma fuente y caso desde tabla, card, menú y revisión; sin doble premio/descuento.
- [ ] Condiciones económicas pendientes identificadas; ningún resultado inventado para declarar cierre.
- [ ] UI compacta, accesible, responsive y con estados de error/carga/vacío; pruebas de dominio proporcionales.
- [ ] Registrar alcance de lo preparado, instalado y verificado por ambiente. Este plan no acredita ejecución.

## Antecedente Técnico

El [plan anterior](antecedentes-20261031/14-cierre-mensual.md) conserva inventario de componentes/RPC y evidencias con su fecha. Es un antecedente para localizar código, **no autoridad para recuperar reglas o navegación sustituidas**. Si su inferencia difiere del Excel y del contrato actual, no aplicarla sin confirmación.
