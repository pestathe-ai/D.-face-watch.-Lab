"""Prova il motore di disegno di D. Face Studio in un browser vero (Chromium).

Per ogni configurazione di esempio:
  - esporta i livelli e il watchface.xml come farebbe l'app;
  - ricompone i livelli ruotandoli come l'orologio (anteprima di controllo);
  - salva tutto in build/studio_check/<nome>/.
Uso: python3 studio/tool/check_renderer.py [--quick]
"""
import asyncio, base64, io, json, pathlib, re, sys, xml.dom.minidom
from PIL import Image
from playwright.async_api import async_playwright

ROOT = pathlib.Path(__file__).resolve().parents[2]
HTML = ROOT / 'studio' / 'assets' / 'renderer' / 'renderer.html'
OUT = ROOT / 'build' / 'studio_check'

def _load_presets():
    """Legge i modelli di partenza dal catalogo Dart (stessa fonte dell'app)."""
    import re as _re
    src = (ROOT / 'studio' / 'lib' / 'model' / 'catalog.dart').read_text()
    body = src[src.index('final Map<String, Map<String, dynamic>> presets'):]
    out = {}
    for m in _re.finditer(r"'([^']+)': _cfg\((\{.*?\n  \})\),", body, _re.S):
        js = m.group(2).replace("'", '"')
        js = _re.sub(r',(\s*[}\]])', r'\1', js)
        out[m.group(1).lower().replace(' ', '_')] = json.loads(js)
    return out


FREE = {
    'mode': 'free',
    'dial': {'color': 'blue', 'finish': 'sunray'}, 'bezel': {'type': 'none'}, 'metal': 'gold',
    'hands': {'style': 'breguet', 'color': 'metal'}, 'seconds': {'style': 'moon', 'color': 'metal'},
    'elements': [
        *[{'t': 'marker', 'style': 'roman', 'color': 'metal', 'label': l, 'x': 233 + 139 * __import__('math').sin(i * __import__('math').pi / 6),
           'y': 233 - 139 * __import__('math').cos(i * __import__('math').pi / 6), 's': 0.8, 'r': 0}
          for i, l in enumerate(['XII', 'I', 'II', 'III', 'IIII', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI']) if i not in (6,)],
        {'t': 'moon', 'x': 233, 'y': 330, 's': 0.8},
        {'t': 'counter', 'data': 'batt', 'shape': 'fan', 'flip': True, 'x': 175, 'y': 200, 's': 0.8, 'r': 20},
        {'t': 'counter', 'data': 'day', 'shape': 'round', 'x': 300, 'y': 210, 's': 0.7, 'r': -15},
        {'t': 'text', 'text': 'Il mio orologio', 'font': 'italic', 'color': 'gold', 'x': 233, 'y': 150, 's': 1, 'r': 0},
    ],
}
SAMPLES = {'blu_acciaio': {}, **_load_presets(), 'libero': FREE}
PREV = dict(h=10, m=9, s=36)
SHADOW = {'hour_sh': (3, 5), 'minute_sh': (5, 8), 'second_sh': (6, 11)}


def compose(files, xml_text):
    """Ricompone come l'orologio leggendo posizioni e pivot dal watchface.xml."""
    imgs = {k: Image.open(io.BytesIO(base64.b64decode(v.split(',', 1)[1]))).convert('RGBA') for k, v in files.items()}
    cv = Image.new('RGBA', (466, 466), (0, 0, 0, 255))
    doc = xml.dom.minidom.parseString(xml_text)

    def put(name, el, angle, dx=0, dy=0):
        x0, y0 = int(el.getAttribute('x')) , int(el.getAttribute('y'))
        im = imgs[name]
        big = Image.new('RGBA', (466, 466))
        big.alpha_composite(im, (max(0, x0), max(0, y0)) if x0 >= 0 and y0 >= 0 else (0, 0))
        if el.getAttribute('pivotX'):
            px = x0 + im.width * float(el.getAttribute('pivotX')); py = y0 + im.height * float(el.getAttribute('pivotY'))
            big = big.rotate(-angle, resample=Image.BICUBIC, center=(px, py))
        cv.alpha_composite(big)

    values = {'[BATTERY_PERCENT]': 78, '[STEP_COUNT]': 6240, '[DAY_OF_WEEK]': 7, '[DAY]': 5, '[MOON_PHASE_POSITION]': 13}
    for el in doc.getElementsByTagName('PartImage'):
        name = el.getElementsByTagName('Image')[0].getAttribute('resource')
        if name == 'glass' or el.getAttribute('alpha') == '0':
            continue
        tr = el.getElementsByTagName('Transform')
        angle = 0.0
        if tr:
            expr = tr[0].getAttribute('value')
            for k, v in values.items():
                expr = expr.replace(k, str(v))
            angle = eval(expr)
        put(name, el, angle)
        if name == 'bg':
            pass
    hands = {'HourHand': (PREV['h'] % 12) * 30 + PREV['m'] * .5, 'MinuteHand': PREV['m'] * 6 + PREV['s'] * .1, 'SecondHand': PREV['s'] * 6}
    # le lancette vanno sopra i contatori ma sotto il vetro: ridisegno il vetro alla fine
    for clock in doc.getElementsByTagName('AnalogClock'):
        for tag, ang in hands.items():
            for el in clock.getElementsByTagName(tag):
                if el.getAttribute('alpha') == '0':
                    continue
                put(el.getAttribute('resource'), el, ang)
    glass = [e for e in doc.getElementsByTagName('PartImage') if e.getAttribute('name') == 'glass']
    if glass:
        put('glass', glass[0], 0)
    return cv


async def main():
    quick = '--quick' in sys.argv
    OUT.mkdir(parents=True, exist_ok=True)
    async with async_playwright() as p:
        b = await p.chromium.launch()
        page = await b.new_page(viewport={'width': 466, 'height': 466})
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))
        await page.goto(HTML.as_uri())
        await page.wait_for_function('window.DFace !== undefined')
        for name, cfg in SAMPLES.items():
            if quick and name != 'blu_acciaio':
                continue
            res = await page.evaluate('(c) => DFace.exportFace(c, {ss: 2, title: "prova"})', cfg)
            d = OUT / name; d.mkdir(exist_ok=True)
            (d / 'watchface.xml').write_text(res['xml'])
            for k, v in res['files'].items():
                (d / f'{k}.png').write_bytes(base64.b64decode(v.split(',', 1)[1]))
            xml.dom.minidom.parseString(res['xml'])  # XML ben formato
            compose(res['files'], res['xml']).save(d / 'composto.png')
            print(name, 'ok', len(res['files']), 'file')
        if errors:
            print('ERRORI JS:', errors); sys.exit(1)
        await b.close()


asyncio.run(main())
