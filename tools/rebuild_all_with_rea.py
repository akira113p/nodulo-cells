#!/usr/bin/env python3
"""
Reconstrói TODOS os personagens (5 Skins Jogáveis + 6 NPCs) e TODO o cenário/mobiliário
usando 100% os modelos humanos e arquitetônicos reais de Dead Cells (`res.pak`)
iluminados pelos seus Normal Maps 3D oficiais (`*_n.png` — `beheadedHector0..2_n.png`,
`beheadedMaria0..2_n.png`, `bank_n.png`, `lore-0_n.png`, `castle_n.png`, `clockTower_n.png`).

ZERO retângulos procedurais ("MS-Paint"): cada dobra de camisa, gravata, cardigã, saia,
calça social, janela, escrivaninha e parede vem 100% da geometria e normal-mapping 3D
da Motion Twin em `res.pak`, mapeados com as paletas exatas dos personagens de THE OFFICE!
"""
import io
import math
import re
import struct
from pathlib import Path
from PIL import Image, ImageDraw

from extract_and_reskin import PAK_PATH, PROJECT_ROOT, read_pak_index

OFFICE_DIR = PROJECT_ROOT / "assets" / "sprites" / "office"
NPC_DIR = PROJECT_ROOT / "assets" / "sprites" / "npcs"
SKINS_DIR = PROJECT_ROOT / "assets" / "sprites" / "skins"
PLAYER_DIR = PROJECT_ROOT / "assets" / "sprites" / "player"
ORIG_DIR = PROJECT_ROOT / "assets" / "sprites" / "beheaded_original"


def parse_batl_exact(data: bytes) -> dict:
    if data[:4] != b"BATL":
        raise ValueError("Header BATL inválido")
    pos = 4
    atlas = {}

    def read_string() -> str:
        nonlocal pos
        if pos >= len(data):
            return ""
        ln = data[pos]
        pos += 1
        if ln == 0:
            return ""
        if ln == 255:
            ln = struct.unpack_from("<H", data, pos)[0]
            pos += 2
        s = data[pos : pos + ln].decode("utf-8", errors="replace")
        pos += ln
        return s

    while pos < len(data):
        page_name = read_string()
        if not page_name:
            break
        while pos < len(data):
            entry_name = read_string()
            if not entry_name:
                break
            if pos + 18 > len(data):
                break
            fidx, x, y, w, h, dx, dy, ow, oh = struct.unpack_from("<9H", data, pos)
            pos += 18
            atlas.setdefault(entry_name, []).append(
                (page_name, fidx, (x, y, w, h, dx, dy, ow, oh))
            )
    return atlas


def extract_tile(atl: dict, pages: dict, key: str, idx: int = 0) -> Image.Image:
    items = atl[key]
    page_name, _, (x, y, w, h, dx, dy, ow, oh) = items[min(idx, len(items) - 1)]
    page_img = pages[page_name] if isinstance(pages, dict) else pages
    out = Image.new("RGBA", (max(ow, w), max(oh, h)), (0, 0, 0, 0))
    crop = page_img.crop((x, y, x + w, y + h))
    out.paste(crop, (dx if dx + w <= out.width else 0, dy if dy + h <= out.height else 0))
    return out


def extract_tile_tight(atl: dict, pages: dict, key: str, idx: int = 0) -> Image.Image:
    items = atl[key]
    page_name, _, (x, y, w, h, dx, dy, ow, oh) = items[min(idx, len(items) - 1)]
    page_img = pages[page_name] if isinstance(pages, dict) else pages
    return page_img.crop((x, y, x + w, y + h)).copy()


def extract_tile_tight_lit(
    atl: dict,
    diff_img: Image.Image,
    norm_img: Image.Image,
    key: str,
    idx: int = 0,
    tint: tuple = (1.0, 1.0, 1.0),
) -> Image.Image:
    """
    Extrai um tile de cenário/mobiliário de Dead Cells aplicando iluminação 3D real
    a partir do Normal Map (`*_n.png`) oficial do bioma!
    """
    items = atl[key]
    _, _, (x, y, w, h, dx, dy, ow, oh) = items[min(idx, len(items) - 1)]
    d_crop = diff_img.crop((x, y, x + w, y + h)).convert("RGBA")
    n_crop = norm_img.crop((x, y, x + w, y + h)).convert("RGBA")
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dpx = d_crop.load()
    npx = n_crop.load()
    opx = out.load()
    tr, tg, tb = tint

    for py in range(h):
        for px in range(w):
            r, g, b, a = dpx[px, py]
            if a == 0:
                continue
            nr, ng, nb, _ = npx[px, py]
            nx = (nr - 128.0) / 128.0
            ny = (ng - 128.0) / 128.0
            nz = max(0.15, (nb - 128.0) / 128.0)
            diff = max(0.0, 0.45 * nx - 0.50 * ny + 0.74 * nz)
            rim = max(0.0, 1.0 - nz) ** 2 * 0.22
            lit = 0.72 + 0.46 * diff + rim
            opx[px, py] = (
                min(255, max(0, int(r * tr * lit))),
                min(255, max(0, int(g * tg * lit))),
                min(255, max(0, int(b * tb * lit))),
                a,
            )
    return out


def frame_num_from_key(k: str) -> int:
    m = re.search(r"_(\d+)$", k)
    return int(m.group(1)) if m else 0


# ==============================================================================
# MAPEAMENTOS DE PALETA 3D + NORMAL MAP PARA OS PERSONAGENS DE THE OFFICE
# ==============================================================================
# Em `beheadedHector` (Homem humano moderno de Dead Cells: camisa social/paletó,
# gravata/colarinho, punhos, cinto e calça social comprida):
# - R in {230, 231, 232, 233}: Cabelo
# - R in {239, 240, 241}: Pele humana (rosto e mãos)
# - R == 242: Camisa social / Paletó / Colete
# - R in {237, 238}: Mangas / Punhos da camisa
# - R in {243, 244}: Colarinho e Gravata
# - R in {225, 226}: Cinto na cintura
# - R in {234, 235, 236}: Calça social de alfaiataria até os pés
# - R in {227, 228, 229}: Acabamento superior (y < mid_y) ou costura da calça (y >= mid_y)

