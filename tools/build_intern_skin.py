#!/usr/bin/env python3
"""Skin do estagiário: o Guia do Terraria (skin oficial do Dead Cells, beheadedTerraria)
redesenhado com camisa social branca, cinto, calça grafite, sapato preto e gravata vermelha.

O Dead Cells guarda a cor de cada material como índice (canal vermelho) numa paleta
(_default_s.png); aqui a paleta é trocada material por material e a luz vem dos mapas de
normais do próprio jogo. Ajustes quadro a quadro:
- a cabeça (cabelo, rosto e pescoço) encolhe para proporções de adulto;
- a faixa da túnica vira o cinto; a saia da túnica vira o quadril da calça e as abas que
  sobravam fora das pernas (a "cauda" que balançava nos pulos) são cortadas;
- só o nó da gravata fica no sprite: o resto é desenhado pelo jogo com física (como o
  cachecol do Dead Cells), preso ao ponto exportado em anim.json ("tie").

Saída: assets/sprites/skins/estagiario/<anim>_strip.png (quadros de 150x150, pés em y=76)
+ anim.json (quadros, fps, laço e o ponto da gravata em cada quadro).

Dead Cells © Motion Twin / Evil Empire — uso acadêmico (ver CREDITOS.md).
Uso: python3 tools/build_intern_skin.py            (gera a skin)
     python3 tools/build_intern_skin.py --preview what,no,yes saida.png   (folha de teste)
"""
import io
import json
import math
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).parent))
from extract_and_reskin import PAK_PATH, PROJECT_ROOT, read_pak_index  # noqa: E402
from rebuild_all_with_rea import parse_batl_exact  # noqa: E402

ATLAS = "beheadedTerraria"
OUT = PROJECT_ROOT / "assets/sprites/skins/estagiario"

# índice da paleta -> cor nova (o resto fica como está)
RECOLOR = {
    # camisa social branca (era azul-acinzentada)
    236: (236, 240, 246), 237: (138, 148, 168), 225: (214, 220, 232), 226: (255, 255, 255),
    # calça grafite (era creme)
    235: (84, 90, 104), 233: (62, 67, 79), 232: (46, 50, 60),
    # sapato preto
    238: (40, 40, 46), 234: (62, 62, 70), 242: (20, 20, 24),
    # cabelo castanho-escuro (era ruivo)
    231: (112, 78, 56), 229: (82, 56, 40), 230: (54, 36, 28), 241: (96, 66, 48),
    # pele mais natural
    239: (238, 178, 138), 240: (196, 132, 96),
    # a poção da animação de beber vira uma caneca de café (branca, borda marrom)
    197: (110, 70, 44), 198: (232, 226, 214),
}
SASH = {225, 226}
TUNIC = {243, 245, 244}
SHIRT_OF_TUNIC = {243: (236, 240, 246), 245: (204, 210, 222), 244: (166, 174, 190)}
PANTS_OF_TUNIC = {243: 233, 245: 232, 244: 232}
PANTS = {232, 233, 235}
SHOES = {238, 234, 242}
HAIR = {229, 230, 231, 241}
EYE = {227, 228}
HEADISH = HAIR | EYE | {239, 240}
HEAD_SCALE = 0.74
BELT = (24, 24, 30)
BUCKLE = (226, 186, 92)
COLLAR = (255, 255, 255)
KNOT = [(214, 38, 48), (150, 18, 28)]  # base, sombra
LIGHT = (-0.45, -0.55, 0.70)  # de cima à esquerda, um pouco de frente

# animação do jogo: (prefixo no atlas, fps, laço)
ANIMS = {
    "idle": ("idle", 30, True), "walk": ("walk", 48, True), "run": ("run", 60, True),
    "jump": ("jumpUp", 30, False), "jump_top": ("jumpTransition", 30, False), "fall": ("jumpDown", 30, True),
    "land": ("land", 40, False), "roll": ("rolling", 60, True), "roll_start": ("rollStart", 60, False),
    "roll_end": ("rollEnd", 60, False), "hey": ("idleHey", 10, False), "think": ("idleThink", 12, True),
    "knock": ("idleKnocking", 14, False), "look": ("idleToLookInZ", 18, False),
    # emoções e gestos (o "o quê?!" de quando ele não entende nada, sim, não, eu?...)
    "what": ("what", 20, False), "no": ("no", 22, False), "yes": ("yes", 22, False),
    "oh_yes": ("ohYes", 20, False), "wow": ("idleHoulala", 12, False), "me": ("me", 18, False),
    "show": ("show", 18, False), "look_self": ("lookAtHimself", 22, False), "drink": ("drink", 38, False),
    "sit": ("sit", 14, False), "sleep": ("sitSleep", 4, True), "wave": ("hey", 18, False),
    "look_back": ("lookInZToIdle", 18, False),
}
# quadros em que o peito não aparece (de costas): a gravata some
TIE_HIDDEN = {"look": range(7, 99), "look_back": range(0, 5)}


