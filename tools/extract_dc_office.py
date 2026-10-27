#!/usr/bin/env python3
"""Extrai do res.pak do Dead Cells os assets do "andar Dead Cells" do escritório-fliperama.

Dead Cells © Motion Twin / Evil Empire. Uso acadêmico, sem fins lucrativos (trabalho de
faculdade); nada aqui deve ser publicado ou vendido. Ver CREDITOS.md.

Saída em assets/sprites/dc_office/:
  props/  peças do bioma Banco (com mapa de normais *_n.png para a luz 2D do Godot)
  anim/   tiras horizontais de animação (NPCs, efeitos, chamas)
  fx/     brilhos, raios de luz e poeira estáticos
  bg/     camadas do fundo 2.5D, coloridas com o gradiente do Banco
  ui/     caixas da interface
  gen/    texturas geradas aqui (mármore da parede, piso)
  manifest.json  tamanhos, quadros, fps e pivôs lidos pelo jogo
e as fontes em assets/fonts/dc/ (BFNT do Heaps convertido para BMFont texto).
"""
import io
import json
import math
import random
import re
import struct
import sys
from pathlib import Path

from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).parent))
from extract_and_reskin import PAK_PATH, PROJECT_ROOT, read_pak_index  # noqa: E402
from rebuild_all_with_rea import parse_batl_exact  # noqa: E402

OUT = PROJECT_ROOT / "assets/sprites/dc_office"
FONT_OUT = PROJECT_ROOT / "assets/fonts/dc"
FLAT_N = (128, 128, 255, 255)


class Pak:
    def __init__(self):
        self.f = open(PAK_PATH, "rb")
        _, self.files = read_pak_index(self.f)
        self.atlases, self.pages = {}, {}

    def raw(self, path):
        pos, size, _ = self.files[path]
        self.f.seek(pos)
        return self.f.read(size)

    def page(self, name):
        if name not in self.pages:
            p = f"atlas/{name}"
            self.pages[name] = Image.open(io.BytesIO(self.raw(p))).convert("RGBA") if p in self.files else None
        return self.pages[name]

    def atlas(self, name):
        if name not in self.atlases:
            self.atlases[name] = parse_batl_exact(self.raw(f"atlas/{name}.atlas"))
        return self.atlases[name]

    def key(self, atlas, name):
        atl = self.atlas(atlas)
        if name in atl:
            return name
        hits = sorted((k for k in atl if k.endswith("/" + name)), key=len)
        if not hits:
            raise KeyError(f"{atlas}:{name}")
        return hits[0]

    def anim_keys(self, atlas, prefix):
        """Quadros prefix0, prefix_1, pasta/prefix_0002... em ordem numérica."""
        rx = re.compile(re.escape(prefix) + r"_?(\d+)")
        found = sorted((int(m.group(1)), k) for k in self.atlas(atlas) if (m := rx.fullmatch(k)))
        return [k for _, k in found]

    def cell(self, atlas, key, normal=False):
        pg, _, (x, y, w, h, dx, dy, ow, oh) = self.atlas(atlas)[key][0]
        cell = Image.new("RGBA", (ow, oh), (0, 0, 0, 0))
        page = self.page(pg.replace(".png", "_n.png") if normal else pg)
        if page is None:
            return None
        cell.paste(page.crop((x, y, x + w, y + h)), (dx, dy))
        return cell


def clean_normal(n_img, diffuse):
    """Normais sem alfa viram planas; o alfa segue o difuso (o jogo usa as duas juntas)."""
    px, dp = n_img.load(), diffuse.load()
    for y in range(n_img.height):
        for x in range(n_img.width):
            r, g, b, a = px[x, y]
            if dp[x, y][3] == 0:
                px[x, y] = (128, 128, 255, 0)
            elif b < 64:  # alguns props marcam "sem relevo" com azul zero
                px[x, y] = FLAT_N
            else:
                px[x, y] = (r, g, b, 255)
    return n_img


def save(img, rel):
    p = OUT / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    img.save(p)
    return rel


MANIFEST = {"scale": 2, "props": {}, "anims": {}, "fx": {}, "bg": {}, "ui": {}, "gen": {}, "fonts": {}, "posters": {}}
POSTERS = ["Bank", "PrisonStart", "ClockTower", "Castle", "Throne", "Cavern", "Distillery", "StiltVillage"]