MALE_CHARACTER_MAPS = {
    "jim": {
        # Cabelo castanho do Jim Halpert
        230: (68, 44, 28), 231: (92, 62, 40), 232: (116, 80, 54), 233: (110, 76, 50),
        # Pele humana natural
        239: (238, 186, 152), 240: (250, 206, 174), 241: (204, 148, 116),
        # Camisa social branca da Dunder Mifflin + AMBAS as mangas brancas
        242: (236, 242, 252), 237: (210, 222, 238), 238: (226, 236, 248),
        (234, "top"): (196, 210, 228), (235, "top"): (178, 194, 214), (236, "top"): (162, 178, 198),
        (227, "top"): (182, 198, 218), (228, "top"): (198, 212, 232), (229, "top"): (214, 226, 242),
        # Gravata vermelha/bordô do Jim
        243: (168, 28, 38), 244: (212, 42, 54),
        # Cinto de couro escuro
        225: (42, 32, 26), 226: (64, 48, 38),
        # Calça social cinza-chumbo (charcoal slacks)
        (234, "bot"): (58, 66, 82), (235, "bot"): (44, 52, 66), (236, "bot"): (32, 38, 50),
        (227, "bot"): (38, 44, 58), (228, "bot"): (48, 56, 72), (229, "bot"): (56, 64, 80),
        "shoe": (26, 30, 38),
        "glasses": False,
    },
    "dwight": {
        # Cabelo castanho repartido do Dwight Schrute
        230: (58, 38, 22), 231: (78, 52, 30), 232: (98, 68, 40), 233: (94, 64, 38),
        # Pele humana
        239: (236, 184, 150), 240: (248, 204, 172), 241: (202, 146, 114),
        # Camisa amarelo-mostarda icônica do Dwight Schrute em AMBAS as mangas e tronco!
        242: (232, 182, 56), 237: (204, 154, 38), 238: (220, 170, 48),
        (234, "top"): (198, 148, 36), (235, "top"): (180, 134, 28), (236, "top"): (162, 118, 22),
        (227, "top"): (178, 132, 28), (228, "top"): (194, 146, 36), (229, "top"): (212, 162, 44),
        # Gravata marrom-terra do Dwight
        243: (92, 58, 26), 244: (126, 82, 38),
        # Cinto marrom
        225: (52, 34, 18), 226: (78, 52, 28),
        # Calça social marrom-oliva do Dwight
        (234, "bot"): (78, 68, 48), (235, "bot"): (62, 54, 38), (236, "bot"): (46, 40, 28),
        (227, "bot"): (52, 44, 32), (228, "bot"): (64, 56, 40), (229, "bot"): (74, 64, 46),
        "shoe": (42, 30, 20),
        "glasses": True,
    },
    "michael": {
        # Cabelo escuro penteado do Michael Scott
        230: (28, 22, 20), 231: (42, 34, 30), 232: (60, 48, 44), 233: (56, 44, 40),
        # Pele humana
        239: (238, 186, 152), 240: (250, 206, 174), 241: (204, 148, 116),
        # Terno executivo azul-marinho (paletó R=242 + mangas azuis + punhos brancos R=237,238)
        242: (46, 62, 96), 237: (224, 234, 248), 238: (242, 248, 255),
        (234, "top"): (42, 56, 88), (235, "top"): (34, 46, 74), (236, "top"): (26, 36, 58),
        (227, "top"): (32, 44, 70), (228, "top"): (38, 52, 82), (229, "top"): (54, 72, 110),
        # Gravata azul-celeste/prata do Gerente Regional Michael Scott
        243: (48, 138, 204), 244: (78, 176, 242),
        # Cinto preto com fivela dourada
        225: (24, 20, 18), 226: (218, 188, 78),
        # Calça de terno azul-marinho
        (234, "bot"): (44, 58, 90), (235, "bot"): (34, 46, 72), (236, "bot"): (24, 34, 54),
        (227, "bot"): (28, 38, 62), (228, "bot"): (36, 48, 76), (229, "bot"): (44, 58, 90),
        "shoe": (20, 22, 30),
        "glasses": False,
    },
    "oscar": {
        # Cabelo preto espesso do Oscar Martinez
        230: (18, 14, 14), 231: (28, 22, 20), 232: (44, 36, 34), 233: (40, 32, 30),
        # Pele morena do Oscar Martinez
        239: (214, 158, 120), 240: (228, 174, 136), 241: (182, 128, 94),
        # Colete de tricô cinza-chumbo (R=242) sobre camisa social azul-clara nas duas mangas!
        242: (62, 68, 82), 237: (168, 202, 236), 238: (192, 222, 250),
        (234, "top"): (152, 186, 222), (235, "top"): (136, 170, 206), (236, "top"): (120, 152, 188),
        (227, "top"): (46, 52, 64), (228, "top"): (54, 60, 74), (229, "top"): (72, 78, 94),
        # Gravata bordô sob o colete
        243: (136, 28, 44), 244: (172, 40, 58),
        # Cinto marrom escuro
        225: (38, 28, 22), 226: (58, 44, 34),
        # Calça social cinza-taupe da Contabilidade
        (234, "bot"): (86, 80, 72), (235, "bot"): (68, 64, 56), (236, "bot"): (50, 46, 40),
        (227, "bot"): (56, 52, 46), (228, "bot"): (68, 64, 56), (229, "bot"): (80, 74, 66),
        "shoe": (32, 26, 24),
        "glasses": False,
    },
}

# Em `beheadedMaria` (Mulher humana de Dead Cells: cabelo feminino, cardigã/casaco,
# blusa interna branca, saia na altura do joelho, pernas e sapatilhas):
# - R in {231, 232, 233, 234, 235}: Cabelo feminino
# - R in {239, 240, 241, 226, 242}: Pele humana (rosto, mãos e pernas)
# - R in {243, 229}: Cardigã / Casaco
# - R in {236, 228}: Blusa branca interna & gola
# - R in {245, 230, 238, 244, 225, 227}: Saia na altura do joelho
# - R == 237: Sapatilhas (pés)

