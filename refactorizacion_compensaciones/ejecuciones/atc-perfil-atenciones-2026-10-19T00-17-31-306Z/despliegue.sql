CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_ruta_permitida(p_ruta text)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=public
AS $$
  SELECT COALESCE(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta = ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia',
    '/compensaciones/calificaciones','/compensaciones/otros-bonos/bono_puntualidad',
    '/compensaciones/otros-bonos/colaborador_mes_atenciones','/compensaciones/llamadas',
    '/compensaciones/referidos','/compensaciones/tarjetas-erroneas','/compensaciones/atenciones',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/otros-bonos/propuesta_innovacion',
    '/compensaciones/otros-bonos/tiktok_live','/compensaciones/incidencias',
    '/compensaciones/evidencias','/compensaciones/liquidaciones'
  ]::text[]), false);
$$;
-- Atenciones respaldadas por una operacion pagada. No genera premios ni pagos.
CREATE TABLE IF NOT EXISTS public.tb_compensacion_atencion (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_operacion_raiz bigint NOT NULL,
  id_operacion_pagada bigint NOT NULL,
  id_usuario_asesor bigint NOT NULL REFERENCES public.tb_usuario(id),
  fecha_atencion timestamptz NOT NULL,
  fecha_registro timestamptz NOT NULL DEFAULT now(),
  estado text NOT NULL DEFAULT 'VIGENTE' CHECK (estado IN ('VIGENTE','LIBERADA')),
  operacion_snapshot jsonb NOT NULL,
  id_usuario_libera bigint REFERENCES public.tb_usuario(id),
  fecha_liberacion timestamptz,
  motivo_liberacion text,
  CHECK ((estado='VIGENTE' AND id_usuario_libera IS NULL AND fecha_liberacion IS NULL AND motivo_liberacion IS NULL)
    OR (estado='LIBERADA' AND id_usuario_libera IS NOT NULL AND fecha_liberacion IS NOT NULL AND motivo_liberacion IS NOT NULL AND length(btrim(motivo_liberacion))>=5))
);
-- Identificadores auditados, validados por RPC. Una eliminacion de Excel no debe borrar
-- el historial ni quedar bloqueada por el seguimiento de atenciones.
ALTER TABLE public.tb_compensacion_atencion DROP CONSTRAINT IF EXISTS tb_compensacion_atencion_id_operacion_raiz_fkey;
ALTER TABLE public.tb_compensacion_atencion DROP CONSTRAINT IF EXISTS tb_compensacion_atencion_id_operacion_pagada_fkey;
CREATE UNIQUE INDEX IF NOT EXISTS uq_compensacion_atencion_operacion_vigente
  ON public.tb_compensacion_atencion(id_operacion_raiz) WHERE estado='VIGENTE';
ALTER TABLE public.tb_compensacion_atencion ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_compensacion_atencion FROM PUBLIC,anon,authenticated;
REVOKE ALL ON SEQUENCE public.tb_compensacion_atencion_id_seq FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atencion_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE u public.tb_usuario%ROWTYPE; admin boolean;
BEGIN
  SELECT x.* INTO u FROM public.tb_usuario x JOIN public.tb_estado e ON e.id=x.id_estado
    WHERE x.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO';
  IF u.id IS NULL THEN RAISE EXCEPTION 'Sesion operativa requerida'; END IF;
  admin:=coalesce(u.flag_super_admin,false) OR coalesce(u.id_rol=1,false);
  IF NOT admin AND (u.id_rol IS DISTINCT FROM 4 OR NOT EXISTS (
    SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado ep ON ep.id=pu.id_estado JOIN public.tb_estado em ON em.id=pm.id_estado
    WHERE pu.id_usuario=u.id AND pm.ruta='/compensaciones/atenciones'
      AND upper(btrim(ep.nombre))='ACTIVO' AND upper(btrim(em.nombre))='ACTIVO'
  )) THEN RAISE EXCEPTION 'Sin acceso a Atenciones en Sistema'; END IF;
  RETURN jsonb_build_object('id_usuario',u.id,'es_admin',admin,'puede_registrar',u.id_rol=4);
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atencion_contexto() FROM PUBLIC,anon,authenticated;

