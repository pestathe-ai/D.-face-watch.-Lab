"""Genera watchface/res/raw/watchface.xml dalle posizioni in tool/layout.json."""
import json, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
L = json.loads((ROOT / 'tool' / 'layout.json').read_text())
SHADOW = {'hour': (3, 5), 'minute': (5, 8), 'second': (6, 11)}
AMBIENT_HIDE = '<Variant mode="AMBIENT" target="alpha" value="0"/>'


def geo(n, dx=0, dy=0):
    g = L[n]
    s = f'x="{g["x"] + dx}" y="{g["y"] + dy}" width="{g["w"]}" height="{g["h"]}"'
    if 'pivotX' in g:
        s += f' pivotX="{g["pivotX"]}" pivotY="{g["pivotY"]}"'
    return s


def part(n, angle_expr=None, ambient=AMBIENT_HIDE, label=None):
    t = f'\n      <Transform target="angle" value="{angle_expr}"/>' if angle_expr else ''
    return f'''    <PartImage {geo(n)} name="{label or n}">{t}
      {ambient}
      <Image resource="{n}"/>
    </PartImage>'''


def clock(suffix, dx=0, dy=0, ambient_alpha=None):
    def hand(tag, n, extra=''):
        v = AMBIENT_HIDE if (tag == 'SecondHand' or ambient_alpha == 0) else ''
        inner = (v + extra).strip()
        body = f'>\n        {inner}\n      </{tag}>' if inner else '/>'
        return f'      <{tag} resource="{n}{suffix}" {geo(n + suffix)}{body}'
    sweep = '<Sweep frequency="15"/>'
    return f'''    <AnalogClock x="{dx}" y="{dy}" width="466" height="466" pivotX="0.5" pivotY="0.5">
{hand("HourHand", "hour")}
{hand("MinuteHand", "minute")}
{hand("SecondHand", "second", sweep)}
    </AnalogClock>'''


DOW_IDX = '(([DAY_OF_WEEK] + 5) % 7)'
xml = f'''<?xml version="1.0" encoding="utf-8"?>
<!-- D. Face Watch Lab - quadrante analogico bianco, blu e acciaio. Generato da tool/build_xml.py -->
<WatchFace width="466" height="466" clipShape="CIRCLE">
  <Metadata key="CLOCK_TYPE" value="ANALOG"/>
  <Metadata key="PREVIEW_TIME" value="10:09:36"/>
  <Scene backgroundColor="#ff000000">
    <!-- disco della fase lunare: gira dietro l'apertura (0 = luna nuova, 14 = luna piena) -->
{part("disc", "([MOON_PHASE_POSITION] / 28 - 0.5) * 360", label="fase_lunare")}
    <!-- quadrante statico, con l'apertura della luna trasparente -->
    <PartImage {geo("bg")} name="quadrante">
      <Variant mode="AMBIENT" target="alpha" value="55"/>
      <Image resource="bg"/>
    </PartImage>
{part("batt_h", "318 - [BATTERY_PERCENT] * 0.96", label="batteria")}
{part("dow_h", f"42 + {DOW_IDX} * 16", label="giorno_settimana")}
{part("steps_h", "([STEP_COUNT] % 10000) * 0.036", label="passi")}
{part("date_h", "([DAY] - 1) * 360 / 31", label="data")}
    <!-- ombre delle lancette (spostate verso il basso a destra) -->
{clock("_sh", *SHADOW["hour"], ambient_alpha=0).replace('resource="minute_sh" ' + geo("minute_sh"), 'resource="minute_sh" ' + geo("minute_sh", SHADOW["minute"][0] - SHADOW["hour"][0], SHADOW["minute"][1] - SHADOW["hour"][1])).replace('resource="second_sh" ' + geo("second_sh"), 'resource="second_sh" ' + geo("second_sh", SHADOW["second"][0] - SHADOW["hour"][0], SHADOW["second"][1] - SHADOW["hour"][1]))}
{clock("")}
    <!-- riflesso del vetro -->
    <PartImage {geo("glass")} name="vetro">
      {AMBIENT_HIDE}
      <Image resource="glass"/>
    </PartImage>
  </Scene>
</WatchFace>
'''
out = ROOT / 'watchface' / 'res' / 'raw' / 'watchface.xml'
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(xml)
print(out)
