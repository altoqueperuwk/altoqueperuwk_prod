CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_carga(p_nombre_archivo character varying, p_ruta_archivo character varying, p_hash_archivo character varying, p_formato character varying DEFAULT 'XLSX'::character varying, p_mime_type character varying DEFAULT NULL::character varying, p_tamano_bytes bigint DEFAULT NULL::bigint, p_version_plantilla character varying DEFAULT NULL::character varying, p_nombre_hoja character varying DEFAULT NULL::character varying, p_zona_horaria character varying DEFAULT 'America/Lima'::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_id bigint;
  v_creado boolean := false;
  v_zona_horaria character varying;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'REGISTRAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La importacion del archivo general requiere alcance GLOBAL';
  END IF;

  IF NULLIF(TRIM(p_nombre_archivo), '') IS NULL
     OR NULLIF(TRIM(p_ruta_archivo), '') IS NULL
     OR NULLIF(TRIM(p_hash_archivo), '') IS NULL THEN
    RAISE EXCEPTION 'Nombre, ruta y hash del archivo son obligatorios';
  END IF;

  IF LENGTH(TRIM(p_hash_archivo)) < 32 THEN
    RAISE EXCEPTION 'El hash del archivo no tiene una longitud valida';
  END IF;

  v_zona_horaria := COALESCE(
    NULLIF(TRIM(p_zona_horaria), ''),
    'America/Lima'
  );

  IF NOT EXISTS (SELECT 1 FROM pg_timezone_names WHERE name = v_zona_horaria) THEN
    RAISE EXCEPTION 'La zona horaria indicada no existe: %', v_zona_horaria;
  END IF;

  INSERT INTO public.tb_asistencia_carga (
    nombre_archivo,
    ruta_archivo,
    hash_archivo,
    formato,
    mime_type,
    tamano_bytes,
    version_plantilla,
    nombre_hoja,
    zona_horaria,
    estado_carga,
    id_usuario
  ) VALUES (
    TRIM(p_nombre_archivo),
    TRIM(p_ruta_archivo),
    LOWER(TRIM(p_hash_archivo)),
    UPPER(TRIM(COALESCE(p_formato, 'XLSX'))),
    NULLIF(TRIM(p_mime_type), ''),
    p_tamano_bytes,
    NULLIF(TRIM(p_version_plantilla), ''),
    NULLIF(TRIM(p_nombre_hoja), ''),
    v_zona_horaria,
    'CARGADA',
    v_id_actor
  )
  ON CONFLICT (hash_archivo) DO NOTHING
  RETURNING id INTO v_id;

  IF v_id IS NOT NULL THEN
    v_creado := true;
  ELSE
    SELECT id INTO v_id
    FROM public.tb_asistencia_carga
    WHERE hash_archivo = LOWER(TRIM(p_hash_archivo));
  END IF;

  RETURN (
    SELECT jsonb_build_object(
      'id', ca.id,
      'nombre_archivo', ca.nombre_archivo,
      'hash_archivo', ca.hash_archivo,
      'estado_carga', ca.estado_carga,
      'creado', v_creado,
      'mensaje', CASE
        WHEN v_creado THEN 'Carga registrada para validacion'
        ELSE 'El archivo ya fue registrado anteriormente'
      END
    )
    FROM public.tb_asistencia_carga ca
    WHERE ca.id = v_id
  );
END;
$function$
