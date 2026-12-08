-- 90. Reversa. Quita solo las funciones nuevas. Las tablas se conservan con su
-- historial. Publicar antes la version anterior de la web, que no las usa.
BEGIN;
DROP FUNCTION IF EXISTS public.f_post_tb_operacion_carga_observada_estado(bigint, boolean);
DROP FUNCTION IF EXISTS public.f_post_tb_operacion_carga_observada(character varying, bigint, jsonb, boolean);
DROP FUNCTION IF EXISTS public.f_get_tb_operacion_carga_observada(character varying, bigint);
DROP FUNCTION IF EXISTS public.f_patch_tb_pago_deuda_eliminar_comision(bigint);
DROP FUNCTION IF EXISTS public.f_patch_tb_pago_deuda_reiniciar_devolucion(bigint);
DROP FUNCTION IF EXISTS public.f_get_tb_pago_deuda_reversion(bigint);
DROP FUNCTION IF EXISTS public.f_private_pago_deuda_reversion_analisis(bigint);
DROP FUNCTION IF EXISTS public.f_private_pago_deuda_reversion_usuario();
NOTIFY pgrst, 'reload schema';
COMMIT;
