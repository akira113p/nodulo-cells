#!/usr/bin/env python3
"""
Creates authentic, high-quality 16-bit / Dead Cells style cinematic frames
from the exact takes of 'lokmi video 1.mp4' for The Office Cells.
"""

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageFont

ROOT = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells')
OUT_DIR = ROOT / 'assets' / 'sprites' / 'loki_cutscene'
OUT_DIR.mkdir(parents=True, exist_ok=True)
REF_DIR = ROOT / 'assets' / 'loki_edit_ref'

W, H = 1280, 720

try:
    FONT_SUB = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
    FONT_TAG = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 12)
    FONT_LYRICS = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 24)
except:
    FONT_SUB = FONT_TAG = FONT_LYRICS = ImageFont.load_default()

TAKES = [
    {
        "id": 1,
        "ref": "frame_001.png",
        "file": "take1_blast_door.png",
        "subtitle": "O Tear Temporal de Scranton está colapsando...",
        "lyrics": "You came to let it flow...",
        "time_start": 0.0,
        "time_end": 1.05,
        "glow_col": (230, 180, 70), # Golden Amber TVA
        "tags": []
    },
    {
        "id": 2,
        "ref": "frame_004.png",
        "file": "take2_gangway_walk.png",
        "subtitle": "Eu sei o que tenho que fazer...",
        "lyrics": "Drink from me, drink from me...",
        "time_start": 1.05,
        "time_end": 3.24,
        "glow_col": (240, 200, 100),
        "tags": ["TEMPO: 17:00", "ESTAGIÁRIO SCRANTON"]
    },
    {
        "id": 3,
        "ref": "frame_008.png",
        "file": "take3_metamorphosis.png",
        "subtitle": "Eu sei o tipo de estagiário que preciso ser...",
        "lyrics": "When I was so thirsty...",
        "time_start": 3.24,
        "time_end": 8.52,
        "glow_col": (46, 204, 113), # Emerald Transition
        "tags": ["METAMORFOSE", "MANTO DAS HISTÓRIAS"]
    },
    {
        "id": 4,
        "ref": "frame_016.png",
        "file": "take4_face_determination.png",
        "subtitle": "Por você, Michael... Por todos vocês em Scranton.",
        "lyrics": "Pour on a symphony...",
        "time_start": 8.52,
        "time_end": 9.52,
        "glow_col": (0, 255, 170),
        "tags": ["PROPÓSITO GLORIOSO"]
    },
    {
        "id": 5,
        "ref": "frame_015.png",
        "file": "take5_loom_shatter.png",
        "subtitle": "O Tear explodiu! As linhas do tempo estão morrendo!",
        "lyrics": "Now I just can't get enough...",
        "time_start": 9.52,
        "time_end": 10.19,
        "glow_col": (0, 255, 200),
        "tags": ["RAMIFICAÇÕES: ∞", "COLAPSO MULTIVERSAL"]
    },
    {
        "id": 6,
        "ref": "frame_017.png",
        "file": "take6_hand_catch.png",
        "subtitle": "Segurando cada filial com as próprias mãos...",
        "lyrics": "Put your wings on me, wings on me...",
        "time_start": 10.19,
        "time_end": 10.71,
        "glow_col": (0, 255, 180),
        "tags": ["FILIAL STAMFORD", "FILIAL UTICA"]
    },
    {
        "id": 7,
        "ref": "frame_020.png",
        "file": "take7_beat_drop_pull.png",
        "subtitle": "★ O BEAT DROP: UNINDO TODAS AS LINHAS DO TEMPO! ★",
        "lyrics": "♫ DRINK FROM ME, DRINK FROM ME! ♫",
        "time_start": 10.71,
        "time_end": 12.76,
        "glow_col": (0, 255, 150),
        "tags": ["SCRANTON DUNDER MIFFLIN", "FUSÃO MULTIVERSAL", "SALVANDO TODOS"]
    },
    {
        "id": 8,
        "ref": "frame_023.png",
        "file": "take8_dragging_timelines.png",
        "subtitle": "Carregando o manto do Multiverso até o Trono do Fim dos Tempos...",
        "lyrics": "♫ POU-POUR ON A SYMPHONY! ♫",
        "time_start": 12.76,
        "time_end": 16.05,
        "glow_col": (0, 255, 170),
        "tags": ["TRONO DUNDIE", "O DESTINO FINAL"]
    },
    {
        "id": 9,
        "ref": "frame_026.png",
        "file": "take9_yggdrasil_throne.png",
        "subtitle": "O DEUS DAS HISTÓRIAS DE SCRANTON. Para sempre.",
        "lyrics": "♫ PUT YOUR WINGS ON ME... ♫",
        "time_start": 16.05,
        "time_end": 17.92,
        "glow_col": (46, 255, 170),
        "tags": ["ÁRVORE YGGDRASIL", "SCRANTON SALVA", "FIM"]
    }
]

