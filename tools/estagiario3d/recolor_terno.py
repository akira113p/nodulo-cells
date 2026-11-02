"""Terno do efetivado: pinta o "toigo_male_suit_3" (MakeHuman, CC0) de paletó preto,
camisa branca e a mesma gravata vermelha lisa do estagiário.

Roda com o python do sistema (precisa do PIL):
  python3 tools/estagiario3d/recolor_terno.py

Saída: ~/.cache/nodulo_mpfb/estagiario/terno_preto_diffuse.png (usada por build_estagiario.py).
"""
import colorsys
from pathlib import Path

from PIL import Image

DATA = Path.home() / ".cache/nodulo_mpfb/blender_user/extensions/.user/user_default/mpfb/data/clothes/toigo_male_suit_3"
OUT = Path.home() / ".cache/nodulo_mpfb/estagiario/terno_preto_diffuse.png"
# a gravata fica sozinha no canto superior direito da textura (fração da largura/altura)
TIE_BOX = (0.835, 0.025, 0.93, 0.27)
TIE_RED = (150, 14, 26)


def main():
    src = Image.open(DATA / "NewSuit3.png").convert("RGBA")
    w, h = src.size
    px = src.load()
    x0, y0, x1, y1 = int(TIE_BOX[0] * w), int(TIE_BOX[1] * h), int(TIE_BOX[2] * w), int(TIE_BOX[3] * h)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
            if x0 <= x <= x1 and y0 <= y <= y1 and (ss > 0.35 and (hh < 0.06 or hh > 0.92) or vv > 0.75):
                # gravata (vermelha com bolinhas brancas) -> vermelho liso, com o tecido do original
                k = 0.86 + 0.14 * min(1.0, lum * 1.6)
                px[x, y] = (int(TIE_RED[0] * k), int(TIE_RED[1] * k), int(TIE_RED[2] * k), a)
            elif vv > 0.62 and ss < 0.42:
                # camisa azul-clara -> branca, mantendo as dobras
                k = min(1.0, 0.80 + 0.24 * vv)
                px[x, y] = (int(238 * k), int(237 * k), int(233 * k), a)
            elif vv < 0.12:
                continue  # botões pretos
            else:
                # paletó e calça azul-marinho -> preto (o risco de giz vira um cinza bem leve)
                v = 0.055 + lum * 0.30
                c = int(255 * v)
                px[x, y] = (c, c, int(c * 1.04), a)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    src.save(OUT)
    print("OK", OUT)


if __name__ == "__main__":
    main()
