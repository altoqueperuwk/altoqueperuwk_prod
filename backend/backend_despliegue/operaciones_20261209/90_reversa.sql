-- Retira la consulta del aviso. La web sigue funcionando; solo deja de avisar.
DROP FUNCTION IF EXISTS public.f_get_tb_operacion_aviso_solicitudes(text[], bigint, bigint);
NOTIFY pgrst, 'reload schema';
