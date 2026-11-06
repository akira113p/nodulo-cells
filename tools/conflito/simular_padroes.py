#!/usr/bin/env python3
"""Prova de que os padrões de esquiva da Central de Chamados têm sempre rota segura (espelho em Python de scripts/conflito/conflito_padroes.gd).
Busca de rota: grade de 2 px, o jogador anda no máximo 1 célula por quadro de 1/60 s (120 px/s, mais lento que os 160 px/s do jogo) e
cada bala bloqueia os pontos a menos de (raio da bala + raio do jogador). Falha se a área alcançável esvaziar. Uso:
  python3 tools/conflito/simular_padroes.py            # raio do jogador 5 px
  python3 tools/conflito/simular_padroes.py --folga    # raio 11 px (folga de 6 px para o erro de mira)"""
import math
import sys

import numpy as np

TAU = math.tau
CELL = 2
PR = 5.0
T = 7.0
DT = 1 / 60
A = 0.6
W, H = 440, 240


def h(i, s):
    x = math.sin(i * 12.9898 + s * 78.233) * 43758.5453
    return x - math.floor(x)


def linhas(t, k, n=5, vel=150, passo=1.2, lac=84, esp=14, r=7, salto=90):
    out = []
    g = H / 2
    for i in range(n):
        g = min(max(g + (h(i, 1) * 2 - 1) * salto, lac / 2 + 8), H - lac / 2 - 8)
        tau = t - (A + i * passo / k)
        if tau < 0:
            continue
        x = W + r - vel * k * tau if i % 2 == 0 else -r + vel * k * tau
        if x < -20 or x > W + 20:
            continue
        y = 0.0
        while y <= H:
            if abs(y - g) >= lac / 2:
                out.append((x, y, r))
            y += esp
    return out


def onda(t, k, hilos=2, n=16, vel=140, amp=60, freq=0.8, dt_=0.2, r=6):
    out = []
    for hl in range(hilos):
        for j in range(n):
            tau = t - (A + j * dt_ / k)
            if tau < 0:
                continue
            x = W + r - vel * k * tau
            if x < -20:
                continue
            out.append((x, H / 2 + amp * math.sin(TAU * freq * k * tau + hl * math.pi), r))
    return out


def chuva(t, k, taxa=4.0, v0=120, dv=70, seed=7):
    out = []
    for i in range(int(taxa * T * k) + 1):
        tau = t - (A + i / (taxa * k))
        if tau < 0:
            continue
        r = 5 + h(i, 3) * 3
        y = -r + (v0 + h(i, 13) * dv) * k * tau
        if y > H + r:
            continue
        out.append((12 + h(i, seed) * (W - 24), y, r))
    return out


def anel(t, k, m=4, n=18, vel=105, giro=0.6, inter=1.5, lacn=3, r=5, cx=0.5, cy=0.18):
    out = []
    for j in range(m):
        tau = t - (A + j * inter / k)
        if tau < 0:
            continue
        a0 = h(j, 5) * TAU
        gi = int(h(j, 9) * n)
        rad = vel * k * tau
        if rad > math.hypot(W, H):
            continue
        for q in range(n):
            if (q - gi) % n < lacn:
                continue
            th = a0 + TAU * q / n + giro * k * tau
            out.append((W * cx + rad * math.cos(th), H * cy + rad * math.sin(th), r))
    return out