class Pak:
    def __init__(self):
        self.f = open(PAK_PATH, "rb")
        _, self.files = read_pak_index(self.f)
        self.atl = parse_batl_exact(self.raw(f"atlas/{ATLAS}.atlas"))
        self.lut = Image.open(io.BytesIO(self.raw(f"atlas/{ATLAS}_default_s.png"))).convert("RGBA")
        lp = self.lut.load()
        for idx, col in RECOLOR.items():
            for row in range(self.lut.size[1]):
                lp[idx, row] = (*col, 255)
        self.lp = lp
        self.pages, self.normals = {}, {}
        ln = math.sqrt(sum(v * v for v in LIGHT))
        self.light = tuple(v / ln for v in LIGHT)

    def raw(self, p):
        pos, size, _ = self.files[p]
        self.f.seek(pos)
        return self.f.read(size)

    def page(self, name, normal=False):
        cache = self.normals if normal else self.pages
        if name not in cache:
            p = "atlas/" + (name.replace(".png", "_n.png") if normal else name)
            cache[name] = Image.open(io.BytesIO(self.raw(p))).convert("RGBA") if p in self.files else None
        return cache[name]

    def keys(self, prefix):
        rx = re.compile(re.escape(prefix) + r"_(\d+)")
        found = []
        for k in self.atl:
            m = rx.fullmatch(k)
            if m:
                found.append((int(m.group(1)), k))
        return [k for _, k in sorted(found)]

    def maps(self, key):
        """Índice do material e luz (sombra, borda) de cada pixel no quadro 150x150."""
        pg, _, (x, y, w, h, dx, dy, ow, oh) = self.atl[key][0]
        diff = self.page(pg).crop((x, y, x + w, y + h)).load()
        npg = self.page(pg, True)
        norm = npg.crop((x, y, x + w, y + h)).load() if npg is not None else None
        ox, oy = dx + (150 - ow) // 2, dy + (150 - oh) // 2
        index, light = {}, {}
        L = self.light
        for yy in range(h):
            for xx in range(w):
                r, g, b, a = diff[xx, yy]
                if a < 20:
                    continue
                X, Y = xx + ox, yy + oy
                if not (0 <= X < 150 and 0 <= Y < 150):
                    continue
                shade, rim = 1.0, 0.0
                if norm is not None:
                    nr, ng, nb, _ = norm[xx, yy]
                    nx, ny, nz = nr / 127.5 - 1.0, ng / 127.5 - 1.0, nb / 127.5 - 1.0
                    d = max(0.0, nx * L[0] + ny * L[1] + nz * L[2])
                    shade = 0.62 + 0.5 * d
                    rim = max(0.0, nx) ** 3 * 0.35
                index[(X, Y)] = (r, g // 64)
                light[(X, Y)] = (shade, rim)
        return index, light

    def render(self, key, knot=True):
        index, light = self.maps(key)
        head, joint = shrink_head(index, light)
        roles = fix_body(index, joint)
        out = Image.new("RGBA", (150, 150), (0, 0, 0, 0))
        op = out.load()
        lw, lh = self.lut.size
        for p, (r, row) in index.items():
            role = roles.get(p)
            if role == "shirt":
                base = SHIRT_OF_TUNIC[r]
            elif role == "pants":
                base = self.lp[PANTS_OF_TUNIC[r], min(row, lh - 1)][:3]
            elif role == "belt":
                base = BELT
            else:
                base = self.lp[min(r, lw - 1), min(row, lh - 1)][:3]
            shade, rim = light[p]
            col = tuple(min(255, int(base[i] * shade + rim * (110, 150, 210)[i])) for i in range(3))
            op[p] = (*col, 255)
        for p in roles.get("_buckle", []):
            op[p] = (*BUCKLE, 255)
        # gola branca em volta do pescoço
        for p, role in roles.items():
            if role in ("shirt", "collarable") and any((p[0] + dx, p[1] + dy) in head for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                op[p] = (*COLLAR, 255)
        anchor = draw_knot(op, roles, joint, knot)
        return out, anchor


def shrink_head(index, light):
    """Encolhe cabelo+rosto+pescoço em direção ao ponto onde a cabeça encosta no corpo.
    Devolve os pixels novos da cabeça e esse ponto (a junta do pescoço)."""
    seeds = [p for p, (r, _) in index.items() if r in HAIR or r in EYE]
    head, stack = set(seeds), list(seeds)
    while stack:
        x, y = stack.pop()
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                q = (x + dx, y + dy)
                if q in index and q not in head and index[q][0] in HEADISH:
                    head.add(q)
                    stack.append(q)
    if not head:
        return set(), None
    joint = [p for p in head if any((p[0] + dx, p[1] + dy) in index and (p[0] + dx, p[1] + dy) not in head
                                   for dx in (-1, 0, 1) for dy in (-1, 0, 1))]
    joint = joint or list(head)
    px = sum(p[0] for p in joint) / len(joint)
    py = sum(p[1] for p in joint) / len(joint)
    src = {p: (index.pop(p), light.pop(p)) for p in head}
    xs, ys = [p[0] for p in head], [p[1] for p in head]
    k = HEAD_SCALE
    x0, x1 = int(px + (min(xs) - px) * k) - 1, int(px + (max(xs) - px) * k) + 2
    y0, y1 = int(py + (min(ys) - py) * k) - 1, int(py + (max(ys) - py) * k) + 2
    new_head = set()
    for Y in range(y0, y1):
        for X in range(x0, x1):
            s = (int(round(px + (X - px) / k)), int(round(py + (Y - py) / k)))
            if s in src:
                index[(X, Y)], light[(X, Y)] = src[s]
                new_head.add((X, Y))
    return new_head, (px, py)


def _hull(points):
    pts = sorted(set(points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def _inside(hull, p, margin=1.0):
    """p está dentro do polígono convexo (ou a até margin pixels dele)?"""
    if len(hull) < 3:
        return any(abs(p[0] - h[0]) <= margin + 0.5 and abs(p[1] - h[1]) <= margin + 0.5 for h in hull)
    n = len(hull)
    area = sum(hull[i][0] * hull[(i + 1) % n][1] - hull[(i + 1) % n][0] * hull[i][1] for i in range(n))
    s = 1.0 if area > 0 else -1.0
    for i in range(n):
        a, b = hull[i], hull[(i + 1) % n]
        ex, ey = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(ex, ey) or 1.0
        # distância com sinal até a aresta: positiva do lado de dentro
        if (ex * (p[1] - a[1]) - ey * (p[0] - a[0])) / ln * s < -margin:
            return False
    return True


def _components(pixels):
    left, comps = set(pixels), []
    while left:
        seed = left.pop()
        comp, stack = {seed}, [seed]
        while stack:
            x, y = stack.pop()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    q = (x + dx, y + dy)
                    if q in left:
                        left.discard(q)
                        comp.add(q)
                        stack.append(q)
        comps.append(comp)
    return comps


def fix_body(index, joint):
    """Papel de cada pixel da túnica: camisa acima do cinto, cinto na faixa, calça abaixo.
    Corta a saia/aba da túnica que fica fora do caminho entre a cintura e as pernas."""
    roles = {}
    if joint is None:
        return roles
    jx, jy = joint
    sash = [p for p, (r, _) in index.items() if r in SASH and math.hypot(p[0] - jx, p[1] - jy) > 6.0]
    legs = [p for p, (r, _) in index.items() if r in PANTS or r in SHOES]
    if sash:
        sx = sum(p[0] for p in sash) / len(sash)
        sy = sum(p[1] for p in sash) / len(sash)
    elif legs:
        lx = sum(p[0] for p in legs) / len(legs)
        ly = sum(p[1] for p in legs) / len(legs)
        sx, sy = jx + (lx - jx) * 0.31, jy + (ly - jy) * 0.31
    else:
        sx, sy = jx, jy + 11.0
    dx, dy = sx - jx, sy - jy
    length = math.hypot(dx, dy) or 1.0
    dx, dy = dx / length, dy / length

    def along(p):
        return (p[0] - jx) * dx + (p[1] - jy) * dy

    belt = set(sash)
    hips = []
    for p, (r, _) in index.items():
        if r in SASH and p not in belt:
            roles[p] = "collarable"
        if r not in TUNIC:
            continue
        a = along(p)
        if abs(a - length) <= 0.75:
            belt.add(p)
        elif a < length:
            roles[p] = "shirt"
        else:
            hips.append(p)
    for p in belt:
        roles[p] = "belt"
    # caminho cintura -> topo de cada perna; o que está fora é aba da túnica
    allowed = []
    if legs and belt:
        for comp in _components(legs):
            near = min(along(p) for p in comp)
            top = [p for p in comp if along(p) <= near + 7.0]
            allowed.append(_hull(list(belt) + top))
    for p in hips:
        if allowed and not any(_inside(h, p, 1.0) for h in allowed):
            del index[p]
            continue
        roles[p] = "pants"
    # fivela na frente do cinto quando ele está de pé
    if belt and dy > 0.7:
        front = max(belt, key=lambda p: (p[0], -p[1]))
        buckle = (front[0] - 1, front[1])
        roles["_buckle"] = [buckle if buckle in belt else front]
    return roles


def draw_knot(op, roles, joint, visible=True):
    """Nó da gravata logo abaixo do pescoço, na frente; devolve o ponto onde a gravata
    (desenhada pelo jogo) se prende, em pixels do quadro."""
    if joint is None:
        return None
    jx, jy = joint
    shirt = {p for p, r in roles.items() if r in ("shirt", "collarable")}
    if not shirt:
        return None
    # o pixel de camisa mais perto de um ponto um pouco abaixo e à frente do pescoço
    tx, ty = jx + 1.2, jy + 2.0
    kx, ky = min(shirt, key=lambda p: (p[0] - tx) ** 2 + (p[1] - ty) ** 2)
    for i, (x, y) in enumerate([(kx, ky), (kx + 1, ky), (kx, ky + 1)]):
        if visible and (x, y) in shirt:
            op[x, y] = (*KNOT[1 if i == 1 else 0], 255)
    return (kx + 0.5, ky + 1.5)


def build(pak, anims):
    OUT.mkdir(parents=True, exist_ok=True)
    meta = {}
    preview = []
    for anim, (prefix, fps, loop) in anims.items():
        keys = pak.keys(prefix)
        if not keys:
            print("  sem quadros:", prefix)
            continue
        frames, ties = [], []
        hidden = TIE_HIDDEN.get(anim, ())
        for i, k in enumerate(keys):
            img, anchor = pak.render(k, i not in hidden)
            frames.append(img)
            if anchor is None:
                ties.append([75.0, 40.0, 0])
            else:
                ties.append([round(anchor[0], 1), round(anchor[1], 1), 0 if i in hidden else 1])
        strip = Image.new("RGBA", (150 * len(frames), 150))
        for i, fr in enumerate(frames):
            strip.paste(fr, (i * 150, 0))
        strip.save(OUT / f"{anim}_strip.png")
        meta[anim] = {"frames": len(frames), "fps": fps, "loop": loop, "tie": ties}
        preview.append((anim, frames))
        print(f"  {anim}: {len(frames)} quadros")
    return meta, preview


def save_preview(preview, path, cols=12):
    sheet = Image.new("RGBA", (cols * 120 + 90, len(preview) * 120), (52, 56, 70, 255))
    d = ImageDraw.Draw(sheet)
    for row, (name, frames) in enumerate(preview):
        d.text((4, row * 120 + 50), name, fill=(255, 225, 140, 255))
        step = max(1, math.ceil(len(frames) / cols))
        for i, fr in enumerate(frames[::step][:cols]):
            crop = fr.crop((35, 10, 115, 90)).resize((120, 120), Image.NEAREST)
            sheet.alpha_composite(crop, (90 + i * 120, row * 120))
    sheet.save(path)


def main():
    pak = Pak()
    if len(sys.argv) > 2 and sys.argv[1] == "--preview":
        rows = []
        for n in sys.argv[2].split(","):
            keys = pak.keys(n)
            rows.append((n, [pak.render(k)[0] for k in keys]))
            print(n, len(keys))
        save_preview(rows, Path(sys.argv[3]) if len(sys.argv) > 3 else Path("preview.png"))
        return
    meta, preview = build(pak, ANIMS)
    (OUT / "anim.json").write_text(json.dumps(meta), encoding="utf-8")
    save_preview(preview, PROJECT_ROOT / "pixel-art" / "estagiario_preview.png")


if __name__ == "__main__":
    main()
