# Informe backend · Centro de Trabajo

Fecha: 18/11/2026  
Resultado: **Sin backend**.

Centro de Trabajo no consulta datos de negocio ni crea registros: únicamente deriva enlaces desde `rutas_permitidas` y las políticas de perfil. No hubo SQL, RPC, cambios de permisos ni cálculos.

## B-a…B-e

- **B-a estados:** N/A; no hay estados de negocio.
- **B-b búsqueda nombre/DNI:** N/A; la búsqueda es local sobre nombres/descripciones de accesos.
- **B-c KPI/totales:** N/A; no hay KPI ni importes.
- **B-d servicio:** N/A; no hay filas operativas.
- **B-e reglas y dinero:** ✔ sin cambios.

La autorización sigue en el guard y en las políticas existentes; el menú y el Centro no conceden permisos nuevos. No se generó ni instaló SQL en desarrollo.
