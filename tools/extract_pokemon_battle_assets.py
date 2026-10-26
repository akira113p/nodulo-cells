#!/usr/bin/env python3
"""
Extracts clean sprites and animations from the user's uploaded sheets:
1. Claudetruel - O Chefe dos Dados (Boss)
2. ChatSpirit - Pokémon IA (Hero)
Outputs transparent RGBA sprites into assets/sprites/pokemon_battle/
"""

from collections import deque
from pathlib import Path
from PIL import Image

PROJECT_ROOT = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells')
OUT_DIR = PROJECT_ROOT / 'assets' / 'sprites' / 'pokemon_battle'
OUT_DIR.mkdir(parents=True, exist_ok=True)

IMG1_PATH = Path('/home/samuel/.gemini/antigravity/brain/cdf2e53c-158e-497e-851d-87570bbc211d/.user_uploaded/media_1792981245261_ebd70122.jpg')
IMG2_PATH = Path('/home/samuel/.gemini/antigravity/brain/cdf2e53c-158e-497e-851d-87570bbc211d/.user_uploaded/media_1792981250098_4d042e23.jpg')

def flood_fill_transparent(im_crop: Image.Image, bg_color, tolerance=24) -> Image.Image:
    im = im_crop.convert('RGBA')
    w, h = im.size
    px = im.load()
    visited = [[False]*w for _ in range(h)]
    queue = deque()
    
    for x in range(w):
        queue.append((x, 0))
        queue.append((x, h - 1))
        visited[0][x] = True
        visited[h - 1][x] = True
    for y in range(h):
        queue.append((0, y))
        queue.append((w - 1, y))
        visited[y][0] = True
        visited[y][w - 1] = True
        
    while queue:
        cx, cy = queue.popleft()
        r, g, b, a = px[cx, cy]
        dist = max(abs(r - bg_color[0]), abs(g - bg_color[1]), abs(b - bg_color[2]))
        if dist <= tolerance:
            px[cx, cy] = (0, 0, 0, 0)
            for dx, dy in [(-1,0), (1,0), (0,-1), (0,1)]:
                nx, ny = cx + dx, cy + dy
                if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                    visited[ny][nx] = True
                    queue.append((nx, ny))
                    
    bbox = im.getbbox()
    return im.crop(bbox) if bbox else im

def extract_all():
    print("Extracting Claudetruel and ChatSpirit assets...")
    
    # --- 1. CLAUDETRUEL (Light background) ---
    im1 = Image.open(IMG1_PATH).convert('RGB')
    bg_claudetruel = (242, 241, 237)
    
    # 1.1 Boss Idle / Main portrait
    boss_crop = im1.crop((20, 50, 290, 340))
    boss_clean = flood_fill_transparent(boss_crop, bg_claudetruel, tolerance=26)
    boss_clean.save(OUT_DIR / 'claudetruel_idle.png')
    print("Saved claudetruel_idle.png:", boss_clean.size)
    
    # 1.2 Attack 1: Lançando Pasta (throwing dismissal folder)
    atk1_crop = im1.crop((320, 305, 425, 385))
    atk1_clean = flood_fill_transparent(atk1_crop, bg_claudetruel, tolerance=26)
    atk1_clean.save(OUT_DIR / 'claudetruel_atk_pasta.png')
    print("Saved claudetruel_atk_pasta.png:", atk1_clean.size)
    
    # 1.3 Attack 2: Carga de Energia (energy charging)
    atk2_crop = im1.crop((428, 305, 535, 385))
    atk2_clean = flood_fill_transparent(atk2_crop, bg_claudetruel, tolerance=26)
    atk2_clean.save(OUT_DIR / 'claudetruel_charge.png')
    print("Saved claudetruel_charge.png:", atk2_clean.size)
    
    # 1.4 Attack 3: Ataque Especial (firing Claude beam)
    atk3_crop = im1.crop((538, 305, 655, 385))
    atk3_clean = flood_fill_transparent(atk3_crop, bg_claudetruel, tolerance=26)
    atk3_clean.save(OUT_DIR / 'claudetruel_special.png')
    print("Saved claudetruel_special.png:", atk3_clean.size)
    
    # 1.5 Dismissal Folder Projectile
    folder_crop = im1.crop((390, 310, 425, 350))
    folder_clean = flood_fill_transparent(folder_crop, bg_claudetruel, tolerance=24)
    folder_clean.save(OUT_DIR / 'pasta_demissao_projectile.png')
    print("Saved pasta_demissao_projectile.png:", folder_clean.size)
    
    # 1.6 Expression portraits (Neutro, Feliz, Bravo, Surpreso)
    expr_names = ['neutro', 'feliz', 'bravo', 'surpreso']
    for idx, name in enumerate(expr_names):
        ex_x = 325 + idx * 80
        ex_crop = im1.crop((ex_x, 48, ex_x + 75, 125))
        ex_clean = flood_fill_transparent(ex_crop, bg_claudetruel, tolerance=26)
        ex_clean.save(OUT_DIR / f'claudetruel_expr_{name}.png')
        print(f"Saved claudetruel_expr_{name}.png")

    # --- 2. CHATSPIRIT (Dark navy background) ---
    im2 = Image.open(IMG2_PATH).convert('RGB')
    bg_chatspirit = (1, 9, 22)
    
    # 2.1 Hero Main Portrait
    hero_crop = im2.crop((15, 20, 215, 260))
    hero_clean = flood_fill_transparent(hero_crop, bg_chatspirit, tolerance=22)
    hero_clean.save(OUT_DIR / 'chatspirit_portrait.png')
    print("Saved chatspirit_portrait.png:", hero_clean.size)
    
    # 2.2 ChatSpirit Idle Strip (5 frames)
    # The frames are evenly distributed from x: 440 to x: 990, y: 35 to 115
    for fi in range(5):
        fx = 445 + fi * 110
        f_crop = im2.crop((fx, 35, fx + 105, 120))
        f_clean = flood_fill_transparent(f_crop, bg_chatspirit, tolerance=20)
        f_clean.save(OUT_DIR / f'chatspirit_idle_{fi}.png')
    print("Saved chatspirit_idle_0..4.png")
    
    # 2.3 ChatSpirit Attack projectile & cast
    # Frame with firing OpenAI burst: around x: 300 to 450, y: 430 to 515
    atk_crop = im2.crop((20, 430, 560, 515))
    atk_clean = flood_fill_transparent(atk_crop, bg_chatspirit, tolerance=22)
    atk_clean.save(OUT_DIR / 'chatspirit_attack_strip.png')
    print("Saved chatspirit_attack_strip.png:", atk_clean.size)
    
    # 2.4 ChatSpirit Projectile (OpenAI luminous core)
    proj_crop = im2.crop((390, 435, 455, 505))
    proj_clean = flood_fill_transparent(proj_crop, bg_chatspirit, tolerance=20)
    proj_clean.save(OUT_DIR / 'chatspirit_projectile.png')
    print("Saved chatspirit_projectile.png:", proj_clean.size)
    
    # 2.5 ChatSpirit Hurt/Damage
    dmg_crop = im2.crop((580, 430, 1000, 515))
    dmg_clean = flood_fill_transparent(dmg_crop, bg_chatspirit, tolerance=20)
    dmg_clean.save(OUT_DIR / 'chatspirit_hurt_strip.png')
    print("Saved chatspirit_hurt_strip.png:", dmg_clean.size)

    print("All Pokémon Boss Battle assets successfully prepared!")

if __name__ == '__main__':
    extract_all()
