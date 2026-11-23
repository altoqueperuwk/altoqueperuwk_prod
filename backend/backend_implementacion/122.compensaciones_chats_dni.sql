-- SQL122. Registro de chats por DNI para Colaborador del Mes (plan 01, Paquete I).
-- Cada ATC registra el DNI del cliente atendido por chat y la fecha de atencion. Un mismo DNI cuenta una sola vez por mes
-- (primer registro activo; un segundo ATC recibe un mensaje claro). Los DNI deben existir en el maestro de clientes.
-- Administracion consulta todos los registros, anula con motivo y certifica el mes (despues del fin de mes, con justificacion).
-- Esta fuente alimenta el ranking ATENCIONES SOLO cuando el mes NO tiene fuente Pancake configurada. Ambas fuentes no se mezclan:
-- si existe pancake_mes se ignora el registro manual, y configurar Pancake se rechaza si ya hay chats activos.
-- Las atenciones ya adjudicadas no cambian (la adjudicacion guarda su snapshot). Sin retroactividad sobre meses adjudicados.
-- Sin ALTER sobre tablas existentes. Tablas nuevas con RLS y sin acceso directo; todo acceso es por RPC con autorizacion propia.
-- Dependencias: 17-20, 79. Reemplaza f_private_compensacion_mes_ranking, f_get_compensacion_pancake_estado,
-- f_post_compensacion_pancake_configurar y f_private_compensacion_atc_ruta_permitida (ver diffs en el generador).
BEGIN;
DO $auth$
BEGIN
  IF NOT EXISTS(SELECT 1 FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
    WHERE u.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO'
      AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))) THEN
    RAISE EXCEPTION 'Se requiere un administrador activo autenticado';
  END IF;
END;
$auth$;

CREATE TABLE IF NOT EXISTS public.tb_compensacion_chat_dni (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  periodo date NOT NULL CHECK(periodo=date_trunc('month',periodo)::date),
  id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
  id_cliente bigint NOT NULL REFERENCES public.tb_cliente(id),
  documento text NOT NULL CHECK(documento ~ '^[0-9]{8}$'),
  fecha_atencion date NOT NULL,
  clave uuid NOT NULL,
  estado text NOT NULL DEFAULT 'ACTIVO' CHECK(estado IN('ACTIVO','ANULADO')),
  motivo_anulacion text,
  id_usuario bigint NOT NULL REFERENCES public.tb_usuario(id),
  fecha_registro timestamptz NOT NULL DEFAULT now(),
  id_usuario_anula bigint REFERENCES public.tb_usuario(id),
  fecha_anulacion timestamptz,
  CONSTRAINT tb_compensacion_chat_dni_fecha_ck CHECK(date_trunc('month',fecha_atencion)::date=periodo),
  CONSTRAINT tb_compensacion_chat_dni_anulado_ck CHECK((estado='ANULADO')=(motivo_anulacion IS NOT NULL AND fecha_anulacion IS NOT NULL))
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_compensacion_chat_dni_activo ON public.tb_compensacion_chat_dni(periodo,documento) WHERE estado='ACTIVO';
CREATE UNIQUE INDEX IF NOT EXISTS ux_compensacion_chat_dni_clave ON public.tb_compensacion_chat_dni(id_usuario,clave);
CREATE INDEX IF NOT EXISTS ix_compensacion_chat_dni_colaborador ON public.tb_compensacion_chat_dni(periodo,id_colaborador) WHERE estado='ACTIVO';
CREATE TABLE IF NOT EXISTS public.tb_compensacion_chat_dni_mes (
  periodo date PRIMARY KEY CHECK(periodo=date_trunc('month',periodo)::date),
  certificacion jsonb NOT NULL,
  id_usuario bigint NOT NULL REFERENCES public.tb_usuario(id),
  fecha timestamptz NOT NULL DEFAULT now()
);
DO $rls$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['tb_compensacion_chat_dni','tb_compensacion_chat_dni_mes'] LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',t);
    EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC,anon,authenticated',t);
  END LOOP;
END;
$rls$;

-- Actor: administrador (consulta/anula/certifica todo) o ATC con asignacion ATENCION_CLIENTE (solo lo propio).
CREATE OR REPLACE FUNCTION public.f_private_compensacion_chat_dni_actor()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth'
AS $function$
DECLARE u record; col bigint;
BEGIN
  SELECT us.id,us.id_rol,coalesce(us.flag_super_admin,false) sa INTO u FROM public.tb_usuario us
  JOIN public.tb_estado e ON e.id=us.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE us.auth_user_id=auth.uid();
  IF u.id IS NULL THEN RAISE EXCEPTION 'Usuario no autorizado'; END IF;
  IF u.id_rol=1 OR u.sa THEN RETURN jsonb_build_object('id_usuario',u.id,'admin',true,'id_colaborador',NULL); END IF;
  IF u.id_rol<>4 THEN RAISE EXCEPTION 'Solo atención al cliente o administración'; END IF;
  SELECT c.id INTO col FROM public.tb_compensacion_colaborador c
  JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
  WHERE c.id_usuario=u.id AND EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    WHERE a.id_colaborador=c.id AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date))
  ORDER BY c.id LIMIT 1;
  IF col IS NULL THEN RAISE EXCEPTION 'No tienes una asignación vigente de atención al cliente'; END IF;
  RETURN jsonb_build_object('id_usuario',u.id,'admin',false,'id_colaborador',col);