def extract_prop(pak, name, atlas, key, with_normal=True):
    k = pak.key(atlas, key)
    img = pak.cell(atlas, k)
    bbox = img.getbbox()
    if bbox is None:
        print("  vazio:", atlas, key)
        return
    ow, oh = img.size
    img = img.crop(bbox)
    entry = {"file": save(img, f"props/{name}.png"), "w": img.width, "h": img.height,
             "ox": bbox[0], "oy": bbox[1], "ow": ow, "oh": oh}
    if with_normal:
        n = pak.cell(atlas, k, normal=True)
        if n is not None:
            entry["normal"] = save(clean_normal(n.crop(bbox), img), f"props/{name}_n.png")
    MANIFEST["props"][name] = entry


def extract_anim(pak, name, atlas, prefix, fps, kind="anims", with_normal=False, keys=None):
    keys = keys or pak.anim_keys(atlas, prefix)
    if not keys:
        print("  sem quadros:", atlas, prefix)
        return
    cells = [pak.cell(atlas, k) for k in keys]
    ow, oh = cells[0].size
    box = None
    for c in cells:
        b = c.getbbox()
        if b:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    box = box or (0, 0, ow, oh)
    fw, fh = box[2] - box[0], box[3] - box[1]
    strip = Image.new("RGBA", (fw * len(cells), fh))
    for i, c in enumerate(cells):
        strip.paste(c.crop(box), (i * fw, 0))
    sub = "anim" if kind == "anims" else kind
    entry = {"file": save(strip, f"{sub}/{name}.png"), "frames": len(cells), "w": fw, "h": fh, "fps": fps,
             "ox": box[0], "oy": box[1], "ow": ow, "oh": oh}
    if with_normal:
        ns = [pak.cell(atlas, k, normal=True) for k in keys]
        if ns[0] is not None:
            nstrip = Image.new("RGBA", strip.size)
            for i, (n, c) in enumerate(zip(ns, cells)):
                nstrip.paste(clean_normal(n.crop(box), c.crop(box)), (i * fw, 0))
            entry["normal"] = save(nstrip, f"{sub}/{name}_n.png")
    MANIFEST[kind][name] = entry


def extract_static(pak, name, atlas, key, kind="fx"):
    img = pak.cell(atlas, pak.key(atlas, key))
    bbox = img.getbbox()
    if bbox:
        img = img.crop(bbox)
    MANIFEST[kind][name] = {"file": save(img, f"{kind}/{name}.png"), "w": img.width, "h": img.height}


def extract_posters(pak):
    """Telas de carregamento dos biomas: viram pôsteres, outdoor e a tela do fliperama."""
    for name in POSTERS:
        img = Image.open(io.BytesIO(pak.raw(f"textures/loadingScreens/{name}.png"))).convert("RGBA")
        bbox = img.getbbox()
        if bbox:
            img = img.crop(bbox)
        MANIFEST["posters"][name] = {"file": save(img, f"posters/{name}.png"), "w": img.width, "h": img.height}


# ---------------------------------------------------------------- fundo 2.5D

def load_gradient(pak, name):
    g = Image.open(io.BytesIO(pak.raw(f"gradients/{name}.png"))).convert("RGB")
    return [g.getpixel((i, 0)) for i in range(256)]


def gradient_map(img, grad, gain=1.0, bias=0.0, emissive=(255, 196, 92)):
    """Mapa de gradiente do Dead Cells: a luminância escolhe a cor no gradiente do bioma."""
    out = Image.new("RGBA", img.size)
    src, dst = img.load(), out.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = src[x, y]
            if a == 0:
                continue
            if r > 200 and g < 60 and b > 200:  # magenta = parte que brilha
                dst[x, y] = (*emissive, a)
                continue
            lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
            i = max(0, min(255, int((lum * gain + bias) * 255)))
            dst[x, y] = (*grad[i], a)
    return out


