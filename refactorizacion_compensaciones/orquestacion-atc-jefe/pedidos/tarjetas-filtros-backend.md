# Tarjetas Erróneas · filtros separados · SQL134

Preparación y pruebas con ROLLBACK autorizadas por el usuario el 18/11/2026. **Instalado solo en desarrollo** tras autorización explícita posterior para --apply.

[134.compensaciones_tarjetas_filtros_separados.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/134.compensaciones_tarjetas_filtros_separados.sql)

- f_get_compensacion_tarjetas_filtradas
  Nuevo lector exclusivo derivado de SQL130. Filtros AND de DNI exacto del cliente, nombre parcial del cliente y nombre parcial/DNI exacto del colaborador beneficiario antes de resumen/paginación. Conserva el lector general, evidencias, referencias, alcance y lógica económica. Categoría fija TARJETA_TERCERO; compuerta TARJETAS inicial para que Jefatura continúe denegada incluso con p_id. Sin ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; consulta DROP final informativa.

Contrato: mismos 11 parámetros de f_get_tb_compensacion_evento, con p_categoria por defecto TARJETA_TERCERO; agrega al final p_documento_cliente text, p_nombre_cliente text y p_colaborador text, todos opcionales. Mismo JSON de retorno. SECURITY DEFINER, search_path pg_catalog/public; EXECUTE para authenticated, PUBLIC/anon revocados.

Verificador: `scripts/verificar-tarjetas-filtros-separados.cjs --pg-module=<módulo temporal pg> [--apply]`. Modo predeterminado ROLLBACK. Resultado: 14 casos sintéticos correctos, PREPARE real, paridad sin filtros adicionales para Admin/ATC; Jefe denegado por contexto, anon denegado por ACL y otra categoría rechazada. Cuerpo/ACL del lector general SQL130 intactos y nueva RPC retirada tras ROLLBACK. Tras aprobación, --apply repitió todos los controles y COMMIT finalizó correctamente. Una segunda conexión independiente de solo lectura confirmó cuerpo exacto SQL134, SECURITY DEFINER/search_path, authenticated permitido y anon denegado, así como cuerpo exacto del lector SQL130 intacto. No se escribieron filas de negocio ni se exportaron datos personales.

Durante la comprobación se corrigió el verificador para comparar `id_rol` como número (PostgreSQL bigint llega como string). No hubo fallo de autorización del servidor; la primera aserción del script era demasiado estricta.