END $function$;

-- Un mes queda cerrado a cambios manuales si usa Pancake, esta certificado o ya fue adjudicado.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_chat_dni_editable(p_mes date)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog','public'
AS $function$
BEGIN
  PERFORM pg_advisory_xact_lock(hashtextextended('PANCAKE:'||p_mes::text,0));
  PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes) THEN
    RAISE EXCEPTION 'Este mes usa la fuente Pancake; el registro por DNI no aplica'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni_mes WHERE periodo=p_mes) THEN
    RAISE EXCEPTION 'El mes ya fue certificado por administración'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=p_mes AND criterio='ATENCIONES') THEN
    RAISE EXCEPTION 'El Colaborador del Mes por atenciones de este mes ya fue adjudicado'; END IF;
END $function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_chat_dni(p_dni text,p_fecha date,p_clave uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth'
AS $function$
DECLARE act jsonb; mes date; hoy date:=(now() AT TIME ZONE 'America/Lima')::date; dni text:=btrim(coalesce(p_dni,'')); cli bigint; ex record; r public.tb_compensacion_chat_dni%ROWTYPE;
BEGIN
  act:=public.f_private_compensacion_chat_dni_actor();
  IF (act->>'admin')::boolean THEN RAISE EXCEPTION 'Solo atención al cliente registra chats'; END IF;
  IF p_clave IS NULL OR p_fecha IS NULL THEN RAISE EXCEPTION 'Fecha y clave de registro obligatorias'; END IF;
  IF dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'El DNI debe tener 8 dígitos'; END IF;
  IF p_fecha>hoy THEN RAISE EXCEPTION 'La fecha de atención no puede ser futura'; END IF;
  mes:=date_trunc('month',p_fecha)::date;
  SELECT * INTO r FROM public.tb_compensacion_chat_dni WHERE id_usuario=(act->>'id_usuario')::bigint AND clave=p_clave;
  IF r.id IS NOT NULL THEN
    RETURN jsonb_build_object('id',r.id,'periodo',r.periodo,'documento',r.documento,'idempotente',true);
  END IF;
  PERFORM public.f_private_compensacion_chat_dni_editable(mes);
  SELECT cl.id INTO cli FROM public.tb_cliente cl JOIN public.tb_estado e ON e.id=cl.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  WHERE cl.numero_documento=dni ORDER BY cl.id LIMIT 1;
  IF cli IS NULL THEN RAISE EXCEPTION 'El DNI no está registrado como cliente activo. Registra primero al cliente'; END IF;
  SELECT cd.id_colaborador,c.nombre_completo INTO ex FROM public.tb_compensacion_chat_dni cd
  JOIN public.tb_compensacion_colaborador c ON c.id=cd.id_colaborador WHERE cd.periodo=mes AND cd.documento=dni AND cd.estado='ACTIVO';
  IF ex.id_colaborador IS NOT NULL THEN
    IF ex.id_colaborador=(act->>'id_colaborador')::bigint THEN RAISE EXCEPTION 'Ya registraste este DNI en el mes'; END IF;
    RAISE EXCEPTION 'Este DNI ya fue registrado en el mes por %', ex.nombre_completo;
  END IF;
  INSERT INTO public.tb_compensacion_chat_dni(periodo,id_colaborador,id_cliente,documento,fecha_atencion,clave,id_usuario)
  VALUES(mes,(act->>'id_colaborador')::bigint,cli,dni,p_fecha,p_clave,(act->>'id_usuario')::bigint) RETURNING * INTO r;
  RETURN jsonb_build_object('id',r.id,'periodo',r.periodo,'documento',r.documento,'idempotente',false);
END $function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_chat_dni_anular(p_id bigint,p_motivo text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth'
AS $function$
DECLARE act jsonb; r public.tb_compensacion_chat_dni%ROWTYPE;
BEGIN
  act:=public.f_private_compensacion_chat_dni_actor();
  IF length(btrim(coalesce(p_motivo,'')))<5 THEN RAISE EXCEPTION 'Indica el motivo de la anulación'; END IF;
  SELECT * INTO r FROM public.tb_compensacion_chat_dni WHERE id=p_id;
  IF r.id IS NULL OR (NOT (act->>'admin')::boolean AND r.id_colaborador IS DISTINCT FROM (act->>'id_colaborador')::bigint) THEN
    RAISE EXCEPTION 'Registro no encontrado'; END IF;
  IF r.estado='ANULADO' THEN RETURN jsonb_build_object('id',r.id,'idempotente',true); END IF;
  PERFORM public.f_private_compensacion_chat_dni_editable(r.periodo);
  UPDATE public.tb_compensacion_chat_dni SET estado='ANULADO',motivo_anulacion=btrim(p_motivo),
    id_usuario_anula=(act->>'id_usuario')::bigint,fecha_anulacion=now() WHERE id=p_id;
  RETURN jsonb_build_object('id',p_id,'idempotente',false);
END $function$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_chats_dni(p_mes date,p_colaborador bigint DEFAULT NULL,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth'
AS $function$
DECLARE act jsonb; mes date; col bigint; pag integer:=greatest(coalesce(p_pagina,1),1); tam integer; total integer; items jsonb; resumen jsonb; cert jsonb; admin boolean; pancake boolean;
BEGIN
  act:=public.f_private_compensacion_chat_dni_actor(); admin:=(act->>'admin')::boolean;
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  mes:=date_trunc('month',p_mes)::date;
  tam:=CASE WHEN p_tamano IN(20,50,100) THEN p_tamano ELSE 20 END;
  col:=CASE WHEN admin THEN p_colaborador ELSE (act->>'id_colaborador')::bigint END;
  SELECT count(*) INTO total FROM public.tb_compensacion_chat_dni cd WHERE cd.periodo=mes AND (col IS NULL OR cd.id_colaborador=col);
  SELECT coalesce(jsonb_agg(x ORDER BY x->>'fecha_atencion' DESC,(x->>'id')::bigint DESC),'[]') INTO items FROM (
    SELECT jsonb_build_object('id',cd.id,'documento',cd.documento,'cliente',cl.nombre,'fecha_atencion',cd.fecha_atencion,
      'id_colaborador',cd.id_colaborador,'colaborador',c.nombre_completo,'estado',cd.estado,'motivo_anulacion',cd.motivo_anulacion,
      'fecha_registro',cd.fecha_registro) x
    FROM public.tb_compensacion_chat_dni cd JOIN public.tb_compensacion_colaborador c ON c.id=cd.id_colaborador
    JOIN public.tb_cliente cl ON cl.id=cd.id_cliente
    WHERE cd.periodo=mes AND (col IS NULL OR cd.id_colaborador=col)
    ORDER BY cd.fecha_atencion DESC,cd.id DESC OFFSET (pag-1)*tam LIMIT tam) q;
  SELECT coalesce(jsonb_agg(jsonb_build_object('id_colaborador',s.id_colaborador,'colaborador',s.nombre,'activos',s.n) ORDER BY s.n DESC,s.nombre),'[]') INTO resumen FROM (
    SELECT cd.id_colaborador,c.nombre_completo nombre,count(*) n FROM public.tb_compensacion_chat_dni cd
    JOIN public.tb_compensacion_colaborador c ON c.id=cd.id_colaborador
    WHERE cd.periodo=mes AND cd.estado='ACTIVO' AND (admin OR cd.id_colaborador=col) GROUP BY 1,2) s;
  SELECT certificacion INTO cert FROM public.tb_compensacion_chat_dni_mes WHERE periodo=mes;
  pancake:=EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=mes);
  RETURN jsonb_build_object('periodo',mes,'admin',admin,'total',total,'pagina',pag,'tamano',tam,'items',items,'resumen',resumen,
    'certificada',cert IS NOT NULL,'certificacion',cert,'usa_pancake',pancake,
    'adjudicado',EXISTS(SELECT 1 FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=mes AND criterio='ATENCIONES'),
    'editable',NOT pancake AND cert IS NULL AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=mes AND criterio='ATENCIONES'));
END $function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_chat_dni_certificar(p_mes date,p_justificacion text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth'
AS $function$
DECLARE act jsonb; mes date; n integer;
BEGIN
  act:=public.f_private_compensacion_chat_dni_actor();
  IF NOT (act->>'admin')::boolean THEN RAISE EXCEPTION 'Solo administración certifica el mes'; END IF;
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  mes:=date_trunc('month',p_mes)::date;
  PERFORM public.f_private_compensacion_chat_dni_editable(mes);
  IF (now() AT TIME ZONE 'America/Lima')::date<mes+interval '1 month' OR length(btrim(coalesce(p_justificacion,'')))<20 THEN
    RAISE EXCEPTION 'Certifica después del fin del mes y sustenta la revisión (mínimo 20 caracteres)'; END IF;
  SELECT count(*) INTO n FROM public.tb_compensacion_chat_dni WHERE periodo=mes AND estado='ACTIVO';
  IF n=0 THEN RAISE EXCEPTION 'No hay chats activos para certificar'; END IF;
  INSERT INTO public.tb_compensacion_chat_dni_mes(periodo,certificacion,id_usuario)
  VALUES(mes,jsonb_build_object('actor',(act->>'id_usuario')::bigint,'fecha',now(),'justificacion',btrim(p_justificacion),'chats_activos',n),(act->>'id_usuario')::bigint);
  RETURN jsonb_build_object('periodo',mes,'estado','CERTIFICADA','chats_activos',n);
END $function$;

-- Reabre un mes certificado por error, solo antes de adjudicar.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_chat_dni_reabrir(p_mes date,p_justificacion text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth'
AS $function$
DECLARE act jsonb; mes date;
BEGIN
  act:=public.f_private_compensacion_chat_dni_actor();
  IF NOT (act->>'admin')::boolean THEN RAISE EXCEPTION 'Solo administración reabre el mes'; END IF;
  IF p_mes IS NULL OR length(btrim(coalesce(p_justificacion,'')))<10 THEN RAISE EXCEPTION 'Indica mes y justificación (mínimo 10 caracteres)'; END IF;
  mes:=date_trunc('month',p_mes)::date;
  PERFORM pg_advisory_xact_lock(hashtextextended('PANCAKE:'||mes::text,0));
  PERFORM public.f_private_compensacion_pancake_abierto(mes);
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=mes AND criterio='ATENCIONES') THEN
    RAISE EXCEPTION 'El mes ya fue adjudicado'; END IF;
  DELETE FROM public.tb_compensacion_chat_dni_mes WHERE periodo=mes;
  IF NOT FOUND THEN RAISE EXCEPTION 'El mes no está certificado'; END IF;
  RETURN jsonb_build_object('periodo',mes,'estado','EN_REVISION');
END $function$;

-- Reemplazos de funciones instaladas (SQL79/80).
CREATE OR REPLACE FUNCTION public.f_private_compensacion_mes_ranking(p_mes date, p_criterio text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE resultado jsonb; BEGIN
 IF p_mes IS NULL OR p_mes<>date_trunc('month',p_mes)::date OR p_criterio NOT IN('ATENCIONES','CALIFICACIONES') OR p_criterio IS NULL THEN RAISE EXCEPTION 'Criterio o mes inválido'; END IF;
 WITH equipo AS (
 SELECT DISTINCT ON(c.id) c.id,c.nombre_completo,a.id_sucursal,
 public.f_private_compensacion_puntualidad_mes(p_mes,c.id) puntualidad
 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
 JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
 WHERE a.fecha_inicio<p_mes+interval '1 month' AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_mes)
 AND c.fecha_ingreso<p_mes+interval '1 month' AND (c.fecha_cese IS NULL OR c.fecha_cese>=p_mes)
 ORDER BY c.id,a.fecha_inicio DESC,a.id DESC
 ), fuente AS (
 SELECT eq.*,
 CASE WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes)
 THEN (SELECT count(*) FROM public.tb_compensacion_pancake_conversacion pc WHERE pc.periodo=p_mes AND pc.id_colaborador=eq.id AND pc.efectiva)
 ELSE (SELECT count(*) FROM public.tb_compensacion_chat_dni cd WHERE cd.periodo=p_mes AND cd.id_colaborador=eq.id AND cd.estado='ACTIVO') END atenciones,
 (SELECT count(*) FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
 WHERE te.codigo='CALIFICACION_PRESENCIAL' AND ev.id_colaborador_beneficiario=eq.id AND ev.periodo_imputacion=p_mes
 AND ev.estado_evento IN('APROBADO','LIQUIDADO')
 AND public.f_private_compensacion_calificacion_valida(ev.datos,ev.descripcion,eq.id,ev.criterios_validacion_snapshot->'validez_calificacion')
 AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia ref
 CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) op
 WHERE ref.id_evento=ev.id AND ref.tipo_referencia='OPERACION' AND (op->>'pagada')::boolean)) estrellas,
 (SELECT count(DISTINCT coalesce(op->>'raiz',op->>'id')) FROM public.tb_compensacion_evento ev
 JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
 JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.tipo_referencia='OPERACION'
 CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) op
 WHERE te.codigo='CALIFICACION_PRESENCIAL' AND ev.id_colaborador_beneficiario=eq.id AND ev.periodo_imputacion=p_mes
 AND ev.estado_evento IN('APROBADO','LIQUIDADO') AND (op->>'pagada')::boolean
 AND public.f_private_compensacion_calificacion_valida(ev.datos,ev.descripcion,eq.id,ev.criterios_validacion_snapshot->'validez_calificacion')) presenciales,
 (NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes)
 OR EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_identidad pi WHERE pi.periodo=p_mes AND pi.id_colaborador=eq.id)) vinculada
 FROM equipo eq
 ), orden AS (
 SELECT id,dense_rank() OVER(ORDER BY CASE WHEN p_criterio='ATENCIONES' THEN atenciones ELSE estrellas END DESC,
 CASE WHEN p_criterio='CALIFICACIONES' THEN presenciales ELSE 0 END DESC) puesto
 FROM fuente WHERE puntualidad->>'estado'='CONSERVA' AND CASE WHEN p_criterio='ATENCIONES' THEN atenciones ELSE estrellas END>0
 ) SELECT jsonb_build_object('periodo',p_mes,'criterio',p_criterio,'bolsa_centimos',10000,
 'fuente',CASE WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes) THEN 'PANCAKE' WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni cd WHERE cd.periodo=p_mes AND cd.estado='ACTIVO') THEN 'CHATS_DNI' ELSE NULL END,
 'revision_fuente',(SELECT revision FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes),
 'certificada',EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND certificacion IS NOT NULL)
 OR EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni_mes WHERE periodo=p_mes),
 'estado',CASE WHEN p_criterio='ATENCIONES' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes) AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni cd WHERE cd.periodo=p_mes AND cd.estado='ACTIVO') THEN 'SIN_FUENTE'
 WHEN count(*)=0 OR bool_or((p_criterio='ATENCIONES' AND NOT vinculada) OR coalesce(puntualidad->>'estado','SIN_DATOS') NOT IN('CONSERVA','PERDIDO'))
 OR (p_criterio='ATENCIONES' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND certificacion IS NOT NULL)
 AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni_mes WHERE periodo=p_mes)) THEN 'EN_REVISION'
 WHEN count(*) FILTER(WHERE o.puesto=1)=0 THEN 'SIN_CANDIDATOS' ELSE 'LISTO' END,
 'candidatos',coalesce(jsonb_agg(jsonb_build_object('id_colaborador',f.id,'nombre',f.nombre_completo,'id_sucursal',f.id_sucursal,
 'atenciones',atenciones,'calificaciones',estrellas,'presenciales',presenciales,'puntualidad',puntualidad,'puesto',o.puesto)
 ORDER BY f.id),'[]')) INTO resultado FROM fuente f LEFT JOIN orden o ON o.id=f.id;
 RETURN resultado||jsonb_build_object('version',md5(resultado::text));
