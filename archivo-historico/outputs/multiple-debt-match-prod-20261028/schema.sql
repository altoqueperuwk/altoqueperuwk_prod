CREATE TABLE IF NOT EXISTS public.tb_pago_deuda_match_distribucion (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_operacion_retorno bigint NOT NULL REFERENCES public.tb_operacion_proceso(id),
  id_pago_deuda bigint NOT NULL REFERENCES public.tb_operacion_proceso(id),
  monto numeric(18,2) NOT NULL CHECK (monto > 0),
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  UNIQUE (id_operacion_retorno, id_pago_deuda),
  CHECK (id_operacion_retorno <> id_pago_deuda)
);
CREATE INDEX IF NOT EXISTS idx_pago_deuda_match_distribucion_deuda
  ON public.tb_pago_deuda_match_distribucion(id_pago_deuda);
ALTER TABLE public.tb_pago_deuda_match_distribucion ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tb_pago_deuda_match_distribucion FROM anon, authenticated;

