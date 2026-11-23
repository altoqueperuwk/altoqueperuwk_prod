import { CompensacionHeading } from "../shared/compensacion-heading";

export const AsistenciaHeader = ({ personal = false }: { personal?: boolean }) => (
    <header className="flex flex-wrap items-center justify-between gap-4">
        <CompensacionHeading section="asistencia" title={personal ? "Mi Asistencia" : "Asistencia"} />
    </header>
);