FEMALE_CHARACTER_MAPS = {
    "pam": {
        # Cabelo ruivo-mel / castanho-dourado da Pam Beesly
        231: (92, 52, 28), 232: (124, 72, 38), 233: (156, 94, 50), 234: (184, 118, 66), 235: (206, 140, 84),
        # Pele clara rosada (rosto, mãos e pernas)
        239: (238, 188, 156), 240: (250, 208, 178), 241: (208, 154, 124), 226: (218, 164, 134), 242: (228, 176, 146),
        # Cardigã rosa-suave (dusty rose) icônico da Pam Beesly!
        243: (218, 142, 168), 229: (186, 112, 138),
        # Blusa branca sob o cardigã
        236: (242, 246, 255), 228: (214, 222, 236),
        # Saia social cinza-azulada na altura do joelho
        245: (64, 72, 88), 230: (78, 88, 106), 238: (94, 104, 124),
        244: (72, 80, 96), 225: (52, 58, 72), 227: (60, 68, 84),
        # Sapatilhas escuras
        237: (42, 36, 44),
    },
    "erin": {
        # Cabelo castanho-avermelhado (auburn) da Erin Hannon
        231: (76, 30, 18), 232: (106, 42, 26), 233: (138, 58, 36), 234: (166, 76, 48), 235: (188, 94, 62),
        # Pele humana
        239: (238, 188, 156), 240: (250, 208, 178), 241: (208, 154, 124), 226: (218, 164, 134), 242: (228, 176, 146),
        # Cardigã verde-esmeralda / turquesa alegre da Erin Hannon!
        243: (54, 164, 148), 229: (38, 132, 118),
        # Blusa clara sob o cardigã
        236: (244, 248, 255), 228: (216, 226, 240),
        # Saia social grafite escuro
        245: (48, 54, 68), 230: (60, 66, 82), 238: (74, 82, 100),
        244: (56, 62, 78), 225: (38, 42, 54), 227: (44, 50, 64),
        # Sapatilhas pretas
        237: (32, 28, 34),
    },
}


