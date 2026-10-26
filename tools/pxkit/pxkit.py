#!/usr/bin/env python3
"""
pxkit — motor de pixel-art normal-mapped no estilo Dead Cells.

Tecnica (recuperada via REA no pipeline da Motion Twin, ver skill dead-cells-office-art):
  Dead Cells renderiza modelos 3D -> sprite com paleta indexada + normal map (*_n.png).
  A cor final de cada pixel = rampa_da_paleta[ quantize(iluminacao(normal)) ].
  diff = max(0, 0.55*nx - 0.45*ny + 0.70*nz);  rim = (1-nz)^2 * k;  lit = a + b*diff + rim

Aqui reconstruimos isso sem modelos 3D: cada parte do corpo e uma primitiva 3D
(capsula / elipsoide / casca conica) que gera uma normal analitica por pixel.
A normal e quantizada numa rampa de cor com hue-shift (sombras puxam pro azul/roxo,
luzes puxam pro amarelo), e no final aplicamos:
  - linhas de profundidade (pixel de tras escurece onde encosta numa parte da frente)
  - membros de tras escurecidos (profundidade)
  - sel-out outline (contorno colorido pela rampa vizinha)
Tudo em resolucao nativa (sem anti-alias), pronto para escalar x2 com NEAREST.
"""
from __future__ import annotations

import colorsys
import math
from PIL import Image, ImageDraw

# ---------------------------------------------------------------- cores / rampas

def hexrgb(h):
    if isinstance(h, tuple):
        return h[:3]
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def _lerp_hue(h, target, t):
    d = ((target - h + 0.5) % 1.0) - 0.5
    return (h + d * t) % 1.0


class Ramp:
    """Rampa de cor indexada (0 = mais escuro). Hue-shift estilo pixel-art."""
    _cache = {}

    def __init__(self, base, n=6, base_at=0.58, shadow_hue=0.70, light_hue=0.13,
                 shadow_depth=0.62, light_lift=0.55, hue_amt=0.22, sat_boost=0.18):
        r, g, b = [c / 255.0 for c in hexrgb(base)]
        h, l, s = colorsys.rgb_to_hls(r, g, b)
        self.base = hexrgb(base)
        self.n = n
        self.colors = []
        bi = base_at * (n - 1)
        for i in range(n):
            t = (i - bi) / max(1e-6, (n - 1))  # negativo = sombra
            if t < 0:
                k = -t / base_at
                hh = _lerp_hue(h, shadow_hue, hue_amt * k)
                ll = l * (1.0 - shadow_depth * k)
                ss = min(1.0, s * (1.0 + sat_boost * k) + 0.04 * k)
            else:
                k = t / max(1e-6, 1.0 - base_at)
                hh = _lerp_hue(h, light_hue, hue_amt * 0.8 * k)
                ll = l + (1.0 - l) * light_lift * k
                ss = s * (1.0 - 0.25 * k)
            rr, gg, bb = colorsys.hls_to_rgb(hh, max(0, min(1, ll)), max(0, min(1, ss)))
            self.colors.append((int(rr * 255 + 0.5), int(gg * 255 + 0.5), int(bb * 255 + 0.5)))
        dk = self.colors[0]
        self.outline = (int(dk[0] * 0.45), int(dk[1] * 0.42), int(dk[2] * 0.55))

    def __getitem__(self, i):
        return self.colors[max(0, min(self.n - 1, i))]

    @classmethod
    def of(cls, base, **kw):
        key = (hexrgb(base), tuple(sorted(kw.items())))
        if key not in cls._cache:
            cls._cache[key] = Ramp(base, **kw)
        return cls._cache[key]


# ---------------------------------------------------------------- iluminacao

LIGHT = dict(a=0.40, b=0.86, rim=0.55, rim_back=0.75)


def shade_value(nx, ny, nz):
    """Formula Dead Cells (REA) + rim de contra-luz pelo lado esquerdo/tras."""
    diff = max(0.0, 0.55 * nx - 0.45 * ny + 0.70 * nz)
    rim = (1.0 - nz) ** 2
    back = max(0.0, -nx) * rim * LIGHT['rim_back']
    top = max(0.0, -ny) * rim * 0.25
    return LIGHT['a'] + LIGHT['b'] * diff + back + top


