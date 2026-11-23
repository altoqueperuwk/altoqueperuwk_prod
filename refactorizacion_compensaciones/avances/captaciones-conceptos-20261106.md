# Captaciones: comisiones por concepto

## Resultado

| Opción | Condición | Comisión ATC vigente |
| --- | --- | --- |
| Registro de Nuevos Clientes | Cliente nuevo del usuario; primera operación final pagada dentro de 168 horas | S/ 0.70 |
| TikTok Live | Alta LIVE con evidencia y condiciones propias cumplidas | S/ 0.70 |
| Referidos | Declaración de cliente nuevo o antiguo; coincide DNI, banco, monto y efectivización pagada al 1% dentro de 168 horas posteriores al registro | 0.40% del monto |

Las tarifas se leen de las reglas vigentes. Un cliente nuevo de TikTok aparece en Registro con Canal TikTok; cada pantalla muestra solamente su comisión. Si se aprueban ambos conceptos, Sueldos recibe dos líneas por S/0.70. Registro nunca muestra S/1.40 por ese cliente. La aprobación y el rechazo son independientes.

Un referido nuevo crea al cliente con su autor real y aparece en Registro con Canal Referido. Un cliente existente conserva su autor. Otra visita requiere otra declaración: se retiró la acción de añadir efectivizaciones a un referido ya validado. La operación solo puede consumirse una vez dentro del concepto Referido; esto no bloquea otros conceptos válidos.

## Coincidencias y revisión

- El seguimiento se calcula al consultar y se actualiza al volver a la ventana o cada minuto visible.
- Una coincidencia única queda Por Aprobar. Sin pago coincidente queda Esperando Operación; al vencer, Plazo Vencido.
- Varias coincidencias quedan Revisar Coincidencias. La interfaz no elige una automáticamente ni habilita aprobación sin candidato único. El RPC central admite una selección explícita válida por un revisor autorizado.
- Pancake es opcional en esta declaración; no existe una fuente externa disponible. El enlace aportado debe ser HTTPS. La operación y declaración siguen siendo obligatorias.
- Se conservan permisos, revisión independiente, control de fuentes cambiadas, reversas y protección de periodos/sueldos consolidados.

## Instalación y datos históricos

1. Evolución junto a `tb_compensacion_captacion_revision` en SQL99: `ALTER TABLE ADD COLUMN concepto_codigo` e índice por cliente/colaborador/concepto. Las decisiones antiguas cuya fuente era LIVE se asignan solo a TikTok; Registro necesita su propia decisión. Los sueldos históricos consolidados no se recalculan.
2. Evolución junto a `tb_compensacion_referido` en SQL18: `ALTER TABLE DROP CONSTRAINT tb_compensacion_referido_cliente_uk`. Permite declaraciones recurrentes; se conserva la restricción única por operación remunerada.
3. Instalar SQL100 después de esas evoluciones. Mantiene los endpoints anteriores como compatibilidad de Registro y añade RPC explícitos por concepto.

El script `scripts/captacion-conceptos-development.cjs --apply` verifica el entorno de desarrollo, instala dentro de una transacción de prueba, prueba con fixtures reversibles, revierte todos esos datos y después instala solo esquema/funciones. Producción requiere su instalación separada. No reinstalar SQL99 completo después de SQL100.

## Verificación

- Prueba real de RPC autenticados: General/LIVE independientes, S/0.70 por vista y S/1.40 en dos líneas distintas del motor; permisos y versión obsoleta; reversa y periodo consolidado.
- Referidos: alta nueva y autor, idempotencia, cliente existente y recurrencia, 1%, monto/banco/plazo/pago, servicios excluidos, ambigüedad, comisión S/4 sobre S/1000, operación consumida y Registro aún pendiente.
- TypeScript y pruebas de componentes/servicios de Captaciones y Referidos.
- DOM con sesión ATC en Registro y Referidos. No se registraron ni aprobaron operaciones reales para verificar la interfaz.
