# 05 · Backend

**No hay SQL previsto para Facturación.** Los diez conceptos ya están en el catálogo del rol 5 y todas las decisiones se resuelven en frontend.

## Verificaciones de solo lectura (las hace el carril A, sin escribir en la base)

1. ¿Qué estados devuelve el servicio de Auditoría de Pagos y cómo trata `LIQUIDADO` frente a `APROBADO`? (insumo de A2)
2. ¿Los registros liquidados llegan con un campo que permita la marca "Liquidación"? Si no llega, se pide un ticket.

## Cuándo se abre un ticket SQL

Solo si una verificación demuestra que el front no puede resolver algo sin el servidor. Reglas:

- Archivo numerado nuevo (siguiente libre: **139**); cuerpo en `backend/backend_implementacion/`.
- Solo desarrollo. Prueba con `BEGIN … ROLLBACK`; `--apply` solo con confirmación del usuario. Usar el helper `refactorizacion_compensaciones/scripts/db-development.cjs` (tiene el candado de desarrollo).
- No cambiar permisos, tarifas ni facultades. No tocar `/operaciones/*` ni sus funciones.
- Mantener el contrato de las RPC existentes; agregar claves nuevas solo si no rompen a otros perfiles.

## Aprendizaje del 139 descartado

El intento de agregar `origen_regla` y `valida` desde el servidor se revirtió: la regla y el validador viven en `shared/compensacion-origen.ts` y no necesitan servidor.
