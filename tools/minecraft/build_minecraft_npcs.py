#!/usr/bin/env python3
"""Steve e o aldeão bibliotecário do Minecraft (Mojang, uso acadêmico) como NPCs 2D.

Tudo vem da extração do REA do jar do Minecraft 26.3 (assets/rea/minecraft, importado e
conferido por tools/rea/importar_rea.py): as peles e a geometria que
tools/minecraft/geometria_javap.py tira do bytecode de PlayerModel/VillagerModel/
CreeperModel (assets/rea/minecraft/geometria.json). Veja docs/rea/minecraft_modelos.md.
Cada quadro é
renderizado em 3/4 com projeção ortográfica, z-buffer e a luz de duas fontes que o
Minecraft usa nas entidades. Sai no mesmo formato dos NPCs do SSF2: tiras PNG em
assets/sprites/minecraft/<npc>/ e um manifest.json lido por scripts/world/dc_assets.gd.

    python3 tools/minecraft/geometria_javap.py
    python3 tools/minecraft/build_minecraft_npcs.py
"""
import json
import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
REA = ROOT / "assets/rea/minecraft"
OUT = ROOT / "assets/sprites/minecraft"
TEX = REA / "assets/minecraft/textures/entity"

PX = 2.0                      # pixels do sprite por unidade do modelo (1/16 de bloco)
YAW = math.radians(-34.0)     # vira a frente para a direita da tela
PITCH = math.radians(12.0)    # câmera um pouco acima, mostra o topo da cabeça
ESCALA = 2.4                  # escala no jogo: o Steve fica com ~160 px, como os NPCs
OUTLINE = (12, 10, 18, 235)

# luz das entidades do Minecraft (Lighting.ENTITY_LIGHT_0/1), com y para baixo
_L0 = (0.2, -1.0, -0.7)
_L1 = (-0.2, -1.0, 0.7)


def _norm(v):
    n = math.sqrt(sum(c * c for c in v))
    return tuple(c / n for c in v)


L0, L1 = _norm(_L0), _norm(_L1)


# ----------------------------------------------------------------------------- modelos
# A árvore de peças sai de geometria.json (bytecode via REA). Caixa:
# (texOffs, origem, tamanho, inflar, espelhar). Pivôs = PartPose.offset.

def load_model(npc):
    geo = json.loads((REA / "geometria.json").read_text())[npc]["pecas"]
    nodes = {}
    for p in geo:
        boxes = [(tuple(b["tex"]), tuple(b["origem"]), tuple(b["tamanho"]), float(b["inflar"]), bool(b["espelhar"]))
                 for b in p["caixas"]]
        nodes[p["nome"]] = {"pivot": tuple(p["pivo"]), "boxes": boxes, "children": {}, "rot": tuple(p["rot"]),
                            "pai": p["pai"]}
    tree = {}
    for name, n in nodes.items():
        (tree if n["pai"] == "root" else nodes[n["pai"]]["children"])[name] = n
    return tree


# ----------------------------------------------------------------------------- matemática

def rot_x(a):
    c, s = math.cos(a), math.sin(a)
    return ((1, 0, 0), (0, c, -s), (0, s, c))


def rot_y(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, 0, s), (0, 1, 0), (-s, 0, c))


def rot_z(a):
    c, s = math.cos(a), math.sin(a)
    return ((c, -s, 0), (s, c, 0), (0, 0, 1))


