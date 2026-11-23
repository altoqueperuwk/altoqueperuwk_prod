import { Cell, Pie, PieChart, ResponsiveContainer, Tooltip } from "recharts";
import { ChartLegendContent, ChartTooltipContent } from "@/components/application/charts/charts-base";
import { CompensacionPanel } from "../shared/compensacion-panel";
import type { SafetyPayAgrupacion } from "./safetypay-panel.service";

const palette = [
    "text-utility-brand-600",
    "text-utility-brand-500",
    "text-utility-brand-400",
    "text-utility-brand-300",
    "text-utility-gray-400",
    "text-utility-green-500",
];
const money = (value: number) => new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" }).format(value);

/** Anillos concéntricos: cada categoría representa su participación en el total. */
export const SafetyPayPieChart = ({
    title,
    rows,
    count = false,
    busy,
    unavailable = false,
}: {
    title: string;
    rows: SafetyPayAgrupacion[];
    count?: boolean;
    busy: boolean;
    unavailable?: boolean;
}) => {
    const data = rows
        .map((row, index) => ({ name: row.nombre, value: Number(count ? row.cantidad : row.monto), className: palette[index % palette.length] }))
        .filter((row) => Number.isFinite(row.value) && row.value > 0);
    const total = data.reduce((sum, row) => sum + row.value, 0);
    const format = (value: number) => (count ? `${value} código(s)` : money(value));
    const ringWidth = Math.min(14, 42 / Math.max(1, data.length));
    const ringGap = Math.min(4, ringWidth / 3);
    return (
        <section aria-label={title} className="min-w-0">
            <CompensacionPanel title={title}>
                {busy || unavailable || !total ? (
                    <p className="flex h-[11.2rem] items-center text-xs text-tertiary">
                        {unavailable ? "Consulta no disponible." : busy ? "Consultando…" : "Sin códigos registrados en este mes."}
                    </p>
                ) : (
                    <div className="flex h-[11.2rem] items-center gap-3">
                        <div className="relative aspect-square w-[55%] max-w-[11.2rem] shrink-0">
                            <div
                                role="img"
                                aria-label={`${title}: ${data.map((row) => `${row.name}: ${format(row.value)}`).join("; ")}`}
                                className="h-full w-full"
                            >
                                <ResponsiveContainer width="100%" height="100%" initialDimension={{ width: 179, height: 179 }}>
                                    <PieChart accessibilityLayer={false} margin={{ top: 0, bottom: 0, left: 0, right: 0 }}>
                                        <Tooltip content={<ChartTooltipContent isPieChart formatter={(value) => format(Number(value))} />} />
                                        {data.map((row, index) => {
                                            const outerRadius = 116 - index * (ringWidth + ringGap);
                                            const innerRadius = outerRadius - ringWidth;
                                            return (
                                                <Pie
                                                    key={row.name}
                                                    data={[
                                                        { name: row.name, value: row.value },
                                                        { name: "Resto", value: total - row.value },
                                                    ]}
                                                    dataKey="value"
                                                    nameKey="name"
                                                    fill="currentColor"
                                                    innerRadius={`${innerRadius / 1.28}%`}
                                                    outerRadius={`${outerRadius / 1.28}%`}
                                                    startAngle={90}
                                                    endAngle={-270}
                                                    cornerRadius={ringWidth / 2}
                                                    stroke="none"
                                                    isAnimationActive={false}
                                                >
                                                    <Cell className={row.className} fill="currentColor" />
                                                    <Cell fill="var(--color-border-secondary)" />
                                                </Pie>
                                            );
                                        })}
                                    </PieChart>
                                </ResponsiveContainer>
                            </div>
                            <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center gap-1">
                                <span className="text-xs text-tertiary">Total</span>
                                <span className="text-sm font-semibold whitespace-nowrap text-primary tabular-nums">{format(total)}</span>
                            </div>
                        </div>
                        <div className="max-h-full min-w-0 flex-1 overflow-y-auto">
                            <ChartLegendContent
                                layout="vertical"
                                align="left"
                                className="pl-0 [&_li]:items-start [&_li]:text-xs [&_li]:break-words [&_li>span]:mt-1 [&_li>span]:shrink-0"
                                payload={data.map((row) => ({
                                    value: `${row.name} · ${format(row.value)}`,
                                    color: `var(--color-${row.className.replace("text-", "")})`,
                                }))}
                            />
                        </div>
                    </div>
                )}
            </CompensacionPanel>
        </section>
    );
};