def grade(t, k, cols=4, lin=3, aviso=0.8, dura=0.6, per=1.9, m=3, step=28, r=16):
    out = []
    cw, ch = W / cols, H / lin
    cur = (cols // 2, lin - 1)
    for s in range(m):
        nb = [(cur[0] + dx, cur[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)
              if (dx or dy) and 0 <= cur[0] + dx < cols and 0 <= cur[1] + dy < lin]
        cur = nb[int(h(s, 21) * len(nb)) % len(nb)]
        t0 = A + s * per / k + aviso
        if t0 <= t < t0 + dura:
            for cx_ in range(cols):
                for cy_ in range(lin):
                    if (cx_, cy_) == cur:
                        continue
                    for x in np.arange(cx_ * cw + step / 2, (cx_ + 1) * cw, step):
                        for y in np.arange(cy_ * ch + step / 2, (cy_ + 1) * ch, step):
                            out.append((float(x), float(y), r))
    return out


def espiral(t, k, bracos=3, giro=1.1, taxa=6.0, vel=100, r=4, cx=0.5, cy=0.5):
    out = []
    for m in range(int(taxa * T * k) + 1):
        te = A + m / (taxa * k)
        tau = t - te
        if tau < 0:
            continue
        rad = vel * k * tau
        if rad > math.hypot(W, H) / 2 + 20:
            continue
        for a in range(bracos):
            th = giro * k * te + TAU * a / bracos
            out.append((W * cx + rad * math.cos(th), H * cy + rad * math.sin(th), r))
    return out


def pendulo(t, k, n=2, r=18, wx=0.9, wy=1.3, mx=30):
    out = []
    tt = t - A
    if tt < 0:
        return out
    for i in range(n):
        ph = i * math.pi
        out.append((W / 2 + (W / 2 - mx) * math.sin(wx * k * tt + ph), H / 2 + (H / 2 - mx) * math.sin(wy * k * tt + 2 * ph + 0.7), r))
    return out


# cada entrada: (nome, função, parâmetros mudados pelos chamados)
CASOS = [
    ("linhas", linhas, {}), ("linhas vel170 passo0,9", linhas, dict(vel=170, passo=0.9)),
    ("onda", onda, {}), ("chuva", chuva, {}), ("chuva 6/s", chuva, dict(taxa=6.0)), ("chuva 3/s", chuva, dict(taxa=3.0)),
    ("anel", anel, {}), ("anel inter1,0", anel, dict(inter=1.0)), ("grade", grade, {}),
    ("espiral", espiral, {}), ("espiral vel120", espiral, dict(vel=120)), ("pendulo", pendulo, {}),
]


def rodar(f, k, w, h_, kw, pr):
    global W, H
    W, H = w, h_
    gw, gh = W // CELL, H // CELL
    X, Y = np.meshgrid((np.arange(gw) + 0.5) * CELL, (np.arange(gh) + 0.5) * CELL)
    inner = (X >= PR) & (X <= W - PR) & (Y >= PR) & (Y <= H - PR)
    reach = np.zeros((gh, gw), bool)
    reach[int((H - 20) / CELL), gw // 2] = True
    maxn = 0
    for fr in range(int(T / DT) + 1):
        b = f(fr * DT, k, **kw)
        maxn = max(maxn, len(b))
        bloq = np.zeros((gh, gw), bool)
        for bx, by, br in b:
            rr = br + pr
            x0, x1 = max(int((bx - rr) / CELL), 0), min(int((bx + rr) / CELL) + 1, gw)
            y0, y1 = max(int((by - rr) / CELL), 0), min(int((by + rr) / CELL) + 1, gh)
            if x0 < x1 and y0 < y1:
                bloq[y0:y1, x0:x1] |= ((X[y0:y1, x0:x1] - bx) ** 2 + (Y[y0:y1, x0:x1] - by) ** 2) < rr * rr
        d = reach.copy()
        d[1:, :] |= reach[:-1, :]; d[:-1, :] |= reach[1:, :]; d[:, 1:] |= reach[:, :-1]; d[:, :-1] |= reach[:, 1:]
        d[1:, 1:] |= reach[:-1, :-1]; d[:-1, :-1] |= reach[1:, 1:]; d[1:, :-1] |= reach[:-1, 1:]; d[:-1, 1:] |= reach[1:, :-1]
        reach = d & ~bloq & inner
        if not reach.any():
            return False, fr, maxn
    return True, 0, maxn


if __name__ == "__main__":
    pr = 11.0 if "--folga" in sys.argv else PR
    falhou = False
    for w, h_ in ((440, 240), (300, 200)):
        for nome, f, kw in CASOS:
            res = []
            for k in (0.7, 1.0, 1.3):
                ok, fr, mx = rodar(f, k, w, h_, kw, pr)
                falhou |= not ok
                res.append(f"k{k}:{'OK' if ok else 'FALHA@' + str(fr)} n<={mx}")
            print(f"{w}x{h_} {nome:24s} " + "  ".join(res))
    sys.exit(1 if falhou else 0)
