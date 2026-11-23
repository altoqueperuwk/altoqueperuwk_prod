import type { AsistenciaSolicitud } from "./asistencia.types";

/** Each existing RPC keeps its own version, permission and closed-period checks. */
export const approveAsistenciaBatch = async (
    requests: AsistenciaSolicitud[],
    reason: string,
    resolve: (id: number, decision: "APROBADA", reason: string) => Promise<unknown>,
) => {
    if (!reason.trim()) throw new Error("El motivo de resolución es obligatorio");
    if (!requests.length || requests.some((item) => !item.puedeResolver || item.esSolicitudPropia || item.estadoSolicitud !== "PENDIENTE"))
        throw new Error("Selecciona únicamente solicitudes pendientes que puedas aprobar");
    const approved: number[] = [];
    const failed: Array<{ id: number; persona: string; message: string }> = [];
    for (const request of requests) {
        try {
            await resolve(request.id, "APROBADA", reason.trim());
            approved.push(request.id);
        } catch (error) {
            failed.push({
                id: request.id,
                persona: request.colaboradorNombre,
                message: error instanceof Error ? error.message : "No fue posible aprobar la solicitud",
            });
        }
    }
    return { approved, failed };
};
