"""Gera os ícones em pixel art 32x32 dos três itens do combate (abridor, estilingue, café do RH).

Uso: python tools/combate/gerar_icones_itens.py
Saída: assets/sprites/combate/itens/{abridor,estilingue,cafe}.png (contorno escuro de 1 px, 3-4 tons por material).
"""
import os
import random
from PIL import Image

N = 32
CONTORNO = (28, 20, 26, 255)
SAIDA = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sprites", "combate", "itens")


class Tela:
    def __init__(self):
        self.p = {}

    def pt(self, x, y, c):
        if 0 <= x < N and 0 <= y < N:
            self.p[(x, y)] = c

    def linha(self, a, b, c, desloc=(0, 0)):
        (x0, y0), (x1, y1) = a, b
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            t = i / n
            self.pt(round(x0 + (x1 - x0) * t) + desloc[0], round(y0 + (y1 - y0) * t) + desloc[1], c)

    def ret(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.pt(x, y, c)

    def imagem(self):
        img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        for (x, y), c in self.p.items():
            img.putpixel((x, y), c if len(c) == 4 else (*c, 255))
        # contorno de 1 px em volta de tudo
        for (x, y), c in list(self.p.items()):
            if len(c) == 4 and c[3] < 255:
                continue  # translúcido (vapor) fica sem contorno
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if q not in self.p and 0 <= q[0] < N and 0 <= q[1] < N:
                    img.putpixel(q, CONTORNO)
        return img


def abridor():
    t = Tela()
    # lâmina: diagonal do punho (13,19) à ponta (28,4); a borda de cima/esquerda brilha, a de baixo/direita fica na sombra
    brilho, metal, sombra, ferrugem, ferrugem2 = (222, 226, 230), (172, 178, 186), (112, 116, 128), (178, 98, 48), (132, 66, 34)
    topo, base = (13, 19), (28, 4)
    for i in range(16):
        x, y = topo[0] + i, topo[1] - i
        larg = 4 if i < 9 else (3 if i < 12 else (2 if i < 14 else 1))  # afina até a ponta
        t.pt(x, y, metal)
        if larg >= 2:
            t.pt(x - 1, y, brilho)
        if larg >= 3:
            t.pt(x + 1, y, metal)
        if larg >= 4:
            t.pt(x + 2, y, sombra)
        elif larg == 3:
            t.pt(x + 1, y, sombra)
    # a ponta e o fio da lâmina
    t.pt(28, 4, brilho)
    t.pt(29, 3, (240, 244, 246))
    # ferrugem
    rnd = random.Random(7)
    for (x, y), c in list(t.p.items()):
        if c in (metal, sombra) and rnd.random() < 0.16:
            t.pt(x, y, ferrugem if rnd.random() < 0.6 else ferrugem2)
    for k in (2, 5, 8):
        t.pt(topo[0] + k, topo[1] - k, ferrugem2)
        t.pt(topo[0] + k - 1, topo[1] - k, ferrugem)
    # virola de metal entre a lâmina e o cabo
    t.linha((11, 19), (14, 22), (150, 154, 160))
    t.linha((12, 18), (15, 21), (200, 204, 210))
    t.linha((10, 20), (13, 23), (96, 98, 108))
    # cabo de madeira: (4,28) até (11,21), com 4 px de largura
    mad_claro, mad, mad_esc = (196, 134, 80), (150, 94, 52), (104, 62, 34)
    for i in range(8):
        x, y = 4 + i, 28 - i
        t.pt(x - 1, y, mad_claro)
        t.pt(x, y, mad)
        t.pt(x + 1, y, mad)
        t.pt(x + 2, y, mad_esc)
    t.pt(3, 28, mad_claro)
    t.pt(4, 29, mad)
    t.pt(5, 29, mad_esc)
    # veio da madeira
    t.pt(7, 25, mad_esc)
    t.pt(9, 23, mad_claro)
    return t.imagem()


def estilingue():
    t = Tela()
    mad_claro, mad, mad_esc = (200, 140, 84), (152, 96, 54), (102, 62, 36)
    # cabo e forquilha em Y
    for y in range(20, 30):
        t.pt(15, y, mad_claro)
        t.pt(16, y, mad)
        t.pt(17, y, mad_esc)
    # braço esquerdo: (14,20) a (7,5); braço direito: (18,20) a (25,5)
    for i in range(16):
        yy = 20 - i
        xe = round(14 - 7 * i / 15)
        xd = round(18 + 7 * i / 15)
        t.pt(xe, yy, mad_claro)
        t.pt(xe + 1, yy, mad)
        t.pt(xe + 2, yy, mad_esc if i < 6 else mad)
        t.pt(xd - 2, yy, mad_claro if i < 6 else mad)
        t.pt(xd - 1, yy, mad)
        t.pt(xd, yy, mad_esc)
    # topo dos braços (nó para o elástico)
    t.ret(6, 4, 9, 5, mad_claro)
    t.ret(23, 4, 26, 5, mad_esc)
    t.pt(7, 4, (220, 165, 110))
    # elástico vermelho de escritório: dos dois braços até o bolso
    verm, verm_c, verm_e = (212, 52, 60), (250, 112, 112), (150, 30, 44)
    bolso = (16, 15)
    for a, d in (((8, 5), (-1, 0)), ((24, 5), (1, 0))):
        t.linha(a, bolso, verm)
        t.linha(a, bolso, verm_c, (d[0] * -0, -1))
    for x in range(13, 20):
        t.pt(x, 15, verm)
        t.pt(x, 16, verm_e)
    t.pt(15, 14, verm_c)
    # clipe de papel metálico no bolso
    clipe, clipe_c = (150, 160, 175), (226, 232, 240)
    for (x, y) in ((14, 17), (15, 17), (16, 17), (17, 17), (17, 18), (17, 19), (16, 19), (15, 19), (15, 18)):
        t.pt(x, y, clipe)
    t.pt(14, 17, clipe_c)
    t.pt(15, 17, clipe_c)
    t.pt(16, 19, clipe_c)
    # clipe solto no cabo, como enfeite
    return t.imagem()


LETRAS = {
    "R": ["XX.", "X.X", "XX.", "X.X", "X.X"],
    "H": ["X.X", "X.X", "XXX", "X.X", "X.X"],
}


def cafe():
    t = Tela()
    branco, luz, meio, sombra = (240, 241, 244), (255, 255, 255), (214, 218, 228), (170, 176, 196)
    # corpo da caneca (16 x 15)
    x0, x1, y0, y1 = 6, 21, 14, 28
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            c = branco
            if x <= x0 + 1:
                c = luz
            elif x >= x1 - 2:
                c = meio if x == x1 - 2 else sombra
            if y >= y1 - 1:
                c = sombra if x > x0 else meio
            t.pt(x, y, c)
    # alça
    alca, alca_s = (232, 234, 240), (160, 166, 188)
    for (x, y) in ((22, 16), (23, 16), (24, 17), (25, 18), (25, 19), (25, 20), (25, 21), (24, 22), (23, 23), (22, 23)):
        t.pt(x, y, alca)
    for (x, y) in ((25, 20), (25, 21), (24, 22), (23, 23), (22, 23)):
        t.pt(x, y, alca_s)
    # café na boca da caneca
    caf, caf_c, caf_e = (96, 56, 34), (142, 88, 52), (62, 34, 22)
    t.ret(x0, 13, x1, 15, caf)
    t.ret(x0 + 1, 13, x1 - 1, 13, caf_e)
    for x in range(x0 + 2, x1 - 3):
        t.pt(x, 14, caf_c if x % 5 in (0, 1) else caf)
    # "RH" em azul-RH
    azul = (44, 108, 178)
    ox = 9
    for ch in "RH":
        for ry, linha in enumerate(LETRAS[ch]):
            for rx, v in enumerate(linha):
                if v == "X":
                    t.pt(ox + rx, 18 + ry, azul)
        ox += 4
    # vapor
    vap, vap_c = (226, 232, 240, 190), (255, 255, 255, 230)
    for x0v, fase in ((10, 0), (14, 2), (18, 1)):
        for k in range(9):
            xx = x0v + (1 if (k + fase) % 4 in (1, 2) else 0)
            t.pt(xx, 11 - k, vap_c if k % 3 == 0 else vap)
    return t.imagem()


def main():
    os.makedirs(SAIDA, exist_ok=True)
    for nome, fn in (("abridor", abridor), ("estilingue", estilingue), ("cafe", cafe)):
        fn().save(os.path.join(SAIDA, nome + ".png"))
        print("ok", nome)


if __name__ == "__main__":
    main()
