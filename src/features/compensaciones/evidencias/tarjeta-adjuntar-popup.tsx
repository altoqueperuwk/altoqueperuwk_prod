import { useState } from "react";
import { Save01, Trash01, XClose } from "@untitledui/icons";
import { FileUploadDropZone } from "@/components/application/file-upload/file-upload-base";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { useAlert } from "@/components/shared/alert-center";
import { CompensacionDialogFooter } from "../shared/compensacion-dialog-chrome";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionSurface } from "../shared/compensacion-surface";

/** Selección local; el formulario sube la imagen al guardar. Conserva enlaces históricos. */
export const TarjetaAdjuntarPopup = ({
    value,
    file,
    isLocked = false,
    onApply,
    onClose,
}: {
    value: string;
    file: File | null;
    isLocked?: boolean;
    onApply: (value: string, file: File | null) => void;
    onClose: () => void;
}) => {
    const notify = useAlert();

    const [draft, setDraft] = useState(value);
    const [draftFile, setDraftFile] = useState(file);

    const apply = () => {
        const link = draft.trim();
        if (!draftFile && link && (!/^https:\/\/\S+$/.test(link) || link.length > 2000)) {
            notify("validation", "Ingresa un enlace HTTPS de evidencia de la detección.");
            return;
        }
        onApply(draftFile ? "" : link, draftFile);
        onClose();
    };
    return (
        <CompensacionSurface title="Adjuntar Evidencia" onClose={onClose}>
            <div className="flex w-full max-w-lg flex-col overflow-hidden rounded-xl border border-secondary bg-primary shadow-xl">
                <CompensacionDialogHeader title={<>Adjuntar Evidencia</>} onClose={onClose} />
                <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4">
                    <FileUploadDropZone
                        labels={{ upload: "Seleccionar archivo", attach: "y adjuntar", drag: "o arrastrar aquí" }}
                        hint="JPG, PNG o WEBP, hasta 5 MB"
                        accept="image/jpeg,image/png,image/webp"
                        allowsMultiple={false}
                        maxSize={5 * 1024 * 1024}
                        isDisabled={isLocked}
                        onDropFiles={(files) => {
                            const next = files[0];
                            if (!next || !["image/jpeg", "image/png", "image/webp"].includes(next.type) || !next.size || next.size > 5 * 1024 * 1024) {
                                notify("validation", "Selecciona una imagen JPG, PNG o WEBP de hasta 5 MB.");
                                return;
                            }
                            setDraftFile(next);
                            setDraft("");
                        }}
                        onDropUnacceptedFiles={() => notify("validation", "Selecciona una imagen JPG, PNG o WEBP.")}
                        onSizeLimitExceed={() => notify("validation", "El archivo debe tener hasta 5 MB.")}
                    />
                    {draftFile && <p className="text-sm break-words text-primary">{draftFile.name}</p>}
                    <Input
                        label="Evidencia"
                        placeholder="Enlace HTTPS de la detección"
                        size="sm"
                        value={draft}
                        isDisabled={isLocked || !!draftFile}
                        maxLength={2000}
                        onChange={(next) => {
                            setDraft(next);
                        }}
                    />
                    {(draft || draftFile) && (
                        <Button
                            size="sm"
                            color="tertiary"
                            iconLeading={Trash01}
                            isDisabled={isLocked}
                            onClick={() => {
                                setDraft("");
                                setDraftFile(null);
                            }}
                        >
                            Quitar
                        </Button>
                    )}
                </div>
                <CompensacionDialogFooter>
                    <Button size="sm" color="primary" iconLeading={Save01} onClick={apply}>
                        Aplicar
                    </Button>
                    <Button size="sm" color="secondary" iconLeading={XClose} onClick={onClose}>
                        Cancelar
                    </Button>
                </CompensacionDialogFooter>
            </div>
        </CompensacionSurface>
    );
};