def build_backdrop(pak):
    grad = load_gradient(pak, "bankMain")
    layers = {
        # nome: (chave no atlas, ganho, viés)
        "far_city": ("bg/scrollerMiddleDown", 0.55, -0.02),
        "far_arches": ("bg/scrollerBack", 0.52, -0.05),
        "mid_blocks": ("bg/scrollerMiddle", 0.62, -0.02),
        "near_struct": ("bg/scrollerFront", 0.95, 0.0),
        "side_tower": ("bg/scrollerBeside", 1.0, 0.04),
        "big_panel": ("bg/bigBG0", 0.75, -0.02),
        "big_column": ("bg/bigColumn", 0.72, 0.0),
    }
    for name, (key, gain, bias) in layers.items():
        img = pak.cell("bank", pak.key("bank", key))
        col = gradient_map(img, grad, gain, bias)
        MANIFEST["bg"][name] = {"file": save(col, f"bg/{name}.png"), "w": col.width, "h": col.height}


# ---------------------------------------------------------------- texturas geradas

def _noise(seed, w, h, cell):
    rnd = random.Random(seed)
    gw, gh = w // cell + 2, h // cell + 2
    grid = [[rnd.random() for _ in range(gw)] for _ in range(gh)]

    def at(x, y):
        fx, fy = x / cell, y / cell
        ix, iy = int(fx), int(fy)
        tx, ty = fx - ix, fy - iy
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        a = grid[iy % gh][ix % gw] * (1 - tx) + grid[iy % gh][(ix + 1) % gw] * tx
        b = grid[(iy + 1) % gh][ix % gw] * (1 - tx) + grid[(iy + 1) % gh][(ix + 1) % gw] * tx
        return a * (1 - ty) + b * ty
    return at


