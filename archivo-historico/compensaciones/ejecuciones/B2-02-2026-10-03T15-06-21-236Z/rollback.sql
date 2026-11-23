BEGIN;
DROP FUNCTION IF EXISTS public.f_get_tb_asistencia_panel(date,date,bigint,bigint,character varying,character varying,integer,integer);
DROP FUNCTION IF EXISTS public.f_private_asistencia_estados_visualizacion(timestamptz,timestamptz,timestamptz,timestamptz,integer,character varying,boolean);
COMMIT;