-- Ultima fila de la familia: nunca rescatar una fila antigua pagada si la actual no lo esta.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_atencion_operacion(p_id bigint)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public
AS $$
  SELECT jsonb_build_object('id',op.id,'raiz',raiz.id,
    'asesor',COALESCE(raiz.id_usuario_solicitud,raiz.id_usuario),
    'codigo',coalesce(nullif(btrim(op.codigo_operacion_deposito_cliente),''),raiz.codigo_operacion_deposito_cliente),
    'cliente',coalesce(nullif(btrim(op.nombre_cliente),''),raiz.nombre_cliente),
    'dni',coalesce(nullif(btrim(op.dni_cliente),''),btrim(raiz.dni_cliente)),
    'servicio',op.tipo_servicio,'monto',op.monto_deposito_cliente,
    -- La fecha del archivo original determina el mes de la atencion, no su pago.
    'fecha',COALESCE(raiz.fecha_deposito_cliente,op.fecha_deposito_cliente),
    'fuente_fecha','FECHA_DEPOSITO_CLIENTE_V1',
    'pagada',upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
      AND upper(regexp_replace(btrim(op.tipo_servicio),'[^a-zA-Z0-9]+','_','g')) IN('EFECTIVIZACION','POS','PAGO_DEUDA','PAGO_DE_DEUDA')
      AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso IN(op.id,raiz.id)))
  FROM public.tb_operacion_proceso solicitada
  JOIN public.tb_operacion_proceso raiz ON raiz.id=coalesce(solicitada.id_operacion_padre,solicitada.id)
  CROSS JOIN LATERAL (SELECT p.* FROM public.tb_operacion_proceso p
    WHERE p.id=raiz.id OR p.id_operacion_padre=raiz.id
    ORDER BY (p.id_operacion_padre IS NOT NULL) DESC,p.id DESC LIMIT 1) op
  WHERE solicitada.id=p_id;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atencion_operacion(bigint) FROM PUBLIC,anon,authenticated;

-- Correccion unica de la fecha historica. Conserva el valor anterior en la snapshot;
-- no toca operaciones, liquidaciones, premios ni pagos. Sin fecha maestra, no inventar.
WITH fechas AS (
  SELECT a.id,public.f_private_compensacion_atencion_operacion(a.id_operacion_raiz) d
  FROM public.tb_compensacion_atencion a
  WHERE a.operacion_snapshot->>'fuente_fecha' IS DISTINCT FROM 'FECHA_DEPOSITO_CLIENTE_V1'
)
UPDATE public.tb_compensacion_atencion a
SET fecha_atencion=(f.d->>'fecha')::timestamptz,
    operacion_snapshot=a.operacion_snapshot || jsonb_build_object(
      'fecha_anterior',a.fecha_atencion,'fecha',f.d->'fecha',
      'fuente_fecha','FECHA_DEPOSITO_CLIENTE_V1')
FROM fechas f WHERE f.id=a.id AND f.d->>'fecha' IS NOT NULL;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_atencion_contexto()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$ SELECT public.f_private_compensacion_atencion_contexto(); $$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_atencion_operaciones(p_codigo text,p_dni text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; items jsonb;
  codigo text:=nullif(btrim(p_codigo),''); dni text:=nullif(btrim(p_dni),'');
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  IF codigo IS NULL AND dni IS NULL THEN RAISE EXCEPTION 'Ingresa DNI o codigo de operacion'; END IF;
  IF codigo IS NOT NULL AND (length(codigo)<3 OR length(codigo)>100) THEN RAISE EXCEPTION 'El codigo debe tener entre 3 y 100 caracteres'; END IF;
  IF dni IS NOT NULL AND dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'El DNI debe tener 8 digitos'; END IF;
  SELECT coalesce(jsonb_agg(q.d),'[]'::jsonb) INTO items FROM (
    SELECT DISTINCT ON((d->>'raiz')::bigint) d FROM public.tb_operacion_proceso op
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(op.id) d
    WHERE op.id_operacion_padre IS NULL
      AND (codigo IS NULL OR strpos(lower(coalesce(op.codigo_operacion_deposito_cliente,'')),lower(codigo))>0
        OR strpos(lower(coalesce(d->>'codigo','')),lower(codigo))>0)
      AND (dni IS NULL OR d->>'dni'=dni)
      AND (d->>'pagada')::boolean
      AND d->>'fecha' IS NOT NULL
      AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_atencion a
        WHERE a.id_operacion_raiz=(d->>'raiz')::bigint AND a.estado='VIGENTE')
    ORDER BY (d->>'raiz')::bigint LIMIT 30
  ) q;
  RETURN items;