def quantize(lit, n):
    # 0.40 .. ~1.45 -> 0..n-1
    v = (lit - 0.34) / 1.08
    return max(0, min(n - 1, int(v * (n - 1) + 0.5)))


# ---------------------------------------------------------------- canvas

class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rp = [[None] * w for _ in range(h)]
        self.ix = [[0] * w for _ in range(h)]
        self.part = [[-1] * w for _ in range(h)]
        self.grp = [[-1] * w for _ in range(h)]
        self.flat = [[None] * w for _ in range(h)]  # cor RGBA direta (efeitos)
        self.nx = [[0.0] * w for _ in range(h)]
        self._pid = 0
        self.dim_parts = set()

    def new_part(self, group=None, dim=0):
        self._pid += 1
        g = self._pid if group is None else group
        if dim:
            self.dim_parts.add((self._pid, dim))
        return self._pid, g

    def put(self, x, y, ramp, idx, pid, grp, nx=0.0):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.rp[y][x] = ramp
            self.ix[y][x] = idx
            self.part[y][x] = pid
            self.grp[y][x] = grp
            self.flat[y][x] = None
            self.nx[y][x] = nx

    def put_flat(self, x, y, rgba, pid=None, grp=None):
        if 0 <= x < self.w and 0 <= y < self.h:
            if pid is None:
                pid, grp = self.new_part()
            self.flat[y][x] = rgba
            self.rp[y][x] = None
            self.part[y][x] = pid
            self.grp[y][x] = grp

    def opaque(self, x, y):
        return 0 <= x < self.w and 0 <= y < self.h and (self.rp[y][x] is not None or self.flat[y][x] is not None)

    # ------------------------------------------------ primitivas 3D

    def capsule(self, a, b, ra, rb, ramp, group=None, dim=0, flat_ends=False, idx_bias=0,
                clip=None, squash=1.0):
        pid, grp = self.new_part(group, dim)
        ax, ay = a
        bx, by = b
        r = max(ra, rb)
        x0 = int(math.floor(min(ax, bx) - r - 1)); x1 = int(math.ceil(max(ax, bx) + r + 1))
        y0 = int(math.floor(min(ay, by) - r - 1)); y1 = int(math.ceil(max(ay, by) + r + 1))
        abx, aby = bx - ax, by - ay
        L2 = abx * abx + aby * aby
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                px, py = x + 0.5, y + 0.5
                if L2 > 1e-9:
                    traw = ((px - ax) * abx + (py - ay) * aby) / L2
                else:
                    traw = 0.0
                if flat_ends and (traw < 0.0 or traw > 1.0):
                    continue
                t = max(0.0, min(1.0, traw))
                cx, cy = ax + abx * t, ay + aby * t
                rr = ra + (rb - ra) * t
                dx, dy = px - cx, (py - cy) / squash
                d = math.hypot(dx, dy)
                if d <= rr + 0.15:
                    if clip and not clip(px, py):
                        continue
                    u = min(1.0, d / max(rr, 1e-6))
                    nz = math.sqrt(max(0.0, 1.0 - u * u))
                    nxv = dx / max(rr, 1e-6)
                    nyv = dy / max(rr, 1e-6)
                    idx = quantize(shade_value(nxv, nyv, nz), ramp.n) + idx_bias
                    self.put(x, y, ramp, max(0, min(ramp.n - 1, idx)), pid, grp, nxv)
        return pid

    def ellipse(self, c, rx, ry, ramp, group=None, dim=0, rot=0.0, idx_bias=0, clip=None,
                normal_tilt=(0.0, 0.0)):
        pid, grp = self.new_part(group, dim)
        cx, cy = c
        R = max(rx, ry) + 1
        cr, sr = math.cos(rot), math.sin(rot)
        for y in range(max(0, int(cy - R - 1)), min(self.h, int(cy + R + 2))):
            for x in range(max(0, int(cx - R - 1)), min(self.w, int(cx + R + 2))):
                px, py = x + 0.5 - cx, y + 0.5 - cy
                lx = px * cr + py * sr
                ly = -px * sr + py * cr
                u, v = lx / rx, ly / ry
                d2 = u * u + v * v
                if d2 <= 1.0 + 0.02:
                    if clip and not clip(x + 0.5, y + 0.5):
                        continue
                    nz = math.sqrt(max(0.0, 1.0 - d2))
                    nxv = u * cr - v * sr + normal_tilt[0]
                    nyv = u * sr + v * cr + normal_tilt[1]
                    idx = quantize(shade_value(nxv, nyv, nz), ramp.n) + idx_bias
                    self.put(x, y, ramp, max(0, min(ramp.n - 1, idx)), pid, grp, nxv)
        return pid

    def polygon(self, pts, ramp, group=None, dim=0, normal=None, idx_bias=0, idx=None,
                shell_axis=None):
        """Poligono com normal: fixa, funcao(x,y)->(nx,ny,nz), ou casca cilindrica
        ao longo de shell_axis=((x0,y0),(x1,y1), half_width_fn)."""
        pid, grp = self.new_part(group, dim)
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        x0, x1 = int(math.floor(min(xs))) - 1, int(math.ceil(max(xs))) + 1
        y0, y1 = int(math.floor(min(ys))) - 1, int(math.ceil(max(ys))) + 1
        mw, mh = x1 - x0 + 1, y1 - y0 + 1
        m = Image.new('L', (mw, mh), 0)
        ImageDraw.Draw(m).polygon([(p[0] - x0, p[1] - y0) for p in pts], fill=255)
        mp = m.load()
        for yy in range(mh):
            for xx in range(mw):
                if mp[xx, yy] == 0:
                    continue
                x, y = x0 + xx, y0 + yy
                if idx is not None:
                    self.put(x, y, ramp, idx, pid, grp)
                    continue
                if shell_axis is not None:
                    (ax, ay), (bx, by), hw = shell_axis
                    abx, aby = bx - ax, by - ay
                    L = math.hypot(abx, aby) or 1.0
                    tx, ty = abx / L, aby / L
                    px, py = x + 0.5 - ax, y + 0.5 - ay
                    t = (px * tx + py * ty) / L
                    lat = px * (-ty) + py * tx  # lateral (direita do eixo = -)
                    w = hw(max(0.0, min(1.0, t)))
                    u = max(-1.0, min(1.0, -lat / max(w, 1e-6)))
                    nz = math.sqrt(max(0.0, 1.0 - u * u))
                    n = (u * (-ty) * -1 if False else u * ty * 0 + u * (1 if ty >= 0 else 1), 0.0, nz)
                    # normal lateral perpendicular ao eixo
                    nxv = -(-ty) * u * -1
                    nxv = u * (ty if ty != 0 else 1.0) if False else u
                    nyv = -u * tx * 0.0
                    lit = shade_value(nxv, nyv, nz)
                elif callable(normal):
                    nxv, nyv, nz = normal(x + 0.5, y + 0.5)
                    lit = shade_value(nxv, nyv, nz)
                else:
                    nxv, nyv, nz = normal if normal else (0.15, -0.1, 0.98)
                    lit = shade_value(nxv, nyv, nz)
                i = quantize(lit, ramp.n) + idx_bias
                self.put(x, y, ramp, max(0, min(ramp.n - 1, i)), pid, grp, nxv)
        return pid

    # ------------------------------------------------ edicao

    def recolor(self, pts, ramp, only_groups=None, idx_shift=0, keep_part=True):
        """Pinta regiao poligonal trocando a rampa e preservando a sombra (normal)."""
        xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
        x0, x1 = int(math.floor(min(xs))) - 1, int(math.ceil(max(xs))) + 1
        y0, y1 = int(math.floor(min(ys))) - 1, int(math.ceil(max(ys))) + 1
        m = Image.new('L', (x1 - x0 + 1, y1 - y0 + 1), 0)
        ImageDraw.Draw(m).polygon([(p[0] - x0, p[1] - y0) for p in pts], fill=255)
        mp = m.load()
        for yy in range(y1 - y0 + 1):
            for xx in range(x1 - x0 + 1):
                if mp[xx, yy] == 0:
                    continue
                x, y = x0 + xx, y0 + yy
                if not (0 <= x < self.w and 0 <= y < self.h):
                    continue
                if self.rp[y][x] is None:
                    continue
                if only_groups is not None and self.grp[y][x] not in only_groups:
                    continue
                old = self.rp[y][x]
                oi = self.ix[y][x]
                ni = int(round(oi * (ramp.n - 1) / max(1, old.n - 1))) + idx_shift
                self.rp[y][x] = ramp
                self.ix[y][x] = max(0, min(ramp.n - 1, ni))

    def px(self, x, y, ramp, idx, group=None, same_part_as=None):
        x, y = int(x), int(y)
        if not (0 <= x < self.w and 0 <= y < self.h):
            return
        if same_part_as is not None and self.part[y][x] >= 0:
            pid, grp = self.part[y][x], self.grp[y][x]
        else:
            pid, grp = self.new_part(group)
        self.put(x, y, ramp, max(0, min(ramp.n - 1, idx)), pid, grp)

    def detail(self, x, y, ramp, idx):
        """Pixel de detalhe que herda a parte embaixo (nao cria linha de profundidade)."""
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            pid = self.part[y][x]; grp = self.grp[y][x]
            if pid < 0:
                pid, grp = self.new_part()
            self.put(x, y, ramp, max(0, min(ramp.n - 1, idx)), pid, grp)

    def darken(self, x, y, amt=1):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h and self.rp[y][x] is not None:
            self.ix[y][x] = max(0, self.ix[y][x] - amt)

    def line(self, a, b, ramp, idx, group=None, detail=True):
        (x0, y0), (x1, y1) = a, b
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        pid, grp = self.new_part(group)
        for i in range(n + 1):
            t = i / max(1, n)
            x = int(round(x0 + (x1 - x0) * t)); y = int(round(y0 + (y1 - y0) * t))
            if detail and self.opaque(x, y) and self.part[y][x] >= 0:
                self.detail(x, y, ramp, idx)
            else:
                if 0 <= x < self.w and 0 <= y < self.h:
                    self.put(x, y, ramp, idx, pid, grp)

    # ------------------------------------------------ finalizacao

    def finalize(self, outline=True, depth_lines=True, outline_alpha=255, dim_back=True):
        w, h = self.w, self.h
        dims = {}
        for pid, d in self.dim_parts:
            dims[pid] = d
        ix = [row[:] for row in self.ix]
        if dim_back:
            for y in range(h):
                for x in range(w):
                    p = self.part[y][x]
                    if p in dims and self.rp[y][x] is not None:
                        ix[y][x] = max(0, ix[y][x] - dims[p])
        if depth_lines:
            for y in range(h):
                for x in range(w):
                    if self.rp[y][x] is None:
                        continue
                    p, g = self.part[y][x], self.grp[y][x]
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        xx, yy = x + dx, y + dy
                        if 0 <= xx < w and 0 <= yy < h and (self.rp[yy][xx] is not None or self.flat[yy][xx] is not None):
                            if self.part[yy][xx] > p and self.grp[yy][xx] != g:
                                ix[y][x] = max(0, ix[y][x] - 2)
                                break
        img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
        pix = img.load()
        for y in range(h):
            for x in range(w):
                if self.flat[y][x] is not None:
                    pix[x, y] = self.flat[y][x]
                elif self.rp[y][x] is not None:
                    c = self.rp[y][x][ix[y][x]]
                    pix[x, y] = (c[0], c[1], c[2], 255)
        if outline:
            out = img.copy()
            op = out.load()
            for y in range(h):
                for x in range(w):
                    if pix[x, y][3] != 0:
                        continue
                    best = None
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        xx, yy = x + dx, y + dy
                        if 0 <= xx < w and 0 <= yy < h and self.rp[yy][xx] is not None:
                            best = self.rp[yy][xx].outline
                            break
                        if 0 <= xx < w and 0 <= yy < h and self.flat[yy][xx] is not None and self.flat[yy][xx][3] > 200:
                            fc = self.flat[yy][xx]
                            best = (fc[0] // 3, fc[1] // 3, fc[2] // 3)
                    if best is not None:
                        op[x, y] = (best[0], best[1], best[2], outline_alpha)
            img = out
        return img


# ---------------------------------------------------------------- utilitarios

def strip(frames):
    w, h = frames[0].size
    s = Image.new('RGBA', (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        s.paste(f, (i * w, 0))
    return s


def upscale(img, k):
    return img.resize((img.width * k, img.height * k), Image.NEAREST)


def lerp(a, b, t):
    return a + (b - a) * t


def ease(t):
    return t * t * (3 - 2 * t)


def bayer4(x, y):
    m = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
    return (m[y & 3][x & 3] + 0.5) / 16.0
