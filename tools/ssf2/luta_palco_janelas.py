#!/usr/bin/env python3
"""Gera a arte original do palco "janelas" (Area de Trabalho do SSF2).

Saida em assets/ssf2_janelas/: fundo.png, janelas.png, solido.png, previa.png, palco_janelas.json, LEIAME.md.

- Determinista: semente fixa. Arte 100% propria (sem logo, nome, icone ou papel de parede reais).
- Desenha em 1 px = 1 unidade do SSF2 (1900x1400, origem em x=-400, y=-300) e amplia 2x com NEAREST.
- Requer Python 3, Pillow e numpy.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

SEMENTE = 20261108
W, H = 1900, 1400            # 1x: 1 px = 1 unidade
ORIGEM = (-400, -300)        # unidade (x, y) do pixel 0,0
ESCALA = 2
SAIDA = Path(__file__).resolve().parents[2] / "assets" / "ssf2_janelas"
RES = "res://assets/ssf2_janelas/"


def px(ux, uy):
    return int(ux - ORIGEM[0]), int(uy - ORIGEM[1])


def pad16(grade):
    linhas = [r.ljust(16, ".")[:16] for r in grade[:16]]
    while len(linhas) < 16:
        linhas.append("." * 16)
    return linhas


# ---------- paleta (limitada) ----------
CEU = [(8, 12, 34), (12, 20, 52), (16, 34, 72), (18, 52, 92), (22, 80, 110), (40, 118, 132)]
AUR_VERDE = [(30, 130, 140), (50, 200, 165), (120, 240, 200)]
AUR_AZUL = [(40, 100, 190), (70, 160, 225)]
ESTRELA = (170, 190, 230)
ESTRELA_CLARA = (240, 246, 255)
MONTE = [((36, 58, 98), (62, 92, 136)), ((24, 40, 74), (44, 66, 108)), ((14, 26, 50), (28, 48, 80))]
NEVOA = [(120, 160, 190), (190, 220, 228)]
ARVORE = (8, 14, 28)
BARRA = (44, 56, 74)
BARRA_TEX = (50, 64, 84)
BARRA_CLARA = (170, 200, 220)
BARRA_MEIA = (104, 132, 158)
BARRA_ESCURA = (12, 16, 26)
CONTORNO = (14, 16, 26)
CORPO = (238, 243, 249)
TEXTO_LINHA = (105, 116, 138)
RELOGIO = (225, 238, 250)
LOSANGO = (210, 228, 240)
LOSANGO_REALCE = (240, 248, 255)

# mapa de cores dos icones
CORES_ICONE = {
    "k": (20, 24, 36), "y": (250, 200, 60), "Y": (200, 150, 30), "w": (240, 244, 248),
    "g": (190, 200, 212), "G": (120, 132, 150), "B": (30, 80, 160), "b": (60, 140, 230),
    "n": (90, 210, 110), "N": (30, 120, 60), "K": (22, 26, 36), "R": (250, 90, 90),
}

ICONES = {
    "pasta": pad16([
        "", "", "..kkkkk.........", ".kyyyyyk........", ".kyyyyyyyyyyyyk.", ".kYYYYYYYYYYYYk.",
        ".kyyyyyyyyyyyyk.", ".kyyyyyyyyyyyyk.", ".kyyyyyyyyyyyyk.", ".kyyyyyyyyyyyyk.",
        ".kyyyyyyyyyyyyk.", ".kyyyyyyyyyyyyk.", ".kkkkkkkkkkkkkk.", "", "", ""]),
    "envelope": pad16([
        "", "", "", ".kkkkkkkkkkkkkk.", ".kwwwwwwwwwwwwk.", ".kwBwwwwwwwwBwk.", ".kwwBwwwwwwBwwk.",
        ".kwwwBwwwwBwwwk.", ".kwwwwBwwBwwwwk.", ".kwwwwwBBwwwwwk.", ".kwwwwBwwBwwwwk.",
        ".kwwwBwwwwBwwwk.", ".kwwBwwwwwwBwwk.", ".kwwwwwwwwwwwwk.", ".kkkkkkkkkkkkkk.", "", ]),
    "globo": pad16([
        "", "", ".....kkkkkk.....", "...kkbbbbbbkk...", "..kbbnnbbbbbbk..", ".kbbnnnnbbbbbbk.",
        ".kbbbnnnbbbbbbk.", ".kbbbbnnbbbbnnk.", ".kbbbbbbbbbnnbk.", ".kbbbbbbbbbbbbk.",
        "..kbbbbbbbbbbk..", "...kkbbbbbbkk...", ".....kkkkkk.....", "", "", ""]),
    "bloco": pad16([
        "", "", "..kkkkkkkkkkkk..", "..kBBBBBBBBBBk..", "..kwwwwwwwwwwk..", "..kwGGGGGGGGwk..",
        "..kwwwwwwwwwwk..", "..kwGGGGGGGGwk..", "..kwwwwwwwwwwk..", "..kwGGGGGGwwwk..",
        "..kwwwwwwwwwwk..", "..kwGGGGGGGGwk..", "..kwwwwwwwwwwk..", "..kwGGGGwwwwwk..",
        "..kwwwwwwwwwwk..", "..kkkkkkkkkkkk.."]),
    "terminal": pad16([
        "", "", ".kkkkkkkkkkkkkk.", ".kBBBBBBBBBBBBk.", ".kKKKKKKKKKKKKk.", ".kKnKKKKKKKKKKk.",
        ".kKKnKKKKKKKKKk.", ".kKnKKKKKKKKKKk.", ".kKKKKKKKKKKKKk.", ".kKnnnnKKKKKKKk.",
        ".kKKKKKKKKKKKKk.", ".kKKKKKKKKKKKKk.", ".kkkkkkkkkkkkkk.", "", "", ""]),
}


def desenha_icone(img, ux, uy, nome):
    x0, y0 = px(ux, uy)
    for r, linha in enumerate(ICONES[nome]):
        for c, ch in enumerate(linha):
            if ch != ".":
                img[y0 + r, x0 + c] = CORES_ICONE[ch]


def desenha_engrenagem(img, ux, uy):
    x0, y0 = px(ux, uy)
    for r in range(16):
        for c in range(16):
            dx, dy = c - 7.5, r - 7.5
            d = (dx * dx + dy * dy) ** 0.5
            dente = (abs(dx) <= 1.3 or abs(dy) <= 1.3) and 5.0 < d <= 7.2
            if d <= 2.4:
                continue  # furo: transparente
            if dente or d <= 5.0:
                cor = CORES_ICONE["G"] if d <= 4.4 or dente else CORES_ICONE["k"]
                if dente and d > 6.4:
                    cor = CORES_ICONE["k"]
                img[y0 + r, x0 + c] = cor


def desenha_losango(img, ux, uy):
    cx, cy = px(ux, uy)
    for dy in range(-8, 9):
        for dx in range(-8, 9):
            s = abs(dx) + abs(dy)
            if s == 7:
                img[cy + dy, cx + dx] = CONTORNO
            elif s < 7:
                img[cy + dy, cx + dx] = LOSANGO_REALCE if (dx < 0 and dy < 0) else LOSANGO


FONTE = {
    "0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
    "2": ["111", "001", "111", "100", "111"], "3": ["111", "001", "111", "001", "111"],
    "4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "111", "001", "111"],
    "6": ["111", "100", "111", "101", "111"], "7": ["111", "001", "010", "010", "010"],
    "8": ["111", "101", "111", "101", "111"], "9": ["111", "101", "111", "001", "111"],
    ":": ["0", "1", "0", "1", "0"],
}


def desenha_texto(img, x, y, texto, cor):
    cx = x
    for ch in texto:
        glifo = FONTE[ch]
        for r, linha in enumerate(glifo):
            for c, bit in enumerate(linha):
                if bit == "1":
                    img[y + r, cx + c] = cor
        cx += len(glifo[0]) + 1


# ---------- papel de parede ----------
def limiar_bayer(w, h):
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 + 1 / 32.0
    return bayer[np.arange(h)[:, None] % 4, np.arange(w)[None, :] % 4]


def cadeia_montanhas(rng, base, amp, n_ondas):
    xs = np.arange(W)
    h = np.zeros(W)
    for k in range(n_ondas):
        freq = rng.uniform(0.6, 4.0) * 2 * np.pi / W * (1 + k * 0.9)
        fase = rng.uniform(0, 2 * np.pi)
        h += rng.uniform(0.4, 1.0) / (k + 1) * np.sin(xs * freq + fase)
    h = h / np.max(np.abs(h)) * amp
    degraus = rng.integers(-2, 3, size=W // 6 + 2)  # serrilhado em blocos de 6 px
    h += np.repeat(degraus, 6)[:W]
    return np.round(base + h).astype(int)


def papel_de_parede(rng):
    L = limiar_bayer(W, H)
    xs = np.arange(W)
    ys = np.arange(H)
    YY = np.repeat(ys[:, None], W, axis=1).astype(float)

    # ceu: gradiente em faixas de cor com dither ordenado
    paleta_ceu = np.array(CEU, np.uint8)
    v = np.clip(YY / 900.0 * (len(CEU) - 1), 0, len(CEU) - 1)
    img = paleta_ceu[np.clip(np.floor(v + L).astype(int), 0, len(CEU) - 1)]

    # aurora: duas faixas onduladas (verde-agua e azul), bordas dithered
    yc1 = 330 + 55 * np.sin(xs / 170.0) + 22 * np.sin(xs / 63.0 + 1.3)
    forca1 = np.exp(-((YY - yc1[None, :]) / 20.0) ** 2) * (0.75 + 0.25 * np.sin(xs / 37.0))[None, :]
    nv = np.clip(np.floor(forca1 * 3.0 + L).astype(int), 0, 3)
    yc2 = 230 + 40 * np.sin(xs / 120.0 + 2.0)
    forca2 = np.exp(-((YY - yc2[None, :]) / 12.0) ** 2) * 0.9
    nb = np.clip(np.floor(forca2 * 2.0 + L).astype(int), 0, 2)
    img[nb > 0] = np.array(AUR_AZUL, np.uint8)[nb[nb > 0] - 1]
    img[nv > 0] = np.array(AUR_VERDE, np.uint8)[nv[nv > 0] - 1]
    aurora = (nv > 0) | (nb > 0)

    # estrelas (nao caem em cima da aurora)
    for _ in range(260):
        x = int(rng.integers(3, W - 3))
        y = int(rng.integers(3, 620))
        if aurora[y, x]:
            continue
        r = rng.random()
        if r < 0.70:
            img[y, x] = ESTRELA
        elif r < 0.93:
            img[y, x] = ESTRELA_CLARA
        else:
            img[y, x] = ESTRELA_CLARA
            img[y - 1, x] = img[y + 1, x] = img[y, x - 1] = img[y, x + 1] = ESTRELA

    # 3 camadas de montanhas, cada uma com nevoa clara logo acima dela
    cadeias = []
    for k, (base, amp, ondas) in enumerate([(560, 90, 5), (700, 70, 5), (880, 42, 4)]):
        top = cadeia_montanhas(rng, base, amp, ondas)
        cadeias.append(top)
        preench, realce = MONTE[k]
        dist = top[None, :] - YY
        nevoa = (dist > 0) & (dist <= 16)
        dens = 0.75 * (1 - dist / 16.0)
        nl = np.clip(np.floor(dens * 2.2 + L).astype(int), 0, 2)
        img[nevoa & (nl == 1)] = NEVOA[0]
        img[nevoa & (nl == 2)] = NEVOA[1]
        abaixo = YY >= top[None, :]
        img[abaixo] = preench
        img[abaixo & (YY < top[None, :] + 3)] = realce

    # arvores pequenas em silhueta, so nas pontas (fora da barra)
    perto = cadeias[2]
    for _ in range(18):
        x = int(rng.integers(6, 470)) if rng.random() < 0.5 else int(rng.integers(1410, 1894))
        altura = int(rng.integers(12, 26))
        base = int(perto[x]) + 2
        for j in range(altura):
            yv = base - j
            meia = int(round((altura - j) * 0.30))
            if 0 <= yv < H:
                img[yv, max(0, x - meia):min(W, x + meia + 1)] = ARVORE
    return img


def desenha_barra(img):
    # bloco da barra de tarefas = chao: topo em y=560 (x 80..1000), desce ate o fim da imagem
    bx0, bx1 = px(80, 560)[0], px(1000, 560)[0]
    by0 = px(0, 560)[1]
    img[by0:H, bx0:bx1] = BARRA
    tex = (np.arange(by0, H)[:, None] + np.arange(bx0, bx1)[None, :]) % 6 == 0
    img[by0:H, bx0:bx1][tex] = BARRA_TEX
    img[by0, bx0:bx1] = BARRA_CLARA
    img[by0 + 1, bx0:bx1] = BARRA_MEIA
    img[by0:H, bx0:bx0 + 2] = BARRA_ESCURA
    img[by0:H, bx1 - 2:bx1] = BARRA_ESCURA

    # losango (inicio) e icones no meio, relogio a direita
    desenha_losango(img, 463, 592)
    for nome, ux in zip(["pasta", "envelope", "globo", "bloco", "terminal"], [488, 512, 536, 560, 584]):
        desenha_icone(img, ux, 584, nome)
    desenha_engrenagem(img, 608, 584)
    desenha_texto(img, *px(950, 586), "10:30", RELOGIO)


# ---------- janelas (plataformas) ----------
JANELAS = [  # (ux, uy, largura, cor da barra de titulo, realce)
    (170, 420, 220, (40, 190, 170), (120, 235, 215)),
    (690, 420, 220, (240, 140, 50), (255, 196, 120)),
    (430, 300, 220, (140, 90, 210), (196, 160, 240)),
]


def desenha_janela(arr, ux, uy, w, cor, realce):
    x0, y0 = px(ux, uy)
    x1 = x0 + w - 1
    y_fim = y0 + 81  # titulo 12 linhas (y0..y0+11) + corpo 70 linhas (y0+12..y0+81)
    arr[y0, x0:x1 + 1] = (*CONTORNO, 255)
    arr[y0 + 1:y0 + 11, x0 + 1:x1] = (*cor, 255)
    arr[y0 + 1, x0 + 1:x1] = (*realce, 255)
    arr[y0 + 11, x0 + 1:x1] = (*CONTORNO, 255)
    arr[y0 + 12:y_fim, x0 + 1:x1] = (*CORPO, 170)
    arr[y0:y_fim + 1, x0] = (*CONTORNO, 255)
    arr[y0:y_fim + 1, x1] = (*CONTORNO, 255)
    arr[y_fim, x0:x1 + 1] = (*CONTORNO, 255)

    # texto falso no titulo
    arr[y0 + 4:y0 + 6, x0 + 8:x0 + 8 + w // 5] = (240, 246, 250, 255)

    # tres botoes: quadrado, quadrado, X
    for i, bx in enumerate([x0 + w - 32, x0 + w - 22, x0 + w - 12]):
        by = y0 + 2
        arr[by:by + 7, bx:bx + 8] = (226, 234, 244, 255)
        arr[by, bx:bx + 8] = (*CONTORNO, 255)
        arr[by + 6, bx:bx + 8] = (*CONTORNO, 255)
        arr[by:by + 7, bx] = (*CONTORNO, 255)
        arr[by:by + 7, bx + 7] = (*CONTORNO, 255)
        if i == 2:
            for k in range(5):
                arr[by + 1 + k, bx + 1 + k] = (*CONTORNO, 255)
                arr[by + 1 + k, bx + 6 - k] = (*CONTORNO, 255)

    # detalhes do corpo: uma pastinha e linhas de texto falsas
    pr, pc = y0 + 15, x0 + 8
    arr[pr:pr + 8, pc:pc + 11] = (*CONTORNO, 255)
    arr[pr + 1:pr + 7, pc + 1:pc + 10] = (250, 200, 60, 255)
    arr[pr + 1, pc + 1:pc + 10] = (255, 228, 120, 255)
    linhas = [(y0 + 16, w - 70), (y0 + 20, w - 92), (y0 + 24, w - 80), (y0 + 34, w - 40),
              (y0 + 40, w - 110), (y0 + 46, w - 74), (y0 + 52, w - 96), (y0 + 60, w - 46)]
    for ry, ln in linhas:
        ini = x0 + 26 if ry < y0 + 30 else x0 + 8
        arr[ry, ini:ini + ln] = (*TEXTO_LINHA, 255)


# ---------- main ----------
def main():
    SAIDA.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(SEMENTE)

    # 1x: papel de parede + barra
    base = papel_de_parede(rng)
    desenha_barra(base)
    fundo_1x = Image.fromarray(base, "RGB")
    fundo_1x.resize((W * ESCALA, H * ESCALA), Image.NEAREST).save(SAIDA / "fundo.png")

    # janelas (fundo transparente)
    jan = np.zeros((H, W, 4), np.uint8)
    for ux, uy, w, cor, realce in JANELAS:
        desenha_janela(jan, ux, uy, w, cor, realce)
    jan_1x = Image.fromarray(jan, "RGBA")
    jan_1x.resize((W * ESCALA, H * ESCALA), Image.NEAREST).save(SAIDA / "janelas.png")

    # solido: 2 px por unidade, vermelho dentro do bloco da barra, preto fora
    solido = np.zeros((H * ESCALA, W * ESCALA, 3), np.uint8)
    sx0, sx1 = px(80, 560)[0] * ESCALA, px(1000, 560)[0] * ESCALA
    sy0 = px(0, 560)[1] * ESCALA
    solido[sy0:, sx0:sx1] = (255, 0, 0)
    Image.fromarray(solido, "RGB").save(SAIDA / "solido.png")

    # previa: fundo + janelas em 1 px = 1 unidade (metade da imagem 2x) com superficies e camera
    previa = Image.alpha_composite(fundo_1x.convert("RGBA"), jan_1x).convert("RGB")
    pa = np.array(previa)
    superficies = [
        {"tipo": "solido", "a": [80, 560], "b": [1000, 560], "peca": "taskbar", "instancia": 1},
        {"tipo": "plataforma", "a": [170, 420], "b": [390, 420], "espessura": 12, "peca": "janela_1", "instancia": 2},
        {"tipo": "plataforma", "a": [690, 420], "b": [910, 420], "espessura": 12, "peca": "janela_2", "instancia": 3},
        {"tipo": "plataforma", "a": [430, 300], "b": [650, 300], "espessura": 12, "peca": "janela_3", "instancia": 4},
    ]
    for s in superficies:
        cor = (255, 0, 0) if s["tipo"] == "solido" else (60, 255, 90)
        (ax, ay), (bx, _) = s["a"], s["b"]
        r0, c0, c1 = ay - ORIGEM[1], ax - ORIGEM[0], bx - ORIGEM[0]
        pa[r0:r0 + 2, c0:c1 + 1] = cor
    cam = [-14, 7, 1100, 711]
    cx0, cy0, cx1, cy1 = cam[0] - ORIGEM[0], cam[1] - ORIGEM[1], cam[2] - ORIGEM[0], cam[3] - ORIGEM[1]
    pa[cy0, cx0:cx1 + 1] = (0, 255, 255)
    pa[cy1, cx0:cx1 + 1] = (0, 255, 255)
    pa[cy0:cy1 + 1, cx0] = (0, 255, 255)
    pa[cy0:cy1 + 1, cx1] = (0, 255, 255)
    Image.fromarray(pa, "RGB").save(SAIDA / "previa.png")

    # palco_janelas.json (formato do palco_desk.json)
    palco = {
        "superficies": superficies,
        "mascara_solida": {"png": RES + "solido.png", "pos": [-400, -300], "px_por_unidade": 2.0},
        "bordas": [
            {"pos": [80, 560], "lado": -1, "caixa": [75, 555, 10, 10]},
            {"pos": [1000, 560], "lado": 1, "caixa": [995, 555, 10, 10]},
        ],
        "limite_ko": [-218, -169, 1515, 1042],
        "limite_camera": cam,
        "entradas": {"p1": [300, 540], "p2": [780, 540]},
        "renascer": {"p1": [330, 150], "p2": [750, 150]},
        "rotulos_iniciais": {},
        "camadas": [
            {"png": RES + "fundo.png", "pos": [-400, -300], "z": 0, "paralaxe": 1.0, "escala": 2.0},
            {"png": RES + "janelas.png", "pos": [-400, -300], "z": 1, "paralaxe": 1.0, "escala": 2.0},
        ],
    }
    (SAIDA / "palco_janelas.json").write_text(json.dumps(palco, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")

    (SAIDA / "LEIAME.md").write_text(LEIAME, encoding="utf-8")


LEIAME = """# Palco "janelas" (Area de Trabalho)

Arte original, gerada pelo script `tools/ssf2/luta_palco_janelas.py`. Nao vem do REA: nenhum arquivo do REA foi usado.
Papel de parede, barra de tarefas, icones e janelas sao desenhos proprios, sem logos, nomes ou icones reais de sistemas.

## Arquivos

- `fundo.png` (3800x2800): papel de parede pixel-art e barra de tarefas (chao). Sem icones no desktop.
- `janelas.png` (3800x2800, fundo transparente): as 3 janelas que sao plataformas.
- `solido.png` (3800x2800, 2 px por unidade): mascara do chao solido (vermelho = solido).
- `previa.png` (1900x1400): conferencia. Linhas verdes = plataformas, vermelha = chao, retangulo ciano = camera.
- `palco_janelas.json`: superficies, camera, entradas e camadas (mesmo formato do `palco_desk.json`).

## Regenerar

    python tools/ssf2/luta_palco_janelas.py

Requer Python 3, Pillow e numpy. A saida e deterministica (semente fixa).
"""

if __name__ == "__main__":
    main()
