#!/usr/bin/env python3
"""
Extrai as animações reais do protagonista (beheaded) e dados físicos (data.cdb)
diretamente do res.pak do Dead Cells, e gera:
1) Os quadros originais do Dead Cells (assets/sprites/beheaded_original/)
2) Os quadros com LUT "Estagiário The Office" (camisa social branca, calça social escura, gravata vermelha)
   em assets/sprites/player/ (e spritesheets horizontais prontos para Godot e Web)
3) O cenário pixel-art modular inspirado na Dunder Mifflin (The Office) em assets/sprites/office/
"""
import io
import json
import os
import struct
from pathlib import Path
from PIL import Image, ImageDraw

_STEAM_PAK = r"C:\Program Files (x86)\Steam\steamapps\common\Dead Cells\res.pak"
PAK_PATH = os.environ.get("DC_PAK") or (
    _STEAM_PAK if os.path.exists(_STEAM_PAK)
    else "/home/samuel/Downloads/Dead.Cells.Gamdie.com/Dead Cells/res.pak")
PROJECT_ROOT = Path(__file__).resolve().parents[1]

def read_pak_index(f):
    magic = f.read(3)
    assert magic == b"PAK", f"Magic inválido: {magic}"
    version = struct.unpack("<B", f.read(1))[0]
    header_size, data_size = struct.unpack("<ii", f.read(8))
    if version >= 1:
        f.read(64)
    files = {}
    def read_entry(prefix=""):
        name_len_b = f.read(1)
        if not name_len_b:
            return
        name_len = name_len_b[0]
        name = f.read(name_len).decode("utf-8", errors="replace") if name_len > 0 else ""
        full_path = f"{prefix}/{name}".strip("/") if prefix or name else ""
        flags = f.read(1)[0]
        if flags & 1:
            count = struct.unpack("<i", f.read(4))[0]
            for _ in range(count):
                read_entry(full_path)
        else:
            pos = header_size + (struct.unpack("<q", f.read(8))[0] if (flags & 2) else struct.unpack("<i", f.read(4))[0])
            size, checksum = struct.unpack("<ii", f.read(8))
            files[full_path] = (pos, size, checksum)
    read_entry()
    return header_size, files

