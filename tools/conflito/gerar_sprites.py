#!/usr/bin/env python3
"""Sprites da Central de Chamados, desenhados por código (Pillow), criação própria, CC0.
Saída em assets/conflito/: mon_c1..mon_c5.png (3 quadros de 48x48 em tira), alma.png (2 quadros 16x16), balas.png (8 balas 16x16).
Paleta fixa de 16 cores; contorno de 1 px gerado sozinho. Uso: python3 tools/conflito/gerar_sprites.py [--previa caminho.png]"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/conflito"

PAL = {
    "out": "#14101f", "n2": "#2b2442", "n3": "#4a3f6b", "n4": "#6e6a8f", "n5": "#a9a7c2", "n6": "#e8e6f2",
    "ouro": "#f5c84b", "ouro2": "#b8862a", "verm": "#e0463e", "verm2": "#8f2230", "cian": "#6fe3ea", "cian2": "#2f8f9f",
    "verde": "#6fd68c", "lar": "#f08a3c", "marr": "#7a4b2a",
}


def C(n):
    h = PAL[n].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


def novo(w=48, h=48):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def contorno(im, cor=None):
    cor = cor or C("out")
    px = im.load()
    w, h = im.size
    res = im.copy()
    rp = res.load()
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    xx, yy = x + dx, y + dy
                    if 0 <= xx < w and 0 <= yy < h and px[xx, yy][3] > 0:
                        rp[x, y] = cor
                        break
    return res


def cadeira(f):
    im, d = novo()
    tilt = [0, 2, -2][f]
    d.line((10, 45, 37, 45), fill=C("n3"), width=2)
    for x in (9, 17, 23, 29, 36):
        d.rectangle((x, 44, x + 2, 47), fill=C("n2"))
    d.rectangle((22, 32, 25, 44), fill=C("n4"))
    d.rectangle((11, 27, 36, 32), fill=C("n5"))
    d.rectangle((11, 31, 36, 32), fill=C("n4"))
    bx = 15 + tilt
    d.rounded_rectangle((bx, 6, bx + 17, 26), radius=4, fill=C("n5"))
    d.rounded_rectangle((bx + 2, 8, bx + 15, 24), radius=3, fill=C("n4"))
    d.rectangle((bx + 7, 26, bx + 10, 29), fill=C("n3"))
    if f < 2:
        px, py = bx + 4, 11 + f
        d.rectangle((px, py, px + 9, py + 9), fill=C("ouro"))
        d.rectangle((px, py + 8, px + 9, py + 9), fill=C("ouro2"))
        d.line((px + 2, py + 3, px + 7, py + 3), fill=C("marr"))
        d.line((px + 2, py + 6, px + 6, py + 6), fill=C("marr"))
        d.ellipse((22, 0, 26, 4), fill=C("n4"))
    else:
        d.polygon([(33, 38), (41, 36), (43, 43), (35, 45)], fill=C("ouro"))
        d.line((35, 40, 40, 39), fill=C("marr"))
    return im


def digitando(f):
    im, d = novo()
    d.rounded_rectangle((5, 6, 42, 32), radius=7, fill=C("n5"))
    d.polygon([(10, 30), (8, 42), (20, 31)], fill=C("n5"))
    d.rounded_rectangle((8, 9, 39, 29), radius=5, fill=C("n6"))
    for ex in (16, 29):
        d.rectangle((ex, 12, ex + 4, 16), fill=C("out"))
        d.rectangle((ex + 1, 13, ex + 2, 14), fill=C("n6"))
    for i in range(3):
        up = 4 if i == f else 0
        d.ellipse((14 + i * 8, 21 - up, 18 + i * 8, 25 - up), fill=C("n4"))
    return im


def oferta(f):
    im, d = novo()
    d.rectangle((9, 4, 38, 43), fill=C("ouro"))
    d.rectangle((11, 6, 36, 41), fill=C("n6"))
    if f == 0:
        d.rectangle((14, 9, 33, 13), fill=C("ouro2"))
        for i in range(4):
            d.line((14, 18 + i * 5, 33 - (i % 2) * 5, 18 + i * 5), fill=C("n4"))
        d.rectangle((18, 36, 29, 39), fill=C("ouro"))
        for sx, sy in ((6, 8), (41, 14), (40, 36), (5, 30)):
            d.line((sx - 2, sy, sx + 2, sy), fill=C("ouro"))
            d.line((sx, sy - 2, sx, sy + 2), fill=C("ouro"))
    else:
        d.rectangle((11, 6, 36, 41), fill=C("n5"))
        for gx in range(12, 36, 6):
            for gy in range(8, 41, 5):
                d.rectangle((gx, gy, gx + 4, gy + 3), fill=C("n6"), outline=C("n4"))
        if f == 1:
            d.polygon([(38, 4), (38, 22), (22, 4)], fill=C("ouro"))
            d.polygon([(38, 22), (22, 4), (28, 14)], fill=C("ouro2"))
        else:
            d.polygon([(38, 4), (38, 9), (33, 4)], fill=C("ouro"))
    return im


def pilha(f):
    im, d = novo()
    desl = [(0, 0, 0, 0), (1, 2, 3, 4), (-1, -2, -3, -4)][f]
    d.rectangle((6, 40, 41, 44), fill=C("n3"))
    for i in range(4):
        y = 33 - i * 9
        x = 7 + desl[i]
        d.rectangle((x, y, x + 33, y + 7), fill=C("n5"))
        d.rectangle((x, y + 6, x + 33, y + 7), fill=C("n4"))
        d.rectangle((x + 2, y + 2, x + 14, y + 5), fill=C("verm") if i % 2 == 0 else C("ouro"))
        d.line((x + 18, y + 3, x + 30, y + 3), fill=C("n3"))
    x = 7 + desl[3]
    d.rectangle((x + 4, 2, x + 8, 5), fill=C("verm"))
    return im


def prazo(f):
    im, d = novo()
    vib = [0, 0, 1][f]
    d.ellipse((8 + vib, 9, 39 + vib, 40), fill=C("verm2"))
    d.ellipse((10 + vib, 11, 37 + vib, 38), fill=C("verm"))
    d.ellipse((14 + vib, 15, 33 + vib, 34), fill=C("n6"))
    d.ellipse((7 + vib - (f == 2), 4, 17 + vib - (f == 2), 12), fill=C("verm2"))
    d.ellipse((30 + vib + (f == 2), 4, 40 + vib + (f == 2), 12), fill=C("verm2"))
    cx, cy = 23.5 + vib, 24.5
    ang = [-0.6, 0.35, -0.1][f]
    d.line((cx, cy, cx + 8 * math.sin(ang + 3.1), cy + 8 * math.cos(ang + 3.1)), fill=C("out"), width=2)
    d.line((cx, cy, cx + 6 * math.sin(2.2), cy - 6 * math.cos(2.2)), fill=C("out"), width=2)
    d.polygon([(22 + vib, 14), (26 + vib, 22), (21 + vib, 27), (25 + vib, 35), (24 + vib, 35), (19 + vib, 28), (23 + vib, 22)], fill=C("verm2"))
    d.rectangle((13, 40, 16, 44), fill=C("verm2"))
    d.rectangle((31, 40, 34, 44), fill=C("verm2"))
    if f != 1:
        d.line((24 + vib, 2, 24 + vib, 8), fill=C("ouro"))
        d.line((21 + vib, 5, 27 + vib, 5), fill=C("ouro"))
    return im


MONSTROS = {"mon_c1": cadeira, "mon_c2": digitando, "mon_c3": oferta, "mon_c4": pilha, "mon_c5": prazo}


def alma():
    tira = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
    for f in range(2):
        im, d = novo(16, 16)
        r = 6.5 + 0.5 * f
        pts = [(8 + r * math.cos(-math.pi / 2 + i * math.pi / 3), 8 + r * math.sin(-math.pi / 2 + i * math.pi / 3)) for i in range(6)]
        d.polygon(pts, fill=C("ouro2"))
        pts2 = [(8 + (r - 2) * math.cos(-math.pi / 2 + i * math.pi / 3), 8 + (r - 2) * math.sin(-math.pi / 2 + i * math.pi / 3)) for i in range(6)]
        d.polygon(pts2, fill=C("ouro"))
        d.ellipse((6, 6, 9 + f, 9 + f), fill=C("n6"))
        tira.paste(contorno(im), (f * 16, 0))
    return tira


def balas():
    tira = Image.new("RGBA", (128, 16), (0, 0, 0, 0))
    for i in range(8):
        im, d = novo(16, 16)
        if i == 0:  # notificação
            d.rounded_rectangle((2, 3, 13, 12), radius=3, fill=C("cian"))
            d.rectangle((4, 6, 11, 7), fill=C("n6"))
            d.ellipse((10, 1, 14, 5), fill=C("verm"))
        elif i == 1:  # envelope
            d.rectangle((1, 4, 14, 12), fill=C("n6"))
            d.line((1, 4, 7, 9), fill=C("n4"))
            d.line((14, 4, 8, 9), fill=C("n4"))
        elif i == 2:  # post-it
            d.rectangle((2, 2, 13, 13), fill=C("ouro"))
            d.rectangle((2, 12, 13, 13), fill=C("ouro2"))
            d.line((4, 6, 11, 6), fill=C("marr"))
            d.line((4, 9, 9, 9), fill=C("marr"))
        elif i == 3:  # visto
            d.ellipse((1, 1, 14, 14), fill=C("n4"))
            d.line((4, 8, 6, 10), fill=C("cian"))
            d.line((6, 10, 10, 5), fill=C("cian"))
            d.line((7, 10, 11, 5), fill=C("cian"))
        elif i == 4:  # urgente
            d.ellipse((1, 1, 14, 14), fill=C("verm"))
            d.rectangle((7, 4, 8, 9), fill=C("n6"))
            d.rectangle((7, 11, 8, 12), fill=C("n6"))
        elif i == 5:  # balão de reticências
            d.rounded_rectangle((1, 2, 14, 11), radius=3, fill=C("n6"))
            d.polygon([(3, 10), (3, 14), (7, 10)], fill=C("n6"))
            for x in (4, 7, 10):
                d.rectangle((x, 6, x + 1, 7), fill=C("n4"))
        elif i == 6:  # relógio
            d.ellipse((1, 1, 14, 14), fill=C("n6"), outline=C("verm"))
            d.line((8, 8, 8, 4), fill=C("out"))
            d.line((8, 8, 11, 9), fill=C("out"))
        else:  # ping (guiada)
            d.ellipse((1, 1, 14, 14), fill=C("lar"))
            d.ellipse((4, 4, 11, 11), fill=C("n6"))
            d.ellipse((6, 6, 9, 9), fill=C("lar"))
        tira.paste(contorno(im), (i * 16, 0))
    return tira


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    folhas = []
    for nome, fn in MONSTROS.items():
        tira = Image.new("RGBA", (144, 48), (0, 0, 0, 0))
        for f in range(3):
            tira.paste(contorno(fn(f)), (f * 48, 0))
        tira.save(OUT / f"{nome}.png")
        folhas.append(tira)
    alma().save(OUT / "alma.png")
    balas().save(OUT / "balas.png")
    print("ok:", ", ".join(sorted(p.name for p in OUT.glob("*.png"))))
    if "--previa" in sys.argv:
        dest = Path(sys.argv[sys.argv.index("--previa") + 1])
        fundo = Image.new("RGBA", (144 * 3 + 40, 48 * 5 + 16 + 40), (30, 30, 50, 255))
        for i, t in enumerate(folhas):
            fundo.alpha_composite(t.resize((144 * 3 // 3 * 1, 48)), (4, 4 + i * 52)) if False else fundo.alpha_composite(t, (4, 4 + i * 52))
        fundo.alpha_composite(alma(), (4, 4 + 5 * 52))
        fundo.alpha_composite(balas(), (40, 4 + 5 * 52))
        fundo = fundo.resize((fundo.width * 3, fundo.height * 3), Image.NEAREST)
        fundo.save(dest)


if __name__ == "__main__":
    main()