END;
$$;

-- Compatibilidad para consumidores anteriores que solo enviaban codigo.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_atencion_operaciones(p_codigo text)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$ SELECT public.f_get_compensacion_atencion_operaciones(p_codigo,NULL::text); $$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_atencion(p_id_operacion bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; d jsonb; r bigint; a public.tb_compensacion_atencion%ROWTYPE;
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  SELECT coalesce(id_operacion_padre,id) INTO r FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
  IF NOT coalesce((ctx->>'puede_registrar')::boolean,false) THEN RAISE EXCEPTION 'El registro corresponde al asesor; administracion puede consultar y liberar'; END IF;
  IF r IS NULL THEN RAISE EXCEPTION 'Operacion no disponible'; END IF;
  PERFORM 1 FROM public.tb_operacion_proceso WHERE id=r FOR UPDATE;
  d:=public.f_private_compensacion_atencion_operacion(r);
  PERFORM 1 FROM public.tb_operacion_proceso WHERE id=(d->>'id')::bigint FOR UPDATE;
  d:=public.f_private_compensacion_atencion_operacion(r);
  -- El usuario operativo no identifica al asesor de Pancake. La vinculacion manual
  -- pertenece al asesor autenticado y mantiene una sola atencion vigente por raiz.
  IF NOT coalesce((d->>'pagada')::boolean,false) THEN
    RAISE EXCEPTION 'La operacion debe estar pagada y disponible';
  END IF;
  IF d->>'fecha' IS NULL THEN
    RAISE EXCEPTION 'La operacion no tiene fecha_deposito_cliente; solicita corregir el archivo de origen';
  END IF;
  SELECT * INTO a FROM public.tb_compensacion_atencion WHERE id_operacion_raiz=r AND estado='VIGENTE';
  IF a.id IS NOT NULL THEN
    IF a.id_usuario_asesor=(ctx->>'id_usuario')::bigint THEN RETURN to_jsonb(a); END IF;
    RAISE EXCEPTION 'La operacion ya tiene una atencion vigente';
  END IF;
  INSERT INTO public.tb_compensacion_atencion(id_operacion_raiz,id_operacion_pagada,id_usuario_asesor,fecha_atencion,operacion_snapshot)
    VALUES(r,(d->>'id')::bigint,(ctx->>'id_usuario')::bigint,(d->>'fecha')::timestamptz,d) RETURNING * INTO a;
  RETURN to_jsonb(a);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_atenciones(p_mes date,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  WITH base AS (
    SELECT a.*,u.nombre asesor,ul.nombre usuario_libera,coalesce((d->>'pagada')::boolean,false) operacion_pagada,
      a.estado='VIGENTE' AND coalesce((d->>'pagada')::boolean,false) contabiliza
    FROM public.tb_compensacion_atencion a JOIN public.tb_usuario u ON u.id=a.id_usuario_asesor
    LEFT JOIN public.tb_usuario ul ON ul.id=a.id_usuario_libera
    CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(a.id_operacion_raiz) d
    WHERE ((ctx->>'es_admin')::boolean OR a.id_usuario_asesor=(ctx->>'id_usuario')::bigint)
      AND (a.fecha_atencion AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
      AND (a.fecha_atencion AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
  ), pagina AS (SELECT * FROM base ORDER BY fecha_atencion DESC,id DESC
    LIMIT least(greatest(p_tamano,1),100) OFFSET (greatest(p_pagina,1)-1)*least(greatest(p_tamano,1),100))
  SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(p)) FROM pagina p),'[]'::jsonb),
    'total',(SELECT count(*) FROM base),'validas',(SELECT count(*) FROM base WHERE contabiliza),
    'liberadas',(SELECT count(*) FROM base WHERE estado='LIBERADA')) INTO resultado;
  RETURN resultado;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_patch_compensacion_atencion_liberar(p_id bigint,p_motivo text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; r bigint; a public.tb_compensacion_atencion%ROWTYPE;
BEGIN
  ctx:=public.f_private_compensacion_atencion_contexto();
  IF NOT (ctx->>'es_admin')::boolean THEN RAISE EXCEPTION 'Solo el administrador puede liberar una operacion'; END IF;
  IF length(btrim(coalesce(p_motivo,'')))<5 OR length(p_motivo)>1000 THEN RAISE EXCEPTION 'Indica un motivo de 5 a 1000 caracteres'; END IF;
  SELECT id_operacion_raiz INTO r FROM public.tb_compensacion_atencion WHERE id=p_id;
  PERFORM 1 FROM public.tb_operacion_proceso WHERE id=r FOR UPDATE;
  SELECT * INTO a FROM public.tb_compensacion_atencion WHERE id=p_id FOR UPDATE;
  IF a.id IS NULL OR a.estado<>'VIGENTE' THEN RAISE EXCEPTION 'La atencion ya no esta vigente'; END IF;
  UPDATE public.tb_compensacion_atencion SET estado='LIBERADA',id_usuario_libera=(ctx->>'id_usuario')::bigint,
    fecha_liberacion=now(),motivo_liberacion=btrim(p_motivo) WHERE id=p_id RETURNING * INTO a;
  RETURN to_jsonb(a);
END;
$$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_atencion_contexto(),public.f_get_compensacion_atencion_operaciones(text),public.f_get_compensacion_atencion_operaciones(text,text),
  public.f_post_compensacion_atencion(bigint),public.f_get_compensacion_atenciones(date,integer,integer),
  public.f_patch_compensacion_atencion_liberar(bigint,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_atencion_contexto(),public.f_get_compensacion_atencion_operaciones(text),public.f_get_compensacion_atencion_operaciones(text,text),
  public.f_post_compensacion_atencion(bigint),public.f_get_compensacion_atenciones(date,integer,integer),
  public.f_patch_compensacion_atencion_liberar(bigint,text) TO authenticated;

-- Catalogo visible en Permisos de usuario. Las asignaciones las decide el administrador.
DO $$
DECLARE grupo bigint; activo bigint;
BEGIN
  SELECT id INTO activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' LIMIT 1;
  SELECT id INTO grupo FROM public.tb_permiso_menu WHERE id_padre IS NULL AND nombre='Gestión comercial' LIMIT 1;
  IF grupo IS NULL THEN RAISE EXCEPTION 'Falta el grupo Gestion comercial; aplicar 41 primero'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.tb_permiso_menu WHERE ruta='/compensaciones/atenciones') THEN
    INSERT INTO public.tb_permiso_menu(nombre,id_padre,ruta,icono,orden,id_estado)
      VALUES('Mis atenciones',grupo,'/compensaciones/atenciones','users',5,activo);
  END IF;
END $$;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_atencion_contexto','f_private_compensacion_atencion_operacion',
 'f_get_compensacion_atencion_contexto','f_get_compensacion_atencion_operaciones','f_post_compensacion_atencion',
 'f_get_compensacion_atenciones','f_patch_compensacion_atencion_liberar')
