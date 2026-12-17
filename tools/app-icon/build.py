#!/usr/bin/env python3
"""產生 NexTAK App 圖示（Android 自適應圖示、iOS、Windows）。

圖案是原創向量（羅盤刻度環＋導航箭頭），由本檔直接產生 SVG，
再用 Chromium（Playwright）轉成 PNG、Pillow 縮成各尺寸。

用法（repo 根目錄）：python3 tools/app-icon/build.py
需要：Python Pillow、Node.js 與 playwright（可找到 Chromium）。
"""
import json
import pathlib
import subprocess
import tempfile

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[2]
APP = ROOT / "apps" / "nextak"
BRANDING = APP / "branding"

import sys
def symbol(mono=False):
    ring = '#FFFFFF' if mono else '#9CCC65'
    light = '#FFFFFF' if mono else 'url(#lt)'
    dark = '#FFFFFF' if mono else 'url(#dk)'
    ticks=[]
    import math
    for i in range(12):
        a=math.radians(i*30)
        card = i%3==0
        if i==0: continue
        r1 = 32.5 if card else 35.5
        w = 3.2 if card else 1.8
        x1,y1=50+r1*math.sin(a),50-r1*math.cos(a)
        x2,y2=50+40*math.sin(a),50-40*math.cos(a)
        ticks.append(f'<line x1="{x1:.2f}" y1="{y1:.2f}" x2="{x2:.2f}" y2="{y2:.2f}" stroke="{ring}" stroke-width="{w}" stroke-linecap="round"/>')
    notch = '' if mono else ''
    return f'''
  <circle cx="50" cy="50" r="40" fill="none" stroke="{ring}" stroke-width="3.2" opacity="1"/>
  {''.join(ticks)}
  <path d="M50 2.5 L56 12 L44 12 Z" fill="{ring}"/>
  <g filter="{'' if mono else 'url(#sh)'}">
  <path d="M50 21 L50 61.5 L31 73 Z" fill="{light}"/>
  <path d="M50 21 L69 73 L50 61.5 Z" fill="{dark}"/>
  </g>
'''
defs='''<defs>
 <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
  <stop offset="0" stop-color="#2A3A24"/><stop offset="1" stop-color="#0C110D"/></linearGradient>
 <radialGradient id="glow" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0" stop-color="#9CCC65" stop-opacity="0.22"/><stop offset="1" stop-color="#9CCC65" stop-opacity="0"/></radialGradient>
 <filter id="sh" x="-30%" y="-30%" width="160%" height="160%"><feDropShadow dx="0" dy="1.2" stdDeviation="1.4" flood-color="#000" flood-opacity="0.45"/></filter>
 <linearGradient id="lt" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E6F5D0"/><stop offset="1" stop-color="#B5DC86"/></linearGradient>
 <linearGradient id="dk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8BC34A"/><stop offset="1" stop-color="#558B2F"/></linearGradient>
</defs>'''
def bg(size):
    g=''.join(f'<line x1="{x}" y1="0" x2="{x}" y2="{size}" stroke="#FFFFFF" stroke-opacity="0.045" stroke-width="{size/400}"/><line x1="0" y1="{x}" x2="{size}" y2="{x}" stroke="#FFFFFF" stroke-opacity="0.045" stroke-width="{size/400}"/>' for x in [size*k/8 for k in range(1,8)])
    return f'<rect width="{size}" height="{size}" fill="url(#bg)"/>{g}<circle cx="{size/2}" cy="{size/2}" r="{size*0.42}" fill="url(#glow)"/>'
def svg(kind, size=1024):
    # full: symbol radius ~ 0.36 size ; adaptive fg: safe zone r=33/108 -> symbol outer (47.5 units) within 0.29*size
    body=''
    if kind in('full','bg'): body+=bg(size)
    if kind!='bg':
        s = size*0.0076 if kind=='full' else size*0.0063
        off=size/2-50*s
        body+=f'<g transform="translate({off} {off}) scale({s})">{symbol(kind=="mono")}</g>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 {size} {size}">{defs}{body}</svg>'


def render(svgs, out_dir):
    js = """
const {chromium} = require('playwright');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({viewport: {width: 1024, height: 1024}});
  for (const [src, dst] of JSON.parse(process.argv[1])) {
    await p.goto('file://' + src);
    await p.screenshot({path: dst, omitBackground: true});
  }
  await b.close();
})();
"""
    pairs = [[str(s), str(out_dir / (s.stem + ".png"))] for s in svgs]
    subprocess.run(["node", "-e", js, json.dumps(pairs)], check=True)


def main():
    BRANDING.mkdir(parents=True, exist_ok=True)
    names = {"full": "icon", "fg": "foreground", "mono": "monochrome", "bg": "background"}
    svgs = []
    for kind, name in names.items():
        p = BRANDING / f"{name}.svg"
        p.write_text(svg(kind).replace('filter=""', ""))
        svgs.append(p)
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        render(svgs, tmp)
        img = {n: Image.open(tmp / f"{n}.png").convert("RGBA") for n in names.values()}

        def save(im, size, path, rgb=False):
            path.parent.mkdir(parents=True, exist_ok=True)
            out = im.resize((size, size), Image.LANCZOS)
            (out.convert("RGB") if rgb else out).save(path)

        res = APP / "android" / "app" / "src" / "main" / "res"
        for d, s in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
            m = res / f"mipmap-{d}"
            save(img["icon"], round(48 * s), m / "ic_launcher.png", rgb=True)
            save(img["foreground"], round(108 * s), m / "ic_launcher_foreground.png")
            save(img["monochrome"], round(108 * s), m / "ic_launcher_monochrome.png")
            save(img["background"], round(108 * s), m / "ic_launcher_background.png", rgb=True)

        # iOS：不可有透明通道。
        ios = APP / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
        for e in json.loads((ios / "Contents.json").read_text())["images"]:
            px = round(float(e["size"].split("x")[0]) * int(e["scale"][0]))
            save(img["icon"], px, ios / e["filename"], rgb=True)

        ico = APP / "windows" / "runner" / "resources" / "app_icon.ico"
        img["icon"].save(ico, sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])


if __name__ == "__main__":
    main()
