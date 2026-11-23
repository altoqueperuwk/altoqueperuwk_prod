"""Renderiza todas las páginas del PDF de prueba con PDFium; no modifica el PDF."""
import hashlib
import json
import pathlib
import sys
import pypdfium2 as pdfium

source = pathlib.Path(sys.argv[1]).resolve()
target = pathlib.Path(sys.argv[2]).resolve()
target.mkdir(parents=True, exist_ok=True)
document = pdfium.PdfDocument(str(source))
pages = []
for index in range(len(document)):
    page = document[index]
    image = page.render(scale=2).to_pil()
    filename = target / f"pdf-pagina-{index + 1:02}.png"
    image.save(filename)
    pages.append({"page": index + 1, "width": image.width, "height": image.height, "png": str(filename)})
    page.close()
document.close()
result = {"source": str(source), "sha256": hashlib.sha256(source.read_bytes()).hexdigest(), "pages": pages}
(target / "pdf-verificacion.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
print(json.dumps(result))