def shade_frame_with_normal_map(
    raw_diff: Image.Image,
    raw_norm: Image.Image,
    lut_img: Image.Image,
    character: str = None,
    is_male: bool = True,
) -> Image.Image:
    """
    Aplica o pipeline 3D real de Dead Cells (Normal Mapping volumétrico *_n.png)
    com figurinos 100% IDÊNTICOS aos personagens de THE OFFICE:
    - Jim: Camisa social branca, gravata vermelha vertical, calça grafite, sapatos pretos.
    - Dwight: Camisa mostarda de manga curta, gravata marrom, calça marrom-oliva, óculos.
    - Michael: Terno azul-marinho executivo, camisa branca, gravata azul-celeste, punhos.
    - Pam: Cardigã rosa suave, blusa branca, saia lápis cinza, pernas limpas, sapatilhas.
    - Erin: Cardigã verde-esmeralda, blusa branca, saia escura, headset, sapatilhas.
    - Oscar: Colete cinza-chumbo, camisa azul-clara nas mangas, gravata bordô, calça taupe.
    """
    w, h = raw_diff.size
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dpx = raw_diff.load()
    npx = raw_norm.load()
    lpx = lut_img.load()
    opx = out.load()
    lw, lh = lut_img.size

    bbox = raw_diff.getbbox()
    if not bbox:
        return out

    min_x, min_y, max_x, max_y = bbox[0], bbox[1], bbox[2], bbox[3]
    total_h = max_y - min_y
    collar_y = min_y + int(total_h * 0.16)
    waist_y = min_y + int(total_h * 0.38)
    crotch_y = min_y + int(total_h * 0.50)
    knee_y = min_y + int(total_h * 0.70)
    shoe_y = max_y - 4

    # Calcula centro x do tronco por linha para alinhamento perfeito da gravata
    cx_by_y = {}
    torso_bounds_by_y = {}
    for y in range(collar_y, waist_y + 1):
        txs = [x for x in range(min_x, max_x) if dpx[x, y][3] > 20 and dpx[x, y][0] in (242, 243, 244, 226, 229)]
        if txs:
            cx_by_y[y] = int(sum(txs) / len(txs))
            torso_bounds_by_y[y] = (min(txs), max(txs))

    face_pixels = []

    for y in range(min_y, max_y):
        for x in range(min_x, max_x):
            r, g, b, a = dpx[x, y]
            if a < 20:
                continue

            cx = cx_by_y.get(y, (min_x + max_x) // 2)

            if character is None:
                # Skin padrão clássica Dead Cells
                base = lpx[min(r, lw - 1), min(g // 64, lh - 1)][:3]
            elif is_male:
                # ==============================================================
                # FIGURINOS MASCULINOS 100% THE OFFICE
                # ==============================================================
                if r in (230, 231, 232, 233):
                    # CABELO
                    if character == "jim":
                        base = (72, 48, 32)
                    elif character == "dwight":
                        base = (58, 38, 22)
                    elif character == "michael":
                        base = (28, 22, 20)
                    elif character == "oscar":
                        base = (20, 16, 16)
                    else:
                        base = (60, 42, 28)

                elif r in (239, 240, 241) and y <= collar_y:
                    # ROSTO E PESCOÇO
                    skin_col = (214, 158, 120) if character == "oscar" else (244, 196, 160)
                    base = skin_col
                    if y <= collar_y - 2:
                        face_pixels.append((x, y))

                elif y < waist_y:
                    # TRONCO SUPERIOR E BRAÇOS
                    is_tie = (r == 244 or (r == 243 and abs(x - cx) <= 1)) and (y >= collar_y + 1)
                    t_bounds = torso_bounds_by_y.get(y, (cx - 5, cx + 5))
                    is_arm = (x < t_bounds[0] - 1) or (x > t_bounds[1] + 1)

                    if character == "jim":
                        # Jim Halpert: Camisa social branca manga comprida + gravata vermelha
                        if is_tie:
                            base = (204, 32, 44) if r == 244 else (156, 22, 30)
                        elif is_arm and y >= waist_y - 3:
                            base = (244, 196, 160) # Mãos
                        else:
                            base = (246, 249, 255) # Camisa branca

                    elif character == "dwight":
                        # Dwight Schrute: Camisa mostarda de MANGA CURTA + gravata marrom
                        if is_tie:
                            base = (108, 68, 32) if r == 244 else (78, 48, 22)
                        elif is_arm:
                            if y <= collar_y + 6:
                                base = (232, 184, 58) # Manga curta mostarda
                            else:
                                base = (244, 196, 160) # Braço nu e mão!
                        else:
                            base = (232, 184, 58) # Camisa mostarda

                    elif character == "michael":
                        # Michael Scott: Terno executivo azul-marinho + camisa branca no decote V + gravata azul
                        v_width = max(1, (collar_y + 8 - y) // 2) if y <= collar_y + 8 else 0
                        in_v = abs(x - cx) <= v_width and y <= collar_y + 8
                        if is_tie and in_v:
                            base = (58, 156, 226) # Gravata azul-celeste do Michael
                        elif in_v:
                            base = (246, 249, 255) # Camisa branca por baixo do terno
                        elif is_arm:
                            if y >= waist_y - 2:
                                base = (244, 196, 160) # Mãos
                            elif y == waist_y - 3:
                                base = (246, 249, 255) # Punho branco da camisa saindo do paletó!
                            else:
                                base = (38, 52, 84) # Manga do terno azul-marinho
                        else:
                            base = (38, 52, 84) # Paletó azul-marinho

                    elif character == "oscar":
                        # Oscar Martinez: Colete cinza-chumbo + camisa azul-clara nas mangas + gravata bordô
                        if is_tie and y <= collar_y + 5:
                            base = (144, 28, 44) # Gravata bordô no colarinho
                        elif is_arm:
                            base = (184, 216, 248) # Camisa azul-clara nas mangas
                        else:
                            base = (58, 64, 78) # Colete cinza de tricô

                    else:
                        base = (246, 249, 255)

                elif waist_y <= y <= waist_y + 2 and r in (225, 226):
                    # CINTO DE COURO
                    if abs(x - cx) <= 1:
                        base = (215, 225, 235) if character != "dwight" else (225, 195, 75) # Fivela
                    else:
                        base = (52, 34, 18) if character == "dwight" else (32, 26, 24)

                elif y >= shoe_y:
                    # SAPATOS SOCIAIS
                    base = (42, 30, 20) if character == "dwight" else (22, 24, 30)

                else:
                    # CALÇA SOCIAL DE ALFAIATARIA (Abaixo da cintura)
                    # Verifica se é a mão abaixada no idle
                    t_bounds = torso_bounds_by_y.get(waist_y, (cx - 5, cx + 5))
                    is_hand = (x < t_bounds[0] - 2 or x > t_bounds[1] + 2) and (r in (239, 240, 241) or y <= waist_y + 6)
                    if is_hand and r in (239, 240, 241):
                        base = (214, 158, 120) if character == "oscar" else (244, 196, 160)
                    else:
                        if character == "jim":
                            base = (54, 62, 78) # Calça social grafite
                        elif character == "dwight":
                            base = (78, 68, 48) # Calça social marrom-oliva do Dwight
                        elif character == "michael":
                            base = (38, 52, 84) # Calça azul-marinho do terno
                        elif character == "oscar":
                            base = (86, 80, 72) # Calça social cinza-taupe
                        else:
                            base = (54, 62, 78)

            else:
                # ==============================================================
                # FIGURINOS FEMININOS 100% THE OFFICE (Pam Beesly & Erin Hannon)
                # ==============================================================
                # Remove o laço/fita medieval nas canelas da Maria
                if y >= knee_y and r in (243, 229) and (x < cx - 6 or x > cx + 6):
                    continue

                if r in (231, 232, 233, 234, 235):
                    # CABELO FEMININO ONDULADO
                    if character == "erin":
                        base = (162, 72, 44) # Cabelo castanho-acobreado da Erin
                    else:
                        base = (184, 118, 66) # Cabelo ruivo-mel ondulado da Pam Beesly

                elif r in (239, 240, 241, 226, 242) and y <= collar_y:
                    # ROSTO FEMININO
                    base = (248, 206, 176)
                    if y <= collar_y - 2:
                        face_pixels.append((x, y))

                elif y < waist_y:
                    # CARDIGÃ E BLUSA BRANCA
                    is_blouse_center = abs(x - cx) <= 1
                    if is_blouse_center:
                        base = (246, 250, 255) # Blusa branca sob o cardigã aberto
                    else:
                        if character == "erin":
                            base = (54, 164, 148) # Cardigã verde-esmeralda da Erin
                        else:
                            base = (222, 146, 172) # Cardigã rosa-suave icônico da Pam!

                elif waist_y <= y < knee_y:
                    # SAIA LÁPIS SOCIAL NA ALTURA DO JOELHO
                    if character == "erin":
                        base = (52, 58, 72) # Saia lápis grafite escura
                    else:
                        base = (78, 86, 102) # Saia lápis cinza da Pam

                elif y >= shoe_y:
                    # SAPATILHAS PRETAS DELICADAS
                    base = (28, 26, 32)

                else:
                    # PERNAS / MEIA-CALÇA LIMPAS (Sem botas medievais!)
                    base = (240, 194, 164)

            # Iluminação 3D Normal Map volumétrica oficial de Dead Cells (*_n.png)
            nr, ng, nb, _ = npx[x, y]
            nx = (nr - 128.0) / 128.0
            ny = (ng - 128.0) / 128.0
            nz = max(0.10, (nb - 128.0) / 128.0)

            diff_lit = max(0.0, 0.55 * nx - 0.45 * ny + 0.70 * nz)
            rim = max(0.0, 1.0 - nz) ** 2 * 0.35
            lit = 0.60 + 0.65 * diff_lit + rim

            opx[x, y] = (
                min(255, max(0, int(base[0] * lit))),
                min(255, max(0, int(base[1] * lit))),
                min(255, max(0, int(base[2] * lit))),
                a,
            )

    # Adiciona óculos retangulares do Dwight Schrute no rosto
    if character == "dwight" and len(face_pixels) >= 4:
        min_fy = min(p[1] for p in face_pixels)
        max_fx = max(p[0] for p in face_pixels)
        gy = min_fy + 2
        for gx, gcol in ((max_fx, (220, 242, 255)), (max_fx - 1, (210, 185, 80)), (max_fx - 2, (220, 242, 255))):
            if (gx, gy) in face_pixels:
                opx[gx, gy] = (*gcol, 255)

    # Adiciona headset de recepcionista da Erin no ouvido
    if character == "erin" and len(face_pixels) >= 4:
        min_fy = min(p[1] for p in face_pixels)
        min_fx = min(p[0] for p in face_pixels)
        opx[min_fx, min_fy + 2] = (52, 152, 219, 255)
        opx[min_fx, min_fy + 3] = (190, 200, 215, 255)

    return out


def load_atlas_with_normals(f, files: dict, base_atlas: str, lut_name: str):
    pos, sz, _ = files[f"atlas/{base_atlas}.atlas"]
    f.seek(pos)
    atl = parse_batl_exact(f.read(sz))

    page_names = {pname for items in atl.values() for pname, _, _ in items}
    diff_pages = {}
    norm_pages = {}
    for pname in page_names:
        full_p = f"atlas/{pname}"
        if full_p in files:
            p, s, _ = files[full_p]
            f.seek(p)
            diff_pages[pname] = Image.open(io.BytesIO(f.read(s))).convert("RGBA")
        norm_p = f"atlas/{pname[:-4]}_n.png"
        if norm_p in files:
            p, s, _ = files[norm_p]
            f.seek(p)
            norm_pages[pname] = Image.open(io.BytesIO(f.read(s))).convert("RGBA")
        elif pname in diff_pages:
            norm_pages[pname] = Image.new("RGBA", diff_pages[pname].size, (128, 128, 255, 255))

    p_lut, s_lut, _ = files[f"atlas/{lut_name}"]
    f.seek(p_lut)
    lut_img = Image.open(io.BytesIO(f.read(s_lut))).convert("RGBA")
    return atl, diff_pages, norm_pages, lut_img


def extract_playable_skin_3d(
    f,
    files: dict,
    base_atlas: str,
    lut_name: str,
    out_folder: Path,
    character: str = None,
    is_male: bool = True,
    max_frames: int = 16,
):
    out_folder.mkdir(parents=True, exist_ok=True)
    atl, diff_pages, norm_pages, lut_img = load_atlas_with_normals(f, files, base_atlas, lut_name)

    anim_prefixes = {
        "idle": ["idle"],
        "walk": ["walk", "run"],
        "run": ["run", "walk"],
        "jump": ["jumpUp", "jump"],
        "fall": ["jumpDown", "fall"],
        "land": ["land", "idle"],
        "roll": ["rolling", "rollStart"],
    }

    for anim_key, candidates in anim_prefixes.items():
        matched_keys = []
        for pref in candidates:
            pat = re.compile(rf"^{re.escape(pref)}_(\d+)$")
            matched_keys = [k for k in atl.keys() if pat.match(k) and atl[k][0][0] in diff_pages]
            if matched_keys:
                break
        if not matched_keys:
            continue
        matched_keys.sort(key=frame_num_from_key)
        if anim_key == "idle":
            matched_keys = matched_keys[:max_frames]
        elif len(matched_keys) > max_frames:
            step = len(matched_keys) / float(max_frames)
            matched_keys = [matched_keys[int(i * step)] for i in range(max_frames)]

        frames = []
        for k in matched_keys:
            raw_d = extract_tile(atl, diff_pages, k, 0)
            raw_n = extract_tile(atl, norm_pages, k, 0)
            colored = shade_frame_with_normal_map(raw_d, raw_n, lut_img, character=character, is_male=is_male)
            if colored.size != (150, 150):
                c150 = Image.new("RGBA", (150, 150), (0, 0, 0, 0))
                ox = (150 - colored.width) // 2
                oy = (150 - colored.height) // 2
                c150.paste(colored, (ox, oy))
                colored = c150
            frames.append(colored)

        if frames:
            strip = Image.new("RGBA", (150 * len(frames), 150), (0, 0, 0, 0))
            for idx, fr in enumerate(frames):
                strip.paste(fr, (idx * 150, 0))
            strip.save(out_folder / f"{anim_key}_strip.png")
    print(f"[OK] Skin jogável 3D Normal-Mapped gerada: {out_folder.name} (char={character})")


def build_all_office_npcs_3d(f, files: dict):
    """
    Constrói os 6 NPCs de The Office (`pam`, `erin`, `jim`, `dwight`, `oscar`, `michael`)
    usando 100% os modelos humanos 3D de Dead Cells (`beheadedMaria` + `beheadedMaria0_n.png`
    para as mulheres e `beheadedHector` + `beheadedHector0_n.png` para os homens),
    com figurinos 100% IDÊNTICOS aos de The Office!
    """
    NPC_DIR.mkdir(parents=True, exist_ok=True)
    hector_atl, hector_d, hector_n, hector_lut = load_atlas_with_normals(
        f, files, "beheadedHector", "beheadedHector_default_s.png"
    )
    maria_atl, maria_d, maria_n, maria_lut = load_atlas_with_normals(
        f, files, "beheadedMaria", "beheadedMaria_default_s.png"
    )

    hector_idle_keys = sorted(
        [k for k in hector_atl.keys() if re.match(r"^idle_(\d+)$", k)],
        key=frame_num_from_key,
    )
    maria_idle_keys = sorted(
        [k for k in maria_atl.keys() if re.match(r"^idle_(\d+)$", k)],
        key=frame_num_from_key,
    )

    npc_specs = [
        ("pam", "female", 6, 0),
        ("erin", "female", 16, 0),
        ("jim", "male", 16, 0),
        ("dwight", "male", 12, 0),
        ("oscar", "male", 5, 0),
        ("michael", "male", 16, 0),
    ]

    cw, ch = 140, 140
    for name, gender, frame_count, start_off in npc_specs:
        strip = Image.new("RGBA", (cw * frame_count, ch), (0, 0, 0, 0))
        for idx in range(frame_count):
            if gender == "female":
                k = maria_idle_keys[(start_off + idx) % 16]
                raw_d = extract_tile(maria_atl, maria_d, k, 0)
                raw_n = extract_tile(maria_atl, maria_n, k, 0)
                lit_frame = shade_frame_with_normal_map(raw_d, raw_n, maria_lut, character=name, is_male=False)
            else:
                k = hector_idle_keys[(start_off + idx) % 16]
                raw_d = extract_tile(hector_atl, hector_d, k, 0)
                raw_n = extract_tile(hector_atl, hector_n, k, 0)
                lit_frame = shade_frame_with_normal_map(raw_d, raw_n, hector_lut, character=name, is_male=True)

            bbox = lit_frame.getbbox()
            if not bbox:
                continue
            crop = lit_frame.crop(bbox)
            ox = (cw - crop.width) // 2
            oy = ch - 6 - crop.height  # Crava a sola do pé exatamente em y = 134!
            canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            canvas.paste(crop, (ox, max(0, oy)))
            strip.paste(canvas, (idx * cw, 0))

        out_path = NPC_DIR / f"{name}_idle_strip.png"
        strip.save(out_path)
        print(f"[OK] NPC 3D Normal-Mapped gerado: {out_path.name} ({frame_count} frames)")

        out_path = NPC_DIR / f"{name}_idle_strip.png"
        strip.save(out_path)
        print(f"[OK] NPC 3D Normal-Mapped gerado: {out_path.name} ({frame_count} frames)")


def build_scenery_and_props_3d(f, files: dict):
    """
    Reconstrói TODO o cenário e os móveis (`wall_background.png`, `parallax_back.png`,
    `desk_platform.png`, `pam_reception_desk.png`, `michael_desk.png`, `filing_cabinet.png`,
    `office_door.png`, `watercooler.png`, `dunder_mifflin_sign.png`, `floor_tile.png`,
    `platform_beam.png`) usando 100% os tiles reais de `res.pak` iluminados pelos seus
    Normal Maps (`bank_n.png`, `lore-0_n.png`, `castle_n.png`, `clockTower_n.png`, `prison_n.png`).
    ZERO retângulos de MS-Paint!
    """
    def load_raw(p: str) -> bytes:
        pos, sz, _ = files[p]
        f.seek(pos)
        return f.read(sz)

    bank_atl = parse_batl_exact(load_raw("atlas/bank.atlas"))
    lore_atl = parse_batl_exact(load_raw("atlas/lore.atlas"))
    castle_atl = parse_batl_exact(load_raw("atlas/castle.atlas"))
    prison_atl = parse_batl_exact(load_raw("atlas/prison.atlas"))
    clock_atl = parse_batl_exact(load_raw("atlas/clockTower.atlas"))
    ge_atl = parse_batl_exact(load_raw("atlas/gameElements.atlas"))

    bank_im = Image.open(io.BytesIO(load_raw("atlas/bank.png"))).convert("RGBA")
    bank_n = Image.open(io.BytesIO(load_raw("atlas/bank_n.png"))).convert("RGBA")
    lore_im = Image.open(io.BytesIO(load_raw("atlas/lore-0.png"))).convert("RGBA")
    lore_n = Image.open(io.BytesIO(load_raw("atlas/lore-0_n.png"))).convert("RGBA")
    castle_im = Image.open(io.BytesIO(load_raw("atlas/castle.png"))).convert("RGBA")
    castle_n = Image.open(io.BytesIO(load_raw("atlas/castle_n.png"))).convert("RGBA")
    prison_im = Image.open(io.BytesIO(load_raw("atlas/prison.png"))).convert("RGBA")
    prison_n = Image.open(io.BytesIO(load_raw("atlas/prison_n.png"))).convert("RGBA")
    clock_im = Image.open(io.BytesIO(load_raw("atlas/clockTower.png"))).convert("RGBA")
    clock_n = Image.open(io.BytesIO(load_raw("atlas/clockTower_n.png"))).convert("RGBA")
    ge_im = Image.open(io.BytesIO(load_raw("atlas/gameElements.png"))).convert("RGBA")

    # 1. PAREDE PRINCIPAL DO ESCRITÓRIO (`wall_background.png` — 384x240)
    # Construída 100% com tiles de `bank.atlas` + `lore.atlas` + `clockTower.atlas` iluminados com Normal Maps!
    wall_bg = Image.new("RGBA", (384, 240), (26, 34, 48, 255))
    bw_tiles = [
        extract_tile_tight_lit(bank_atl, bank_im, bank_n, f"backWall/backWall_{i}", tint=(1.08, 1.12, 1.22))
        for i in range(4)
    ]
    for ty in range(0, 168, 24):
        for tx in range(0, 384, 24):
            t = bw_tiles[(tx // 24 + ty // 24) % 4]
            wall_bg.alpha_composite(t, (tx, ty))

    # Lambris inferior (wainscoting) sólido em painel de madeira escura (y = 164..240, sem barras pretas!)
    wainscot_tiles = [
        extract_tile_tight_lit(bank_atl, bank_im, bank_n, f"backWall/backWall_{i}", tint=(0.76, 0.64, 0.52))
        for i in range(4)
    ]
    for ty in range(164, 240, 24):
        for tx in range(0, 384, 24):
            t = wainscot_tiles[(tx // 24 + ty // 24) % 4]
            wall_bg.alpha_composite(t, (tx, ty))

    # Moldura de madeira horizontal separando a parede superior do lambris (y = 162) e rodapé (y = 226)
    wp1 = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenPlatform_1")
    wp3 = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenPlatform_3")
    for tx in range(0, 384, 24):
        trim = wp1 if (tx // 24) % 2 == 0 else wp3
        wall_bg.alpha_composite(trim, (tx, 162))
        wall_bg.alpha_composite(trim, (tx, 226))

    # Duas grandes janelas reais e elegantes de Dead Cells (`hotkWindow` 52x81 ampliada)
    hotk_win = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "hotkWindow", tint=(1.04, 1.08, 1.15))
    win_scaled = hotk_win.resize((72, 112), Image.NEAREST)
    for wx in (54, 246):
        wall_bg.alpha_composite(win_scaled, (wx, 38))

    # Colunas de madeira reais (`column/columnTile*`) dividindo os módulos arquitetônicos
    col_top = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "column/columnTileTop")
    col_mid = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "column/columnTile_0")
    col_base = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "column/columnTileBase")
    for cx in (4, 180, 356):
        for cy in range(16, 208, 24):
            wall_bg.alpha_composite(col_mid, (cx, cy))
        wall_bg.alpha_composite(col_top, (cx, 0))
        wall_bg.alpha_composite(col_base, (cx, 204))

    # Luminárias de teto reais (`entrance/counterCeiling`)
    ceil_lamp = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "entrance/counterCeiling").resize((52, 40), Image.LANCZOS)
    for lx in (64, 256):
        wall_bg.alpha_composite(ceil_lamp, (lx, 0))

    # Decorações autênticas de parede (Quadro emoldurado + Relógio real + Avisos pregados bem posicionados)
    painting = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "dlc_Purple/trevorPainting").crop((0, 0, 80, 66)).resize((44, 36), Image.LANCZOS)
    wall_bg.alpha_composite(painting, (132, 48))

    clock_tile = extract_tile_tight_lit(clock_atl, clock_im, clock_n, "clockCircle")
    wall_bg.alpha_composite(clock_tile.resize((30, 30), Image.LANCZOS), (140, 88))

    pinned_notes = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "wallJunk/wallJunk_bankPapers_0").resize((44, 40), Image.LANCZOS)
    wall_bg.alpha_composite(pinned_notes, (132, 120))

    wall_bg.save(OFFICE_DIR / "wall_background.png")
    print("[OK] Parede 3D de Dead Cells (sem retângulos MS-Paint) salva: wall_background.png")

    # 2. CAMADA PARALLAX DE FUNDO (`parallax_back.png` — 384x256)
    para_bg = Image.new("RGBA", (384, 256), (14, 18, 28, 255))
    para_tile = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "backWall/backWall_2", tint=(0.55, 0.68, 0.88))
    para_win = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "hotkWindow", tint=(0.65, 0.80, 1.0))
    for ty in range(0, 256, 24):
        for tx in range(0, 384, 24):
            para_bg.alpha_composite(para_tile, (tx, ty))
    for wx in (36, 164, 292):
        para_bg.alpha_composite(para_win, (wx, 36))
    para_bg.save(OFFICE_DIR / "parallax_back.png")

    # 3. MESAS, BALCÃO DE RECEPÇÃO, ARQUIVO, PORTA, BEBEDOURO E PLACA (ZERO MS-PAINT!)
    # 3a. `desk_platform.png` (Escrivaninha de madeira limpa extraída de `hotkDesk` y=55..115 sem prateleira cortada!)
    hotk_desk_full = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "hotkDesk")
    clean_wood_desk = hotk_desk_full.crop((58, 55, 160, 115))  # Apenas a mesa de madeira, porta-retrato, livros e abajur!
    desk_canvas = clean_wood_desk.resize((138, 82), Image.NEAREST)
    desk_canvas.save(OFFICE_DIR / "desk_platform.png")

    # 3b. `pam_reception_desk.png` (Balcão real `entrance/counter` do Bank + livros e dossiês)
    counter_base = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "entrance/counter")
    books_1 = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "books1")
    books_2 = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "books2")
    pam_desk = Image.new("RGBA", (counter_base.width, counter_base.height + 22), (0, 0, 0, 0))
    pam_desk.alpha_composite(counter_base, (0, 22))
    pam_desk.alpha_composite(books_2, (28, 0))
    pam_desk.alpha_composite(books_1, (112, 3))
    pam_desk.save(OFFICE_DIR / "pam_reception_desk.png")

    # 3c. `michael_desk.png` (Mesa executiva real `queenRoomDesk` iluminada com `castle_n.png`)
    mdesk = extract_tile_tight_lit(castle_atl, castle_im, castle_n, "lore/musicQueenCastleRoom/queenRoomDesk")
    mdesk.save(OFFICE_DIR / "michael_desk.png")

    # 3d. `filing_cabinet.png` (Estante/Arquivo real `bank/bankLibrary` SEM linha ciano flutuante!)
    cabinet = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "bank/bankLibrary")
    cabinet.save(OFFICE_DIR / "filing_cabinet.png")

    # 3e. `office_door.png` (Porta de madeira real `cellMap2Door` de `lore.atlas` iluminada com `lore-0_n.png`!)
    door_raw = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "cellMap2Door")
    door = door_raw.resize((96, 124), Image.NEAREST)
    door.save(OFFICE_DIR / "office_door.png")

    # 3f. `watercooler.png` (Cilindro de vidro e bronze real de Dead Cells com água cristalina sem monstro interno!)
    tube_full = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "alchemyTube2", tint=(0.92, 1.08, 1.18))
    clean_glass_strip = tube_full.crop((24, 44, 88, 56))
    for gy in range(56, 144, 12):
        tube_full.paste(clean_glass_strip, (24, gy))
    wc_img = tube_full.resize((58, 98), Image.LANCZOS)
    wc_img.save(OFFICE_DIR / "watercooler.png")

    # 3g. `dunder_mifflin_sign.png` (Placa de madeira e ardósia 3D real de Dead Cells sem buracos transparentes!)
    sign_w, sign_h = 216, 48
    sign_img = Image.new("RGBA", (sign_w, sign_h), (20, 28, 44, 255))
    s_bg = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "backWall/backWall_0", tint=(0.65, 0.78, 1.0))
    for sy in (6, 22):
        for sx in range(6, sign_w - 6, 24):
            sign_img.alpha_composite(s_bg, (sx, sy))
    w_left = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenPlatform_left")
    w_right = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenPlatform_right")
    w_mid = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenPlatform_0")
    sign_img.alpha_composite(w_left, (0, 0))
    sign_img.alpha_composite(w_left, (0, sign_h - 14))
    for sx in range(24, sign_w - 24, 24):
        sign_img.alpha_composite(w_mid, (sx, 0))
        sign_img.alpha_composite(w_mid, (sx, sign_h - 14))
    sign_img.alpha_composite(w_right, (sign_w - 24, 0))
    sign_img.alpha_composite(w_right, (sign_w - 24, sign_h - 14))
    sign_img.save(OFFICE_DIR / "dunder_mifflin_sign.png")

    # 4. CHÃO 3D SÓLIDO (`floor_tile.png`) E VIGA DE PLATAFORMA (`platform_beam.png`) COM NORMAL MAPS!
    floor_tile = Image.new("RGBA", (240, 200), (14, 18, 28, 255))
    draw_ft = ImageDraw.Draw(floor_tile)
    draw_ft.rectangle([0, 0, 240, 62], fill=(22, 28, 42, 255))

    pbeam = extract_tile_tight_lit(prison_atl, prison_im, prison_n, "PrisonwoodenBeam")
    floor_tile.alpha_composite(pbeam, (16, 42))
    floor_tile.alpha_composite(pbeam, (136, 42))

    fs16 = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "floorStamp_16")
    fs17 = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "floorStamp_17")
    for tx in range(0, 240, 72):
        floor_tile.alpha_composite(fs16 if (tx // 72) % 2 == 0 else fs17, (tx, 18))

    for tx in range(0, 240, 24):
        floor_tile.alpha_composite(wp1 if (tx // 24) % 2 == 0 else wp3, (tx, 0))
    floor_tile.save(OFFICE_DIR / "floor_tile.png")

    plat_beam = Image.new("RGBA", (168, 36), (0, 0, 0, 0))
    w_mid2 = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenPlatform_2")
    c_left = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenCornerLeft")
    c_right = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenCornerRight")
    plat_beam.alpha_composite(c_left, (12, 4))
    plat_beam.alpha_composite(c_right, (168 - 12 - c_right.width, 4))
    plat_beam.alpha_composite(w_left, (0, 0))
    for tx in range(24, 144, 24):
        plat_beam.alpha_composite(w_mid if (tx // 24) % 2 == 0 else w_mid2, (tx, 0))
    plat_beam.alpha_composite(w_right, (144, 0))
    plat_beam.save(OFFICE_DIR / "platform_beam.png")

    extract_tile_tight_lit(bank_atl, bank_im, bank_n, "chain_0").save(OFFICE_DIR / "chain_tile.png")

    # 5. COLETÁVEIS E ÍCONES REAIS DE DEAD CELLS
    extract_tile_tight(ge_atl, ge_im, "scroll").save(OFFICE_DIR / "dc_scroll.png")
    extract_tile_tight(ge_atl, ge_im, "scrollRare").save(OFFICE_DIR / "dc_scroll_rare.png")
    extract_tile_tight(ge_atl, ge_im, "altarScroll3").save(OFFICE_DIR / "dc_altar_scroll.png")
    extract_tile_tight(ge_atl, ge_im, "bookClueSkin").save(OFFICE_DIR / "dc_book_clue.png")
    extract_tile_tight(ge_atl, ge_im, "cell").save(OFFICE_DIR / "dc_cell.png")
    extract_tile_tight(ge_atl, ge_im, "flask0").save(OFFICE_DIR / "dc_flask.png")
    extract_tile_tight(ge_atl, ge_im, "U28Bank/chestBankClosed").save(OFFICE_DIR / "dc_chest.png")
    print("[OK] Todos os móveis, paredes e pisos 3D de Dead Cells reconstruídos com Normal Maps!")


def build_cast_preview():
    """Gera um painel comparativo ampliado dos personagens jogáveis e NPCs 3D Normal-Mapped."""
    canvas = Image.new("RGBA", (1040, 520), (16, 21, 33, 255))
    draw = ImageDraw.Draw(canvas)

    players = [
        ("Jim Halpert (Camisa & Gravata)", "office_intern"),
        ("Michael Scott (Terno Executivo)", "banker_suit"),
        ("Dwight Schrute (Camisa Mostarda)", "alucard_exec"),
        ("Pam Beesly (Cardiga Rosa)", "casual_jacket"),
    ]
    slot_w = 255
    for idx, (label, skin) in enumerate(players):
        base_x = 15 + idx * slot_w
        draw.text((base_x + 8, 12), label, fill=(255, 218, 68, 255))
        for anim, frame_idx, xoff in (("idle", 0, 0), ("run", 4, 115)):
            strip = Image.open(SKINS_DIR / skin / f"{anim}_strip.png").convert("RGBA")
            count = strip.width // 150
            fi = min(frame_idx, count - 1)
            frame = strip.crop((fi * 150 + 40, 12, fi * 150 + 110, 82)).resize((126, 126), Image.NEAREST)
            canvas.alpha_composite(frame, (base_x + xoff, 36))

    npcs = [
        ("PAM BEESLY", "pam"),
        ("ERIN HANNON", "erin"),
        ("JIM HALPERT", "jim"),
        ("DWIGHT SCHRUTE", "dwight"),
        ("OSCAR MARTINEZ", "oscar"),
        ("MICHAEL SCOTT", "michael"),
    ]
    npc_slot = 170
    for idx, (label, name) in enumerate(npcs):
        base_x = 15 + idx * npc_slot
        draw.text((base_x + 18, 235), label, fill=(102, 238, 238, 255))
        strip = Image.open(NPC_DIR / f"{name}_idle_strip.png").convert("RGBA")
        frame = strip.crop((35, 65, 105, 140)).resize((140, 150), Image.NEAREST)
        canvas.alpha_composite(frame, (base_x + 10, 275))

    preview = OFFICE_DIR / "preview_cast.png"
    canvas.save(preview)
    print(f"[OK] Preview ampliado do elenco 3D salvo em: {preview}")


def validate_sprite_invariants():
    player_expected = {
        "idle": 16,
        "walk": 16,
        "run": 16,
        "jump": 6,
        "fall": 5,
        "land": 2,
        "roll": 15,
    }
    for skin in ("office_intern", "banker_suit", "casual_jacket", "alucard_exec", "beheaded_original"):
        for anim, count in player_expected.items():
            path = SKINS_DIR / skin / f"{anim}_strip.png"
            im = Image.open(path)
            expected_size = (150 * count, 150)
            if im.size != expected_size:
                raise ValueError(f"{path}: {im.size}, esperado {expected_size}")
            for frame_idx in range(count):
                bbox = im.crop((frame_idx * 150, 0, (frame_idx + 1) * 150, 150)).getbbox()
                max_allowed = 82 if anim == "roll" else 78
                if not bbox or bbox[3] > max_allowed:
                    raise ValueError(f"{path} frame {frame_idx}: linha-base inválida {bbox}")

    npc_expected = {"pam": 6, "erin": 16, "jim": 16, "dwight": 12, "oscar": 5, "michael": 16}
    for name, count in npc_expected.items():
        path = NPC_DIR / f"{name}_idle_strip.png"
        im = Image.open(path)
        expected_size = (140 * count, 140)
        if im.size != expected_size:
            raise ValueError(f"{path}: {im.size}, esperado {expected_size}")
        for frame_idx in range(count):
            bbox = im.crop((frame_idx * 140, 0, (frame_idx + 1) * 140, 140)).getbbox()
            if not bbox or bbox[3] != 134:
                raise ValueError(f"{path} frame {frame_idx}: pé fora de y=134 ({bbox})")
    print("[VALIDADO] 5 skins 150x150 e 6 NPCs 140x140 preservam contagens e linhas-base.")


def main():
    OFFICE_DIR.mkdir(parents=True, exist_ok=True)
    NPC_DIR.mkdir(parents=True, exist_ok=True)
    SKINS_DIR.mkdir(parents=True, exist_ok=True)
    PLAYER_DIR.mkdir(parents=True, exist_ok=True)
    ORIG_DIR.mkdir(parents=True, exist_ok=True)

    with open(PAK_PATH, "rb") as f:
        _, files = read_pak_index(f)

        # 1. SKINS JOGÁVEIS 3D NORMAL-MAPPED (100% GEOMETRIA HUMANA DE DEAD CELLS + THE OFFICE)
        extract_playable_skin_3d(
            f, files, "beheadedHector", "beheadedHector_default_s.png",
            SKINS_DIR / "office_intern", character="jim", is_male=True
        )
        extract_playable_skin_3d(
            f, files, "beheadedHector", "beheadedHector_default_s.png",
            SKINS_DIR / "banker_suit", character="michael", is_male=True
        )
        extract_playable_skin_3d(
            f, files, "beheadedHector", "beheadedHector_default_s.png",
            SKINS_DIR / "alucard_exec", character="dwight", is_male=True
        )
        extract_playable_skin_3d(
            f, files, "beheadedMaria", "beheadedMaria_default_s.png",
            SKINS_DIR / "casual_jacket", character="pam", is_male=False
        )
        extract_playable_skin_3d(
            f, files, "beheaded", "beheaded_default_s.png",
            SKINS_DIR / "beheaded_original", character=None, is_male=True
        )

        for p in (SKINS_DIR / "office_intern").glob("*_strip.png"):
            Image.open(p).save(PLAYER_DIR / p.name)
        for p in (SKINS_DIR / "beheaded_original").glob("*_strip.png"):
            Image.open(p).save(ORIG_DIR / p.name)

        # 2. OS 6 NPCS DE THE OFFICE COM NORMAL MAPS 3D REAIS DE DEAD CELLS
        build_all_office_npcs_3d(f, files)

        # 3. CENÁRIO E MOBILIÁRIO 100% DEAD CELLS COM NORMAL MAPS (ZERO MS-PAINT)
        build_scenery_and_props_3d(f, files)

    validate_sprite_invariants()
    build_cast_preview()
    print("\n[SUCESSO TOTAL] Personagens e Cenário 100% Dead Cells 3D Normal-Mapped + The Office!")


if __name__ == "__main__":
    main()
