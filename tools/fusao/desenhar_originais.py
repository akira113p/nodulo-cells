#!/usr/bin/env python3
"""Personagens ORIGINAIS da fusão de realidades (nada copiado de jogo nenhum).

- Minerador de Dados: bonequinho de blocos (capacete amarelo com lanterna, colete laranja
  refletivo, calça de trabalho e uma picareta de cristal verde de dados). Sai em peças de vista
  lateral (cabeça, tronco, braço, perna, picareta), para o jogo animar osso a osso e "bugar"
  cada membro separado.
- O Vigia: o gêmeo apagado do minerador, de frente, todo escuro: no lugar do rosto só estática
  (o jogo desenha) e, no capacete, a lanterna que acende e mira no estagiário.
- Lutadores no estilo de jogo de luta de plataforma: Bólido (robô boxeador de luvas vermelhas)
  e Kiko (skatista de boné laranja virado e moletom verde), em poses desenhadas por formas
  (cápsulas, elipses) num quadro pequeno, com sombra, luz e contorno de pixel art.

    python3 tools/fusao/desenhar_originais.py

Saída: assets/sprites/fusao_originais/*.png e manifest.json.
"""
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/sprites/fusao_originais"
INK = (20, 18, 26, 255)


def hexc(h: str, a: int = 255) -> tuple:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# ------------------------------------------------------------------ minerador (peças de blocos)

def px(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), hexc(c) if isinstance(c, str) else c)


