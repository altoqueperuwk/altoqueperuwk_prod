# Pendientes de Verificación — Corte Actual

Corte Markdown:12/11/2026. Revisión estática de las fuentes locales, sin DB/RPC/DOM ni instalación. La carpeta conserva el nombre de su corte original.

## Qué está localizado

Rutas, servicios, tablas y funciones candidatas del código local. Compensaciones está implementado hasta los contratos de SQL115 según sus informes de desarrollo. Los documentos de planes ya no deben interpretarse como ausencia total de esos módulos.

## Qué no certifica esta revisión

1. Firmas, cuerpos/ACL/RLS, usuarios y cron realmente instalados hoy en desarrollo/producción.
2. Paridad de saldos/cierres y conciliación con bancos reales.
3. Autorización exhaustiva de todas las RPC: algunas consultas de Seguimientos se describen como globales; revisar cada contrato antes de ampliar accesos.
4. Cobertura de todos los formatos de entrada/salida y sus identificadores persistentes.
5. Integración auténtica Pancake/redes, margen y candado económico mensual completo de Compensaciones.
6. Aceptación integral de casos históricos hasta liquidación/cierre y producción de todo el módulo.

## Cómo resolverlo

Las preguntas específicas se formulan después de comprobar el código, el contrato y la evidencia disponible. No reabrir decisiones que el usuario ya cerró. Una prueba o despliegue nuevo necesita alcance/destino explícitos y su resultado fechado.
Para acciones operativas usar [verificación/despliegue](../verificacion-y-despliegue-vigentes.md). Para reglas laborales usar [estado vigente de Compensaciones](../compensaciones-estado-vigente.md). No ejecutar los scripts del archivo histórico para llenar contexto.
