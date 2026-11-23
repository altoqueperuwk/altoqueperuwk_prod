-- ============================================================================
-- COMPENSACIONES - EVIDENCIA DE TIKTOK LIVE EN STORAGE PRIVADO
-- ============================================================================
-- Los bytes de la imagen viven en Supabase Storage; el evento solo conserva
-- bucket, ruta y metadatos. El acceso se ata a la ruta TIKTOK_LIVE y al perfil
-- autorizado. No se publican capturas ni se guardan binarios en PostgreSQL.

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'compensaciones-tiktok-live',
  'compensaciones-tiktok-live',
  false,
  5242880,
  ARRAY['image/jpeg','image/png','image/webp']::text[]
)
ON CONFLICT (id) DO UPDATE
SET public = false,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_storage(
  p_accion character varying,
  p_ruta text
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth, storage
AS $$
DECLARE
  v_contexto jsonb;
  v_usuario uuid := auth.uid();
  v_id_usuario bigint;
  v_id_colaborador bigint;
  v_sucursal bigint;
  v_alcance text;
BEGIN
  IF v_usuario IS NULL OR p_ruta IS NULL OR btrim(p_ruta) = '' THEN RETURN false; END IF;

  IF p_accion IN ('SUBIR','ELIMINAR_HUERFANO') THEN
    BEGIN
      PERFORM public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','REGISTRAR');
    EXCEPTION WHEN OTHERS THEN
      RETURN false;
    END;
    IF split_part(p_ruta,'/',1) <> v_usuario::text
       OR array_length(string_to_array(p_ruta,'/'),1) <> 2
       OR split_part(p_ruta,'/',2) !~* '^[0-9a-f-]{36}\.(jpg|jpeg|png|webp)$' THEN
      RETURN false;
    END IF;
    IF p_accion='SUBIR' THEN RETURN true; END IF;
    RETURN NOT EXISTS (
      SELECT 1
      FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_tipo tipo ON tipo.id=ev.id_tipo_evento
      CROSS JOIN LATERAL jsonb_array_elements(
        CASE WHEN jsonb_typeof(ev.evidencia)='array' THEN ev.evidencia ELSE '[]'::jsonb END
      ) evidencia(item)
      WHERE tipo.codigo='TIKTOK_LIVE'
        AND evidencia.item->>'bucket'='compensaciones-tiktok-live'
        AND evidencia.item->>'path'=p_ruta
    );
  END IF;

  IF p_accion <> 'LEER' THEN RETURN false; END IF;
  BEGIN
    v_contexto:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
  EXCEPTION WHEN OTHERS THEN
    RETURN false;
  END;
  v_id_usuario:=(v_contexto->>'id_usuario')::bigint;
  v_id_colaborador:=NULLIF(v_contexto->>'id_colaborador','')::bigint;
  v_sucursal:=NULLIF(v_contexto->>'id_sucursal_alcance','')::bigint;
  v_alcance:=v_contexto->>'alcance';

  RETURN EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo tipo ON tipo.id=ev.id_tipo_evento
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(ev.evidencia)='array' THEN ev.evidencia ELSE '[]'::jsonb END
    ) evidencia(item)
    WHERE tipo.codigo='TIKTOK_LIVE'
      AND evidencia.item->>'bucket'='compensaciones-tiktok-live'
      AND evidencia.item->>'path'=p_ruta
      AND (
        COALESCE((v_contexto->>'es_super_admin')::boolean,false)
        OR ev.id_usuario_registra=v_id_usuario
        OR ev.id_colaborador_beneficiario=v_id_colaborador
        OR ev.id_colaborador_responsable=v_id_colaborador
        OR (v_alcance='SEDE' AND (
          ev.id_sucursal_origen=v_sucursal
          OR ev.id_sucursal_responsable=v_sucursal
          OR EXISTS (
            SELECT 1 FROM public.tb_compensacion_colaborador colaborador
            JOIN public.tb_usuario usuario ON usuario.id=colaborador.id_usuario
            WHERE colaborador.id=ev.id_colaborador_beneficiario
              AND usuario.id_sucursal=v_sucursal
          )
        ))
      )
  );
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_storage(character varying,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_private_compensacion_tiktok_storage(character varying,text) TO authenticated;

DROP POLICY IF EXISTS compensaciones_tiktok_insert ON storage.objects;
CREATE POLICY compensaciones_tiktok_insert ON storage.objects
FOR INSERT TO authenticated
WITH CHECK (
  bucket_id='compensaciones-tiktok-live'
  AND public.f_private_compensacion_tiktok_storage('SUBIR',name)
);

DROP POLICY IF EXISTS compensaciones_tiktok_select ON storage.objects;
CREATE POLICY compensaciones_tiktok_select ON storage.objects
FOR SELECT TO authenticated
USING (
  bucket_id='compensaciones-tiktok-live'
  AND public.f_private_compensacion_tiktok_storage('LEER',name)
);

DROP POLICY IF EXISTS compensaciones_tiktok_delete_orphan ON storage.objects;
CREATE POLICY compensaciones_tiktok_delete_orphan ON storage.objects
FOR DELETE TO authenticated
USING (
  bucket_id='compensaciones-tiktok-live'
  AND public.f_private_compensacion_tiktok_storage('ELIMINAR_HUERFANO',name)
);

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_tiktok_storage')
ORDER BY n.nspname, p.proname;
