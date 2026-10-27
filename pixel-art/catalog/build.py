#!/usr/bin/env python3
"""Recorta as folhas de assets geradas pelo usuário no ChatGPT (source/) em sprites.

- office_catalog.png: móveis e objetos de escritório (fundo azul-escuro liso)
- rooftops_neon.png:  prédios e telhados à noite com letreiros (fundo azul-escuro liso)
- rooftops_dusk.png:  prédios, postes e objetos de rua ao entardecer (fundo transparente)

O fundo liso é apagado só onde encosta nas bordas, para não furar as partes escuras
das peças. Cada peça vira um PNG em assets/sprites/dc_office/catalog/ e entra no
manifest.json na seção "catalog" (nome = folha_número; NAMES dá apelidos legíveis).

Uso: python3 build.py   (gera contact_<folha>.png aqui, com o número de cada peça)
"""
import json
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).parent
ROOT = HERE.parent.parent
OUT = ROOT / "assets/sprites/dc_office/catalog"
MANIFEST = ROOT / "assets/sprites/dc_office/manifest.json"
SHEETS = [("office", "office_catalog.png", (11, 17, 28)), ("neon", "rooftops_neon.png", (9, 11, 23)), ("dusk", "rooftops_dusk.png", None)]
# apelidos das peças do catálogo de escritório (ver contact_office.png)
NAMES = {
    "reception": "office_01", "desk_lamp_pc": "office_02", "sofa_set": "office_03", "armchair": "office_04",
    "elevator": "office_05", "door_wood": "office_06", "door_glass": "office_07", "sign_recepcao": "office_08",
    "locker": "office_09", "bookshelf": "office_10", "wall_shelves": "office_11", "file_cabinet": "office_12",
    "cubicle": "office_13", "credenza": "office_14", "water_cooler": "office_15", "desk_pc": "office_16",
    "desk_dual": "office_17", "monitor": "office_18", "phone": "office_19", "printer": "office_20",
    "coffee_machine": "office_21", "water_dispenser": "office_22", "desk_lamp": "office_24", "box_a": "office_25",
    "box_b": "office_26", "box_open": "office_27", "binders": "office_28", "papers": "office_30", "trays": "office_31",
    "plant_desk": "office_33", "frame_photo": "office_35", "cradle": "office_36", "globe": "office_37",
    "bin_paper": "office_38", "bin_recycle": "office_39", "clock": "office_40", "painting_city": "office_41",
    "painting_abstract": "office_42", "corkboard": "office_43", "whiteboard": "office_44", "directory": "office_45",
    "exit_sign": "office_46", "extinguisher_sign": "office_47", "wifi_sign": "office_48", "nosmoke_sign": "office_49",
    "plant_tall": "office_50", "rug_blue": "office_51", "rug_red": "office_52", "plant_a": "office_53",
    "plant_b": "office_54", "planter_long": "office_55", "planter_wide": "office_56", "plant_hanging": "office_57",
    "plant_flower": "office_58", "side_table": "office_59", "plant_big": "office_00a", "floor_lamp": "office_00b",
    "bld_hotel": "neon_00", "bld_billboard": "neon_01", "bld_tank": "neon_02", "bld_poster": "neon_03",
    "bld_office": "neon_04", "bld_shop": "neon_05", "bld_bar": "neon_06", "bld_garage": "neon_07",
    "bld_terrace": "neon_08", "bld_small": "neon_09", "bld_cafe": "neon_10", "bld_depot": "neon_11",
    "water_tower": "neon_25", "pole": "neon_23", "sign_hotel": "neon_50", "sign_bar": "neon_51",
    "sign_ramen": "neon_52", "sign_24h": "neon_53", "sign_p": "neon_54", "board_sunset": "neon_55",
    "board_anime": "neon_56", "board_map": "neon_57",
}
# escala de cada folha para ficar na proporção do estagiário (≈125 px de altura)
SCALE = {"office": 0.62, "neon": 0.6, "dusk": 0.6}


def key_background(img, bg, tol=30):
    w, h = img.size
    px = img.load()
    seen = bytearray(w * h)
    q = deque([(x, 0) for x in range(w)] + [(x, h - 1) for x in range(w)] + [(0, y) for y in range(h)] + [(w - 1, y) for y in range(h)])
    while q:
        x, y = q.popleft()
        i = y * w + x
        if seen[i]:
            continue
        seen[i] = 1
        r, g, b, a = px[x, y]
        if abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) > tol:
            continue
        px[x, y] = (r, g, b, 0)
        if x + 1 < w: q.append((x + 1, y))
        if x > 0: q.append((x - 1, y))
        if y + 1 < h: q.append((x, y + 1))
        if y > 0: q.append((x, y - 1))
    return img


