#!/usr/bin/env python3
"""
Extracts all 13 'The Office' characters cleanly:
1. Michael, Dwight, Jim, Pam, Erin, Oscar from exec-55dc (clean native alpha).
2. Andy, Angela, Kevin, Stanley, Ryan, Kelly, Creed from exec-de04 (flood fill alpha).
"""

from collections import deque
from pathlib import Path
from PIL import Image

PROJECT_ROOT = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells')
CODEX_DIR = Path('/home/samuel/.codex/generated_images/01a175b8-4543-71b0-a32d-6d60507188b8')
OUT_DIR = PROJECT_ROOT / 'assets' / 'sprites' / 'npcs' / 'cast_hd'
OUT_DIR.mkdir(parents=True, exist_ok=True)

def flood_fill_alpha(im_crop: Image.Image, bg_color=(12, 23, 42), tolerance=22) -> Image.Image:
    im = im_crop.convert('RGBA')
    w, h = im.size
    px = im.load()
    visited = [[False]*w for _ in range(h)]
    queue = deque()
    
    # Outer perimeter seed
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
    print("Extracting all 13 characters...")
    
    # 1. Native Alpha Source (exec-55dc)
    src_alpha = Image.open(CODEX_DIR / 'exec-55dc3913-37ae-4cf9-b7b4-11bf9b140d5f.png').convert('RGBA')
    # Bounding boxes in 55dc:
    native_chars = {
        'michael': (37, 20, 428, 715),
        'dwight':  (444, 20, 725, 715),
        'jim':     (810, 20, 1109, 715),
        'pam':     (1186, 60, 1447, 715),
        'erin':    (1520, 50, 1820, 715),
        'oscar':   (1859, 40, 2133, 715)
    }
    for name, box in native_chars.items():
        crop = src_alpha.crop(box)
        bbox = crop.getbbox()
        if bbox:
            crop = crop.crop(bbox)
        crop.save(OUT_DIR / f'{name}.png')
        print(f"Saved native {name}: {crop.size}")
        
    # 2. Row 2 & Andy from exec-de04 (flood fill)
    src_de04 = Image.open(CODEX_DIR / 'exec-de0449a6-a300-461b-972e-c8f9bb4c5596.png').convert('RGBA')
    flood_chars = {
        'andy':    (1280, 20, 1515, 450),
        'angela':  (70, 520, 205, 940),
        'kevin':   (245, 510, 485, 935),
        'stanley': (490, 520, 780, 935),
        'ryan':    (795, 510, 985, 935),
        'kelly':   (1020, 520, 1215, 935),
        'creed':   (1265, 510, 1490, 935)
    }
    for name, box in flood_chars.items():
        crop = src_de04.crop(box)
        clean = flood_fill_alpha(crop)
        clean.save(OUT_DIR / f'{name}.png')
        print(f"Saved flood {name}: {clean.size}")
        
    print("All 13 characters successfully extracted!")

if __name__ == '__main__':
    extract_all()
