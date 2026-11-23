# Colaboradores

- Administración y jefatura: tabla compacta con DNI, persona, cargo, sede, horario y estado.
- Filtros en una cabecera separada; detalle y edición respetan los permisos del contrato existente.
- El alta sigue inline, visible al pulsar Nuevo Colaborador. Cancelar cierra el formulario sin guardar.
- ATC y Facturación conservan la consulta de su ficha personal.
- No se modifican tarifas, reglas económicas ni permisos.

## Datos de desarrollo

Alcance: los 12 usuarios concretos indicados por el usuario, sin incorporar las cuentas genéricas.
Diez ya tenían ficha. El usuario autorizó datos ficticios para los dos restantes.

- Valeria Alessandra Caballero Vigil: registrada en Sede Miraflores, cargo Jefe de Tienda.
  DNI ficticio 99000021; ingreso ficticio 30/10/2026. Horario y configuración general existentes, sin importes personalizados.
- Jhon Chirinos Quispe: pendiente. El backend exige cuenta confirmada en Supabase Auth y ese acceso no existe.
  No se creó una identidad, se eludió la validación ni se insertó una ficha incompleta.

Script idempotente: `scripts/completar-colaboradores-dummy-development.cjs`.
Sin `--apply` revierte todas las escrituras; con `--apply` solo opera en el destino confirmado como desarrollo.
