import { screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";
import { FileUpload } from "@/components/application/file-upload/file-upload-base";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";

describe("Etiquetas de importación de asistencia", () => {
    it("permite textos en español sin cambiar el mecanismo de carga", () => {
        render(
            <FileUpload.DropZone
                accept=".xlsx,.xls,.csv"
                allowsMultiple={false}
                labels={{ upload: "Elegir archivo", attach: "", drag: "o arrástralo aquí" }}
                hint="XLSX, XLS o CSV hasta 20 MB"
            />,
        );
        expect(screen.getAllByRole("button", { name: "Elegir archivo" }).length).toBeGreaterThan(0);
        expect(screen.getByText("o arrástralo aquí")).toBeInTheDocument();
        expect(screen.queryByText("Click to upload")).not.toBeInTheDocument();
        const input = document.querySelector<HTMLInputElement>('input[type="file"]')!;
        expect(input.accept).toBe(".xlsx,.xls,.csv");
        expect(input.multiple).toBe(false);
    });

    it("conserva los textos predeterminados de otros módulos", () => {
        render(<FileUpload.DropZone />);
        expect(screen.getByText("Click to upload")).toBeInTheDocument();
        expect(screen.getByText("and attach files")).toBeInTheDocument();
        expect(screen.getByText("or drag and drop")).toBeInTheDocument();
    });
});
