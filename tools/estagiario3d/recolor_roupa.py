#!/usr/bin/env python3
"""Roupa do estagiário 3D: repinta a textura do male_casualsuit01 (MakeHuman, CC0).
A camisa jeans vira camisa social branca e a calça jeans vira calça grafite, mantendo as
dobras e costuras (só a luminância da textura original é aproveitada). Os sapatos do
conjunto ficam pretos (couro).

Uso: python3 tools/estagiario3d/recolor_roupa.py <male_casualsuit01_diffuse.png> <saida.png>
"""
import sys
from PIL import Image, ImageFilter

src, dst = sys.argv[1], sys.argv[2]
im = Image.open(src).convert("RGB")
W, H = im.size
px = im.load()
out = Image.new("RGB", (W, H))
op = out.load()
bg = px[W // 2, 8]  # fundo azul liso do atlas


def lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


for y in range(H):
    for x in range(W):
        c = px[x, y]
        u, v = x / W, y / H
        L = lum(c) / 255.0
        is_bg = abs(c[0] - bg[0]) + abs(c[1] - bg[1]) + abs(c[2] - bg[2]) < 18
        if is_bg:
            op[x, y] = (238, 240, 244)
            continue
        jeans = 0.36 < u < 0.72
        shoes = u < 0.32 and v < 0.31
        if shoes:
            g = int(18 + L * 70)
            op[x, y] = (g, g, int(g * 1.04))
        elif jeans:
            # grafite: luminância do jeans comprimida para tons escuros, leve frio
            g = 26 + L * 72
            op[x, y] = (int(g * 0.96), int(g), int(g * 1.08))
        else:
            # camisa branca: dobras viram sombras suaves azul-acinzentadas
            g = 168 + (L / 0.42) * 80
            g = min(252.0, g)
            op[x, y] = (int(g * 0.985), int(g * 0.99), int(min(255, g * 1.01)))
out = out.filter(ImageFilter.SMOOTH_MORE) if "--smooth" in sys.argv else out
out.save(dst)
print("ok", dst, out.size)
