-- Pruebas unitarias aisladas del reparto de Meta SafetyPay.
-- Ejecutar después del script 46 en una transacción de prueba.
DO $$
DECLARE total numeric; tres numeric;
BEGIN
  IF public.f_private_compensacion_meta_repartir_bolsa(300,3,1)<>100
     OR public.f_private_compensacion_meta_repartir_bolsa(300,3,2)<>100
     OR public.f_private_compensacion_meta_repartir_bolsa(300,3,3)<>100 THEN
    RAISE EXCEPTION 'La bolsa de S/ 300 no se divide correctamente entre tres personas';
  END IF;
  SELECT sum(public.f_private_compensacion_meta_repartir_bolsa(300,7,n)) INTO total
  FROM generate_series(1,7) n;
  IF total<>300 THEN RAISE EXCEPTION 'El reparto de siete personas no conserva la bolsa'; END IF;
  SELECT sum(public.f_private_compensacion_meta_repartir_bolsa(100.01,3,n)) INTO tres
  FROM generate_series(1,3) n;
  IF tres<>100.01 THEN RAISE EXCEPTION 'El reparto de centavos no conserva el total'; END IF;
  BEGIN
    PERFORM public.f_private_compensacion_meta_repartir_bolsa(300,0,1);
    RAISE EXCEPTION 'Debió rechazarse una población vacía';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM='Debió rechazarse una población vacía' THEN RAISE; END IF;
  END;
END $$;

SELECT 'Bonos automaticos: reparto SafetyPay OK' AS resultado;
