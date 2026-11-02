#!/usr/bin/env python3
"""Sobrepõe os quadros renderizados (fundo transparente) aos do vídeo de referência e monta uma
folha: [vídeo | render por cima do vídeo]. Uso: compose.py <dir_ref> <dir_render> <saida.png> <quadro> ..."""
import sys
from PIL import Image, ImageDraw

ref_dir, ren_dir, out = sys.argv[1:4]
frames = [int(x) for x in sys.argv[4:]]
tw = 192
tiles = []
for n in frames:
    ref = Image.open("%s/f_%04d.png" % (ref_dir, n)).convert("RGBA")
    ren = Image.open("%s/r_%04d.png" % (ren_dir, n)).convert("RGBA").resize(ref.size)
    a = ren.getchannel("A").point(lambda v: int(v * 0.62))
    ren.putalpha(a)
    over = Image.alpha_composite(ref, ren)
    pair = Image.new("RGB", (ref.width * 2, ref.height))
    pair.paste(ref.convert("RGB"), (0, 0))
    pair.paste(over.convert("RGB"), (ref.width, 0))
    th = int(ref.height * tw / ref.width)
    pair = pair.resize((tw * 2, th))
    d = ImageDraw.Draw(pair)
    d.rectangle([0, 0, 92, 14], fill=(0, 0, 0))
    d.text((3, 2), "#%d %.2fs" % (n, (n - 1) / 30.0), fill=(255, 255, 0))
    tiles.append(pair)
cols = 4
rows = (len(tiles) + cols - 1) // cols
W, H = tiles[0].size
sheet = Image.new("RGB", (cols * W + (cols - 1) * 6, rows * H), (30, 30, 30))
for i, t in enumerate(tiles):
    sheet.paste(t, ((i % cols) * (W + 6), (i // cols) * H))
sheet.save(out)
print(sheet.size)
