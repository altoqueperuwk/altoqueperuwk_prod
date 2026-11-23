CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_revision(j jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE r public.tb_compensacion_captacion_revision%ROWTYPE; u public.tb_usuario%ROWTYPE;
 h text; estado text; elegible boolean; protegido boolean; propio boolean; permiso boolean; periodo_pago date;
BEGIN
 h:=public.f_private_compensacion_captacion_huella(j);
 SELECT * INTO r FROM public.tb_compensacion_captacion_revision WHERE id_cliente=(j->>'id')::bigint AND id_colaborador=(j->>'id_colaborador')::bigint ORDER BY id DESC LIMIT 1;
 SELECT * INTO u FROM public.tb_usuario WHERE auth_user_id=auth.uid();
 elegible:=j->>'estado'='BONO_HABILITADO' AND (j->>'ganancia')::numeric>0
  AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada WHERE id_operacion_proceso=(j->>'id_operacion')::bigint)
  AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado((j->>'id_operacion')::bigint)->>'pagada')::boolean,false);
 estado:=CASE WHEN NOT coalesce(elegible,false) THEN 'NO_ELEGIBLE' WHEN r.id IS NULL THEN 'PENDIENTE_APROBACION'
  WHEN r.huella IS DISTINCT FROM h THEN 'REQUIERE_REVISION' ELSE r.decision END;
 periodo_pago:=date_trunc('month',(j->>'fecha_efectiva')::timestamptz AT TIME ZONE 'America/Lima')::date;
 protegido:=EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=periodo_pago AND estado_periodo IN('APROBADO','CERRADO')) OR EXISTS(
  SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo p ON p.id=l.id_periodo
  WHERE l.id_colaborador=(j->>'id_colaborador')::bigint AND p.periodo=periodo_pago AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
 propio:=EXISTS(SELECT 1 FROM public.tb_cliente WHERE id=(j->>'id')::bigint AND id_usuario=u.id)
  OR EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador WHERE id=(j->>'id_colaborador')::bigint AND id_usuario=u.id);
 permiso:=coalesce(u.flag_super_admin,false) OR u.id_rol=1 AND EXISTS(
  SELECT 1 FROM jsonb_array_elements_text(public.f_get_tb_navegacion_x_usuario(u.id)->'rutas_permitidas') x
  WHERE x=CASE WHEN j->>'canal'='TIKTOK_LIVE' THEN '/compensaciones/otros-bonos/tiktok_live' ELSE '/compensaciones/atenciones' END);
 RETURN jsonb_build_object('estado_aprobacion',estado,'comision_propuesta',j->'ganancia',
  'ganancia',CASE WHEN estado='APROBADO' THEN (j->>'ganancia')::numeric ELSE 0 END,
  'revision_version',md5(h||coalesce(r.id::text,'')),'motivo_revision',r.motivo,'fecha_revision',r.fecha_revision,
  'revisado_por',(SELECT nombre FROM public.tb_usuario WHERE id=r.id_usuario_revisa),
  'puede_resolver',coalesce(permiso AND NOT propio AND NOT protegido AND elegible AND estado IN('PENDIENTE_APROBACION','REQUIERE_REVISION'),false),
  'bloqueo_revision',CASE WHEN propio THEN 'Requiere un revisor independiente' WHEN protegido THEN 'Periodo o sueldo consolidado: requiere ajuste auditado' WHEN NOT coalesce(elegible,false) THEN 'Primero debe cumplir pago, plazo y regla vigente' ELSE '' END);
END; $function$
