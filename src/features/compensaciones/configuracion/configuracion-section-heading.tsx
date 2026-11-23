import { AlertTriangle, Clock, Coins01, Gift01, Target04, Users01 } from "@untitledui/icons";

export const configurationSections = {
    pagos: { label: "Pagos", icon: Coins01, color: "bg-utility-blue-50 text-utility-blue-700 ring-utility-blue-200", accent: "border-t-utility-blue-500" },
    bonos: { label: "Bonos", icon: Gift01, color: "bg-utility-green-50 text-utility-green-700 ring-utility-green-200", accent: "border-t-utility-green-500" },
    metas: {
        label: "Metas",
        icon: Target04,
        color: "bg-utility-purple-50 text-utility-purple-700 ring-utility-purple-200",
        accent: "border-t-utility-purple-500",
    },
    cargos: {
        label: "Sueldos por cargo",
        icon: Users01,
        color: "bg-utility-blue-50 text-utility-blue-700 ring-utility-blue-200",
        accent: "border-t-utility-blue-500",
    },
    jornadas: {
        label: "Horarios",
        icon: Clock,
        color: "bg-utility-yellow-50 text-utility-yellow-700 ring-utility-yellow-200",
        accent: "border-t-utility-yellow-500",
    },
    penalidades: {
        label: "Penalidades",
        icon: AlertTriangle,
        color: "bg-utility-red-50 text-utility-red-700 ring-utility-red-200",
        accent: "border-t-utility-red-500",
    },
} as const;

export type ConfigurationSection = keyof typeof configurationSections;

export const ConfiguracionSectionHeading = ({
    section,
    title,
    description,
    inset = true,
}: {
    section: ConfigurationSection;
    title: string;
    description: string;
    inset?: boolean;
}) => {
    const { icon: Icon, color } = configurationSections[section];
    return (
        <div className={`flex items-start gap-3 ${inset ? "px-4 pt-3 pb-5" : ""}`}>
            <span className={`flex size-8 shrink-0 items-center justify-center rounded-xl ring-1 ring-inset ${color}`}>
                <Icon className="size-4" aria-hidden="true" />
            </span>
            <div className="min-w-0">
                <h2 className="text-xs font-medium text-tertiary">{title}</h2>
                <p className="mt-1 text-xs text-tertiary">{description}</p>
            </div>
        </div>
    );
};