END $function$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_pancake_estado(p_mes date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
BEGIN
 PERFORM public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF p_mes IS NULL OR p_mes<>date_trunc('month',p_mes)::date THEN RAISE EXCEPTION 'Periodo mensual obligatorio'; END IF;
 RETURN jsonb_build_object('periodo',p_mes,
 'fuente',CASE WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes) THEN 'PANCAKE' WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni cd WHERE cd.periodo=p_mes AND cd.estado='ACTIVO') THEN 'CHATS_DNI' ELSE NULL END,
 'estado',CASE
 WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes) THEN
 CASE WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND certificacion IS NOT NULL) THEN 'CERTIFICADA' ELSE 'EN_REVISION' END
 WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni_mes WHERE periodo=p_mes) THEN 'CERTIFICADA'
 WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni cd WHERE cd.periodo=p_mes AND cd.estado='ACTIVO') THEN 'EN_REVISION'
 ELSE 'SIN_FUENTE' END);
END $function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_pancake_configurar(p_mes date, p_paginas text[], p_identidades jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE actor bigint; r jsonb; BEGIN
 actor:=public.f_private_compensacion_pancake_actor();
 PERFORM pg_advisory_xact_lock(hashtextextended('PANCAKE:'||p_mes::text,0));
 PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
 IF coalesce(cardinality(p_paginas),0)=0 OR cardinality(p_paginas)>100
 OR EXISTS(SELECT 1 FROM unnest(p_paginas) x WHERE x IS NULL OR btrim(x)='' OR length(x)>200)
 OR (SELECT count(DISTINCT x) FROM unnest(p_paginas) x)<>cardinality(p_paginas)
 OR jsonb_typeof(p_identidades) IS DISTINCT FROM 'array' OR jsonb_array_length(p_identidades)>10000 THEN RAISE EXCEPTION 'Páginas e identidades inválidas'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_importacion WHERE periodo=p_mes)
 OR EXISTS(SELECT 1 FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=p_mes) THEN
 RAISE EXCEPTION 'Fuente utilizada: no se cambia el alcance o las identidades'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni cd WHERE cd.periodo=p_mes AND cd.estado='ACTIVO') OR EXISTS(SELECT 1 FROM public.tb_compensacion_chat_dni_mes WHERE periodo=p_mes) THEN
 RAISE EXCEPTION 'El mes ya usa el registro de chats por DNI; no se mezcla con Pancake'; END IF;
 INSERT INTO public.tb_compensacion_pancake_mes(periodo,paginas,id_usuario) VALUES(p_mes,p_paginas,actor)
 ON CONFLICT(periodo) DO UPDATE SET paginas=excluded.paginas,id_usuario=actor,revision=tb_compensacion_pancake_mes.revision+1,certificacion=NULL;
 DELETE FROM public.tb_compensacion_pancake_identidad WHERE periodo=p_mes;
 FOR r IN SELECT value FROM jsonb_array_elements(p_identidades) LOOP
 IF NOT coalesce(r->>'pagina'=ANY(p_paginas),false) OR length(btrim(coalesce(r->>'usuario_externo','')))=0
 OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
 JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4
 JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
 JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
 WHERE c.id=(r->>'id_colaborador')::bigint AND a.fecha_inicio<(p_mes+interval '1 month')
 AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_mes)) THEN RAISE EXCEPTION 'Identidad sin asignación ATC válida'; END IF;
 INSERT INTO public.tb_compensacion_pancake_identidad VALUES(p_mes,r->>'pagina',r->>'usuario_externo',(r->>'id_colaborador')::bigint);
 END LOOP;
 RETURN jsonb_build_object('periodo',p_mes,'estado','FUENTE_PENDIENTE');
