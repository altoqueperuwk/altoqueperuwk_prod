CREATE OR REPLACE FUNCTION public.f_private_compensacion_pancake_csv(p_original text, p_separador text)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE s text:=p_original; i integer:=1; n integer; ch text; token text:=''; quoted boolean:=false;
 closed boolean:=false; row_data text[]:='{}'; headers text[]; result jsonb:='[]'; obj jsonb; j integer;
BEGIN
 IF p_separador IS NULL OR p_separador NOT IN(',', ';',E'\t') THEN RAISE EXCEPTION 'Separador CSV inválido'; END IF;
 IF left(s,1)=chr(65279) THEN s:=substr(s,2); END IF; n:=length(s);
 WHILE i<=n+1 LOOP
 ch:=CASE WHEN i=n+1 THEN E'\n' ELSE substr(s,i,1) END;
 IF quoted THEN
 IF i>n THEN RAISE EXCEPTION 'CSV con comillas sin cerrar'; END IF;
 IF ch='"' THEN
 IF substr(s,i+1,1)='"' THEN token:=token||'"'; i:=i+1;
 ELSE quoted:=false; closed:=true; END IF;
 ELSE token:=token||ch; END IF;
 ELSE
 IF ch='"' AND token='' AND NOT closed THEN quoted:=true;
 ELSIF ch=p_separador OR ch IN(E'\n',E'\r') THEN
 row_data:=array_append(row_data,token); token:=''; closed:=false;
 IF cardinality(row_data)>100 THEN RAISE EXCEPTION 'CSV supera 100 columnas'; END IF;
 IF ch<>p_separador THEN
 IF NOT(cardinality(row_data)=1 AND row_data[1]='') THEN
 IF headers IS NULL THEN
 headers:=row_data;
 IF EXISTS(SELECT 1 FROM unnest(headers) h WHERE btrim(h)='') OR (SELECT count(DISTINCT h) FROM unnest(headers) h)<>cardinality(headers) THEN
 RAISE EXCEPTION 'Cabeceras CSV vacías o repetidas'; END IF;
 ELSE
 IF cardinality(row_data)<>cardinality(headers) THEN RAISE EXCEPTION 'Fila CSV con columnas distintas'; END IF;
 obj:='{}'; FOR j IN 1..cardinality(headers) LOOP obj:=obj||jsonb_build_object(headers[j],row_data[j]); END LOOP;
 result:=result||jsonb_build_array(obj);
 IF jsonb_array_length(result)>20000 THEN RAISE EXCEPTION 'CSV supera 20000 conversaciones'; END IF;
 END IF;
 END IF;
 row_data:='{}';
 IF ch=E'\r' AND substr(s,i+1,1)=E'\n' THEN i:=i+1; END IF;
 END IF;
 ELSIF closed OR ch='"' THEN RAISE EXCEPTION 'Comillas CSV mal ubicadas';
 ELSE token:=token||ch; END IF;
 END IF;
 IF length(token)>100000 THEN RAISE EXCEPTION 'Campo CSV demasiado largo'; END IF;
 i:=i+1;
 END LOOP;
 IF headers IS NULL THEN RAISE EXCEPTION 'CSV sin cabeceras'; END IF;
 RETURN result;
END $function$