def mmul(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def mvec(m, v):
    return tuple(sum(m[i][k] * v[k] for k in range(3)) for i in range(3))


IDENT = ((1, 0, 0), (0, 1, 0), (0, 0, 1))
CAMERA = mmul(rot_x(PITCH), rot_y(YAW))


def faces_of(box):
    """As seis faces de uma caixa: (nome, normal, [(ponto, uv) x4]) no espaço da peça,
    com o desdobramento de UV do ModelPart.Cube."""
    (u, v), (x, y, z), (w, h, d), inflate, mirror = box
    x0, y0, z0 = x - inflate, y - inflate, z - inflate
    x1, y1, z1 = x + w + inflate, y + h + inflate, z + d + inflate
    f = {
        "front": ((0, 0, -1), [((x0, y0, z0), (u + d, v + d)), ((x1, y0, z0), (u + d + w, v + d)),
                               ((x1, y1, z0), (u + d + w, v + d + h)), ((x0, y1, z0), (u + d, v + d + h))]),
        "back": ((0, 0, 1), [((x1, y0, z1), (u + 2 * d + w, v + d)), ((x0, y0, z1), (u + 2 * d + 2 * w, v + d)),
                             ((x0, y1, z1), (u + 2 * d + 2 * w, v + d + h)), ((x1, y1, z1), (u + 2 * d + w, v + d + h))]),
        "right": ((-1, 0, 0), [((x0, y0, z1), (u, v + d)), ((x0, y0, z0), (u + d, v + d)),
                               ((x0, y1, z0), (u + d, v + d + h)), ((x0, y1, z1), (u, v + d + h))]),
        "left": ((1, 0, 0), [((x1, y0, z0), (u + d + w, v + d)), ((x1, y0, z1), (u + 2 * d + w, v + d)),
                             ((x1, y1, z1), (u + 2 * d + w, v + d + h)), ((x1, y1, z0), (u + d + w, v + d + h))]),
        "top": ((0, -1, 0), [((x0, y0, z1), (u + d, v)), ((x1, y0, z1), (u + d + w, v)),
                             ((x1, y0, z0), (u + d + w, v + d)), ((x0, y0, z0), (u + d, v + d))]),
        "bottom": ((0, 1, 0), [((x0, y1, z0), (u + d + w, v)), ((x1, y1, z0), (u + d + 2 * w, v)),
                               ((x1, y1, z1), (u + d + 2 * w, v + d)), ((x0, y1, z1), (u + d + w, v + d))]),
    }
    out = []
    for name, (n, corners) in f.items():
        if mirror:
            # .mirror() espelha a caixa no próprio eixo X mantendo o UV de cada face
            corners = [((x0 + x1 - p[0], p[1], p[2]), uv) for p, uv in corners]
            n = (-n[0], n[1], n[2])
        uvs = [uv for _, uv in corners]
        out.append((name, n, corners, (min(a for a, _ in uvs), min(b for _, b in uvs),
                                       max(a for a, _ in uvs), max(b for _, b in uvs))))
    return out


def collect(model, pose):
    """Achata a árvore de peças em faces no espaço do modelo, aplicando pivô e rotação
    na ordem do Minecraft (translate, depois rotationZYX)."""
    tris = []

    def walk(name, p, parent_m, parent_t):
        rx, ry, rz = p["rot"]
        dx, dy, dz = pose.get(name, (0.0, 0.0, 0.0))
        local = mmul(rot_z(rz + dz), mmul(rot_y(ry + dy), rot_x(rx + dx)))
        piv = mvec(parent_m, p["pivot"])
        t = (parent_t[0] + piv[0], parent_t[1] + piv[1], parent_t[2] + piv[2])
        m = mmul(parent_m, local)
        for box in p["boxes"]:
            for fname, n, corners, uvr in faces_of(box):
                pts = []
                for pt, uv in corners:
                    q = mvec(m, pt)
                    pts.append(((q[0] + t[0], q[1] + t[1], q[2] + t[2]), uv))
                tris.append((mvec(m, n), pts, uvr))
        for cname, child in p["children"].items():
            walk(cname, child, m, t)

    for name, p in model.items():
        walk(name, p, IDENT, (0.0, 0.0, 0.0))
    return tris


def shade(n):
    d = max(0.0, sum(a * b for a, b in zip(n, L0))) + max(0.0, sum(a * b for a, b in zip(n, L1)))
    return min(1.0, 0.4 + 0.6 * d)


def render(model, pose, tex, origin):
    """Rasteriza as faces num quadro RGBA. origin = pixel onde cai o ponto (0, 24, 0),
    o chão entre os pés."""
    w, h = FRAME
    color = [None] * (w * h)
    depth = [1e9] * (w * h)
    tw, th = tex.size
    texel = tex.load()
    foot = mvec(CAMERA, (0.0, 24.0, 0.0))
    for n_model, pts, (u0, v0, u1, v1) in collect(model, pose):
        n_cam = mvec(CAMERA, n_model)
        if n_cam[2] >= -1e-4:
            continue  # de costas para a câmera
        sh = shade(n_model)
        scr = []
        for p, uv in pts:
            c = mvec(CAMERA, p)
            scr.append(((c[0] - foot[0]) * PX + origin[0], (c[1] - foot[1]) * PX + origin[1], c[2], uv))
        for tri in ((scr[0], scr[1], scr[2]), (scr[0], scr[2], scr[3])):
            (ax, ay, az, auv), (bx, by, bz, buv), (cx, cy, cz, cuv) = tri
            area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
            if abs(area) < 1e-6:
                continue
            xmin, xmax = max(0, int(math.floor(min(ax, bx, cx)))), min(w - 1, int(math.ceil(max(ax, bx, cx))))
            ymin, ymax = max(0, int(math.floor(min(ay, by, cy)))), min(h - 1, int(math.ceil(max(ay, by, cy))))
            for py in range(ymin, ymax + 1):
                fy = py + 0.5
                for px in range(xmin, xmax + 1):
                    fx = px + 0.5
                    wa = ((bx - fx) * (cy - fy) - (by - fy) * (cx - fx)) / area
                    wb = ((cx - fx) * (ay - fy) - (cy - fy) * (ax - fx)) / area
                    wc = 1.0 - wa - wb
                    if wa < -1e-6 or wb < -1e-6 or wc < -1e-6:
                        continue
                    z = wa * az + wb * bz + wc * cz
                    i = py * w + px
                    if z >= depth[i]:
                        continue
                    u = wa * auv[0] + wb * buv[0] + wc * cuv[0]
                    v = wa * auv[1] + wb * buv[1] + wc * cuv[1]
                    tu = min(max(int(u), int(u0)), int(u1) - 1)
                    tv = min(max(int(v), int(v0)), int(v1) - 1)
                    if not (0 <= tu < tw and 0 <= tv < th):
                        continue
                    r, g, b, a = texel[tu, tv]
                    if a < 128:
                        continue
                    depth[i] = z
                    color[i] = (int(r * sh), int(g * sh), int(b * sh), 255)
    img = Image.new("RGBA", FRAME, (0, 0, 0, 0))
    pix = img.load()
    for i, c in enumerate(color):
        if c:
            pix[i % w, i // w] = c
    # contorno escuro de 1 px, como o dos NPCs do SSF2, para ler bem sobre o escritório
    out = img.copy()
    po = out.load()
    for y in range(h):
        for x in range(w):
            if pix[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < w and 0 <= y + dy < h and pix[x + dx, y + dy][3]:
                    po[x, y] = OUTLINE
                    break
    return out


# ----------------------------------------------------------------------------- animações

def steve_anims():
    def idle(t):
        a = 2 * math.pi * t
        # balanço de respiração do HumanoidModel (bobModelPart) + olhar em volta
        bob = 0.05 + 0.05 * math.cos(a)
        return {"head": (0.06 * math.sin(2 * a), 0.35 * math.sin(a), 0.0),
                "right_arm": (0.05 * math.sin(a), 0.0, bob), "left_arm": (-0.05 * math.sin(a), 0.0, -bob)}

    def talk(t):
        a = 2 * math.pi * t
        # gesticula com o braço direito e balança a cabeça
        return {"head": (0.12 * math.sin(2 * a), 0.18, 0.0),
                "right_arm": (-0.9 - 0.45 * math.sin(2 * a), 0.25, 0.1),
                "left_arm": (0.05 * math.sin(a), 0.0, -0.06)}

    def walk(t):
        a = 2 * math.pi * t
        s = 0.9 * math.sin(a)
        return {"right_leg": (s, 0, 0), "left_leg": (-s, 0, 0),
                "right_arm": (-s * 0.8, 0, 0.05), "left_arm": (s * 0.8, 0, -0.05), "head": (0.04 * math.cos(2 * a), 0, 0)}

    def mine(t):
        # o soco/minerar do Minecraft: o braço sobe e desce em arco
        a = math.sin(math.pi * t)
        return {"right_arm": (-0.4 - 1.6 * a, -0.4 * a, 0.0), "head": (0.1 * a, 0.2, 0.0), "body": (0.0, 0.25 * a, 0.0)}

    return {"idle": (idle, 24, 10.0), "talk": (talk, 16, 12.0), "walk": (walk, 16, 14.0), "mine": (mine, 8, 16.0)}


def villager_anims():
    def idle(t):
        a = 2 * math.pi * t
        return {"head": (0.05 * math.sin(2 * a), 0.3 * math.sin(a), 0.0)}

    def talk(t):
        a = 2 * math.pi * t
        # o "hrmm" do aldeão: a cabeça faz que sim, rápido
        return {"head": (0.28 * math.sin(2 * a), 0.12, 0.0)}

    def walk(t):
        a = 2 * math.pi * t
        s = 0.6 * math.sin(a)
        return {"right_leg": (s, 0, 0), "left_leg": (-s, 0, 0), "head": (0.03 * math.cos(2 * a), 0, 0)}

    def no(t):
        # "não": a cabeça balança de um lado para o outro (aldeão sem negócio)
        return {"head": (0.0, 0.42 * math.sin(4 * math.pi * t), 0.0)}

    return {"idle": (idle, 24, 10.0), "talk": (talk, 16, 12.0), "walk": (walk, 16, 12.0), "no": (no, 12, 12.0)}


def creeper_anims():
    def walk(t):
        # CreeperModel.setupAnim: pernas em diagonal com cos(limbSwing * 0.6662) * 1.4
        s = 0.7 * math.cos(2 * math.pi * t)
        return {"right_hind_leg": (s, 0, 0), "left_hind_leg": (-s, 0, 0),
                "right_front_leg": (-s, 0, 0), "left_front_leg": (s, 0, 0)}

    def idle(t):
        return {"head": (0.0, 0.3 * math.sin(2 * math.pi * t), 0.0)}

    return {"idle": (idle, 16, 8.0), "walk": (walk, 12, 12.0)}


# ----------------------------------------------------------------------------- saída

FRAME = (72, 84)
ORIGIN = (36, 78)


def load_tex(path):
    return Image.open(TEX / path).convert("RGBA")


def bbox_of(img):
    b = img.getbbox()
    return list(b) if b else [0, 0, 1, 1]


def build():
    # o aldeão do jogo é desenhado em camadas (pele, roupa do bioma, profissão) com o mesmo
    # modelo; empilhar as três texturas dá o mesmo resultado
    villager = load_tex("villager/villager.png")
    for layer in ("villager/type/plains.png", "villager/profession/librarian.png"):
        villager.alpha_composite(load_tex(layer))
    npcs = {
        "steve": (load_model("steve"), load_tex("player/wide/steve.png"), steve_anims()),
        "aldeao": (load_model("aldeao"), villager, villager_anims()),
        # o creeper só aparece andando do outro lado das fendas para o Minecraft
        "creeper": (load_model("creeper"), load_tex("creeper/creeper.png"), creeper_anims()),
    }
    manifest = {"anims": {}}
    report = {}
    for npc, (model, tex, anims) in npcs.items():
        folder = OUT / npc
        folder.mkdir(parents=True, exist_ok=True)
        for anim, (fn, frames, fps) in anims.items():
            strip = Image.new("RGBA", (FRAME[0] * frames, FRAME[1]), (0, 0, 0, 0))
            for i in range(frames):
                strip.paste(render(model, fn(i / frames), tex, ORIGIN), (i * FRAME[0], 0))
            strip.save(folder / f"npc_{anim}.png")
            if anim == "idle":
                body = bbox_of(render(model, {}, tex, ORIGIN))
                report[npc] = body
            key = f"npc_mc_{npc}" + ("" if anim == "idle" else f"_{anim}")
            manifest["anims"][key] = {
                "w": FRAME[0], "h": FRAME[1], "escala": ESCALA, "pe": list(ORIGIN),
                "file": f"res://assets/sprites/minecraft/{npc}/npc_{anim}.png",
                "frames": frames, "fps": fps,
            }
        for key, e in manifest["anims"].items():
            if key.startswith(f"npc_mc_{npc}"):
                e["corpo"] = report[npc]
                # com a câmera inclinada a sola da frente desce abaixo do centro dos pés:
                # o chão fica 2 px acima da borda de baixo, como nos NPCs do SSF2
                e["pe"] = [ORIGIN[0], report[npc][3] - 2]
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")
    return manifest


def build_preview():
    """Prévia lado a lado (2x) para conferir sem abrir o jogo."""
    sheets = []
    for npc, anims in (("steve", ("idle", "talk", "walk")), ("aldeao", ("idle", "talk", "walk")), ("creeper", ("walk",))):
        for anim in anims:
            strip = Image.open(OUT / npc / f"npc_{anim}.png")
            sheets.append(strip.crop((0, 0, FRAME[0] * 4, FRAME[1])))
    prev = Image.new("RGBA", (FRAME[0] * 4, FRAME[1] * len(sheets)), (46, 52, 64, 255))
    for i, s in enumerate(sheets):
        prev.alpha_composite(s, (0, i * FRAME[1]))
    prev = prev.resize((prev.width * 2, prev.height * 2), Image.NEAREST)
    prev.save(OUT / "preview.png")


if __name__ == "__main__":
    m = build()
    build_preview()
    for k, e in m["anims"].items():
        print(f"{k:24} {e['frames']:3d} quadros  corpo={e['corpo']}")
