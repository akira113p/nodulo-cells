#!/usr/bin/env python3
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells')
OUT_DIR = Path('/home/samuel/.gemini/antigravity/brain/cdf2e53c-158e-497e-851d-87570bbc211d')
SPRITES = ROOT / 'assets' / 'sprites' / 'pokemon_battle'

def render_battle_scene(out_path: Path):
    W, H = 1280, 720
    im = Image.new('RGBA', (W, H), (6, 10, 20, 255))
    draw = ImageDraw.Draw(im)

    # 1. Cyber Grid
    for gy in range(0, H, 40):
        alpha = int(20 + (gy / H) * 35)
        draw.line([(0, gy), (W, gy)], fill=(46, 107, 184, alpha), width=1)
    for gx in range(0, W, 50):
        draw.line([(gx, 0), (gx, H)], fill=(46, 107, 184, 25), width=1)

    # 2. Pedestals
    # Boss Pedestal (930, 310)
    bx, by = 930, 310
    draw.polygon([
        (bx - 190, by),
        (bx, by - 45),
        (bx + 190, by),
        (bx, by + 45)
    ], fill=(61, 31, 13, 220), outline=(255, 153, 0, 255), width=3)

    # Hero Pedestal (280, 480)
    hx, hy = 280, 480
    draw.polygon([
        (hx - 170, hy),
        (hx, hy - 40),
        (hx + 170, hy),
        (hx, hy + 40)
    ], fill=(10, 46, 82, 220), outline=(0, 255, 255, 255), width=3)

    # 3. Boss Sprite: Claudetruel
    boss_path = SPRITES / 'claudetruel_idle.png'
    if boss_path.exists():
        boss_img = Image.open(boss_path).convert('RGBA')
        boss_img = boss_img.resize((240, 260), Image.Resampling.LANCZOS)
        im.alpha_composite(boss_img, (bx - 120, by - 265))

    # 4. Hero Sprite: Chatspirit
    hero_path = SPRITES / 'chatspirit_portrait.png'
    if hero_path.exists():
        hero_img = Image.open(hero_path).convert('RGBA')
        hero_img = hero_img.resize((190, 210), Image.Resampling.LANCZOS)
        im.alpha_composite(hero_img, (hx - 95, hy - 215))

    # 5. Projectiles
    pasta_path = SPRITES / 'pasta_demissao_projectile.png'
    if pasta_path.exists():
        pasta_img = Image.open(pasta_path).convert('RGBA').resize((48, 48))
        im.alpha_composite(pasta_img, (720, 280))

    proj_path = SPRITES / 'chatspirit_projectile.png'
    if proj_path.exists():
        proj_img = Image.open(proj_path).convert('RGBA').resize((60, 50))
        im.alpha_composite(proj_img, (480, 340))

    # Load default font
    try:
        font_large = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
        font_mid = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 15)
        font_small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 13)
        font_tag = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 11)
    except:
        font_large = font_mid = font_small = font_tag = ImageFont.load_default()

    # 6. Status Box Boss: Claudetruel (110, 75)
    sb_x, sb_y, sb_w, sb_h = 100, 65, 380, 92
    draw.rectangle([sb_x, sb_y, sb_x + sb_w, sb_y + sb_h], fill=(15, 23, 41, 240), outline=(255, 153, 0), width=2)
    draw.rectangle([sb_x, sb_y, sb_x + sb_w, sb_y + 4], fill=(255, 153, 0))
    draw.text((sb_x + 18, sb_y + 16), "CLAUDETRUEL", fill=(255, 255, 255), font=font_large)
    draw.text((sb_x + sb_w - 75, sb_y + 18), ":L100", fill=(255, 153, 0), font=font_mid)
    draw.text((sb_x + 18, sb_y + 48), "HP", fill=(255, 216, 77), font=font_tag)
    draw.rectangle([sb_x + 55, sb_y + 49, sb_x + 355, sb_y + 63], fill=(5, 8, 13), outline=(50, 70, 95))
    draw.rectangle([sb_x + 56, sb_y + 50, sb_x + 354, sb_y + 62], fill=(46, 204, 113)) # Full HP
    draw.text((sb_x + sb_w - 145, sb_y + 68), "1000 / 1000", fill=(192, 208, 224), font=font_small)

    # 7. Status Box Hero: Chatspirit (790, 360)
    sh_x, sh_y, sh_w, sh_h = 790, 355, 380, 92
    draw.rectangle([sh_x, sh_y, sh_x + sh_w, sh_y + sh_h], fill=(15, 23, 41, 240), outline=(0, 255, 255), width=2)
    draw.rectangle([sh_x, sh_y, sh_x + sh_w, sh_y + 4], fill=(0, 255, 255))
    draw.text((sh_x + 18, sh_y + 16), "CHATSPIRIT", fill=(255, 255, 255), font=font_large)
    draw.text((sh_x + sh_w - 70, sh_y + 18), ":L99", fill=(0, 255, 255), font=font_mid)
    draw.text((sh_x + 18, sh_y + 48), "HP", fill=(255, 216, 77), font=font_tag)
    draw.rectangle([sh_x + 55, sh_y + 49, sh_x + 355, sh_y + 63], fill=(5, 8, 13), outline=(50, 70, 95))
    draw.rectangle([sh_x + 56, sh_y + 50, sh_x + 354, sh_y + 62], fill=(46, 204, 113)) # Full HP
    draw.text((sh_x + sh_w - 130, sh_y + 68), "450 / 450", fill=(192, 208, 224), font=font_small)

    # 8. Bottom Battle UI (20, 545, 1240, 155)
    ui_x, ui_y, ui_w, ui_h = 20, 545, 1240, 155
    draw.rectangle([ui_x, ui_y, ui_x + ui_w, ui_y + ui_h], fill=(20, 28, 46, 250), outline=(255, 216, 77), width=2)
    draw.rectangle([ui_x, ui_y, ui_x + ui_w, ui_y + 4], fill=(255, 216, 77))

    # Left: Battle Log / Dialogue
    log_w = int(ui_w * 0.55)
    draw.text((ui_x + 28, ui_y + 24), "Um CLAUDETRUEL selvagem apareceu!", fill=(255, 255, 255), font=font_mid)
    draw.text((ui_x + 28, ui_y + 52), "O Chefe dos Dados ameaça a filial de Scranton!", fill=(255, 216, 77), font=font_mid)
    draw.text((ui_x + 28, ui_y + 88), "Claudetruel: \"Mais eficiência. Menos pessoas.\"", fill=(220, 180, 255), font=font_small)
    draw.text((ui_x + 28, ui_y + 116), "O que CHATSPIRIT vai fazer?", fill=(0, 255, 255), font=font_small)

    # Vertical Separator
    draw.line([(ui_x + log_w, ui_y + 10), (ui_x + log_w, ui_y + ui_h - 10)], fill=(61, 82, 122), width=2)

    # Right: Command Grid
    cmd_x = ui_x + log_w + 35
    draw.text((cmd_x, ui_y + 28), "[1] LUTAR (Atacar)", fill=(255, 216, 77), font=font_mid)
    draw.text((cmd_x + 240, ui_y + 28), "[2] MOCHILA (Itens)", fill=(129, 236, 236), font=font_mid)
    draw.text((cmd_x, ui_y + 82), "[3] DADOS (Stats)", fill=(160, 192, 224), font=font_mid)
    draw.text((cmd_x + 240, ui_y + 82), "[4] FUGIR (Escritório)", fill=(255, 118, 117), font=font_mid)
    draw.text((cmd_x, ui_y + 125), "Pressione [1] a [4] no teclado para jogar", fill=(140, 160, 180), font=font_tag)

    im.save(out_path, format='PNG')
    print(f"Battle scene rendered successfully to {out_path}")

if __name__ == '__main__':
    render_battle_scene(OUT_DIR / 'screenshot_pokemon_battle.png')