def gen_marble_wall(size=192, seed=7):
    """Mármore verde com treliça dourada em losangos, como as paredes do Banco."""
    n1, n2, n3 = _noise(seed, size, size, 48), _noise(seed + 1, size, size, 16), _noise(seed + 2, size, size, 6)
    pal = [(22, 30, 30), (28, 40, 36), (34, 50, 40), (42, 60, 44), (54, 74, 48), (74, 92, 52), (104, 116, 58)]
    img = Image.new("RGBA", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            # período = size para a textura repetir sem costura
            u = (x + y * 0.6) / size * math.tau * 2
            turb = n1(x, y) * 3.2 + n2(x, y) * 1.3 + n3(x, y) * 0.35
            v = 0.5 + 0.5 * math.sin(u + turb * 2.4)
            vein = max(0.0, (v - 0.86) / 0.14) ** 2
            base = 0.30 + n1(x, y) * 0.22 + n2(x, y) * 0.10 + (n3(x, y) - 0.5) * 0.08
            t = min(1.0, base + vein * 0.55)
            # pontilhado ordenado para o degradê virar pixel art
            bayer = ((x & 1) * 2 + (y & 1) * 3 + ((x >> 1) & 1)) % 4 / 4.0 - 0.375
            idx = max(0, min(len(pal) - 1, int(t * (len(pal) - 1) + bayer * 0.9)))
            px[x, y] = (*pal[idx], 255)
    # treliça: losangos de 96 px com sombra e brilho (luz vem de cima)
    gold, gold_hi, shadow = (196, 142, 56, 255), (246, 206, 112, 255), (12, 16, 14, 255)
    period = size // 2
    for y in range(size):
        for x in range(size):
            for d in ((x + y) % period, (x - y) % period):
                if d == 0:
                    px[x, y] = gold_hi
                elif d == 1:
                    px[x, y] = gold
                elif d == 2:
                    px[x, y] = shadow
    # rosetas nos cruzamentos
    for cy in range(0, size + 1, period):
        for cx in range(0, size + 1, period):
            for (ox, oy) in ((0, 0), (period // 2, period // 2)):
                X, Y = (cx + ox) % size, (cy + oy) % size
                for dy in range(-2, 3):
                    for dx in range(-2, 3):
                        if abs(dx) + abs(dy) <= 2:
                            c = gold_hi if abs(dx) + abs(dy) <= 1 else gold
                            px[(X + dx) % size, (Y + dy) % size] = c
    return img


def gen_floor(width=192, height=78, seed=11):
    """Piso de pedra escura com friso dourado no topo."""
    rnd = random.Random(seed)
    n = _noise(seed, width, height, 10)
    img = Image.new("RGBA", (width, height))
    px = img.load()
    for y in range(height):
        for x in range(width):
            depth = y / height
            v = 0.42 - depth * 0.28 + (n(x, y) - 0.5) * 0.10
            c = (int(30 + v * 40), int(40 + v * 52), int(36 + v * 34))
            px[x, y] = (*c, 255)
    # blocos de pedra
    bh = 18
    for row, y0 in enumerate(range(6, height, bh)):
        off = (row * 37) % 64
        x0 = -off
        while x0 < width:
            bw = rnd.choice((48, 64, 64, 80))
            for x in range(max(0, x0), min(width, x0 + bw)):
                px[x, y0] = (16, 20, 20, 255)
                if y0 + 1 < height:
                    r, g, b, _ = px[x, y0 + 1]
                    px[x, y0 + 1] = (min(255, r + 18), min(255, g + 22), min(255, b + 14), 255)
            for y in range(y0, min(height, y0 + bh)):
                if 0 <= x0 < width:
                    px[x0, y] = (16, 20, 20, 255)
            x0 += bw
    # friso dourado
    for x in range(width):
        px[x, 0] = (252, 222, 128, 255)
        px[x, 1] = (214, 156, 60, 255)
        px[x, 2] = (150, 96, 34, 255)
        px[x, 3] = (60, 40, 22, 255)
        if x % 24 in (0, 1):
            px[x, 1] = (252, 222, 128, 255)
    return img


# ---------------------------------------------------------------- fontes

def convert_bfnt(pak, src, dst_name):
    d = pak.raw(f"fonts/exported/{src}.fnt")
    assert d[:4] == b"BFNT" and d[4] == 0 and d[5] == 1, src
    o = 6

    def rd(fmt):
        nonlocal o
        v = struct.unpack_from(fmt, d, o)[0]
        o += struct.calcsize(fmt)
        return v

    def rs():
        nonlocal o
        n = rd("<H")
        v = d[o:o + n].decode()
        o += n
        return v
    face, size, tile = rs(), rd("<h"), rs()
    line_h, base, _default = rd("<h"), rd("<h"), rd("<i")
    glyphs, kern = [], []
    while True:
        cid = rd("<i")
        if cid == 0:
            break
        x, y, w, h = rd("<H"), rd("<H"), rd("<H"), rd("<H")
        dx, dy, adv = rd("<h"), rd("<h"), rd("<h")
        glyphs.append((cid, x, y, w, h, dx, dy, adv))
        while True:
            prev = rd("<i")
            if prev == 0:
                break
            kern.append((prev, cid, rd("<h")))
    page = Image.open(io.BytesIO(pak.raw(f"fonts/exported/{tile}"))).convert("LA")
    rgba = Image.new("RGBA", page.size, (255, 255, 255, 0))
    rgba.putalpha(page.getchannel("A"))
    FONT_OUT.mkdir(parents=True, exist_ok=True)
    rgba.save(FONT_OUT / f"{dst_name}.png")
    lines = [f'info face="{face}" size={size} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1',
             f"common lineHeight={line_h} base={base} scaleW={page.width} scaleH={page.height} pages=1 packed=0",
             f'page id=0 file="{dst_name}.png"', f"chars count={len(glyphs)}"]
    for cid, x, y, w, h, dx, dy, adv in glyphs:
        lines.append(f"char id={cid} x={x} y={y} width={w} height={h} xoffset={dx} yoffset={dy} xadvance={adv} page=0 chnl=15")
    if kern:
        lines.append(f"kernings count={len(kern)}")
        lines += [f"kerning first={a} second={b} amount={v}" for a, b, v in kern]
    (FONT_OUT / f"{dst_name}.fnt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    MANIFEST["fonts"][dst_name] = {"file": f"res://assets/fonts/dc/{dst_name}.fnt", "face": face, "size": size,
                                   "line_height": line_h, "base": base}


# ---------------------------------------------------------------- lista do que entra no jogo

BANK_PROPS = {
    "counter": "entrance/counter", "counter_back": "entrance/counterBack", "counter_ceiling": "entrance/counterCeiling",
    "exit_sign": "entrance/exitBankSign", "parkour_sign": "entrance/parkourBankSign",
    "elevator_back": "elevator/elevatorBack", "elevator_front": "elevator/elevatorFront",
    "elevator_up": "elevator/elevatorUp", "elevator_up_on": "elevator/elevatorUpActive",
    "elevator_down": "elevator/elevatorDown", "elevator_down_on": "elevator/elevatorDownActive",
    "gramophone": "elevator/ceilGramophone", "chandelier": "entrance/bankChandelier",
    "giving_machine": "entrance/givingMachine",
    "column_base": "column/columnTileBase", "column_top": "column/columnTileTop",
    "chain_anchor": "chainAnchor", "chain_up": "chainUp", "chain_down": "chainDown", "chain_tile": "chaindecorative/chainTile",
    "alcove_0": "alcove/alcove_0", "alcove_1": "alcove/alcove_1",
    "floor1_door": "entrance/floor1Door", "floor1_door_side": "entrance/floor1DoorSide",
    "floor2_door": "entrance/floor2Door", "floor2_door_side": "entrance/floor2DoorSide",
    "floor3_door": "entrance/floor3Door", "floor3_door_side": "entrance/floor3DoorSide",
    "gold_door": "entrance/goldExitDoor", "gold_door_side": "entrance/goldExitDoorSide",
    "gold_door_side_open": "entrance/goldExitDoorSideOpen", "gold_door_broken": "entrance/goldExitDoorBroken",
    "exit_door_bank": "exitDoorBank", "exit_door": "exitDoor", "small_door_meta": "smallDoorMetaFront",
    "portal_back": "PortalBackOut_0",
    "fence_end": "entrance/fenceEnd", "fence_tile": "entrance/fenceTile",
    "chandelier_goth": "floorJunk/floorJunk_chandeliergoth_0",
    "guigui_dor": "wallJunkOnce/wallJunk_guiguiDor",
    "window_arc_small": "windows/windowArcSmall_0", "window_arc": "windows/windowArc_0", "window_square": "windows/windowSquare_0",
    "wood_left": "woodenPlatform_left", "wood_right": "woodenPlatform_right",
    "wood_corner_left": "woodenCornerLeft", "wood_corner_right": "woodenCornerRight",
    "piggy_bank": "lore/piggyBank_0", "special_scroll": "lore/bankSpecialScroll",
    "black_beam_tl": "blackBeam_topLeft_0", "black_beam_tr": "blackBeam_topRight_0",
    "little_beam_tl": "littleBlackBeam_topLeft_0", "little_beam_tr": "littleBlackBeam_topRight_0",
    "ladder_platform": "ladderPlatform",
}
BANK_SERIES = {  # nome_base: (prefixo, quantidade)
    "column": ("column/columnTile", 9), "chain": ("chain", 5), "chain_bot": ("chaindecorative/chainBot", 7),
    "alcove_inside": ("alcove/alcoveInside", 6), "bank_chest": ("floorJunk/floorJunk_bankChest", 3),
    "gold_pile": ("floorJunk/floorJunk_goldPile", 16), "paper_junk": ("floorJunk/floorJunk_paperJunk", 2),
    "statue": ("floorJunk/floorjunk_GuillainStatue", 5), "banner": ("wallJunk/wallJunk_bankBanner", 4),
    "papers": ("wallJunk/wallJunk_bankPapers", 3), "bankhole": ("wallJunk/wallJunk_bankhole", 4),
    "safe": ("wallJunk/wallJunk_safe", 2), "wood": ("woodenPlatform", 5), "piggy_broken": ("lore/piggyBankBroken", 3),
    "stone_wall": ("stoneWall", 8), "ceiling": ("ceiling", 4), }
GE_PROPS = {
    "chest_bank": "U28Bank/chestBankClosed", "chest_bank_open_bottom": "U28Bank/chestBankOpenBottom",
    "chest_bank_open_top": "U28Bank/chestBankOpenTop", "chest_rune_glow": "U28Bank/chestBankRuneGlow",
    "scroll": "scroll", "scroll_rare": "scrollRare", "cell": "cell", "sign": "sign", "red_teleporter": "redTeleporter",
    "sub_teleport": "subTeleport0", "stele_glow": "steleGlow", "stele": "stele", "stele_cell": "steleCell",
    "boss_banner": "bossBanner", "book_clue": "bookClueSkin", "lever_arch": "leverArch", "lever_arm": "leverArm",
    "lever_base": "leverBase", "coin_large": "coinLarge", "gold_nugget": "goldNugget1", "potion_xl": "redPotionXL",
    "door_closed": "doorClosed", "door_opened": "doorOpened", "elevator_mid": "elevatorMid_0", "elevator_side": "elevatorSide",
    "cell_hud": "cellHUD", "discount_lights": "discountLights", "roof_god_light": "roofGodLight0",
}
NPCS = {  # nome: (atlas, prefixo, fps)
    "npc_intern": ("collectorIntern", "Idle", 12), "npc_tailor": ("taylor", "taylorIdle", 9),
    "npc_tailor_talk": ("taylor", "taylorTalk", 10), "npc_merchant": ("merchantDefault", "npcMerchantIdle", 9),
    "npc_blacksmith": ("blacksmith", "npcBlacksmithIdle", 9), "npc_scribe": ("scribe", "npcScribeIdle", 7),
    "npc_doctor": ("doctor", "DoctorIdle", 9), "npc_banker": ("bankGuillains", "MerchantSmallBanker", 7),
    "npc_librarian": ("bankGuillains", "GuillainLibrarian", 9), "npc_gamer": ("barber", "TailorDaughter_Headphones", 12),
    "npc_collector": ("collector", "npcCollectorIdlePotion", 9), "npc_guillain_kid": ("bankGuillains", "GuillainKidIdle", 9),
}
ANIM_FX = {  # nome: (atlas, prefixo, fps)
    "giving_machine_on": ("bank", "entrance/givingMachineActive", 10),
    "fx_dust": ("fxCommon", "dust_effect", 24), "fx_airdash": ("fxCommon", "fxAirDash/fxAirDash", 45),
    "fx_hit": ("fxCommon", "fxHit_noblood/Fxhit_noblood", 34), "fx_consume": ("fxCommon", "fxConsume/fxConsume", 40),
    "fx_lethal_fall": ("fxCommon", "fxLethalFall/fxLethalFall", 30), "fx_combo": ("fxCommon", "U34/fxCombo/fxCombo", 30),
    "fx_cast_objective": ("fxCommon", "castObjective/castObjective", 30),
    "fx_stars": ("fxCommon", "fxShootingStars/fxShootingStars", 30),
    "fx_candle_a": ("fxCommon", "fxCandleA/fxCandleA", 12), "fx_candle_b": ("fxCommon", "fxCandleB/fxCandleB", 12),
    "fx_candle_pillar": ("fxCommon", "fxCandlePillar_2/fxCandlePillar_2", 12),
    "fx_candle_vault": ("fxCommon", "fxCandleVault/fxCandleVault", 12),
    "fx_ash_a": ("fxCommon", "ashParallaxA", 8), "fx_ash_b": ("fxCommon", "ashParallaxB", 8),
    "fx_consume_part": ("fxCommon", "consumePart", 30), "fx_butterfly": ("fxCommon", "butterfly", 10),
    "fx_basic_fire": ("fxLevelFire", "fxBasicFire/fxBasicFire", 24),
    "fx_little_fire": ("fxLevelFire", "fxLittleFire/fxLittleFire", 30),
    "fx_lh_fire_small": ("fxLevelFire", "fxLHFireSmall/fxLHFireSmall", 30),
    "fx_willo": ("fxLevelFire", "fxWillo/fxWillo", 30),
    "fx_chandelier_flames": ("fxLevelCandle", "fxCandleChandelierBank/fxCandleChandelierBank", 12),
    "fx_candle_alcove_m": ("fxLevelCandle", "fxCandleAlcoveMedium_0/fxCandleAlcoveMedium_0", 12),
    "fx_candle_alcove_s": ("fxLevelCandle", "fxCandleAlcoveSmall_0/fxCandleAlcoveSmall_0", 12),
    "fx_candle_shelf": ("fxLevelCandle", "fxCandleShelf_0/fxCandleShelf_0", 12),
    "fx_candle_entrance": ("fxLevelCandle", "fxCandleEntrance/fxCandleAlcoveEntrance", 12),
    "fx_exit_door": ("fxLevelCandle", "fxExitDoor/fxExitDoor", 12),
    "fx_candle_zdoor": ("fxLevelCandle", "fxCandleZDoor/fxCandleZDoor", 12),
    # pulo, pouso e arrancada do herói; brilho de início; vapor (café) e o ponteiro
    "fx_jump": ("fxCommon", "fx_jump", 30), "fx_land": ("fxCommon", "fx_land", 30),
    "fx_dash": ("fxCommon", "fx_dash", 30), "fx_impact": ("fxCommon", "fx_impact/Impact", 30),
    "fx_start": ("fxCommon", "fxStart/fxStart", 30),
    "fx_steam": ("fxCommon", "fxDistillerySmoke/fxDistillerySmoke", 14),
    "fx_steam2": ("fxCommon", "fxDistillerySmoke2/fxDistillerySmoke2", 20),
    "fx_pointer": ("fxCommon", "pointeur3/pointeur", 24),
    "fx_orb_cast": ("fxCommon", "fxMagicOrbCast/fxMagicOrbCast", 30),
}
STATIC_FX = {
    "glow_yellow": ("fxCommon", "fxGlowYellow"), "glow_white": ("fxCommon", "fxGlowWhite"),
    "glow_green": ("fxCommon", "fxGlowGreen"), "glow_pink": ("fxCommon", "fxGlowPink"),
    "glow_red": ("fxCommon", "fxGlowRed"), "glow_blue": ("fxCommon", "fxGlowBlue"),
    "halo": ("fxCommon", "fxHalo"), "large_halo": ("fxCommon", "fxLargeHalo"), "small_halo": ("fxCommon", "fxSmallHalo"),
    "radial": ("fxCommon", "fxRadial"), "nova": ("fxCommon", "fxNova"), "darkness_halo": ("fxCommon", "fxDarknessHalo"),
    "godray": ("fxCommon", "fxGodray"), "exit_door_godray": ("fxCommon", "exitDoorGodray"),
    "exit_door_light": ("fxCommon", "exitDoorLight"), "exit_ground_glow": ("fxCommon", "exitGroundGlow"),
    "door_light": ("fxCommon", "fxDoor"), "dust_lens_big": ("fxCommon", "dustLensBig"),
    "dust_lens_small": ("fxCommon", "dustLensSmall"), "dust_lens_fg": ("fxCommon", "dustLensFG"),
    "parallax_dust": ("fxCommon", "fxParallaxDust"), "brume": ("fxCommon", "brume"),
    "large_smoke": ("fxCommon", "fxLargeSmoke"), "smoke_white": ("fxCommon", "fxSmokeWhite"),
    "blurry_smoke": ("fxCommon", "fxBlurrySmoke"), "window_glow": ("fxCommon", "castleWindowGlow"),
    "fx_cell": ("fxCommon", "fxCell"), "circle_white": ("fxCommon", "fxCircleWhite"), "spiked_circle": ("fxCommon", "fxSpikedCircle"),
    "side_ring": ("fxCommon", "fxSideRing"), "line_white": ("fxCommon", "fxLineWhite"), "dot_large": ("fxCommon", "fxDotLarge"),
    "bank_archive_ray": ("fxLevelGodRay", "bankArchiveGodRay"), "godray_left": ("fxLevelGodRay", "godrayLeft"),
    "painting_glow": ("fxLevelGodRay", "lightPaintingGlow"), "painting_glow2": ("fxLevelGodRay", "lightPaintingGlow2"),
    "trident_light": ("fxLevelGodRay", "tridentRoomLight"),
    # brilhos, estrelinhas, bolhas e notas para os efeitos do estagiário
    "star": ("fxCommon", "fxStar"), "small_star": ("fxCommon", "fxSmallStar"), "gold_spark": ("fxCommon", "goldSpark"),
    "diamond_white": ("fxCommon", "fxDiamondWhite"), "diamond_yellow": ("fxCommon", "fxDiamondYellow"),
    "note_white": ("fxCommon", "fxOudeNoteWhite"), "bubble0": ("fxCommon", "fxBubble0"),
    "bubble1": ("fxCommon", "fxBubble1"), "bubble2": ("fxCommon", "fxBubble2"),
    "side_ring0": ("fxCommon", "fxSideRing0"), "flat_wave": ("fxCommon", "fxFlatWave0"),
    "raised_halo": ("fxCommon", "fxRaisedHalo"), "raised_halo_glow": ("fxCommon", "fxRaisedHaloGlow"),
    "strong_glow": ("fxCommon", "fxStrongGlow"), "white_ray": ("fxCommon", "fxWhiteRay"),
    "square_glow": ("fxCommon", "squareGlow"), "spin": ("fxCommon", "fxSpin0"), "drip": ("fxCommon", "fxDrip"),
    "line_phong": ("fxCommon", "fxLinePhong"),
}
UI = {
    "box_dialog": "ui/boxDialog", "box_collector": "ui/boxCollecorDialog", "box_main": "ui/boxMain", "box_hud": "ui/boxHud",
    "box_life": "ui/boxLife", "box_info": "ui/boxInfo", "box_event": "ui/boxEvent", "box_event_big": "ui/boxEventBig",
    "box_think": "ui/boxThink", "box_select": "ui/boxSelect", "box_line": "ui/boxLine", "box_validation": "ui/boxValidation",
    "flask_a": "ui/flaskA_0", "flask_b": "ui/flaskB_0", "key_left": "ui/big_keyboardLeft", "key_right": "ui/big_keyboardRight",
    "key_tile": "ui/big_keyboardTile", "adys_logo": "ui/adysLogo27",
}
FONTS = {"adys_27": "latin_adys_27", "adys_18": "latin_adys_18", "adys_12": "latin_adys_12",
         "berylium_48": "latin_medieval_48", "berylium_27": "latin_medieval_27",
         "dosis_27": "latin_27", "dosis_18": "latin_18", "dosis_12": "latin_12"}


def main():
    pak = Pak()
    print("props do Banco...")
    for name, key in BANK_PROPS.items():
        extract_prop(pak, name, "bank", key)
    for base, (prefix, count) in BANK_SERIES.items():
        for i in range(count):
            key = f"{prefix}{i:02d}" if base == "gold_pile" else f"{prefix}_{i}"
            try:
                extract_prop(pak, f"{base}_{i}", "bank", key)
            except KeyError as e:
                print("  faltou", e)
    print("elementos de jogo...")
    for name, key in GE_PROPS.items():
        try:
            extract_prop(pak, name, "gameElements", key)
        except KeyError as e:
            print("  faltou", e)
    print("NPCs e efeitos animados...")
    for name, (atlas, prefix, fps) in NPCS.items():
        extract_anim(pak, name, atlas, prefix, fps)
    for name, (atlas, prefix, fps) in ANIM_FX.items():
        extract_anim(pak, name, atlas, prefix, fps, with_normal=(atlas == "bank"))
    extract_anim(pak, "flask", "gameElements", "flask", 8)
    extract_anim(pak, "ui_flask", "ui", "ui/flask", 8, kind="ui")
    for name, (atlas, key) in STATIC_FX.items():
        try:
            extract_static(pak, name, atlas, key)
        except KeyError as e:
            print("  faltou", e)
    for name, key in UI.items():
        try:
            extract_static(pak, name, "ui", key, kind="ui")
        except KeyError as e:
            print("  faltou", e)
    print("fundo 2.5D e pôsteres...")
    build_backdrop(pak)
    extract_posters(pak)
    print("texturas geradas...")
    MANIFEST["gen"]["wall_marble"] = {"file": save(gen_marble_wall(), "gen/wall_marble.png"), "w": 192, "h": 192}
    MANIFEST["gen"]["floor"] = {"file": save(gen_floor(), "gen/floor.png"), "w": 192, "h": 78}
    print("fontes...")
    for dst, src in FONTS.items():
        convert_bfnt(pak, src, dst)
    old = OUT / "manifest.json"
    if old.exists():  # mantém o que outros geradores escreveram (ex.: "office" de pixel-art/office)
        for k, v in json.loads(old.read_text(encoding="utf-8")).items():
            MANIFEST.setdefault(k, v)
    old.write_text(json.dumps(MANIFEST, indent=1, ensure_ascii=False), encoding="utf-8")
    counts = {k: len(v) for k, v in MANIFEST.items() if isinstance(v, dict)}
    print("ok", counts)


if __name__ == "__main__":
    main()
