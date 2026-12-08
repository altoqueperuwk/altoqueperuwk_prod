-- 00. Verificacion previa. SOLO LECTURA. Todas las filas deben decir OK.
SELECT requisito, CASE WHEN cumple THEN 'OK' ELSE 'FALTA' END AS resultado
FROM (
  SELECT 'funcion ' || f AS requisito,
         EXISTS (SELECT 1 FROM pg_proc WHERE pronamespace = 'public'::regnamespace AND proname = f) AS cumple
  FROM unnest(ARRAY[
    'f_private_conciliacion_usuario', 'f_private_conciliacion_codigo',
    'f_get_tb_pago_deuda_tiene_cierre', 'f_lock_tb_pago_deuda_familia',
    'f_lock_tb_cajas_operativas', 'f_apply_tb_operacion_caja_delta',
    'f_get_tb_operacion_calculo_comision_servicio', 'f_sync_tb_ruta_operacion_kpi_operacion',
    'f_patch_tb_pago_deuda_match_multiple'
  ]) f
  UNION ALL
  SELECT 'tabla ' || t, to_regclass('public.' || t) IS NOT NULL
  FROM unnest(ARRAY['tb_operacion_proceso', 'tb_operacion_caja', 'tb_caja_operativa',
    'tb_operacion_carga_excel', 'tb_pago_deuda_match_distribucion']) t
  UNION ALL
  SELECT 'columna ' || t || '.' || c,
         EXISTS (SELECT 1 FROM information_schema.columns
                 WHERE table_schema = 'public' AND table_name = t AND column_name = c)
  FROM (VALUES
    ('tb_usuario', 'auth_user_id'), ('tb_usuario', 'flag_super_admin'),
    ('tb_operacion_caja', 'id_operacion_caja_relacionada'), ('tb_operacion_caja', 'id_caja_cierre'),
    ('tb_operacion_proceso', 'monto_devuelto'), ('tb_operacion_proceso', 'id_operacion_match')
  ) v(t, c)
  UNION ALL
  SELECT 'estado ' || n, EXISTS (SELECT 1 FROM public.tb_estado WHERE UPPER(nombre) = n)
  FROM unnest(ARRAY['ACTIVO', 'PENDIENTE', 'PROCESADO', 'PAGADO']) n
  UNION ALL
  SELECT 'rol ' || n, EXISTS (SELECT 1 FROM public.tb_rol
    WHERE TRANSLATE(UPPER(BTRIM(nombre)), 'ÁÓ', 'AO') = n)
  FROM unnest(ARRAY['ADMINISTRADOR', 'JEFE DE TIENDA', 'AREA DE PAGOS', 'ATENCION AL CLIENTE']) n
) r
ORDER BY cumple, requisito;
