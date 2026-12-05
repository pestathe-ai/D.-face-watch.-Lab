"""Ricompone i livelli PNG come farebbe l'orologio, per controllare posizioni e rotazioni.
Uso: python3 tool/simulate.py OUT.png [ora minuto secondo batteria passi giorno(1=dom) data fase(0-27) ambient]
Con SIM_HIRES=1 usa i livelli 4K di build/hires.
"""
import json, os, pathlib, sys
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
HI = os.environ.get('SIM_HIRES') == '1'
D = ROOT / ('build/hires' if HI else 'watchface/res/drawable-nodpi')
LAY = json.loads((ROOT / 'tool' / ('layout_hires.json' if HI else 'layout.json')).read_text())
N = LAY['bg']['w']; K = N / 466
SHADOW = {k: (round(v[0] * K), round(v[1] * K)) for k, v in {'hour_sh': (3, 5), 'minute_sh': (5, 8), 'second_sh': (6, 11)}.items()}


def place(canvas, name, angle=0.0, dx=0, dy=0):
    L = LAY[name]
    im = Image.open(D / f'{name}.png').convert('RGBA')
    if 'pivotX' not in L:
        canvas.alpha_composite(im, (L['x'] + dx, L['y'] + dy)); return
    px, py = L['x'] + L['w'] * L['pivotX'], L['y'] + L['h'] * L['pivotY']
    big = Image.new('RGBA', canvas.size)
    big.alpha_composite(im, (L['x'], L['y']))
    rot = big.rotate(-angle, resample=Image.BICUBIC, center=(px, py))
    canvas.alpha_composite(rot, (dx, dy)) if dx or dy else canvas.alpha_composite(rot)


def angles(h, m, s, batt, steps, dow, day, moon):
    return {
        'hour': (h % 12) * 30 + m * 0.5, 'minute': m * 6 + s * 0.1, 'second': s * 6,
        'batt': 318 - batt * 0.96, 'dow': 42 + ((dow + 5) % 7) * 16,
        'steps': (steps % 10000) * 0.036, 'date': (day - 1) * 360 / 31, 'disc': (moon / 28 - 0.5) * 360,
    }


def main():
    out = sys.argv[1]
    a = [float(v) for v in sys.argv[2:11]] or [10, 9, 36, 78, 6240, 7, 5, 24]
    ambient = len(sys.argv) > 11 and sys.argv[11] == '1'
    A = angles(*a[:8])
    cv = Image.new('RGBA', (N, N), (0, 0, 0, 255))
    place(cv, 'disc', A['disc'])
    place(cv, 'bg')
    place(cv, 'batt_h', A['batt']); place(cv, 'dow_h', A['dow']); place(cv, 'steps_h', A['steps'])
    place(cv, 'date_h', A['date'])
    for n in ('hour', 'minute') + (() if ambient else ('second',)):
        dx, dy = SHADOW[n + '_sh']
        place(cv, n + '_sh', A[n], dx, dy)
        place(cv, n, A[n])
    place(cv, 'glass')
    cv.save(out)


main()