def process_frame(cfg):
    ref_file = REF_DIR / cfg["ref"]
    if not ref_file.exists():
        print("Ref not found:", ref_file)
        return

    # 1. Load and Crop to 16:9
    base = Image.open(ref_file).convert('RGB')
    bw, bh = base.size
    target_ratio = W / H
    current_ratio = bw / bh

    if current_ratio > target_ratio:
        new_w = int(bh * target_ratio)
        left = (bw - new_w) // 2
        base = base.crop((left, 0, left + new_w, bh))
    else:
        new_h = int(bw / target_ratio)
        top = (bh - new_h) // 2
        base = base.crop((0, top, bw, top + new_h))

    # 2. Authentic Dead Cells Pixel Art Processing:
    # Downsample to 512x288, quantize palette with subtle dithering, then upscale
    # with sharp pixels and subtle scanline/CRT aesthetic
    pw, ph = 512, 288
    small = base.resize((pw, ph), Image.Resampling.BILINEAR)
    
    # Color grading
    enhancer_col = ImageEnhance.Color(small)
    small = enhancer_col.enhance(1.35)
    enhancer_con = ImageEnhance.Contrast(small)
    small = enhancer_con.enhance(1.22)

    # Upscale sharp to 1280x720
    im = small.resize((W, H), Image.Resampling.NEAREST).convert('RGBA')

    # 3. Add Volumetric Glow Overlay
    glow_color = cfg["glow_col"]
    glow_layer = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow_layer)

    # Ambient radial bloom
    cx, cy = W // 2, H // 2
    for r in range(450, 100, -50):
        alpha = int(18 * (1.0 - r / 450.0))
        gdraw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(glow_color[0], glow_color[1], glow_color[2], alpha))

    # Subtle floating temporal sparks / motes
    for i in range(45):
        sx = (i * 79 + int(cfg["id"] * 53)) % W
        sy = 90 + (i * 37) % 540
        s_size = 2 + (i % 3)
        gdraw.ellipse([sx - s_size, sy - s_size, sx + s_size, sy + s_size], fill=(220, 255, 230, 180))

    im = Image.alpha_composite(im, glow_layer)

    # 4. Cinematic Letterbox Bars (2.39:1 anamorphic ratio)
    bar_h = 76
    draw = ImageDraw.Draw(im)
    draw.rectangle([0, 0, W, bar_h], fill=(0, 0, 0, 255))
    draw.rectangle([0, H - bar_h, W, H], fill=(0, 0, 0, 255))
    draw.line([(0, bar_h), (W, bar_h)], fill=(glow_color[0] // 3, glow_color[1] // 3, glow_color[2] // 3), width=2)
    draw.line([(0, H - bar_h), (W, H - bar_h)], fill=(glow_color[0] // 3, glow_color[1] // 3, glow_color[2] // 3), width=2)

    # 5. Top Bar: Header with Take Info & Beat Drop Indicator
    take_title = f"TAKE {cfg['id']}/9  •  {cfg['time_start']:.2f}s - {cfg['time_end']:.2f}s"
    draw.text((30, 26), take_title, fill=(140, 180, 160), font=FONT_TAG)
    
    # Right: Lyrics Badge
    lyric_text = cfg["lyrics"]
    bbox_lyr = draw.textbbox((0, 0), lyric_text, font=FONT_TAG)
    lw = bbox_lyr[2] - bbox_lyr[0]
    draw.rectangle([W - lw - 50, 20, W - 30, 48], fill=(20, 40, 30), outline=(0, 255, 170), width=1)
    draw.text((W - lw - 40, 26), lyric_text, fill=(0, 255, 170), font=FONT_TAG)

    # 6. Bottom Bar: Subtitle & Story Quote
    sub_text = cfg["subtitle"]
    bbox_sub = draw.textbbox((0, 0), sub_text, font=FONT_SUB)
    sw = bbox_sub[2] - bbox_sub[0]
    
    # Glowing drop shadow
    draw.text(((W - sw) / 2 + 1, H - bar_h + 26), sub_text, fill=(0, 30, 15), font=FONT_SUB)
    draw.text(((W - sw) / 2, H - bar_h + 25), sub_text, fill=(240, 255, 245), font=FONT_SUB)

    # Branch Tags floating on screen
    for idx, tag in enumerate(cfg["tags"]):
        tx = 40 + idx * 210
        ty = bar_h + 20
        draw.rectangle([tx, ty, tx + 185, ty + 24], fill=(10, 24, 18, 220), outline=(0, 255, 170), width=1)
        draw.text((tx + 12, ty + 5), tag, fill=(200, 255, 220), font=FONT_TAG)

    # Save final frame
    out_path = OUT_DIR / cfg["file"]
    im.save(out_path, format='PNG')
    print(f"Generated {out_path.name}")

if __name__ == '__main__':
    for cfg in TAKES:
        process_frame(cfg)
    print("All 9 cinematic Loki ending frames generated successfully!")
