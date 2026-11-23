# Bono Liderazgo: Seguimiento Diario

- Se calcula automáticamente al consultar, con refresco cada minuto y al volver a la página.
- Cada subordinado conserva o pierde su propio aporte según puntualidad, uniforme e indisciplina. No se anula el bono de todo el equipo por una persona.
- Se muestran el colaborador, la fecha y la causa de cada incumplimiento confirmado.
- Las incidencias pendientes y las marcaciones incompletas quedan **Por Evaluar**. No equivalen a una falta confirmada.
- El equipo se obtiene automáticamente de los ATC con asignación vigente en la sede del jefe en la fecha evaluada.
- Se respetan las fechas de ingreso, traslado y cese. El seguimiento considera asistencia confirmada/manual desde el inicio de la relación laboral con esa sede y jefe.
- **Seguimiento del Mes** muestra un importe provisional. **Bono Confirmado** conserva el cálculo económico existente basado en el cierre del mes anterior.
- No se registran bonos ni equipos manuales. Los cargos, sedes y fechas se gestionan desde Colaboradores.

Despliegue: SQL72 antes del cálculo mensual y getter actualizados de SQL29. No requiere cambios de tablas.
Verificación: `scripts/liderazgo-seguimiento-development.cjs`, con fixtures siempre revertidos.
