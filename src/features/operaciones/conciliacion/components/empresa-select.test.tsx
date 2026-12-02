import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { EmpresaSelect } from "./empresa-select";

afterEach(cleanup);

describe("selector de empresa", () => {
    it("busca dentro de la lista y elige la empresa", async () => {
        const onChange = vi.fn();
        const empresas = [
            { id: 1, label: "Hueso Cash" },
            { id: 2, label: "Capital Nova" },
        ];
        render(<EmpresaSelect empresas={empresas} seleccionada={1} placeholder="Selecciona" onChange={onChange} />);

        fireEvent.click(screen.getByRole("button", { name: "Empresa: Hueso Cash" }));
        fireEvent.change(await screen.findByRole("searchbox"), { target: { value: "capi" } });
        expect(screen.getAllByRole("option")).toHaveLength(1);
        fireEvent.click(screen.getByRole("option", { name: "Capital Nova" }));

        expect(onChange).toHaveBeenCalledWith(2);
        expect(screen.queryByRole("listbox")).not.toBeInTheDocument();
    });
});