def components(img, alpha_min=40, min_area=80, gap=3):
    w, h = img.size
    a = img.getchannel("A").point(lambda v: 255 if v >= alpha_min else 0)
    # dilata a máscara (junta pedaços a até "gap" px) e rotula na máscara dilatada
    from PIL import ImageFilter
    dil = a.filter(ImageFilter.MaxFilter(gap * 2 + 1)) if gap > 0 else a
    m = dil.load()
    orig = a.load()
    seen = bytearray(w * h)
    boxes = []
    for y in range(h):
        for x in range(w):
            if m[x, y] == 0 or seen[y * w + x]:
                continue
            q = deque([(x, y)])
            seen[y * w + x] = 1
            x0 = x1 = x
            y0 = y1 = y
            area = 0
            while q:
                cx, cy = q.popleft()
                if orig[cx, cy]:
                    area += 1
                    x0, x1, y0, y1 = min(x0, cx), max(x1, cx), min(y0, cy), max(y1, cy)
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h and m[nx, ny] and not seen[ny * w + nx]:
                        seen[ny * w + nx] = 1
                        q.append((nx, ny))
            if area >= min_area:
                boxes.append((x0, y0, x1 + 1, y1 + 1))
    boxes.sort(key=lambda b: (round(b[1] / 60), b[0]))
    return boxes


def split_column(piece):
    """Coluna mais vazia no miolo da peça (para separar duas peças grudadas)."""
    a = piece.getchannel("A").load()
    w, h = piece.size
    best, best_x = None, w // 2
    for x in range(w // 4, w * 3 // 4):
        n = sum(1 for y in range(h) if a[x, y] > 40)
        if best is None or n < best:
            best, best_x = n, x
    return best_x


def tidy(piece, scale):
    """Reduz para a escala do jogo e endurece o alfa (borda limpa, sem halo do fundo)."""
    if scale != 1.0:
        piece = piece.resize((max(1, round(piece.width * scale)), max(1, round(piece.height * scale))), Image.LANCZOS)
    r, g, b, a = piece.split()
    a = a.point(lambda v: 0 if v < 110 else 255)
    return Image.merge("RGBA", (r, g, b, a))


def kind_of(w, h, sheet):
    if sheet == "office":
        return "office"
    if w >= 100 and h >= 110:
        return "building"
    if h >= 55 and w <= 40:
        return "lamp" if sheet == "dusk" else "post"
    return "prop"


def normal_map(img):
    """Relevo a partir do alfa borrado e da luminância (convenção OpenGL), igual ao pixel-art/office."""
    import math
    from PIL import ImageFilter
    w, h = img.size
    a = img.getchannel("A")
    hmap = Image.blend(a.filter(ImageFilter.GaussianBlur(1.8)), img.convert("L").filter(ImageFilter.GaussianBlur(0.8)), 0.35)
    hp, ap = hmap.load(), a.load()
    out = Image.new("RGBA", (w, h))
    op = out.load()
    for y in range(h):
        for x in range(w):
            if ap[x, y] == 0:
                op[x, y] = (128, 128, 255, 0)
                continue
            nx = -(hp[min(w - 1, x + 1), y] - hp[max(0, x - 1), y]) / 255.0 * 2.2
            ny = (hp[x, min(h - 1, y + 1)] - hp[x, max(0, y - 1)]) / 255.0 * 2.2
            ln = math.sqrt(nx * nx + ny * ny + 1.0)
            op[x, y] = (int((nx / ln * 0.5 + 0.5) * 255), int((ny / ln * 0.5 + 0.5) * 255), int((1.0 / ln * 0.5 + 0.5) * 255), 255)
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    entries = {}
    for sheet, fname, bg in SHEETS:
        img = Image.open(HERE / "source" / fname).convert("RGBA")
        if bg is not None:
            img = key_background(img, bg)
        boxes = components(img)
        contact = Image.new("RGBA", (1700, 2400), (52, 56, 70, 255))
        d = ImageDraw.Draw(contact)
        cx = cy = 6
        row_h = 0
        pieces = []
        for k, b in enumerate(boxes):
            piece = img.crop(b)
            key = "%s_%02d" % (sheet, k)
            if key == "office_00":
                cut = split_column(piece)
                pieces.append((key + "a", piece.crop((0, 0, cut, piece.height)), b))
                pieces.append((key + "b", piece.crop((cut, 0, piece.width, piece.height)), b))
            pieces.append((key, piece, b))
        for key, piece, b in pieces:
            piece = tidy(piece.crop(piece.getbbox() or (0, 0, piece.width, piece.height)), SCALE[sheet])
            piece.save(OUT / (key + ".png"))
            e = {"file": "catalog/%s.png" % key, "w": piece.width, "h": piece.height, "sheet": sheet, "src": list(b),
                 "kind": kind_of(piece.width, piece.height, sheet)}
            if sheet == "office":
                normal_map(piece).save(OUT / (key + "_n.png"))
                e["normal"] = "catalog/%s_n.png" % key
            entries[key] = e
            thumb = piece.copy()
            thumb.thumbnail((130, 130))
            if cx + 140 > contact.width:
                cx = 6
                cy += row_h + 16
                row_h = 0
            contact.alpha_composite(thumb, (cx, cy))
            d.text((cx, cy + thumb.height + 1), "%d %dx%d" % (k, piece.width, piece.height), fill=(255, 225, 140, 255))
            cx += 140
            row_h = max(row_h, thumb.height)
        contact.crop((0, 0, contact.width, cy + row_h + 20)).save(HERE / ("contact_%s.png" % sheet))
        print(sheet, len(boxes), "peças")
    for alias, key in NAMES.items():
        if key in entries:
            entries[alias] = dict(entries[key], alias_of=key)
    m = json.loads(MANIFEST.read_text(encoding="utf-8"))
    m["catalog"] = entries
    MANIFEST.write_text(json.dumps(m, indent=1, ensure_ascii=False), encoding="utf-8")


if __name__ == "__main__":
    main()