def apply_office_lut(crop_img, lut_img):
    """
    Converte o mapa indexado R/G do Dead Cells em duas versões:
    - original_img: usando a paleta original beheaded_default_s.png
    - office_img: remapeando as zonas do corpo do Beheaded para visual "The Office Intern"
      (camisa social branca/azul-clara, calça social cinza-carvão, gravata vermelha, cabelo escuro)
    """
    w, h = crop_img.size
    orig = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    office = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    orig_px = orig.load()
    off_px = office.load()
    src_px = crop_img.load()
    lut_px = lut_img.load()
    lut_w, lut_h = lut_img.size

    for y in range(h):
        rel_y = y / max(1, h)
        for x in range(w):
            r, g, b, a = src_px[x, y]
            if a == 0:
                continue
            row = min(g // 64, lut_h - 1)
            col = min(r, lut_w - 1)
            pr, pg, pb, pa = lut_px[col, row]
            orig_px[x, y] = (pr, pg, pb, a)

            # Luminância base do pixel original para preservar todo o sombreamento pixel-art
            lum = (0.299 * pr + 0.587 * pg + 0.114 * pb) / 255.0
            # Detecta zonas quentes/brilhantes (chama/olhos/cachecol no original) -> gravata vermelha / detalhes
            is_warm = (pr > pg + 35 and pr > 100)
            is_cyan_glow = (pb > pr + 40 and pg > pr + 20)

            if is_warm:
                # Gravata vermelha Dunder Mifflin / detalhe executivo
                nr = int(min(255, 150 + lum * 105))
                ng = int(min(255, 22 + lum * 35))
                nb = int(min(255, 30 + lum * 35))
            elif is_cyan_glow or rel_y < 0.30:
                # Cabeça / cabelo / rosto de estagiário
                if lum > 0.55:
                    # Tom de pele iluminado
                    nr = int(min(255, 215 + (lum - 0.5) * 80))
                    ng = int(min(255, 172 + (lum - 0.5) * 70))
                    nb = int(min(255, 140 + (lum - 0.5) * 60))
                else:
                    # Cabelo castanho-escuro / contorno
                    nr = int(max(20, 48 * (lum * 1.8)))
                    ng = int(max(16, 36 * (lum * 1.8)))
                    nb = int(max(14, 30 * (lum * 1.8)))
            elif rel_y < 0.62:
                # Tronco: Camisa social branca/azul-gelo de escritório
                shade = 0.55 + 0.45 * lum
                nr = int(min(255, 232 * shade))
                ng = int(min(255, 238 * shade))
                nb = int(min(255, 248 * shade))
            else:
                # Pernas/Calça social preta/grafite e sapatos
                shade = 0.22 + 0.35 * lum
                nr = int(min(255, 75 * shade))
                ng = int(min(255, 82 * shade))
                nb = int(min(255, 96 * shade))

            off_px[x, y] = (nr, ng, nb, a)
    return orig, office

def parse_batl_and_extract(f, files):
    pos_atl, size_atl, _ = files["atlas/beheaded.atlas"]
    f.seek(pos_atl)
    atlas_data = f.read(size_atl)

    # Carrega todas as páginas de textura beheaded0.png, beheaded1.png, beheaded2.png
    pages = {}
    for page_name in ["beheaded0.png", "beheaded1.png", "beheaded2.png"]:
        full_key = f"atlas/{page_name}"
        if full_key in files:
            p, s, _ = files[full_key]
            f.seek(p)
            pages[page_name] = Image.open(io.BytesIO(f.read(s))).convert("RGBA")

    p_lut, s_lut, _ = files["atlas/beheaded_default_s.png"]
    f.seek(p_lut)
    lut_img = Image.open(io.BytesIO(f.read(s_lut))).convert("RGBA")

    wanted = {
        "idle": ["idle"],
        "walk": ["walk"],
        "run": ["run"],
        "jump": ["jumpUp", "jump"],
        "fall": ["jumpDown", "fall"],
        "land": ["land"],
        "roll": ["rolling", "rollStart"],
        "attack": ["atkKick", "punchA", "swordA"]
    }
    collected = {k: [] for k in wanted}

    s = io.BytesIO(atlas_data)
    current_tex = None
    while s.tell() < len(atlas_data):
        if atlas_data[s.tell():s.tell()+4] == b"BATL":
            s.read(4)
            tlen = s.read(1)[0]
            current_tex = s.read(tlen).decode("utf-8", errors="replace")
            continue
        len_b = s.read(1)
        if not len_b:
            break
        nlen = len_b[0]
        if nlen == 0:
            # Fim do bloco BATL atual; próximo pode ser outro BATL
            continue
        if len(atlas_data) - s.tell() < nlen + 18:
            break
        name = s.read(nlen).decode("utf-8", errors="replace")
        frame_idx = struct.unpack("<H", s.read(2))[0]
        x, y, w, h, dx, dy, ow, oh = struct.unpack("<HHHHHHHH", s.read(16))
        base = name.split("_")[0] if "_" in name else name
        for target_key, prefixes in wanted.items():
            if base in prefixes and current_tex in pages:
                collected[target_key].append((frame_idx, current_tex, (x, y, w, h, dx, dy, ow, oh), name))

    orig_root = PROJECT_ROOT / "assets" / "sprites" / "beheaded_original"
    player_root = PROJECT_ROOT / "assets" / "sprites" / "player"
    orig_root.mkdir(parents=True, exist_ok=True)
    player_root.mkdir(parents=True, exist_ok=True)

    manifest = {}
    for anim_key, items in collected.items():
        if not items:
            continue
        # Se houver múltiplos prefixos, pega o primeiro prefixo que tiver quadros
        first_base = items[0][3].split("_")[0]
        filtered = [it for it in items if it[3].split("_")[0] == first_base]
        filtered.sort(key=lambda x: x[0])
        # Limita a no máx 16 frames por animação para manter leve
        filtered = filtered[:16]

        (orig_root / anim_key).mkdir(parents=True, exist_ok=True)
        (player_root / anim_key).mkdir(parents=True, exist_ok=True)

        frames_office = []
        frames_orig = []
        for idx, (_, tex_name, (x, y, w, h, dx, dy, ow, oh), raw_name) in enumerate(filtered):
            tex_img = pages[tex_name]
            crop = tex_img.crop((x, y, x + w, y + h))
            orig_crop, off_crop = apply_office_lut(crop, lut_img)

            canvas_orig = Image.new("RGBA", (ow, oh), (0, 0, 0, 0))
            canvas_orig.paste(orig_crop, (dx, dy))
            canvas_orig.save(orig_root / anim_key / f"{anim_key}_{idx:02d}.png")
            frames_orig.append(canvas_orig)

            canvas_off = Image.new("RGBA", (ow, oh), (0, 0, 0, 0))
            canvas_off.paste(off_crop, (dx, dy))
            canvas_off.save(player_root / anim_key / f"{anim_key}_{idx:02d}.png")
            frames_office.append(canvas_off)

        # Salva também uma tira horizontal (spritesheet) para facilitar edição/visualização e uso Web/Godot
        if frames_office:
            fw, fh = frames_office[0].size
            sheet = Image.new("RGBA", (fw * len(frames_office), fh), (0, 0, 0, 0))
            sheet_orig = Image.new("RGBA", (fw * len(frames_orig), fh), (0, 0, 0, 0))
            for i, fr in enumerate(frames_office):
                sheet.paste(fr, (i * fw, 0))
                sheet_orig.paste(frames_orig[i], (i * fw, 0))
            sheet.save(player_root / f"{anim_key}_strip.png")
            sheet_orig.save(orig_root / f"{anim_key}_strip.png")
            manifest[anim_key] = {
                "frame_count": len(frames_office),
                "frame_width": fw,
                "frame_height": fh,
                "strip": f"assets/sprites/player/{anim_key}_strip.png",
                "original_strip": f"assets/sprites/beheaded_original/{anim_key}_strip.png",
                "source_anim": first_base,
            }
            print(f"[OK] Animação '{anim_key}' (fonte Dead Cells: {first_base}): {len(frames_office)} frames ({fw}x{fh})")

    return manifest

def generate_the_office_assets():
    """
    Gera tiles e elementos modulares do cenário 'The Office (Dunder Mifflin Scranton)'
    em PNGs separados na pasta assets/sprites/office/, prontos para o usuário editar.
    """
    office_dir = PROJECT_ROOT / "assets" / "sprites" / "office"
    office_dir.mkdir(parents=True, exist_ok=True)

    # 1. Background repetível de parede do escritório Dunder Mifflin (com persianas e rodapé)
    bg = Image.new("RGBA", (320, 180), (218, 212, 198, 255))
    d = ImageDraw.Draw(bg)
    # Faixa superior e teto acústico de escritório
    d.rectangle([0, 0, 320, 22], fill=(182, 180, 172, 255))
    for x in range(0, 320, 32):
        d.line([(x, 0), (x, 22)], fill=(160, 158, 150, 255), width=1)
        # Luminárias fluorescentes
        if (x // 32) % 2 == 0:
            d.rectangle([x + 4, 4, x + 28, 12], fill=(246, 250, 255, 255), outline=(130, 135, 140, 255))
    # Janelas com persianas brancas típicas da Dunder Mifflin Scranton
    for wx in [28, 130, 232]:
        d.rectangle([wx, 34, wx + 64, 114], fill=(165, 198, 228, 255), outline=(110, 98, 82, 255), width=2)
        # Persianas horizontais
        for by in range(38, 112, 5):
            d.line([(wx + 2, by), (wx + 62, by)], fill=(242, 242, 238, 255), width=2)
        # Cordão da persiana
        d.line([(wx + 56, 36), (wx + 56, 95)], fill=(200, 195, 185, 255), width=1)
    # Painel de madeira inferior (wainscoting) e rodapé
    d.rectangle([0, 138, 320, 160], fill=(176, 156, 128, 255))
    d.line([(0, 138), (320, 138)], fill=(125, 105, 80, 255), width=2)
    # Carpete comercial cinza-azulado da Dunder Mifflin
    d.rectangle([0, 160, 320, 180], fill=(92, 98, 108, 255))
    d.line([(0, 160), (320, 160)], fill=(60, 64, 72, 255), width=2)
    bg.save(office_dir / "wall_background.png")

    # 2. Mesa de escritório (plataforma atravessável igual às plataformas do Dead Cells)
    desk = Image.new("RGBA", (96, 48), (0, 0, 0, 0))
    dd = ImageDraw.Draw(desk)
    # Tampo de madeira
    dd.rectangle([0, 14, 95, 20], fill=(168, 122, 76, 255), outline=(92, 62, 34, 255))
    # Gaveteiro e pés metálicos
    dd.rectangle([4, 20, 10, 47], fill=(110, 114, 120, 255))
    dd.rectangle([60, 20, 91, 47], fill=(138, 142, 148, 255), outline=(80, 84, 90, 255))
    dd.rectangle([63, 23, 88, 32], fill=(124, 128, 134, 255), outline=(90, 94, 100, 255))
    dd.rectangle([63, 35, 88, 44], fill=(124, 128, 134, 255), outline=(90, 94, 100, 255))
    # Monitor Dell/comp de escritório + teclado + pilha de papel Dunder Mifflin
    dd.rectangle([18, 0, 42, 12], fill=(50, 54, 62, 255), outline=(25, 28, 32, 255))
    dd.rectangle([20, 2, 40, 10], fill=(98, 168, 224, 255))
    dd.rectangle([28, 12, 32, 14], fill=(80, 84, 90, 255))
    # Pilha de papel branco
    dd.rectangle([50, 8, 66, 14], fill=(248, 248, 245, 255), outline=(180, 180, 175, 255))
    desk.save(office_dir / "desk_platform.png")

    # 3. Armário de Arquivo Alto (plataforma alta para parkour corporativo)
    cab = Image.new("RGBA", (48, 80), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cab)
    cd.rectangle([2, 0, 45, 79], fill=(142, 148, 152, 255), outline=(72, 76, 82, 255), width=2)
    for gy in [4, 28, 52]:
        cd.rectangle([6, gy, 41, gy + 20], fill=(156, 162, 166, 255), outline=(96, 100, 106, 255))
        cd.rectangle([19, gy + 4, 28, gy + 8], fill=(235, 235, 225, 255))
        cd.rectangle([20, gy + 11, 27, gy + 14], fill=(90, 94, 98, 255))
    cab.save(office_dir / "filing_cabinet.png")

    # 4. Bebedouro (Watercooler — ponto de checkpoint/fofoca/cura igual à fonte de cura do Dead Cells)
    wc = Image.new("RGBA", (32, 64), (0, 0, 0, 0))
    wd = ImageDraw.Draw(wc)
    # Galão azul
    wd.rounded_rectangle([6, 2, 25, 26], radius=5, fill=(110, 195, 245, 220), outline=(55, 130, 185, 255), width=2)
    wd.rectangle([12, 26, 19, 30], fill=(80, 150, 205, 255))
    # Corpo branco
    wd.rectangle([4, 30, 27, 63], fill=(238, 236, 230, 255), outline=(140, 138, 132, 255), width=2)
    wd.rectangle([9, 36, 13, 42], fill=(220, 60, 60, 255)) # torneira quente
    wd.rectangle([18, 36, 22, 42], fill=(60, 130, 220, 255)) # torneira fria
    wc.save(office_dir / "watercooler.png")

    # 5. Placa Dunder Mifflin Paper Company
    sign = Image.new("RGBA", (140, 36), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sign)
    sd.rounded_rectangle([0, 0, 139, 35], radius=4, fill=(28, 52, 94, 255), outline=(215, 220, 230, 255), width=2)
    sd.text((12, 6), "DUNDER MIFFLIN", fill=(255, 255, 255, 255))
    sd.text((22, 20), "PAPER COMPANY", fill=(185, 205, 235, 255))
    sign.save(office_dir / "dunder_mifflin_sign.png")

    # 6. Grampeador na Gelatina (Item colecionável / Easter egg do Jim & Dwight)
    jelly = Image.new("RGBA", (28, 24), (0, 0, 0, 0))
    jd = ImageDraw.Draw(jelly)
    # Pratinho
    jd.ellipse([2, 18, 26, 23], fill=(220, 225, 230, 255), outline=(140, 145, 150, 255))
    # Grampeador preto dentro
    jd.rectangle([8, 11, 20, 17], fill=(40, 42, 46, 255))
    # Domo de gelatina amarela/laranja translúcida
    jd.pieslice([3, 3, 25, 32], 180, 360, fill=(245, 185, 35, 175), outline=(215, 140, 15, 255))
    jelly.save(office_dir / "jelly_stapler.png")

    # 7. Caneca "World's Best Boss" / Café Expresso (Boost de velocidade estilo Speed Combo do Dead Cells)
    mug = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    md = ImageDraw.Draw(mug)
    md.rectangle([4, 6, 17, 21], fill=(245, 245, 242, 255), outline=(110, 110, 115, 255), width=1)
    md.arc([14, 8, 22, 18], 270, 90, fill=(110, 110, 115, 255), width=2)
    md.rectangle([6, 11, 15, 16], fill=(35, 75, 145, 255))
    mug.save(office_dir / "worlds_best_boss_mug.png")

    # 8. Porta entre salas (Estilo transição de bioma/sala do Dead Cells)
    door = Image.new("RGBA", (44, 76), (0, 0, 0, 0))
    drd = ImageDraw.Draw(door)
    drd.rectangle([0, 0, 43, 75], fill=(112, 74, 44, 255), outline=(64, 40, 22, 255), width=2)
    drd.rectangle([5, 5, 38, 75], fill=(144, 98, 60, 255), outline=(82, 52, 28, 255), width=1)
    # Vidro jateado da porta de escritório
    drd.rectangle([10, 10, 33, 34], fill=(190, 220, 235, 255), outline=(92, 62, 34, 255))
    # Maçaneta dourada
    drd.ellipse([31, 42, 36, 47], fill=(235, 195, 65, 255))
    door.save(office_dir / "office_door.png")

    print("[OK] Assets modulares de The Office gerados em:", office_dir)

def main():
    with open(PAK_PATH, "rb") as f:
        _, files = read_pak_index(f)
        # Extrai parâmetros reais do herói do data.cdb
        cdb_pos, cdb_size, _ = files["data.cdb"]
        f.seek(cdb_pos)
        cdb = json.loads(f.read(cdb_size).decode("utf-8"))
        sheets = {s["name"]: s["lines"] for s in cdb["sheets"]}
        hero_data = sheets["hero"][0]
        anim_manifest = parse_batl_and_extract(f, files)

    generate_the_office_assets()

    data_dir = PROJECT_ROOT / "data"
    data_dir.mkdir(parents=True, exist_ok=True)
    with open(data_dir / "deadcells_extracted_physics.json", "w", encoding="utf-8") as out:
        json.dump({
            "source_pak": PAK_PATH,
            "hero_cdb": hero_data,
            "animations": anim_manifest,
        }, out, indent=2, ensure_ascii=False)
    print("[OK] Física e manifesto salvos em data/deadcells_extracted_physics.json")

if __name__ == "__main__":
    main()
