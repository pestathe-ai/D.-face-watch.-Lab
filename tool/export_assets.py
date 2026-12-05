"""Esporta i livelli grafici del quadrante da design/face2.html in PNG nativi 466x466.

Ogni livello viene ritagliato al suo contenuto; per le lancette viene calcolato
il punto di rotazione relativo (pivot) da usare in watchface.xml.
Uso: python3 tool/export_assets.py  -> scrive watchface/res/drawable-nodpi/*.png e tool/layout.json
"""
import asyncio, json, pathlib, urllib.parse
from PIL import Image
from playwright.async_api import async_playwright

ROOT = pathlib.Path(__file__).resolve().parent.parent
HTML = ROOT / 'design' / 'face2.html'
OUT = ROOT / 'watchface' / 'res' / 'drawable-nodpi'
TMP = ROOT / 'build' / 'layers'
S, C = 466, 233

# layer -> pivot point in screen coordinates (None = static layer)
LAYERS = {
    'bg': None, 'disc': (C, C - 70 + 8), 'glass': None,
    'hour': (C, C), 'minute': (C, C), 'second': (C, C),
    'hour_sh': (C, C), 'minute_sh': (C, C), 'second_sh': (C, C),
    'date_h': (C, C), 'batt_h': (C - 92, C), 'dow_h': (C + 92, C), 'steps_h': (C, C + 84),
}


async def render(page, params, path):
    url = HTML.as_uri() + '#' + urllib.parse.quote(json.dumps(params))
    await page.goto('about:blank')
    await page.goto(url)
    await page.wait_for_function("document.title==='done'")
    await page.locator('canvas').screenshot(path=str(path), omit_background=True)


async def main():
    OUT.mkdir(parents=True, exist_ok=True); TMP.mkdir(parents=True, exist_ok=True)
    layout = {}
    async with async_playwright() as p:
        b = await p.chromium.launch()
        page = await b.new_page(viewport={'width': S, 'height': S}, device_scale_factor=1)
        await page.add_init_script("document.documentElement.style.background='transparent'")
        for name, pivot in LAYERS.items():
            raw = TMP / f'{name}.png'
            await render(page, {'layer': name}, raw)
            im = Image.open(raw).convert('RGBA')
            if name == 'bg':
                # the page background is black; keep the round face opaque and the moon window see-through
                pass
            if pivot is None:
                im.save(OUT / f'{name}.png', optimize=True)
                layout[name] = {'x': 0, 'y': 0, 'w': S, 'h': S}
                continue
            bbox = im.getchannel('A').point(lambda a: 255 if a > 2 else 0).getbbox()
            l, t, r, btm = bbox
            px, py = pivot
            # keep the box symmetric horizontally around the pivot so the hand stays centred
            half = max(px - l, r - px)
            l, r = px - half, px + half
            t, btm = min(t, py - 1), max(btm, py + 1)
            crop = im.crop((l, t, r, btm))
            crop.save(OUT / f'{name}.png', optimize=True)
            w, h = r - l, btm - t
            layout[name] = {'x': l, 'y': t, 'w': w, 'h': h,
                            'pivotX': round((px - l) / w, 4), 'pivotY': round((py - t) / h, 4)}
        await render(page, {}, TMP / 'preview_full.png')
        await b.close()
    Image.open(TMP / 'preview_full.png').convert('RGBA').resize((S, S)).save(OUT / 'preview.png', optimize=True)
    (ROOT / 'tool' / 'layout.json').write_text(json.dumps(layout, indent=1))
    print(json.dumps(layout, indent=1))


asyncio.run(main())
