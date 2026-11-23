CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_publicacion(p_url text)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE u text:=regexp_replace(btrim(p_url),'#.*$',''); ident text;
BEGIN
 IF u ~* '^https://(www\.)?(youtube\.com|youtu\.be)/' THEN
  ident:=coalesce(substring(u from '(?:[?&]v=|youtu\.be/|/shorts/)([A-Za-z0-9_-]+)'),'');
  IF ident<>'' THEN RETURN 'youtube:'||ident; END IF;
 ELSIF u ~* '^https://([a-z]+\.)?tiktok\.com/' THEN
  ident:=substring(u from '/video/([0-9]+)'); IF ident IS NOT NULL THEN RETURN 'tiktok:'||ident; END IF;
 ELSIF u ~* '^https://(www\.)?instagram\.com/' THEN
  ident:=substring(u from '/(?:reel|p|tv)/([A-Za-z0-9_-]+)'); IF ident IS NOT NULL THEN RETURN 'instagram:'||ident; END IF;
 END IF;
 RETURN regexp_replace(regexp_replace(u,'([?&])(utm_[^=&]+|fbclid)=[^&]*','\1','gi'),'[?&]+$','');
END; $function$
