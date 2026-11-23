# Referidos · filtros separados · SQL132

Preparación, pruebas con ROLLBACK e instalación solo en desarrollo autorizadas por el usuario el 18/11/2026. **Instalado en desarrollo** tras confirmación explícita, seguido de comprobación independiente.

[132.compensaciones_referidos_filtros_separados.sql](../../../backend/backend_implementacion/132.compensaciones_referidos_filtros_separados.sql)
- `f_get_compensacion_referidos_filtrados`
Nueva RPC de lectura derivada de SQL128. Conserva columnas, resumen, paginación, contexto de autorización y lógica económica; agrega filtros AND de documento exacto del cliente, nombre parcial del cliente y nombre parcial o DNI exacto del colaborador. La RPC anterior queda intacta. Sin ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; la consulta DROP final es informativa. SECURITY DEFINER con search_path pg_catalog/public; EXECUTE solo authenticated y propietario, anon/PUBLIC revocados.

Contrato: parámetros existentes `p_id bigint`, `p_id_colaborador_referente bigint`, `p_id_sucursal bigint`, `p_estado_referido varchar`, `p_fecha_desde date`, `p_fecha_hasta date`, `p_busqueda varchar`, `p_pagina integer`, `p_tamano_pagina integer`; al final `p_documento_cliente text`, `p_nombre_cliente text`, `p_colaborador text`. Todos conservan valores por defecto/opcionales. Devuelve el mismo JSON del lector SQL128.

Verificador: `refactorizacion_compensaciones/scripts/verificar-referidos-filtros-separados.cjs --pg-module=<módulo temporal pg>`; modo predeterminado ROLLBACK. Pasaron 14 casos sintéticos, análisis PREPARE contra esquema instalado, preservación de RPC vieja/ACL y retirada de nueva función tras ROLLBACK. Comparación real sin filtros: Admin/Jefe/ATC devolvieron igualdad de resultados entre ambas RPC; anon denegado por ACL. Tras autorización expresa, se ejecutó `--apply` con los mismos controles y COMMIT. Una segunda conexión independiente de solo lectura confirmó cuerpo exacto de SQL132, SECURITY DEFINER, search_path pg_catalog/public, authenticated permitido y anon denegado; también confirmó que la RPC anterior sigue coincidiendo con SQL128. Sin registros de negocio escritos ni identidades/filas exportadas.