ORDER BY n.nspname,p.proname;

-- Firmas afectadas por la fecha maestra de atencion.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_atencion_operacion','f_get_compensacion_atencion_operaciones','f_post_compensacion_atencion')
ORDER BY n.nspname,p.proname;

-- Consulta personal ATC. No crea premios, periodos, liquidaciones ni pagos.
-- Dependencias: 20, 23, 27, 30 y 42. Ejecutar despues de ellas.
-- La fuente de atenciones web requiere 44 instalado antes de consultar el reconocimiento mensual.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_atc_bono_seguimiento(
  p_codigo text, p_mes date
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  ctx jsonb; a public.tb_compensacion_asignacion%ROWTYPE;
  mes date; fin date; meta jsonb; calculo jsonb; periodo_id bigint;
  codigo text := upper(btrim(p_codigo));
BEGIN
  IF codigo IS NULL OR codigo NOT IN ('META_SEDE_SAFETYPAY','COLABORADOR_MES_ATENCIONES') THEN
    RAISE EXCEPTION 'Bono de seguimiento no permitido';
  END IF;
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  mes := date_trunc('month',p_mes)::date;
  fin := (mes + interval '1 month - 1 day')::date;
  ctx := public.f_private_compensacion_contexto(('BONO:'||codigo)::varchar,'CONSULTAR');
  IF ctx->>'alcance' <> 'PROPIO' OR NOT EXISTS (
    SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=4
  ) THEN RAISE EXCEPTION 'Esta consulta corresponde al perfil personal ATC'; END IF;
  SELECT ax.* INTO a FROM public.tb_compensacion_asignacion ax
    JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE ax.id_colaborador=(ctx->>'id_colaborador')::bigint
      AND ax.fecha_inicio<=fin AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=fin)
    ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1;
  IF a.id IS NULL THEN RETURN jsonb_build_object('estado','SIN_ASIGNACION','mes',mes); END IF;
  IF codigo='COLABORADOR_MES_ATENCIONES' THEN
    RETURN jsonb_build_object('estado','SEGUIMIENTO','mes',mes,
      'fuente','ATENCIONES_WEB_OPERACIONES_V1',
      'atenciones_validas',(SELECT count(*) FROM public.tb_compensacion_atencion atn
        CROSS JOIN LATERAL public.f_private_compensacion_atencion_operacion(atn.id_operacion_raiz) op
        WHERE atn.id_usuario_asesor=(ctx->>'id_usuario')::bigint AND atn.estado='VIGENTE'
          AND (op->>'pagada')::boolean
          AND (atn.fecha_atencion AT TIME ZONE 'America/Lima')::date BETWEEN mes AND fin),
      'mensaje','Se cuentan tus atenciones registradas en la web con operaciones pagadas y vinculacion vigente. El reconocimiento mensual requiere validar puntualidad y disciplina; este contador no asigna un ganador ni un pago.');
  END IF;
  meta := public.f_private_compensacion_meta_evaluar(a.id_plan,a.id_sucursal,mes);
  SELECT id INTO periodo_id FROM public.tb_compensacion_periodo WHERE periodo=mes;
  IF periodo_id IS NOT NULL THEN
    calculo := public.f_private_compensacion_meta_area_calcular(periodo_id,a.id_colaborador);
  END IF;
  -- No devolver meta_snapshot, reglas ni poblacion con identidades de terceros.
  RETURN jsonb_build_object('mes',mes,'estado',CASE
      WHEN (meta->>'valor_meta')::numeric IS NULL OR (meta->>'valor_meta')::numeric<=0 THEN 'SIN_META'
      WHEN periodo_id IS NULL THEN 'SIN_PERIODO' ELSE 'PROVISIONAL' END,
    'fuente',meta->>'fuente', 'meta',jsonb_build_object(
      'objetivo',meta->'valor_meta','acumulado',meta->'acumulado',
      'operaciones',meta->'operaciones','porcentaje',meta->'porcentaje',
      'heredada',meta->'meta_heredada','periodo_origen',meta->'periodo_origen'),
    'importe_provisional',calculo#>'{detalles,0,importe}',
    'pendientes',COALESCE((SELECT jsonb_agg(jsonb_build_object('codigo',b->>'codigo','mensaje',b->>'mensaje'))
      FROM jsonb_array_elements(COALESCE(calculo->'bloqueos','[]'::jsonb)) b),'[]'::jsonb));
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_atc_bono_seguimiento(text,date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_atc_bono_seguimiento(text,date) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_compensacion_atc_bono_seguimiento')
ORDER BY n.nspname, p.proname;
