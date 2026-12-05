"""Esporta i livelli grafici del quadrante da design/face2.html.

Ogni livello viene disegnato in super-campionamento (SS volte la risoluzione finale)
e ridotto con filtro Lanczos su alfa premoltiplicato: bordi e scritte più puliti.
Per le lancette viene calcolato il punto di rotazione (pivot) per watchface.xml.

Uso:
  python3 tool/export_assets.py                 -> risorse dell'orologio (466 px) + preview.png
  python3 tool/export_assets.py --size 3840     -> livelli 4K in build/hires (per l'anteprima 4K)
"""
import argparse, asyncio, json, pathlib, subprocess, sys, urllib.parse
from PIL import Image
from playwright.async_api import async_playwright

ROOT = pathlib.Path(__file__).resolve().parent.parent
HTML = ROOT / 'design' / 'face2.html'
BASE, C = 466, 233

# livello -> pivot in coordinate dello schermo a 466 px (None = livello fisso)
ZOOM = 232 / 211   # come in face2.html: la ghiera blu arriva al bordo
LAYERS = {
    'bg': None, 'disc': (C, C - 60 * ZOOM), 'glass': None,
    'hour': (C, C), 'minute': (C, C), 'second': (C, C),
    'hour_sh': (C, C), 'minute_sh': (C, C), 'second_sh': (C, C),
    'date_h': (C, C), 'batt_h': (C - 90 * ZOOM, C), 'dow_h': (C + 90 * ZOOM, C), 'steps_h': (C, C + 82 * ZOOM),
}


async def render(page, params, path):
    url = HTML.as_uri() + '#' + urllib.parse.quote(json.dumps(params))
    await page.goto('about:blank')
    await page.goto(url)
    await page.wait_for_function("document.title==='done'", timeout=120000)
    await page.locator('canvas').screenshot(path=str(path), omit_background=True)


def downscale(im, size):
    if im.size[0] == size:
        return im
    return im.convert('RGBa').resize((size, size), Image.LANCZOS).convert('RGBA')


async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--size', type=int, default=BASE)
    a = ap.parse_args()
    N = a.size
    device = N == BASE
    out = ROOT / 'watchface' / 'res' / 'drawable-nodpi' if device else ROOT / 'build' / 'hires'
    tmp = ROOT / 'build' / ('layers' if device else 'layers_hires')
    out.mkdir(parents=True, exist_ok=True); tmp.mkdir(parents=True, exist_ok=True)
    k = N / BASE
    dpr = 4 * k if device else k          # 4x super-campionamento per l'orologio
    layout = {}
    async with async_playwright() as p:
        b = await p.chromium.launch()
        page = await b.new_page(viewport={'width': BASE, 'height': BASE}, device_scale_factor=dpr)
        for name, pivot in LAYERS.items():
            raw = tmp / f'{name}.png'
            await render(page, {'layer': name}, raw)
            im = downscale(Image.open(raw).convert('RGBA'), N)
            if pivot is None:
                im.save(out / f'{name}.png', optimize=True)
                layout[name] = {'x': 0, 'y': 0, 'w': N, 'h': N}
                continue
            l, t, r, btm = im.getchannel('A').point(lambda v: 255 if v > 2 else 0).getbbox()
            px, py = round(pivot[0] * k), round(pivot[1] * k)
            half = max(px - l, r - px)          # riquadro simmetrico attorno al pivot
            l, r = px - half, px + half
            t, btm = min(t, py - 1), max(btm, py + 1)
            im.crop((l, t, r, btm)).save(out / f'{name}.png', optimize=True)
            w, h = r - l, btm - t
            layout[name] = {'x': l, 'y': t, 'w': w, 'h': h,
                            'pivotX': round((px - l) / w, 4), 'pivotY': round((py - t) / h, 4)}
        await b.close()
    lay_file = ROOT / 'tool' / ('layout.json' if device else 'layout_hires.json')
    lay_file.write_text(json.dumps(layout, indent=1))
    if device:
        # anteprima per il selettore dei quadranti: livelli ricomposti come sull'orologio
        subprocess.run([sys.executable, str(ROOT / 'tool' / 'simulate.py'), str(out / 'preview.png')], check=True)
    print(lay_file)


asyncio.run(main())
