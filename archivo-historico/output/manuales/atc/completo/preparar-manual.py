from pathlib import Path
from PIL import Image
from io import BytesIO
import json, base64, hashlib

root = Path(__file__).resolve().parent
data = json.loads((root / 'contenido-manual.json').read_text(encoding='utf-8'))
images = {}
for filename in dict.fromkeys(s[0] for chapter in data['chapters'] for s in chapter['screens']):
    original = Image.open(root / 'capturas' / filename).convert('RGB')
    original.thumbnail((1440, 1600))
    buffer = BytesIO()
    original.save(buffer, 'JPEG', quality=85, optimize=True)
    images[filename] = 'data:image/jpeg;base64,' + base64.b64encode(buffer.getvalue()).decode()
data['images'] = images
pdf = Image.open(root.parent / 'pdf-pagina-2.png').convert('RGB')
pdf.thumbnail((1440, 2000))
buffer = BytesIO()
pdf.save(buffer, 'JPEG', quality=88, optimize=True)
pdf_uri = 'data:image/jpeg;base64,' + base64.b64encode(buffer.getvalue()).decode()
target = root / 'manual-atc-completo.html'
html = target.read_text(encoding='utf-8')
if '__MANUAL_DATA__' not in html:
    raise SystemExit('El HTML ya está preparado; no reemplazar sin restaurar la plantilla.')
html = html.replace('__MANUAL_DATA__', json.dumps(data, ensure_ascii=False).replace('</', '<\\/')).replace('__PDF_IMAGE__', pdf_uri)
target.write_text(html, encoding='utf-8')
files = sorted((root / 'capturas').glob('*'))
manifest = {
    'fecha_local': '2026-11-02', 'zona': 'America/Lima', 'perfil_observado': 'Atención al Cliente',
    'cuenta_observada': 'atc_ivonne', 'origen': 'Navegador integrado: DOM y capturas de la pestaña; no pantalla del equipo',
    'periodos_observados': ['2026-11', '2026-10'], 'opciones': len(data['chapters']),
    'conceptos_pdf': len(data['concepts']), 'pagina_pdf': 2, 'capturas_incluidas': len(images),
    'mutaciones_de_negocio': False,
    'archivos': [{'nombre': p.name, 'sha256': hashlib.sha256(p.read_bytes()).hexdigest(), 'bytes': p.stat().st_size} for p in files],
}
(root / 'fuentes-y-capturas.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding='utf-8')
print(json.dumps({'html_bytes': target.stat().st_size, 'opciones': len(data['chapters']), 'conceptos': len(data['concepts']), 'capturas': len(images)}))