END $function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE((p_ruta NOT LIKE '/compensaciones/%' AND p_ruta<>'/compensaciones')
    OR p_ruta = ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/calificaciones',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/referidos',
    '/compensaciones/llamadas','/compensaciones/tarjetas-erroneas','/compensaciones/atenciones','/compensaciones/chats-dni',
    '/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/tiktok_live'
  ]::text[]), false);
$function$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_chat_dni_actor(),public.f_private_compensacion_chat_dni_editable(date),
  public.f_private_compensacion_mes_ranking(date,text),public.f_private_compensacion_atc_ruta_permitida(text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_chat_dni(text,date,uuid),public.f_post_compensacion_chat_dni_anular(bigint,text),
  public.f_get_compensacion_chats_dni(date,bigint,integer,integer),public.f_post_compensacion_chat_dni_certificar(date,text),
  public.f_post_compensacion_chat_dni_reabrir(date,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_chat_dni(text,date,uuid),public.f_post_compensacion_chat_dni_anular(bigint,text),
  public.f_get_compensacion_chats_dni(date,bigint,integer,integer),public.f_post_compensacion_chat_dni_certificar(date,text),
  public.f_post_compensacion_chat_dni_reabrir(date,text) TO authenticated;

-- Menu: "Chats por DNI" bajo Gestion comercial, para ATC y administradores que ya tienen "Mis atenciones".
DO $menu$
DECLARE activo bigint; actor bigint; padre bigint; destino bigint; usuario record; existente bigint;
BEGIN
  LOCK TABLE public.tb_usuario,public.tb_permiso_menu,public.tb_permiso_usuario IN SHARE ROW EXCLUSIVE MODE;
  SELECT u.id INTO STRICT actor FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado
    WHERE u.auth_user_id=auth.uid() AND upper(btrim(e.nombre))='ACTIVO' AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false));
  SELECT id INTO STRICT activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO';
  SELECT id_padre INTO STRICT padre FROM public.tb_permiso_menu WHERE ruta='/compensaciones/atenciones' AND id_estado=activo;
  SELECT id INTO destino FROM public.tb_permiso_menu WHERE ruta='/compensaciones/chats-dni';
  IF destino IS NULL THEN
    INSERT INTO public.tb_permiso_menu(nombre,id_padre,ruta,orden,id_estado,id_usuario)
    VALUES('Chats por DNI',padre,'/compensaciones/chats-dni',6,activo,actor) RETURNING id INTO destino;
  ELSE
    UPDATE public.tb_permiso_menu SET id_estado=activo WHERE id=destino AND id_estado<>activo;
  END IF;
  FOR usuario IN SELECT u.id FROM public.tb_usuario u WHERE u.id_rol IN(1,4) AND u.id_estado=activo AND EXISTS(
      SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      WHERE pu.id_usuario=u.id AND pu.id_estado=activo AND pm.id_estado=activo AND pm.ruta='/compensaciones/atenciones')
    ORDER BY u.id
  LOOP
    SELECT pu.id INTO existente FROM public.tb_permiso_usuario pu WHERE pu.id_usuario=usuario.id AND pu.id_permiso_menu=destino;
    IF existente IS NULL THEN
      PERFORM public.f_post_tb_permiso_usuario(usuario.id,destino,activo,actor);
    ELSIF NOT EXISTS(SELECT 1 FROM public.tb_permiso_usuario WHERE id=existente AND id_estado=activo) THEN
      PERFORM public.f_patch_tb_permiso_usuario(existente,p_id_estado=>activo,p_id_usuario_registra=>actor);
    END IF;
  END LOOP;
END;
$menu$;
NOTIFY pgrst,'reload schema';
COMMIT;

-- DROP informativo; no ejecutar el resultado al instalar.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_chat_dni_actor','f_private_compensacion_chat_dni_editable','f_post_compensacion_chat_dni',
  'f_post_compensacion_chat_dni_anular','f_get_compensacion_chats_dni','f_post_compensacion_chat_dni_certificar','f_post_compensacion_chat_dni_reabrir')
ORDER BY n.nspname,p.proname;
-- DROP informativo de tablas nuevas (borra datos): DROP TABLE IF EXISTS public.tb_compensacion_chat_dni_mes, public.tb_compensacion_chat_dni;