def rect(img, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px(img, x, y, c)


def shade_box(img, x0, y0, x1, y1, base, light, dark):
    """Caixa com luz em cima/esquerda e sombra em baixo/direita (1 texel)."""
    rect(img, x0, y0, x1, y1, base)
    rect(img, x0, y0, x1, y0, light)
    rect(img, x0, y0, x0, y1, light)
    rect(img, x0, y1, x1, y1, dark)
    rect(img, x1, y0, x1, y1, dark)


def minerador_cabeca(dark=False) -> Image.Image:
    """10 x 10 texels, olhando para a direita: capacete com aba, lanterna, rosto de perfil."""
    im = Image.new("RGBA", (10, 10), (0, 0, 0, 0))
    hel, hel_l, hel_d = ("#f2c230", "#ffe27a", "#b88a17") if not dark else ("#26272c", "#34363c", "#18191d")
    skin, skin_d = ("#b5794f", "#8f5b38") if not dark else ("#121215", "#0c0c0e")
    shade_box(im, 1, 0, 8, 3, hel, hel_l, hel_d)
    rect(im, 0, 3, 9, 3, hel_d)              # aba do capacete
    rect(im, 4, 1, 5, 1, hel_d)              # friso central
    # lanterna na frente do capacete (apagada no gêmeo)
    rect(im, 8, 1, 9, 2, "#3a3a3a" if not dark else "#101012")
    if not dark:
        px(im, 9, 1, "#fff6c8")
        px(im, 9, 2, "#f2dc84")
    # rosto
    shade_box(im, 1, 4, 8, 9, skin, skin, skin_d)
    rect(im, 1, 4, 2, 6, "#2a1d16" if not dark else "#0a0a0b")   # cabelo da nuca
    rect(im, 3, 5, 4, 6, skin_d)                                 # orelha
    if not dark:
        px(im, 6, 4, "#3b2618")                                  # sobrancelha
        px(im, 7, 4, "#3b2618")
        px(im, 6, 5, "#f4f4f4")                                  # olho
        px(im, 7, 5, "#1e1712")
        px(im, 8, 6, "#c98b5e")                                  # nariz
        px(im, 7, 8, "#6d4128")                                  # boca
        for x in (3, 5, 6, 8):                                   # barba por fazer
            px(im, x, 9, "#7d5134")
    return im


def minerador_tronco(dark=False) -> Image.Image:
    """4 x 12: colete laranja com faixas refletivas sobre a camisa."""
    im = Image.new("RGBA", (4, 12), (0, 0, 0, 0))
    vest, vest_l, vest_d = ("#ff7a1a", "#ffa257", "#c9550c") if not dark else ("#1b1b20", "#222228", "#121216")
    shade_box(im, 0, 0, 3, 11, vest, vest_l, vest_d)
    rect(im, 0, 0, 3, 0, "#56645a" if not dark else "#16161a")   # gola da camisa
    for y in (5, 8):
        rect(im, 0, y, 3, y, "#d8e2e6" if not dark else "#2c2f33")
    rect(im, 0, 11, 3, 11, "#2b2622")                            # cinto
    if not dark:
        px(im, 2, 11, "#c9a63a")                                 # fivela
    return im


def minerador_braco(dark=False) -> Image.Image:
    im = Image.new("RGBA", (4, 12), (0, 0, 0, 0))
    if dark:
        shade_box(im, 0, 0, 3, 11, "#17171b", "#1e1e23", "#101013")
        return im
    shade_box(im, 0, 0, 3, 4, "#56645a", "#6c7c70", "#46524a")   # manga
    shade_box(im, 0, 5, 3, 9, "#b5794f", "#c98b5e", "#8f5b38")   # braço
    shade_box(im, 0, 10, 3, 11, "#7a5a33", "#93703f", "#5e4426")  # luva
    return im


def minerador_perna(dark=False) -> Image.Image:
    im = Image.new("RGBA", (4, 12), (0, 0, 0, 0))
    if dark:
        shade_box(im, 0, 0, 3, 11, "#141418", "#1b1b20", "#0e0e11")
        return im
    shade_box(im, 0, 0, 3, 9, "#2f3a52", "#3d4a66", "#242d40")   # calça
    rect(im, 0, 5, 3, 6, "#5a5a5a")                              # joelheira
    px(im, 0, 5, "#737373")
    shade_box(im, 0, 10, 3, 11, "#3b2a1e", "#4d3828", "#1a1410")  # bota
    rect(im, 0, 11, 3, 11, "#1a1410")
    return im


def picareta() -> Image.Image:
    """12 x 12: cabo de madeira e cabeça de cristal de dados (a ponta brilha)."""
    im = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    for y in range(3, 12):
        px(im, 6, y, "#6b4a2a")
        px(im, 7, y, "#4d341d")
    head = [(1, 2), (2, 1), (3, 1), (4, 0), (5, 0), (6, 0), (7, 0), (8, 1), (9, 1), (10, 2)]
    for x, y in head:
        px(im, x, y, "#7dff9a")
        px(im, x, y + 1, "#2a9a4c")
    for x in (4, 5, 6, 7):
        px(im, x, 1, "#e2ffe8")
    px(im, 0, 3, "#2a9a4c")
    px(im, 11, 3, "#2a9a4c")
    px(im, 6, 2, "#6b4a2a")
    px(im, 7, 2, "#4d341d")
    return im


def vigia() -> Image.Image:
    """16 x 32, de frente: o gêmeo apagado. O rosto (x 4..11, y 3..7) fica vazio para a estática
    que o jogo desenha; a lanterna do capacete (x 7..8, y 1) é onde nasce o facho."""
    im = Image.new("RGBA", (16, 32), (0, 0, 0, 0))
    shade_box(im, 4, 20, 7, 31, "#141418", "#1b1b20", "#0e0e11")
    shade_box(im, 8, 20, 11, 31, "#141418", "#1b1b20", "#0e0e11")
    shade_box(im, 0, 8, 3, 19, "#17171b", "#1e1e23", "#101013")
    shade_box(im, 12, 8, 15, 19, "#17171b", "#1e1e23", "#101013")
    shade_box(im, 4, 8, 11, 19, "#1b1b20", "#222228", "#121216")
    for y in (13, 16):
        rect(im, 4, y, 11, y, "#2c2f33")
    rect(im, 4, 3, 11, 7, "#050506")
    shade_box(im, 3, 0, 12, 2, "#26272c", "#34363c", "#18191d")
    rect(im, 3, 2, 12, 2, "#18191d")
    rect(im, 7, 1, 8, 1, "#3a3a3a")
    return im


# ------------------------------------------------------------------ lutadores (formas)

class Canvas:
    """Desenha um personagem por partes num quadro pequeno; cada parte ganha luz e sombra e,
    no fim, o contorno da silhueta inteira."""

    def __init__(self, w: int, h: int):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    def _part(self, draw_fn, base, light, dark):
        mask = Image.new("L", (self.w, self.h), 0)
        draw_fn(ImageDraw.Draw(mask))
        m = mask.load()
        out = self.img.load()
        for y in range(self.h):
            for x in range(self.w):
                if not m[x, y]:
                    continue
                inside = lambda xx, yy: 0 <= xx < self.w and 0 <= yy < self.h and m[xx, yy]
                if not inside(x + 1, y + 1) or not inside(x + 1, y):
                    out[x, y] = dark
                elif not inside(x - 1, y - 1) or not inside(x, y - 1):
                    out[x, y] = light
                else:
                    out[x, y] = base

    def capsule(self, a, b, r, cols):
        def f(d):
            d.line([a, b], fill=255, width=int(r * 2))
            for p in (a, b):
                d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=255)
        self._part(f, *cols)

    def ellipse(self, c, rx, ry, cols):
        self._part(lambda d: d.ellipse([c[0] - rx, c[1] - ry, c[0] + rx, c[1] + ry], fill=255), *cols)

    def poly(self, pts, cols):
        self._part(lambda d: d.polygon(pts, fill=255), *cols)

    def pixel(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.img.putpixel((int(x), int(y)), c)

    def line(self, a, b, c, width=1):
        ImageDraw.Draw(self.img).line([a, b], fill=c, width=width)

    def done(self) -> Image.Image:
        a = self.img.getchannel("A")
        out = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        edge = Image.new("RGBA", self.img.size, INK)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = Image.new("L", self.img.size, 0)
            sh.paste(a, (dx, dy))
            out.paste(edge, (0, 0), sh)
        out.alpha_composite(self.img)
        return out


def pal(base: str, light: str, dark: str) -> tuple:
    return (hexc(base), hexc(light), hexc(dark))


TEAL = pal("#2fa6a0", "#6fdcd2", "#1d6f6c")
GREY = pal("#6c7380", "#a9b0bb", "#464b55")
RED = pal("#e2412f", "#ff8a6a", "#9e2416")
VISOR = pal("#ffd84a", "#fff3a8", "#c79a1c")
SKIN = pal("#e0a878", "#f3c79c", "#b97d51")
HAIR = pal("#5a3a24", "#7a5234", "#3b2516")
CAP = pal("#ff8c1a", "#ffb366", "#c96200")
HOOD = pal("#3fae5a", "#77d68b", "#2a7a3e")
SHORTS = pal("#e6e6e6", "#ffffff", "#a9a9b4")
SHOE = pal("#e83a3a", "#ff7b7b", "#a11e1e")
SOLE = pal("#f4f4f4", "#ffffff", "#bdbdc8")

W, H = 48, 56  # quadro dos lutadores (1x); o jogo desenha em 3x


def bolido(pose: str) -> Image.Image:
    """Robô boxeador, de lado olhando para a direita. Chão em y = 54."""
    c = Canvas(W, H)
    bob = {"idle0": 0, "idle1": 1, "carga": 2, "golpe": 0}[pose]
    lean = {"idle0": 0, "idle1": 0, "carga": -3, "golpe": 4}[pose]
    hip = (22 + lean // 2, 36 + bob)
    chest = (22 + lean, 25 + bob)
    head = (23 + lean * 1.3, 14 + bob)
    # perna de trás, braço de trás
    c.capsule((hip[0] - 2, hip[1]), (hip[0] - 7, 46), 3, GREY)
    c.capsule((hip[0] - 7, 46), (hip[0] - 6, 52), 3, TEAL)
    c.ellipse((hip[0] - 5, 53), 5, 2, GREY)
    back_glove = {"idle0": (31, 22), "idle1": (31, 23), "carga": (8 + lean, 26), "golpe": (24, 30)}[pose]
    c.capsule((chest[0] - 2, chest[1] - 3), back_glove, 2, GREY)
    c.ellipse(back_glove, 5, 5, RED)
    # corpo
    c.capsule((hip[0] + 2, hip[1]), (hip[0] + 5, 46), 3, GREY)
    c.capsule((hip[0] + 5, 46), (hip[0] + 6, 52), 3, TEAL)
    c.ellipse((hip[0] + 8, 53), 5, 2, GREY)
    c.ellipse(chest, 9, 10, TEAL)
    c.ellipse((chest[0] + 2, chest[1] - 1), 4, 4, pal("#bff3ee", "#ffffff", "#7fcfc7"))
    c.ellipse(head, 8, 7, TEAL)
    c.poly([(head[0] + 1, head[1] - 2), (head[0] + 9, head[1] - 2), (head[0] + 9, head[1] + 2), (head[0] + 1, head[1] + 2)], VISOR)
    c.capsule((head[0] - 3, head[1] - 7), (head[0] - 5, head[1] - 11), 1, GREY)  # antena
    c.ellipse((head[0] - 5, head[1] - 12), 2, 2, RED)
    # braço da frente
    front_glove = {"idle0": (36, 18), "idle1": (36, 19), "carga": (12 + lean, 20), "golpe": (45, 22)}[pose]
    c.capsule((chest[0] + 2, chest[1] - 3), front_glove, 2, GREY)
    c.ellipse(front_glove, 6 if pose == "golpe" else 5, 5, RED)
    img = c.done()
    if pose in ("idle0", "idle1", "carga", "golpe"):
        for x in (int(head[0] + 4), int(head[0] + 6)):
            img.putpixel((x, int(head[1])), hexc("#fff3a8"))
    return img


def kiko(pose: str) -> Image.Image:
    """Skatista de boné laranja virado, de lado olhando para a esquerda (encara o Bólido)."""
    c = Canvas(W, H)
    if pose in ("idle0", "idle1"):
        b = 1 if pose == "idle1" else 0
        hip, chest, head = (25, 35 + b), (25, 26 + b), (25, 14 + b)
        legs = [((27, 36 + b), (30, 45)), ((30, 45), (30, 51)), ((23, 36 + b), (19, 45)), ((19, 45), (18, 51))]
        arms = [((22, 22 + b), (16, 27)), ((28, 22 + b), (20, 30))]
        tilt = 0
    elif pose == "dor":
        hip, chest, head = (26, 34), (28, 25), (32, 15)
        legs = [((27, 35), (22, 43)), ((22, 43), (16, 47)), ((25, 35), (30, 44)), ((30, 44), (27, 51))]
        arms = [((26, 21), (17, 14)), ((30, 22), (40, 15))]
        tilt = 1
    else:  # "rodando": encolhido
        hip, chest, head = (25, 31), (24, 25), (21, 17)
        legs = [((25, 32), (33, 30)), ((33, 30), (32, 37)), ((25, 33), (31, 38)), ((31, 38), (27, 41))]
        arms = [((23, 22), (30, 27)), ((25, 23), (32, 33))]
        tilt = 2
    # pernas (shorts + canela + tênis)
    for (a, k), i in zip(legs, range(4)):
        if i % 2 == 0:
            c.capsule(a, k, 3, SHORTS)
        else:
            c.capsule(a, k, 2, SKIN)
            c.ellipse((k[0] - 1, k[1] + 2), 4, 2, SHOE)
    # braço de trás, tronco (moletom), cabeça
    c.capsule(arms[1][0], arms[1][1], 2, HOOD)
    c.ellipse(arms[1][1], 2, 2, SKIN)
    c.ellipse(chest, 7, 9, HOOD)
    c.poly([(chest[0] - 4, chest[1] + 2), (chest[0] + 4, chest[1] + 2), (chest[0] + 3, chest[1] + 6), (chest[0] - 3, chest[1] + 6)],
           pal("#2f8a47", "#4fb366", "#21633a"))  # bolso
    c.ellipse(head, 7, 7, SKIN)
    # boné virado para trás (aba na nuca) e cabelo
    c.ellipse((head[0], head[1] - 3), 7, 4, CAP)
    back = 1 if tilt != 2 else -1
    c.capsule((head[0] + 4 * back, head[1] - 2), (head[0] + 10 * back, head[1] - 1), 1, CAP)
    c.ellipse((head[0] + 5, head[1] + 1), 2, 3, HAIR)
    c.capsule(arms[0][0], arms[0][1], 2, HOOD)
    c.ellipse(arms[0][1], 2, 2, SKIN)
    img = c.done()
    # rosto (olha para a esquerda)
    ex, ey = int(head[0] - 4), int(head[1])
    if pose == "dor":
        for d in (-1, 1):
            img.putpixel((ex + d, ey - 1 + (d + 1) // 2), INK)
        img.putpixel((ex + 1, ey + 3), INK)
        img.putpixel((ex, ey + 3), INK)
    else:
        img.putpixel((ex, ey), INK)
        img.putpixel((ex + 1, ey + 3), hexc("#8a4a3a"))
    return img


def kiko_tela() -> Image.Image:
    """De frente, esmagado contra o vidro da tela: braços e pernas abertos, olhos em X."""
    w, h = 64, 64
    c = Canvas(w, h)
    cx = 32
    # pernas abertas em V
    for s in (-1, 1):
        c.capsule((cx + 4 * s, 40), (cx + 14 * s, 52), 4, SHORTS)
        c.capsule((cx + 14 * s, 52), (cx + 20 * s, 59), 3, SKIN)
        c.ellipse((cx + 22 * s, 60), 5, 3, SHOE)
    # braços abertos para cima, mãos espalmadas
    for s in (-1, 1):
        c.capsule((cx + 7 * s, 26), (cx + 20 * s, 18), 3, HOOD)
        c.capsule((cx + 20 * s, 18), (cx + 27 * s, 8), 3, HOOD)
        c.ellipse((cx + 28 * s, 6), 4, 4, SKIN)
    c.ellipse((cx, 33), 11, 12, HOOD)  # tronco amassado (mais largo que alto)
    c.poly([(cx - 6, 36), (cx + 6, 36), (cx + 5, 42), (cx - 5, 42)], pal("#2f8a47", "#4fb366", "#21633a"))
    c.ellipse((cx, 17), 11, 9, SKIN)   # rosto achatado no vidro
    c.ellipse((cx, 10), 11, 4, CAP)    # boné torto
    c.capsule((cx + 4, 8), (cx + 14, 4), 2, CAP)
    img = c.done()
    for s in (-1, 1):  # olhos em X
        ox = cx + 5 * s
        for d in (-2, -1, 0, 1, 2):
            img.putpixel((ox + d, 16 + d), INK)
            img.putpixel((ox + d, 16 - d), INK)
    for x in range(cx - 4, cx + 5):  # boca aberta amassada
        img.putpixel((x, 22), hexc("#6a2a24"))
        img.putpixel((x, 23), hexc("#8a3a30"))
    # reflexo do vidro: o rosto e as mãos ficam brancos onde encostam
    hl = hexc("#ffffff", 160)
    for x, y in ((cx - 7, 13), (cx - 6, 13), (cx - 8, 14), (cx - 28, 4), (cx + 27, 4)):
        img.alpha_composite(Image.new("RGBA", (1, 1), hl), (x, y))
    return img


def plataforma() -> Image.Image:
    """Plataforma flutuante de pedra com borda dourada (palco genérico de jogo de luta)."""
    w, h = 96, 22
    c = Canvas(w, h)
    c.poly([(2, 4), (93, 4), (86, 13), (64, 20), (32, 20), (9, 13)], pal("#7a6a8e", "#a594ba", "#4f4362"))
    c.poly([(1, 1), (94, 1), (94, 5), (1, 5)], pal("#e2c35a", "#fff0a6", "#a5862b"))
    img = c.done()
    for x in range(12, 84, 9):  # pedras
        img.putpixel((x, 10), hexc("#5c4f70"))
        img.putpixel((x + 3, 14), hexc("#5c4f70"))
    return img


def sheet(frames: list, dest: Path) -> dict:
    fw = max(f.width for f in frames)
    fh = max(f.height for f in frames)
    out = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.alpha_composite(f, (i * fw + (fw - f.width) // 2, fh - f.height))
    out.save(dest)
    return {"png": "res://" + str(dest.relative_to(ROOT)), "w": fw, "h": fh, "frames": len(frames)}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    man = {"nota": "Personagens originais do projeto (não vêm de nenhum jogo).", "texel_px": 5}
    parts = {
        "cabeca": minerador_cabeca(), "tronco": minerador_tronco(), "braco": minerador_braco(),
        "perna": minerador_perna(), "picareta": picareta(),
    }
    atlas = Image.new("RGBA", (40, 12), (0, 0, 0, 0))
    regions = {}
    x = 0
    for k, im in parts.items():
        atlas.alpha_composite(im, (x, 0))
        regions[k] = [x, 0, im.width, im.height]
        x += im.width + 1
    atlas.save(OUT / "minerador_partes.png")
    man["minerador"] = {"png": "res://assets/sprites/fusao_originais/minerador_partes.png", "regioes": regions,
                        "nome": "Minerador_de_Dados"}
    vigia().save(OUT / "vigia.png")
    man["vigia"] = {"png": "res://assets/sprites/fusao_originais/vigia.png", "rosto": [4, 3, 8, 5], "lanterna": [8.0, 1.5]}
    man["bolido"] = sheet([bolido(p) for p in ("idle0", "idle1", "carga", "golpe")], OUT / "bolido.png")
    man["bolido"]["poses"] = ["idle0", "idle1", "carga", "golpe"]
    man["kiko"] = sheet([kiko(p) for p in ("idle0", "idle1", "dor", "rodando")], OUT / "kiko.png")
    man["kiko"]["poses"] = ["idle0", "idle1", "dor", "rodando"]
    kiko_tela().save(OUT / "kiko_tela.png")
    man["kiko_tela"] = {"png": "res://assets/sprites/fusao_originais/kiko_tela.png", "w": 64, "h": 64}
    plataforma().save(OUT / "plataforma.png")
    man["plataforma"] = {"png": "res://assets/sprites/fusao_originais/plataforma.png", "w": 96, "h": 22}
    (OUT / "manifest.json").write_text(json.dumps(man, indent=1, ensure_ascii=False) + "\n")
    print("ok", list(man))


if __name__ == "__main__":
    main()
