#!/usr/bin/env python3
"""
Constrói o cenário autêntico "DEAD CELLS x THE OFFICE (Dunder Mifflin Scranton)"
combinando os sprites reais extraídos de `res.pak` (`lore-0.png`, `prison.png`, `castle.png`, `bank.png`)
com a arquitetura inconfundível do escritório da Dunder Mifflin em pixel-art sombreado estilo Dead Cells!
"""
import io
import struct
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance

from extract_and_reskin import PAK_PATH, PROJECT_ROOT, read_pak_index

OFFICE_DIR = PROJECT_ROOT / "assets" / "sprites" / "office"
NPC_DIR = PROJECT_ROOT / "assets" / "sprites" / "npcs"
PLAYER_DIR = PROJECT_ROOT / "assets" / "sprites" / "player"
ORIG_DIR = PROJECT_ROOT / "assets" / "sprites" / "beheaded_original"


def parse_batl_all(atlas_bytes: bytes):
    s = io.BytesIO(atlas_bytes)
    cur_tex = None
    sprites = {}
    while s.tell() < len(atlas_bytes):
        if atlas_bytes[s.tell() : s.tell() + 4] == b"BATL":
            s.read(4)
            tlen = s.read(1)[0]
            cur_tex = s.read(tlen).decode("utf-8", errors="replace")
            continue
        b = s.read(1)
        if not b:
            break
        nlen = b[0]
        if nlen == 0:
            continue
        if len(atlas_bytes) - s.tell() < nlen + 18:
            break
        name = s.read(nlen).decode("utf-8", errors="replace")
        fidx = struct.unpack("<H", s.read(2))[0]
        rect = struct.unpack("<HHHHHHHH", s.read(16))
        sprites.setdefault(name, []).append((cur_tex, fidx, rect))
    return sprites


def extract_sprite(sprites_dict, page_img, name, frame=0) -> Image.Image:
    items = sorted(sprites_dict[name], key=lambda item: item[1])
    _, _, (x, y, w, h, dx, dy, ow, oh) = items[min(frame, len(items) - 1)]
    crop = page_img.crop((x, y, x + w, y + h))
    out = Image.new("RGBA", (max(w, ow), max(h, oh)), (0, 0, 0, 0))
    out.paste(crop, (dx if dx + w <= out.width else 0, dy if dy + h <= out.height else 0))
    return out


def draw_pixel_monitor(draw: ImageDraw.ImageDraw, mx: int, my: int, glow=(75, 220, 255)):
    """Desenha um monitor de escritório apoiado exatamente em y = my + 24."""
    draw.rectangle([mx + 10, my + 19, mx + 16, my + 23], fill=(40, 44, 54, 255))
    draw.rectangle([mx + 5, my + 22, mx + 21, my + 24], fill=(24, 27, 34, 255))
    draw.rectangle([mx, my, mx + 26, my + 19], fill=(52, 58, 70, 255), outline=(18, 20, 26, 255))
    draw.rectangle([mx + 1, my + 1, mx + 25, my + 2], fill=(82, 90, 108, 255))
    draw.rectangle([mx + 2, my + 3, mx + 24, my + 17], fill=(16, 36, 58, 255))
    draw.rectangle([mx + 4, my + 4, mx + 22, my + 7], fill=glow + (255,))
    draw.rectangle([mx + 4, my + 9, mx + 12, my + 11], fill=(110, 245, 195, 255))
    draw.rectangle([mx + 4, my + 13, mx + 16, my + 15], fill=(255, 210, 85, 255))
    draw.rectangle([mx + 18, my + 9, mx + 21, my + 15], fill=(255, 95, 115, 255))


