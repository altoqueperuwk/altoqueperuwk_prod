import { createClient } from "@supabase/supabase-js";

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabasePublishableKey = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY;

if (!supabaseUrl || !supabasePublishableKey) {
  throw new Error("Missing Supabase environment variables");
}

export const supabase = createClient(supabaseUrl, supabasePublishableKey, {
  // El latido de la conexión en tiempo real va en un worker: así el aviso de bancos sigue llegando con la pestaña en
  // segundo plano, donde el navegador frena los temporizadores de la página.
  realtime: { worker: typeof Worker !== "undefined" },
});
