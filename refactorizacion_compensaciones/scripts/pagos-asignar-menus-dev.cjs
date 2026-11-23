/** Desarrollo: asigna a Jefe Superior (10) y Encargados (8, 9) de Pagos las mismas opciones de Compensaciones que la política de Pagos.
 *  Idempotente: reactiva o inserta solo las que faltan. --simular (ROLLBACK, por defecto) | --apply. */
const assert = require("node:assert/strict");
const { connection } = require("./db-development.cjs");
const args = process.argv.slice(2),
    pg = args.find((x) => x.startsWith("--pg-module="));
assert(pg && args.every((x) => x === "--apply" || x === "--simular" || x.startsWith("--pg-module=")), "Argumentos inválidos");
const USUARIOS = [8, 9, 10];
const RUTAS = [
    "resumen",
    "asistencia",
    "atenciones",
    "referidos",
    "calificaciones",
    "auditoria-activa",
    "incidencias",
    "otros-bonos/bono_puntualidad",
    "otros-bonos/tiktok_live",
    "otros-bonos/propuesta_innovacion",
    "otros-bonos/reporte_abandono",
].map((r) => `/compensaciones/${r}`);
(async () => {
    const c = connection(pg.slice(12));
    await c.connect();
    try {
        await c.query("BEGIN");
        const activo = (await c.query("SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1")).rows[0].id;
        const admin = (await c.query("SELECT id FROM public.tb_usuario WHERE id_rol=1 ORDER BY id LIMIT 1")).rows[0].id;
        for (const u of USUARIOS) {
            for (const ruta of RUTAS) {
                const m = (await c.query("SELECT id FROM public.tb_permiso_menu WHERE ruta=$1 ORDER BY id LIMIT 1", [ruta])).rows[0];
                assert(m, `Falta menú ${ruta}`);
                const e = (await c.query("SELECT id,id_estado FROM public.tb_permiso_usuario WHERE id_usuario=$1 AND id_permiso_menu=$2", [u, m.id])).rows[0];
                if (!e)
                    await c.query("INSERT INTO public.tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado,id_usuario_registra) VALUES($1,$2,$3,$4)", [
                        u,
                        m.id,
                        activo,
                        admin,
                    ]);
                else if (String(e.id_estado) !== String(activo)) await c.query("UPDATE public.tb_permiso_usuario SET id_estado=$1 WHERE id=$2", [activo, e.id]);
            }
        }
        const n = (
            await c.query(
                "SELECT pu.id_usuario,count(*) FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu WHERE pu.id_usuario=ANY($1) AND pu.id_estado=$2 AND pm.ruta LIKE '/compensaciones%' GROUP BY 1 ORDER BY 1",
                [USUARIOS, activo],
            )
        ).rows;
        console.log(n);
        if (args.includes("--apply")) {
            await c.query("COMMIT");
            console.log("Aplicado");
        } else {
            await c.query("ROLLBACK");
            console.log("ROLLBACK (simulación)");
        }
    } catch (e) {
        await c.query("ROLLBACK").catch(() => {});
        console.error("FALLO:", e.message);
        process.exitCode = 1;
    } finally {
        await c.end();
    }
})();
