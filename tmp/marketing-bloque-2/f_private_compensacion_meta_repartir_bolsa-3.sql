CREATE OR REPLACE FUNCTION public.f_private_compensacion_meta_repartir_bolsa(p_bolsa numeric, p_poblacion integer, p_posicion integer)
 RETURNS numeric
 LANGUAGE plpgsql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE centavos bigint; base bigint; sobrantes bigint;
BEGIN
  IF p_bolsa IS NULL OR p_bolsa<0 OR p_poblacion IS NULL OR p_poblacion<1
     OR p_posicion IS NULL OR p_posicion<1 OR p_posicion>p_poblacion THEN
    RAISE EXCEPTION 'Bolsa o posición de reparto inválida';
  END IF;
  centavos:=round(p_bolsa*100)::bigint;
  base:=centavos/p_poblacion;
  sobrantes:=mod(centavos,p_poblacion);
  RETURN (base+CASE WHEN p_posicion<=sobrantes THEN 1 ELSE 0 END)::numeric/100;
END;
$function$
