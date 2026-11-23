import { Save01 } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { CompensacionDatePicker } from "../shared/compensacion-date-picker";
import { CompensacionNoteField } from "../shared/compensacion-note-field";
import { CompensacionPanel } from "../shared/compensacion-panel";

export type MarketingCampaignValues = Record<string, string>;
const channels = ["TIKTOK", "INSTAGRAM", "FACEBOOK", "YOUTUBE", "WHATSAPP", "OTRO"];

export const MarketingCampaignForm = ({
    campaign,
    onChange,
    saving,
    onSave,
}: {
    campaign: MarketingCampaignValues;
    onChange: (update: (old: MarketingCampaignValues) => MarketingCampaignValues) => void;
    saving: boolean;
    onSave: () => void;
}) => (
    <CompensacionPanel title="Registrar Campaña">
        <div className="flex flex-wrap items-end gap-3 [&_label]:whitespace-nowrap">
            <div className="min-w-48 flex-1">
                <Input
                    label="Nombre"
                    size="sm"
                    value={campaign.nombre}
                    onChange={(v) => onChange((old) => ({ ...old, nombre: v }))}
                    isRequired
                    maxLength={200}
                />
            </div>
            <div className="w-40">
                <Select
                    label="Canal"
                    size="sm"
                    selectedKey={campaign.canal}
                    onSelectionChange={(v) => onChange((old) => ({ ...old, canal: String(v) }))}
                    items={channels.map((id) => ({ id, label: id }))}
                >
                    {(item) => <Select.Item {...item} />}
                </Select>
            </div>
            <div className="min-w-56 flex-1">
                <CompensacionNoteField label="Descripción" value={campaign.descripcion} onChange={(v) => onChange((old) => ({ ...old, descripcion: v }))} />
            </div>
            <div className="w-40 shrink-0">
                <CompensacionDatePicker label="Inicio" value={campaign.fecha_inicio} onChange={(v) => onChange((old) => ({ ...old, fecha_inicio: v }))} />
            </div>
            <Button
                size="sm"
                color="primary"
                iconLeading={Save01}
                isDisabled={saving || campaign.nombre.trim().length < 3 || campaign.descripcion.trim().length < 3}
                onClick={onSave}
            >
                Guardar
            </Button>
        </div>
    </CompensacionPanel>
);
