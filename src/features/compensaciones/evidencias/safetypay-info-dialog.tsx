import { CompensacionInfoDialog } from "../shared/compensacion-info-dialog";

/** Fuente: contexto-actual/01-reglas-y-flujos.md y fuentes/roles/02-jefe-de-tienda.md, Meta de Sede. */
export const SafetyPayInfoDialog = ({ isStoreManager, isAdvisor, onClose }: { isStoreManager: boolean; isAdvisor: boolean; onClose: () => void }) => (
    <CompensacionInfoDialog
        title="Información de SafetyPay"
        resumen={[
            {
                concepto: isStoreManager ? "Bono por Meta de Sede (SafetyPay)" : "Bono de Sede SafetyPay",
                tipo: { label: "Bono (+)", tone: "success" },
                ...(isStoreManager ? { monto: "S/ 200.00" } : {}),
                observacion: isStoreManager
                    ? "Requiere alcanzar el 100% de la meta mensual y que Administración confirme que no hubo descuido de chats."
                    : isAdvisor
                      ? "El umbral visible corresponde al 80% de la meta de sede y no confirma un pago aprobado."
                      : "El monto y la elegibilidad dependen del perfil beneficiario y de la configuración vigente.",
            },
        ]}
        pasos={[
            "Registras los códigos de SafetyPay; solo las operaciones pagadas suman a la meta.",
            isStoreManager
                ? "La sede debe alcanzar el 100% y completar la revisión de calidad y cuota diaria configurada."
                : isAdvisor
                  ? "El sistema muestra el avance de la sede y el umbral alcanzado."
                  : "El sistema muestra el avance y las revisiones registradas para la sede.",
            "Administración revisa la elegibilidad y resuelve el bono según las reglas vigentes.",
        ]}
        nota={
            isStoreManager
                ? "Un reporte pendiente queda en revisión y no anula el bono. El control diario de calidad no aprueba ni anula por sí solo."
                : "El avance y el umbral no equivalen a una aprobación ni a un pago."
        }
        onClose={onClose}
    />
);
