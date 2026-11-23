# Registro de Nuevos Clientes — ATC

Opción transversal renombrada, conservando `/compensaciones/atenciones` y el concepto del PDF «Registro Nuevo y Efectivización».

## Captura

- `/atencion/cliente`: el alta guarda al ATC autenticado como creador, incluso si una versión anterior del frontend omite el usuario.
- `/operaciones/pagodeuda`: cuando el documento no existe, la solicitud crea el cliente atribuido al ATC. Si existe, reutiliza su ficha.
- `/compensaciones/atenciones`: consulta la misma ficha; no crea una copia ni requiere un segundo registro.
- Editar una ficha existente no la convierte en captación de ATC ni cambia su creador.
- El alta de TikTok Live conserva su captura de evidencia y el control de no duplicar comisión.

## Seguimiento

1. Cliente nuevo: esperando operación.
2. Operación pendiente: todavía no habilita la comisión.
3. Primera operación final pagada en las 168 horas desde el alta: elegible y por aprobar. Pago Deuda exige comisión final cobrada, no solo una fila técnica pagada.
4. Administración aprueba o rechaza. El desembolso se gestiona en Sueldos.
5. Sin pago válido dentro de los siete días: no cumple.

Los importes dependen de las reglas del colaborador. La edición no reinicia el plazo. Las fichas históricas sin autor no se adjudican automáticamente.

## Verificación

`node scripts/captacion-altas-atc-development.cjs` prueba los contratos reales de ambas rutas y revierte sus fixtures. `--apply` instala únicamente `f_post_tb_cliente` y `f_patch_tb_cliente` después de pasar las pruebas, usando la conexión de desarrollo.

Casos: autor autenticado; duplicados; suplantación del creador; existentes sin autor; solicitudes sucesivas; match de Efectivización; Pago Deuda sin/con cobro final; vencimiento; aprobación pendiente.
