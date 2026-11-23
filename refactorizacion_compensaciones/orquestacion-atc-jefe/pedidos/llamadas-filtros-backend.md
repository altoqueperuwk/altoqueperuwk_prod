# Llamadas · filtros separados · SQL133

Preparación y pruebas con ROLLBACK autorizadas por el usuario el 18/11/2026. **Instalado solo en desarrollo**, tras autorización explícita del usuario para instalar los cambios SQL de desarrollo.

[133.compensaciones_llamadas_filtros_separados.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/133.compensaciones_llamadas_filtros_separados.sql)
- f_get_compensacion_llamadas_filtradas
Nuevo lector exclusivo de Llamadas derivado de SQL130. Agrega filtros AND de DNI exacto de cliente, nombre parcial de cliente y nombre parcial/DNI exacto del colaborador beneficiario. Conserva contexto, reglas, resumen, fechas y paginación. La categoría queda fijada a LLAMADA y rechaza otras categorías. No altera la RPC general. Sin ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; DROP final informativo.

Contrato: mismos 11 parámetros de f_get_tb_compensacion_evento, con p_categoria por defecto LLAMADA; al final p_documento_cliente text, p_nombre_cliente text, p_colaborador text, opcionales. Devuelve el mismo JSON del lector general. SECURITY DEFINER, search_path pg_catalog/public y EXECUTE para authenticated; PUBLIC/anon revocados.

Verificador: scripts/verificar-llamadas-filtros-separados.cjs --pg-module=<módulo temporal pg> [--apply]. Modo predeterminado ROLLBACK. Pasaron 14 casos sintéticos, PREPARE contra esquema instalado, comprobación de preservación de función general y ACL; paridad real sin nuevos filtros para Administración/Jefe/ATC, categoría indebida rechazada y anon denegado. Sin registros de negocio escritos ni identidades/filas exportadas. El verificador confirmó retirada de la nueva RPC tras ROLLBACK.

Instalación: --apply volvió a completar los 14 casos, PREPARE, paridad por perfil y denegaciones; COMMIT exitoso. Una segunda conexión independiente de solo lectura confirmó cuerpo exacto SQL133, SECURITY DEFINER, search_path pg_catalog/public, authenticated permitido y anon denegado. El cuerpo del lector general sigue coincidiendo con SQL130. No se ejecutó ninguna otra SQL pendiente.
