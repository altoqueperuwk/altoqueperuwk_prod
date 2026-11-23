# Base común de backend (todas las opciones)

## Principio
La refactorización es de presentación. Backend SOLO con ticket y solo si el frontend no lo resuelve con lo que el servidor ya devuelve. Si no hace falta, el informe dice "Sin backend" y se cierra.

## Reglas
- Solo base de DESARROLLO con herramientas pg temporales y la guarda refactorizacion_compensaciones/scripts/db-development.cjs. Nunca producción.
- SQL nuevo desde el número 132 en backend/backend_implementacion/ (BEGIN/COMMIT; SECURITY DEFINER; search_path=pg_catalog,public; ACL idénticas; DROP FUNCTION informativo al final; NOTIFY pgrst si cambia firma). Antes de reemplazar una función, leer su definición y ACL VIGENTES.
- No cambiar montos, tarifas, plazos, tolerancias, tramos, permisos ni estados de flujo; si el ticket lo implica, DETENERSE y consultar.
- Pruebas con ROLLBACK como ATC, Jefe, Administrador y un perfil no autorizado. No tocar fixtures QA_IVONNE_HALLAZGOS_20261112.
- `--apply` en desarrollo: lo ejecutas tú tras ROLLBACK exitoso y guarda de identidad, sin pedir aprobación por SQL de Compensaciones. Producción: nunca.
- Nada de /operaciones/*. Sin commit.

## Flujo
Leer definición → proponer SQL → probar con rollback → informar → instalar en desarrollo sin pedir aprobación → verificar cuerpo y ACL tras COMMIT → registrar en `informe-backend.md` de la opción.

## Entrega
Formato de AGENTS.md (archivo con enlace, funciones, resumen corto; mencionar ALTER/DROP) y qué se probó de verdad.
