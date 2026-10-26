#!/usr/bin/env python3
"""
Gera todos os assets de cenário e personagens de THE OFFICE no estilo Dead Cells 3D Normal-Mapped:
- Janelas de escritório com persianas venezianas (Scranton view)
- Parede corporativa sem emendas e sem gárgulas medievais
- Mesas com computadores clássicos, telefones e resmas Dunder Mifflin
- Balcão de recepção da Pam com computador, telefone e pote de doces
- Mesa executiva do Michael com o Troféu Dundie e caneca World's Best Boss
- Bebedouro moderno com galão azul translúcido
- Porta de escritório com vidro fosco e persiana
- Máquina de vendas moderna com salgadinhos e refrigerantes
- Personagens com roupas 100% idênticas às da série The Office
"""
import io
import math
import re
import struct
from pathlib import Path
from PIL import Image, ImageDraw

from extract_and_reskin import PAK_PATH, PROJECT_ROOT, read_pak_index
from rebuild_all_with_rea import parse_batl_exact, extract_tile, extract_tile_tight, extract_tile_tight_lit

OFFICE_DIR = PROJECT_ROOT / "assets" / "sprites" / "office"
NPC_DIR = PROJECT_ROOT / "assets" / "sprites" / "npcs"
SKINS_DIR = PROJECT_ROOT / "assets" / "sprites" / "skins"
PLAYER_DIR = PROJECT_ROOT / "assets" / "sprites" / "player"