def build_scranton_window(w: int = 92, h: int = 96) -> Image.Image:
    win = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(win)
    d.rectangle([0, 0, w - 1, h - 1], fill=(42, 31, 27, 255), outline=(18, 13, 12, 255))
    d.rectangle([3, 3, w - 4, h - 4], fill=(64, 47, 39, 255), outline=(28, 20, 17, 255))
    d.rectangle([7, 7, w - 8, h - 8], fill=(115, 178, 220, 255))
    d.rectangle([7, 54, 34, h - 8], fill=(62, 92, 122, 255))
    d.rectangle([38, 42, 68, h - 8], fill=(74, 108, 140, 255))
    d.rectangle([70, 58, w - 8, h - 8], fill=(55, 84, 112, 255))
    d.rectangle([w // 2 - 2, 7, w // 2 + 2, h - 8], fill=(50, 37, 31, 255))
    for by in range(10, h - 12, 6):
        d.rectangle([9, by, w - 10, by + 3], fill=(230, 236, 245, 242))
        d.line([(9, by + 4), (w - 10, by + 4)], fill=(155, 220, 255, 200))
    d.line([(22, 8), (22, h - 10)], fill=(190, 198, 210, 230))
    d.line([(w - 23, 8), (w - 23, h - 10)], fill=(190, 198, 210, 230))
    d.rectangle([0, h - 6, w - 1, h - 1], fill=(76, 56, 46, 255), outline=(22, 16, 14, 255))
    return win


def build_pam_painting() -> Image.Image:
    img = Image.new("RGBA", (88, 54), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 87, 53], fill=(92, 64, 38, 255), outline=(26, 18, 12, 255))
    d.rectangle([3, 3, 84, 50], fill=(135, 98, 56, 255), outline=(52, 36, 22, 255))
    d.rectangle([6, 6, 81, 28], fill=(168, 208, 238, 255))
    d.rectangle([6, 28, 81, 47], fill=(72, 82, 92, 255))
    d.rectangle([6, 26, 81, 31], fill=(88, 142, 76, 255))
    d.rectangle([18, 15, 70, 38], fill=(226, 222, 212, 255), outline=(95, 90, 84, 255))
    d.rectangle([18, 13, 70, 16], fill=(120, 72, 58, 255))
    for wx in range(23, 66, 9):
        d.rectangle([wx, 19, wx + 5, 24], fill=(78, 118, 152, 255))
        d.rectangle([wx, 28, wx + 5, 33], fill=(78, 118, 152, 255))
    return img


def recolor_strip_with_bbox(src_img: Image.Image, style: dict) -> Image.Image:
    """Recolore um strip horizontal de 150px de altura calculando o bounding box real de cada frame."""
    w, h = src_img.size
    frames = max(1, w // h)
    fw = w // frames
    dst = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    spx = src_img.load()
    dpx = dst.load()
    ndraw = ImageDraw.Draw(dst)

    for f_i in range(frames):
        x0 = f_i * fw
        ymin, ymax = h, 0
        xmin_head, xmax_head = fw, 0
        for y in range(h):
            for x in range(x0, x0 + fw):
                if spx[x, y][3] > 10:
                    if y < ymin:
                        ymin = y
                    if y > ymax:
                        ymax = y
        if ymax <= ymin:
            continue
        span = float(max(1, ymax - ymin))

        for y in range(ymin, ymax + 1):
            rel = (y - ymin) / span
            for x in range(x0, x0 + fw):
                r, g, b, a = spx[x, y]
                if a == 0:
                    continue
                if rel < 0.25:
                    xmin_head = min(xmin_head, x - x0)
                    xmax_head = max(xmax_head, x - x0)
                lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
                is_warm = (r > g + 35 and r > 105)
                if is_warm and rel < 0.55:
                    t = style["accent"]
                elif rel < 0.26:
                    t = (240, 198, 166) if lum > 0.48 else style["head"]
                elif rel < 0.62:
                    t = style["shirt"]
                else:
                    t = style["pants"]
                shade = 0.40 + 0.85 * lum
                dpx[x, y] = (
                    min(255, int(t[0] * shade)),
                    min(255, int(t[1] * shade)),
                    min(255, int(t[2] * shade)),
                    a,
                )
        if style.get("glasses") and xmax_head > xmin_head:
            gx = x0 + (xmin_head + xmax_head) // 2 - 3
            gy = ymin + int(span * 0.12)
            ndraw.rectangle([gx, gy, gx + 4, gy + 3], outline=(250, 225, 110, 255))
            ndraw.rectangle([gx + 6, gy, gx + 10, gy + 3], outline=(250, 225, 110, 255))
    return dst


def main():
    OFFICE_DIR.mkdir(parents=True, exist_ok=True)
    NPC_DIR.mkdir(parents=True, exist_ok=True)

    with open(PAK_PATH, "rb") as f:
        _, files = read_pak_index(f)

        def load_raw(path):
            pos, sz, _ = files[path]
            f.seek(pos)
            return f.read(sz)

        bank_atlas = parse_batl_all(load_raw("atlas/bank.atlas"))
        lore_atlas = parse_batl_all(load_raw("atlas/lore.atlas"))
        prison_atlas = parse_batl_all(load_raw("atlas/prison.atlas"))
        castle_atlas = parse_batl_all(load_raw("atlas/castle.atlas"))

        bank_img = Image.open(io.BytesIO(load_raw("atlas/bank.png"))).convert("RGBA")
        lore_img = Image.open(io.BytesIO(load_raw("atlas/lore-0.png"))).convert("RGBA")
        prison_img = Image.open(io.BytesIO(load_raw("atlas/prison.png"))).convert("RGBA")
        castle_img = Image.open(io.BytesIO(load_raw("atlas/castle.png"))).convert("RGBA")

    # 1. PAREDE REPETÍVEL (384x240)
    wall_w, wall_h = 384, 240
    wall = Image.new("RGBA", (wall_w, wall_h), (42, 48, 62, 255))
    col_plaster = extract_sprite(castle_atlas, castle_img, "columnTile3_0")
    for ty in range(18, wall_h - 60, 64):
        for tx in range(0, wall_w, 56):
            patch = col_plaster.resize((56, 64), Image.Resampling.NEAREST)
            patch = ImageEnhance.Brightness(patch).enhance(0.62 if (tx // 56) % 2 == 0 else 0.58)
            wall.alpha_composite(patch, (tx, ty))

    tint = Image.new("RGBA", (wall_w, wall_h), (58, 66, 82, 115))
    wall = Image.alpha_composite(wall, tint)
    w_draw = ImageDraw.Draw(wall)

    wood_tile = extract_sprite(bank_atlas, bank_img, "woodenPlatform_0")
    for tx in range(0, wall_w, 24):
        wall.alpha_composite(wood_tile, (tx, wall_h - 68))
        wall.alpha_composite(wood_tile, (tx, wall_h - 22))
    w_draw.rectangle([0, wall_h - 62, wall_w, wall_h - 14], fill=(48, 35, 29, 245))
    w_draw.line([(0, wall_h - 64), (wall_w, wall_h - 64)], fill=(96, 72, 56, 255), width=2)
    for px in range(10, wall_w, 48):
        w_draw.rectangle([px, wall_h - 56, px + 36, wall_h - 22], fill=(38, 28, 23, 255), outline=(74, 55, 44, 255))
        w_draw.line([(px + 2, wall_h - 54), (px + 34, wall_h - 54)], fill=(92, 68, 54, 200))

    wood_beam = extract_sprite(prison_atlas, prison_img, "PrisonwoodenBeam")
    for bx in [0, 192]:
        beam_strip = wood_beam.crop((0, 0, 18, wood_beam.height)).resize((18, wall_h - 16), Image.Resampling.NEAREST)
        wall.alpha_composite(beam_strip, (bx, 16))

    scranton_win = build_scranton_window(92, 94)
    wall.alpha_composite(scranton_win, (34, 34))
    wall.alpha_composite(scranton_win, (226, 34))

    papers_wall = extract_sprite(bank_atlas, bank_img, "wallJunk/wallJunk_bankPapers_0")
    wall.alpha_composite(papers_wall.resize((92, 56), Image.Resampling.NEAREST), (130, 56))
    pam_art = build_pam_painting()
    wall.alpha_composite(pam_art, (324, 52))

    cx, cy = 172, 34
    w_draw.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=(235, 238, 242, 255), outline=(32, 26, 24, 255), width=2)
    w_draw.line([(cx, cy), (cx, cy - 6)], fill=(25, 25, 30, 255), width=2)
    w_draw.line([(cx, cy), (cx + 5, cy + 2)], fill=(200, 40, 40, 255), width=1)

    ceil_stamp = extract_sprite(bank_atlas, bank_img, "stampCeilingBig_0")
    for tx in range(0, wall_w, 120):
        wall.alpha_composite(ceil_stamp, (tx, 0))
    for lx in [30, 222]:
        w_draw.rectangle([lx, 6, lx + 100, 16], fill=(28, 34, 44, 255), outline=(14, 17, 22, 255))
        w_draw.rectangle([lx + 6, 9, lx + 94, 14], fill=(220, 250, 255, 255))
        w_draw.rectangle([lx + 2, 15, lx + 98, 19], fill=(110, 220, 255, 115))

    wall.save(OFFICE_DIR / "wall_background.png")

    # 2. MESA DE ESCRITÓRIO / PLATAFORMA (`desk_platform.png` — 136x76)
    commode = extract_sprite(lore_atlas, lore_img, "StilltStaphyCommode")
    desk1 = extract_sprite(lore_atlas, lore_img, "desk1")
    desk_canvas = Image.new("RGBA", (136, 76), (0, 0, 0, 0))
    desk_canvas.alpha_composite(commode, (8, 4))
    d_draw = ImageDraw.Draw(desk_canvas)
    draw_pixel_monitor(d_draw, 58, 7, glow=(80, 225, 255))
    d_draw.rectangle([90, 23, 102, 29], fill=(32, 36, 45, 255), outline=(15, 18, 22, 255))
    d_draw.rectangle([92, 21, 100, 24], fill=(55, 62, 76, 255))
    d_draw.line([(28, 30), (114, 30)], fill=(255, 220, 115, 210), width=2)
    desk_canvas.save(OFFICE_DIR / "desk_platform.png")

    # 3. BALCÃO DA RECEPÇÃO DA PAM (`pam_reception_desk.png` usando `desk1` limpo)
    pam_desk = Image.new("RGBA", (128, 68), (0, 0, 0, 0))
    pam_desk.alpha_composite(desk1.resize((116, 54), Image.Resampling.NEAREST), (6, 14))
    pd_draw = ImageDraw.Draw(pam_desk)
    draw_pixel_monitor(pd_draw, 52, 13, glow=(110, 240, 220))
    pd_draw.ellipse([86, 29, 98, 37], fill=(220, 240, 255, 210), outline=(70, 95, 125, 255))
    pd_draw.point([(89, 33), (92, 34), (94, 32), (91, 35)], fill=(255, 90, 120, 255))
    pd_draw.point([(90, 32), (93, 35), (95, 34)], fill=(120, 235, 140, 255))
    pam_desk.save(OFFICE_DIR / "pam_reception_desk.png")

    # 4. RECOLORIR PERSONAGEM PRINCIPAL E NPCS COM BOUNDING BOX PRECISO
    intern_style = {"shirt": (235, 242, 252), "pants": (42, 48, 62), "head": (65, 46, 36), "accent": (210, 35, 45), "glasses": False}
    for anim in ["idle", "walk", "run", "jump", "fall", "land", "roll"]:
        orig_strip = ORIG_DIR / f"{anim}_strip.png"
        if orig_strip.exists():
            src_im = Image.open(orig_strip).convert("RGBA")
            recolored = recolor_strip_with_bbox(src_im, intern_style)
            recolored.save(PLAYER_DIR / f"{anim}_strip.png")

    base_idle = Image.open(ORIG_DIR / "idle_strip.png").convert("RGBA")
    npc_styles = {
        "pam":     {"shirt": (215, 155, 178), "pants": (58, 68, 88),  "head": (185, 115, 68), "accent": (245, 235, 240), "glasses": False},
        "jim":     {"shirt": (185, 215, 248), "pants": (40, 46, 58),  "head": (85, 58, 40),   "accent": (48, 85, 155),   "glasses": False},
        "dwight":  {"shirt": (235, 192, 58),  "pants": (72, 54, 36),  "head": (95, 68, 42),   "accent": (140, 90, 28),   "glasses": True},
        "michael": {"shirt": (46, 54, 74),    "pants": (32, 38, 52),  "head": (40, 34, 34),   "accent": (215, 38, 48),   "glasses": False},
    }
    for npc_id, st in npc_styles.items():
        npc_img = recolor_strip_with_bbox(base_idle, st)
        npc_img.save(NPC_DIR / f"{npc_id}_idle_strip.png")

    print("[SUCESSO] Sprites de cenário, Estagiário e NPCs refinados com bounding box exato!")


if __name__ == "__main__":
    main()