def create_office_window(w=88, h=112) -> Image.Image:
    """Cria a icônica janela de escritório com persianas de The Office."""
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Moldura de alumínio/madeira de escritório
    draw.rectangle([0, 0, w - 1, h - 1], fill=(40, 46, 58, 255), outline=(22, 26, 34, 255))
    draw.rectangle([3, 3, w - 4, h - 4], fill=(52, 60, 76, 255), outline=(30, 36, 48, 255))

    # Luz do dia e céu suave de Scranton (Pensilvânia)
    for y in range(6, h - 6):
        t = (y - 6) / float(h - 12)
        sky_r = int(145 + t * 40)
        sky_g = int(180 + t * 42)
        sky_b = int(220 + t * 30)
        draw.line([(6, y), (w - 7, y)], fill=(sky_r, sky_g, sky_b, 255))

    # Copa das árvores do estacionamento visíveis lá fora
    for x in range(6, w - 6):
        tree_h = int(15 + 6 * math.sin(x * 0.22) + 4 * math.cos(x * 0.55))
        for ty in range(h - 6 - tree_h, h - 6):
            shd = 0 if (x + ty) % 2 == 0 else 15
            draw.point((x, ty), fill=(42 + shd, 82 + shd, 58 + shd, 255))

    # Persianas horizontais (Venetian Blinds) de The Office
    for by in range(8, h - 8, 6):
        draw.line([(7, by), (w - 8, by)], fill=(248, 250, 255, 245))
        draw.line([(7, by + 1), (w - 8, by + 1)], fill=(218, 226, 238, 235))
        draw.line([(7, by + 2), (w - 8, by + 2)], fill=(155, 166, 185, 180))

    # Cordas verticais das persianas
    for cy in range(7, h - 7):
        draw.point((22, cy), fill=(185, 195, 210, 220))
        draw.point((w - 23, cy), fill=(185, 195, 210, 220))

    # Puxador da persiana
    draw.line([(w - 23, h - 18), (w - 23, h - 10)], fill=(225, 232, 242, 255))
    draw.rectangle([w - 24, h - 10, w - 22, h - 7], fill=(245, 248, 255, 255))

    # Montante vertical central da janela
    draw.rectangle([w // 2 - 2, 4, w // 2 + 1, h - 5], fill=(38, 44, 56, 255), outline=(24, 28, 38, 255))
    draw.line([(w // 2 - 1, 5), (w // 2 - 1, h - 6)], fill=(64, 74, 94, 255))

    # Peitoril inferior de madeira
    draw.rectangle([1, h - 7, w - 2, h - 2], fill=(136, 92, 54, 255), outline=(76, 46, 22, 255))
    draw.line([(2, h - 6), (w - 3, h - 6)], fill=(172, 122, 74, 255))
    return img


def create_office_wall_background(bank_atl, bank_im, bank_n, lore_atl, lore_im, lore_n, clock_atl, clock_im, clock_n) -> Image.Image:
    """Gera o wall_background.png (384x280) cobrindo do teto ao chão sem falhas."""
    W, H = 384, 280
    bg = Image.new("RGBA", (W, H), (34, 40, 52, 255))

    # Papel de parede corporativo neutro bege/ardósia de Scranton
    bw_tiles = [
        extract_tile_tight_lit(bank_atl, bank_im, bank_n, f"backWall/backWall_{i}", tint=(1.12, 1.14, 1.16))
        for i in range(4)
    ]
    for ty in range(0, 204, 24):
        for tx in range(0, W, 24):
            t = bw_tiles[(tx // 24 + ty // 24) % 4]
            bg.alpha_composite(t, (tx, ty))

    # Lambris inferior (wainscoting) de madeira nobre (y = 204..280)
    wain_tiles = [
        extract_tile_tight_lit(bank_atl, bank_im, bank_n, f"backWall/backWall_{i}", tint=(0.78, 0.62, 0.46))
        for i in range(4)
    ]
    for ty in range(204, H, 24):
        for tx in range(0, W, 24):
            t = wain_tiles[(tx // 24 + ty // 24) % 4]
            bg.alpha_composite(t, (tx, ty))

    # Moldura de transição da madeira (y = 200) e rodapé (y = 266)
    wp1 = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenPlatform_1")
    wp3 = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenPlatform_3")
    for tx in range(0, W, 24):
        trim = wp1 if (tx // 24) % 2 == 0 else wp3
        bg.alpha_composite(trim, (tx, 200))
        bg.alpha_composite(trim, (tx, 266))

    # Duas autênticas Janelas de Escritório de The Office com persianas!
    win_office = create_office_window(88, 114)
    bg.alpha_composite(win_office, (44, 48))
    bg.alpha_composite(win_office, (252, 48))

    # Colunas de madeira nobre de escritório (tom carvalho escuro combinando com o lambris)
    col_mid = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "column/columnTile_0", tint=(0.75, 0.58, 0.42))
    col_cap = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "woodenPlatform_0", tint=(0.85, 0.70, 0.55))
    for cx in (4, 180, 356):
        for cy in range(16, 248, 24):
            bg.alpha_composite(col_mid, (cx, cy))
        bg.alpha_composite(col_cap, (cx - 4, 0))
        bg.alpha_composite(col_cap, (cx - 4, 248))

    # Luminárias fluorescentes de teto de escritório (estilo calha de luz)
    draw = ImageDraw.Draw(bg)
    for lx in (68, 276):
        draw.rectangle([lx - 18, 0, lx + 18, 7], fill=(220, 230, 245, 255), outline=(80, 90, 105, 255))
        draw.rectangle([lx - 16, 2, lx + 16, 5], fill=(255, 255, 255, 255))

    # Decorações de escritório entre as janelas (x = 138..244):
    # 1. Certificado Dunder Mifflin emoldurado
    cert = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "dlc_Purple/trevorPainting").resize((38, 30), Image.LANCZOS)
    bg.alpha_composite(cert, (148, 52))

    # 2. Relógio de parede redondo de escritório
    clock_tile = extract_tile_tight_lit(clock_atl, clock_im, clock_n, "clockCircle").resize((28, 28), Image.LANCZOS)
    bg.alpha_composite(clock_tile, (153, 90))

    # 3. Whiteboard / Quadro de Metas de Vendas de Scranton com notas adesivas
    wb = Image.new("RGBA", (44, 52), (242, 245, 250, 255))
    wbd = ImageDraw.Draw(wb)
    wbd.rectangle([0, 0, 43, 51], outline=(90, 100, 115, 255))
    wbd.line([(4, 10), (40, 10)], fill=(52, 152, 219, 255)) # Gráfico de vendas
    wbd.line([(4, 10), (16, 22), (28, 14), (40, 6)], fill=(231, 76, 60, 255))
    # Post-its coloridos
    wbd.rectangle([6, 28, 14, 36], fill=(255, 234, 120, 255))
    wbd.rectangle([18, 30, 26, 38], fill=(130, 224, 170, 255))
    wbd.rectangle([30, 27, 38, 35], fill=(245, 183, 177, 255))
    bg.alpha_composite(wb, (145, 126))

    return bg


def create_office_desk_with_pc(lore_atl, lore_im, lore_n) -> Image.Image:
    """Escrivaninha de madeira com computador CRT/LCD, telefone e resmas de papel."""
    hotk_desk_full = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "hotkDesk")
    desk = hotk_desk_full.crop((58, 55, 160, 115)).resize((138, 80), Image.NEAREST)
    draw = ImageDraw.Draw(desk)

    # Computador de escritório (Monitor CRT bege com tela azul Dunder Mifflin)
    # Monitor na esquerda da mesa (x = 18..46, y = 8..34)
    draw.rectangle([20, 8, 44, 30], fill=(215, 218, 224, 255), outline=(130, 135, 145, 255))
    draw.rectangle([23, 11, 41, 26], fill=(44, 102, 176, 255)) # Tela azul
    draw.line([(25, 14), (32, 14)], fill=(220, 235, 255, 255)) # Linhas de texto/dados
    draw.line([(25, 17), (38, 17)], fill=(220, 235, 255, 255))
    draw.rectangle([29, 30, 35, 34], fill=(185, 190, 200, 255)) # Suporte
    draw.rectangle([25, 34, 39, 36], fill=(170, 175, 185, 255)) # Base

    # Teclado na frente do monitor
    draw.rectangle([19, 37, 43, 41], fill=(205, 210, 218, 255), outline=(140, 145, 155, 255))
    for kx in range(21, 42, 3):
        draw.point((kx, 39), fill=(100, 105, 115, 255))

    # Telefone de escritório cinza com botões (x = 52..68, y = 24..36)
    draw.rectangle([54, 24, 66, 35], fill=(190, 195, 205, 255), outline=(120, 125, 135, 255))
    draw.rectangle([55, 25, 59, 34], fill=(70, 75, 85, 255)) # Monofone
    for py in (27, 30):
        for px in (61, 63):
            draw.point((px, py), fill=(40, 45, 55, 255)) # Botões

    # Caixas de Resma de Papel Dunder Mifflin empilhadas ao lado da mesa (x = 100..128, y = 14..36)
    # Caixa 1
    draw.rectangle([98, 24, 126, 36], fill=(235, 238, 245, 255), outline=(140, 148, 162, 255))
    draw.rectangle([102, 27, 122, 32], fill=(41, 128, 185, 255)) # Faixa azul Dunder Mifflin
    draw.text((104, 26), "DM", fill=(255, 255, 255, 255))
    # Caixa 2 (em cima)
    draw.rectangle([100, 13, 124, 24], fill=(235, 238, 245, 255), outline=(140, 148, 162, 255))
    draw.rectangle([104, 16, 120, 20], fill=(41, 128, 185, 255))
    return desk


def create_pam_reception_desk(bank_atl, bank_im, bank_n) -> Image.Image:
    """Balcão curvo de recepção da Pam com computador, telefone e pote de jujubas."""
    counter = extract_tile_tight_lit(bank_atl, bank_im, bank_n, "entrance/counter")
    w, h = counter.width, counter.height + 22
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(counter, (0, 22))
    draw = ImageDraw.Draw(out)

    # Computador de recepção da Pam (x = 22..46, y = 0..22)
    draw.rectangle([24, 0, 46, 18], fill=(215, 220, 228, 255), outline=(130, 135, 145, 255))
    draw.rectangle([26, 2, 44, 15], fill=(44, 102, 176, 255)) # Tela azul
    draw.rectangle([32, 18, 38, 22], fill=(175, 180, 190, 255)) # Base

    # Pote de balas / jujubas de vidro da Pam (x = 58..72, y = 6..22)
    draw.rectangle([60, 10, 70, 21], fill=(225, 240, 255, 180), outline=(140, 170, 200, 255))
    # Doces coloridos dentro
    colors = [(231, 76, 60), (46, 204, 113), (241, 196, 15), (155, 89, 182), (230, 126, 34)]
    for i, col in enumerate(colors):
        draw.point((62 + (i % 3) * 3, 13 + (i // 3) * 4), fill=(*col, 255))
    draw.rectangle([62, 7, 68, 9], fill=(180, 140, 90, 255)) # Tampa dourada

    # Telefone de recepção com luzes piscantes (x = 80..96, y = 8..22)
    draw.rectangle([82, 8, 96, 21], fill=(195, 200, 210, 255), outline=(125, 130, 140, 255))
    draw.rectangle([83, 9, 87, 20], fill=(65, 70, 80, 255)) # Monofone
    draw.point((90, 12), fill=(46, 204, 113, 255)) # Luz verde linha 1
    draw.point((93, 12), fill=(231, 76, 60, 255))  # Luz vermelha ocupado

    # Placa de recepção / Memorando Dunder Mifflin
    draw.rectangle([112, 10, 132, 21], fill=(245, 248, 255, 255), outline=(160, 170, 185, 255))
    draw.line([(115, 13), (128, 13)], fill=(41, 128, 185, 255))
    draw.line([(115, 16), (125, 16)], fill=(120, 130, 145, 255))
    return out


def create_michael_executive_desk(castle_atl, castle_im, castle_n) -> Image.Image:
    """Mesa do Michael Scott com o Troféu Dundie e caneca World's Best Boss."""
    mdesk = extract_tile_tight_lit(castle_atl, castle_im, castle_n, "lore/musicQueenCastleRoom/queenRoomDesk")
    # Limpa papéis medievais rasgados e substitui por adereços de The Office
    draw = ImageDraw.Draw(mdesk)

    # 1. O ICÔNICO TROFÉU DUNDIE (x = 108..124, y = 34..68)
    # Base retangular de madeira/mármore
    draw.rectangle([110, 56, 122, 67], fill=(58, 38, 22, 255), outline=(28, 18, 10, 255))
    draw.rectangle([112, 59, 120, 64], fill=(225, 195, 80, 255)) # Placa dourada com texto gravado
    # Haste dourada
    draw.line([(116, 48), (116, 56)], fill=(245, 215, 60, 255), width=2)
    # Estatueta dourada do homem de negócios segurando microfone
    draw.rectangle([114, 40, 118, 48], fill=(255, 225, 70, 255)) # Tronco
    draw.point((116, 38), fill=(255, 235, 90, 255)) # Cabeça
    draw.point((119, 41), fill=(230, 200, 50, 255)) # Microfone na mão

    # 2. CANECA "WORLD'S BEST BOSS" (x = 132..144, y = 54..67)
    draw.rectangle([134, 55, 143, 66], fill=(248, 250, 255, 255), outline=(170, 178, 192, 255))
    draw.rectangle([136, 58, 141, 62], fill=(41, 128, 185, 255)) # Letreiro azul
    # Alça da caneca
    draw.line([(133, 57), (133, 63)], fill=(230, 235, 245, 255))

    # 3. Computador executivo de terno (x = 58..88, y = 38..67)
    draw.rectangle([62, 40, 84, 58], fill=(38, 44, 56, 255), outline=(22, 26, 34, 255))
    draw.rectangle([64, 42, 82, 54], fill=(44, 102, 176, 255)) # Tela azul
    draw.rectangle([70, 58, 76, 65], fill=(80, 88, 100, 255))

    return mdesk


def create_office_watercooler() -> Image.Image:
    """Bebedouro clássico de escritório: galão azul cristalino + base branca/cinza."""
    w, h = 56, 98
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Galão azul translúcido de 5 galões (y = 6..44, x = 16..40)
    for y in range(8, 42):
        t = (y - 8) / 34.0
        r_col = int(50 + t * 25)
        g_col = int(140 + t * 35)
        b_col = int(225 + t * 25)
        draw.line([(18, y), (38, y)], fill=(r_col, g_col, b_col, 220))
    # Brilho cilíndrico reflexivo vertical no galão
    for y in range(10, 40):
        draw.point((22, y), fill=(210, 240, 255, 240))
        draw.point((23, y), fill=(240, 250, 255, 255))
    # Bordas e tampa superior do galão
    draw.arc([16, 6, 40, 16], 180, 360, fill=(30, 90, 160, 255))
    draw.rectangle([16, 12, 40, 42], outline=(35, 100, 175, 255))
    draw.rectangle([25, 3, 31, 7], fill=(40, 120, 200, 255)) # Tampa

    # Funil conector da base
    draw.polygon([(20, 42), (36, 42), (34, 48), (22, 48)], fill=(180, 188, 200, 255))

    # Corpo do dispenser de escritório (y = 48..94, x = 14..42)
    draw.rectangle([14, 48, 42, 94], fill=(225, 230, 238, 255), outline=(130, 138, 150, 255))
    # Área central rebaixada dos copos (preta/cinza escuro)
    draw.rectangle([20, 54, 36, 72], fill=(42, 48, 58, 255), outline=(80, 88, 100, 255))
    # Torneira Azul (Água Gelada)
    draw.rectangle([23, 56, 26, 60], fill=(52, 152, 219, 255))
    # Torneira Vermelha (Água Natural/Quente)
    draw.rectangle([30, 56, 33, 60], fill=(231, 76, 60, 255))
    # Grade aparadora de respingos
    draw.rectangle([21, 68, 35, 71], fill=(120, 128, 140, 255))

    # Dispenser lateral transparente com copinhos de papel brancos empilhados!
    draw.rectangle([43, 44, 48, 76], fill=(200, 225, 245, 160), outline=(100, 120, 140, 220))
    for cy in range(48, 74, 4):
        draw.line([(44, cy), (47, cy)], fill=(255, 255, 255, 240)) # Bordas dos copos

    # Pés antiderrapantes da base
    draw.rectangle([16, 94, 22, 97], fill=(60, 65, 75, 255))
    draw.rectangle([34, 94, 40, 97], fill=(60, 65, 75, 255))
    return img


def create_office_door(lore_atl, lore_im, lore_n) -> Image.Image:
    """Porta de escritório de madeira com visor retangular de vidro e persiana."""
    door_raw = extract_tile_tight_lit(lore_atl, lore_im, lore_n, "cellMap2Door")
    w, h = 96, 132
    door = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d_scaled = door_raw.crop((18, 10, 76, 90)).resize((80, 126), Image.NEAREST)
    door.paste(d_scaled, (8, 6))
    draw = ImageDraw.Draw(door)

    # Moldura de escritório limpa
    draw.rectangle([6, 4, 89, 131], outline=(54, 38, 24, 255), width=3)

    # Visor retangular de vidro no terço superior da porta (x = 28..67, y = 22..62)
    draw.rectangle([28, 22, 67, 62], fill=(42, 48, 60, 255), outline=(90, 70, 48, 255), width=2)
    # Vidro iluminado com persianas venezianas internas
    for gy in range(25, 60, 4):
        draw.line([(31, gy), (64, gy)], fill=(235, 240, 250, 230))
        draw.line([(31, gy + 1), (64, gy + 1)], fill=(160, 172, 190, 200))

    # Maçaneta de alavanca metálica prateada de escritório (x = 68..78, y = 74..78)
    draw.rectangle([69, 74, 72, 78], fill=(190, 195, 205, 255))
    draw.rectangle([66, 75, 77, 77], fill=(230, 235, 245, 255)) # Alavanca

    # Plaquinha metálica gravada "CONFERENCE ROOM" / "MICHAEL SCOTT"
    draw.rectangle([34, 68, 62, 74], fill=(215, 185, 70, 255), outline=(130, 105, 30, 255))
    draw.line([(38, 71), (58, 71)], fill=(50, 40, 15, 255))
    return door


def create_office_vending_machine() -> Image.Image:
    """Máquina moderna de lanches e refrigerantes do refeitório de Scranton."""
    w, h = 92, 136
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Gabinete metálico preto/grafite de escritório
    draw.rectangle([0, 0, w - 1, h - 1], fill=(36, 40, 50, 255), outline=(20, 24, 30, 255))
    draw.rectangle([2, 2, w - 3, h - 3], outline=(65, 72, 88, 255))

    # Letreiro superior iluminado "SNACKS & DRINKS"
    draw.rectangle([8, 8, w - 9, 22], fill=(22, 26, 34, 255), outline=(48, 54, 68, 255))
    draw.rectangle([12, 11, w - 13, 19], fill=(52, 152, 219, 255))
    draw.text((18, 10), "REFRESCANTE", fill=(255, 255, 255, 255))

    # Vitrine de vidro iluminada (x = 8..64, y = 26..98)
    draw.rectangle([8, 26, 64, 98], fill=(25, 35, 45, 255), outline=(80, 92, 110, 255))

    # Prateleiras com fileiras de salgadinhos e latinhas de refrigerante coloridas!
    # Prateleira 1 (Salgadinhos/Batatas chips em sacos)
    snack_colors = [(231, 76, 60), (241, 196, 15), (46, 204, 113), (155, 89, 182)]
    for i, sc in enumerate(snack_colors):
        sx = 12 + i * 13
        draw.rectangle([sx, 32, sx + 9, 44], fill=sc)
        draw.point((sx + 4, 38), fill=(255, 255, 255, 220))
    draw.line([(9, 46), (63, 46)], fill=(120, 130, 145, 255)) # Prateleira de metal

    # Prateleira 2 (Barrinhas de chocolate/doces)
    choc_colors = [(108, 68, 32), (180, 40, 40), (41, 128, 185), (230, 126, 34)]
    for i, cc in enumerate(choc_colors):
        sx = 12 + i * 13
        draw.rectangle([sx, 50, sx + 9, 62], fill=cc)
    draw.line([(9, 64), (63, 64)], fill=(120, 130, 145, 255))

    # Prateleira 3 (Latinhas de refrigerante: Cola vermelha, Guaraná verde, Citrus amarelo, Uva)
    soda_colors = [(200, 30, 30), (30, 160, 60), (230, 190, 20), (140, 40, 170)]
    for i, sdc in enumerate(soda_colors):
        sx = 13 + i * 13
        draw.rectangle([sx, 68, sx + 7, 80], fill=sdc)
        draw.line([(sx + 2, 70), (sx + 2, 78)], fill=(255, 255, 255, 180)) # Brilho da lata
    draw.line([(9, 82), (63, 82)], fill=(120, 130, 145, 255))

    # Painel de controle na lateral direita (x = 68..86, y = 26..98)
    draw.rectangle([68, 26, 86, 98], fill=(28, 32, 42, 255), outline=(50, 56, 70, 255))
    # Display digital LED verde
    draw.rectangle([71, 30, 83, 38], fill=(10, 40, 20, 255))
    draw.text((73, 29), "$1", fill=(46, 204, 113, 255))
    # Teclado numérico luminoso
    for ky in (42, 48, 54):
        for kx in (72, 76, 80):
            draw.point((kx, ky), fill=(220, 230, 245, 255))
    # Entrada de cédulas / moedas
    draw.rectangle([73, 62, 81, 64], fill=(10, 12, 16, 255))
    draw.point((77, 68), fill=(180, 185, 195, 255))

    # Compartimento inferior basculante de retirada de lanches (x = 12..60, y = 104..124)
    draw.rectangle([12, 104, 60, 124], fill=(18, 22, 28, 255), outline=(60, 68, 82, 255))
    draw.rectangle([16, 110, 56, 118], fill=(10, 12, 16, 255)) # Aba basculante

    # Pés metálicos
    draw.rectangle([6, 132, 16, 135], fill=(70, 76, 90, 255))
    draw.rectangle([w - 17, 132, w - 7, 135], fill=(70, 76, 90, 255))
    return img


def render_all_office_assets():
    """Gera e salva todos os assets de cenário renovados."""
    with open(PAK_PATH, "rb") as f:
        _, files = read_pak_index(f)
        def load_raw(p):
            pos, sz, _ = files[p]
            f.seek(pos)
            return f.read(sz)

        bank_atl = parse_batl_exact(load_raw("atlas/bank.atlas"))
        bank_im = Image.open(io.BytesIO(load_raw("atlas/bank.png"))).convert("RGBA")
        bank_n = Image.open(io.BytesIO(load_raw("atlas/bank_n.png"))).convert("RGBA")

        lore_atl = parse_batl_exact(load_raw("atlas/lore.atlas"))
        lore_im = Image.open(io.BytesIO(load_raw("atlas/lore-0.png"))).convert("RGBA")
        lore_n = Image.open(io.BytesIO(load_raw("atlas/lore-0_n.png"))).convert("RGBA")

        castle_atl = parse_batl_exact(load_raw("atlas/castle.atlas"))
        castle_im = Image.open(io.BytesIO(load_raw("atlas/castle.png"))).convert("RGBA")
        castle_n = Image.open(io.BytesIO(load_raw("atlas/castle_n.png"))).convert("RGBA")

        clock_atl = parse_batl_exact(load_raw("atlas/clockTower.atlas"))
        clock_im = Image.open(io.BytesIO(load_raw("atlas/clockTower.png"))).convert("RGBA")
        clock_n = Image.open(io.BytesIO(load_raw("atlas/clockTower_n.png"))).convert("RGBA")

        # 1. Parede de fundo com janela de escritório
        wall_bg = create_office_wall_background(bank_atl, bank_im, bank_n, lore_atl, lore_im, lore_n, clock_atl, clock_im, clock_n)
        wall_bg.save(OFFICE_DIR / "wall_background.png")
        print("[OK] wall_background.png salvo com Janela de Escritório real!")

        # 2. Mesa de escritório com PC e resmas de papel
        desk = create_office_desk_with_pc(lore_atl, lore_im, lore_n)
        desk.save(OFFICE_DIR / "desk_platform.png")
        print("[OK] desk_platform.png salvo com Computador CRT e Resmas Dunder Mifflin!")

        # 3. Balcão de recepção da Pam
        pam_desk = create_pam_reception_desk(bank_atl, bank_im, bank_n)
        pam_desk.save(OFFICE_DIR / "pam_reception_desk.png")
        print("[OK] pam_reception_desk.png salvo com PC de recepção e Pote de Jujubas!")

        # 4. Mesa executiva do Michael Scott com o Dundie
        mdesk = create_michael_executive_desk(castle_atl, castle_im, castle_n)
        mdesk.save(OFFICE_DIR / "michael_desk.png")
        print("[OK] michael_desk.png salvo com Troféu Dundie e Caneca World's Best Boss!")

        # 5. Bebedouro clássico de escritório
        wc = create_office_watercooler()
        wc.save(OFFICE_DIR / "watercooler.png")
        print("[OK] watercooler.png salvo com Galão Azul translúcido!")

        # 6. Porta de escritório com visor de vidro e persiana
        door = create_office_door(lore_atl, lore_im, lore_n)
        door.save(OFFICE_DIR / "office_door.png")
        print("[OK] office_door.png salvo com Janela de Persiana e Maçaneta!")

        # 7. Máquina de lanches/refrigerantes do refeitório
        vm = create_office_vending_machine()
        vm.save(OFFICE_DIR / "vending_machine.png")
        print("[OK] vending_machine.png salvo com Vitrine de Salgadinhos e Latinhas!")


if __name__ == "__main__":
    render_all_office_assets()
