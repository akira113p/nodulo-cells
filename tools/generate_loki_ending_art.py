#!/usr/bin/env python3
"""
Generates the 9 cinematic cutscene takes for the 'Loki Season 2 Finale' edit
reimagined for The Office Cells (The God of Scranton Stories).
Uses the exact camera composition, color palette and pacing from lokmi video 1.mp4
"""

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells')
OUT_DIR = ROOT / 'assets' / 'sprites' / 'loki_cutscene'
OUT_DIR.mkdir(parents=True, exist_ok=True)
REF_DIR = ROOT / 'assets' / 'loki_edit_ref'

W, H = 1280, 720

try:
    FONT_TITLE = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 26)
    FONT_SUB = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 18)
    FONT_QUOTE = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Oblique.ttf", 20)
except:
    FONT_TITLE = FONT_SUB = FONT_QUOTE = ImageFont.load_default()

def draw_letterbox(draw, text_quote=""):
    # 2.39:1 Cinematic Letterbox Bars
    bar_h = 75
    draw.rectangle([0, 0, W, bar_h], fill=(0, 0, 0, 255))
    draw.rectangle([0, H - bar_h, W, H], fill=(0, 0, 0, 255))
    draw.line([(0, bar_h), (W, bar_h)], fill=(20, 30, 25), width=2)
    draw.line([(0, H - bar_h), (W, H - bar_h)], fill=(20, 30, 25), width=2)
    if text_quote:
        bbox = draw.textbbox((0, 0), text_quote, font=FONT_QUOTE)
        tw = bbox[2] - bbox[0]
        draw.text(((W - tw) / 2, H - bar_h + 24), text_quote, fill=(200, 240, 210), font=FONT_QUOTE)

# --- TAKE 1: The Scranton TVA Blast Door Opens (0.0s - 1.05s) ---
def render_take1():
    im = Image.new('RGBA', (W, H), (14, 12, 10, 255))
    draw = ImageDraw.Draw(im)

    # Ambient golden smoke and mist
    for i in range(120):
        gx = (i * 97) % W
        gy = 100 + (i * 37) % 500
        r = 60 + (i % 7) * 15
        draw.ellipse([gx - r, gy - r, gx + r, gy + r], fill=(210, 160, 70, 8))

    # Circular Blast Door Frame
    cx, cy = W // 2, H // 2
    draw.ellipse([cx - 280, cy - 280, cx + 280, cy + 280], fill=(22, 20, 18), outline=(180, 140, 60), width=16)
    draw.ellipse([cx - 260, cy - 260, cx + 260, cy + 260], outline=(100, 80, 40), width=6)

    # Vault Gears and Pistons
    draw.rectangle([cx - 320, cy - 35, cx - 270, cy + 35], fill=(140, 110, 50))
    draw.rectangle([cx + 270, cy - 35, cx + 320, cy + 35], fill=(140, 110, 50))

    # Deep temporal chamber glow
    draw.ellipse([cx - 210, cy - 230, cx + 210, cy + 230], fill=(240, 200, 110, 45))

    # Silhouetted Protagonist standing in doorway
    # Long trench coat, head flaming
    px, py = cx, cy + 50
    draw.rectangle([px - 22, py - 40, px + 22, py + 120], fill=(25, 20, 18)) # Body
    draw.polygon([(px - 35, py + 120), (px + 35, py + 120), (px + 20, py), (px - 20, py)], fill=(20, 16, 14)) # Coat
    # Head / Flaming Eye
    draw.ellipse([px - 16, py - 70, px + 16, py - 40], fill=(220, 100, 30))
    draw.ellipse([px - 8, py - 60, px + 8, py - 45], fill=(255, 220, 80))

    draw_letterbox(draw, "\"O Tear Temporal de Scranton está colapsando...\"")
    im.save(OUT_DIR / 'take1_blast_door.png')
    print("Take 1 saved.")

# --- TAKE 2: Walking into the Temporal Gale (1.05s - 3.24s) ---
def render_take2():
    im = Image.new('RGBA', (W, H), (22, 18, 14, 255))
    draw = ImageDraw.Draw(im)

    # Gangway catwalk stretching to vanishing point
    draw.polygon([(W * 0.42, H), (W * 0.58, H), (W * 0.52, 280), (W * 0.48, 280)], fill=(35, 30, 25))
    # Catwalk grating lines
    for y in range(290, H, 25):
        w_spread = (y - 280) * 0.16
        draw.line([(W * 0.5 - w_spread, y), (W * 0.5 + w_spread, y)], fill=(80, 65, 45), width=2)

    # Intense cosmic wind particles (loose papers, sparks)
    for i in range(160):
        sx = (i * 83) % W
        sy = 80 + (i * 47) % 560
        slen = 40 + (i % 5) * 20
        draw.line([(sx, sy), (sx + slen, sy - 8)], fill=(255, 210, 120, 90), width=1)
        # Flying Dunder Mifflin documents
        if i % 6 == 0:
            draw.rectangle([sx, sy, sx + 12, sy + 16], fill=(240, 240, 230, 120))

    # Mid-shot of Protagonist walking forward into camera
    # Trench coat flaring open wildly in the wind
    cx, cy = W // 2, H // 2 + 30
    # Billowing coat
    draw.polygon([(cx - 85, cy + 180), (cx - 150, cy + 90), (cx - 40, cy - 20), (cx, cy + 60)], fill=(45, 32, 24))
    draw.polygon([(cx + 85, cy + 180), (cx + 150, cy + 90), (cx + 40, cy - 20), (cx, cy + 60)], fill=(45, 32, 24))
    # Torso (White office shirt & tie flapping)
    draw.rectangle([cx - 40, cy - 20, cx + 40, cy + 110], fill=(225, 225, 230))
    draw.line([(cx, cy - 20), (cx + 35, cy + 50)], fill=(180, 40, 40), width=8) # Tie flapping right
    # Head with intense glowing eye facing destiny
    draw.ellipse([cx - 28, cy - 80, cx + 28, cy - 24], fill=(220, 80, 20))
    draw.ellipse([cx - 14, cy - 65, cx + 14, cy - 35], fill=(255, 230, 100))

    draw_letterbox(draw, "\"Eu sei o que tenho que fazer...\"")
    im.save(OUT_DIR / 'take2_gangway_walk.png')
    print("Take 2 saved.")

# --- TAKE 3: The Temporal Radiation & Metamorphosis (3.24s - 8.52s) ---
def render_take3():
    im = Image.new('RGBA', (W, H), (10, 18, 14, 255))
    draw = ImageDraw.Draw(im)

    # Green & golden cosmic radiation streams washing over scene
    for i in range(180):
        gx = (i * 61) % W
        gy = 80 + (i * 31) % 560
        r = 50 + (i % 8) * 12
        draw.ellipse([gx - r, gy - r, gx + r, gy + r], fill=(46, 204, 113, 14))

    # Emerald temporal filaments crackling
    for i in range(25):
        x1 = (i * 53) % W
        y1 = 0
        x2 = x1 + (i % 5 - 2) * 80
        y2 = H
        draw.line([(x1, y1), (x2, y2)], fill=(0, 255, 170, 40), width=2)

    # Metamorphosis of Protagonist:
    # Corporate suit disintegrating into green mystical robe / cape of stories
    cx, cy = W // 2, H // 2 + 20
    # Flowing emerald cape
    draw.polygon([(cx - 140, cy + 220), (cx - 170, cy + 60), (cx - 45, cy - 30)], fill=(18, 92, 52))
    draw.polygon([(cx + 140, cy + 220), (cx + 170, cy + 60), (cx + 45, cy - 30)], fill=(18, 92, 52))
    # Robe body
    draw.rectangle([cx - 45, cy - 30, cx + 45, cy + 130], fill=(26, 45, 34))

    # The Iconic Horns of Destiny forming from emerald cosmic flame!
    draw.ellipse([cx - 30, cy - 90, cx + 30, cy - 30], fill=(46, 204, 113))
    draw.ellipse([cx - 15, cy - 75, cx + 15, cy - 45], fill=(220, 255, 230))
    # Left Horn
    draw.polygon([(cx - 20, cy - 85), (cx - 65, cy - 170), (cx - 15, cy - 110)], fill=(18, 92, 52), outline=(46, 204, 113), width=3)
    # Right Horn
    draw.polygon([(cx + 20, cy - 85), (cx + 65, cy - 170), (cx + 15, cy - 110)], fill=(18, 92, 52), outline=(46, 204, 113), width=3)

    draw_letterbox(draw, "\"Eu sei o tipo de chefe... o tipo de estagiário que preciso ser.\"")
    im.save(OUT_DIR / 'take3_metamorphosis.png')
    print("Take 3 saved.")

# --- TAKE 4: Extreme Close-Up of Fierce Determination (8.52s - 9.52s) ---
def render_take4():
    im = Image.new('RGBA', (W, H), (12, 24, 18, 255))
    draw = ImageDraw.Draw(im)

    # Radiant golden-emerald rim lighting
    cx, cy = W // 2, H // 2 - 10
    for r in range(400, 100, -30):
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(46, 204, 113, 8))

    # Huge close-up of Hero's Face and Horn Crown
    # Massive Horns arching upward
    draw.polygon([(cx - 90, cy - 80), (cx - 240, cy - 280), (cx - 70, cy - 160)], fill=(20, 65, 40), outline=(0, 255, 170), width=4)
    draw.polygon([(cx + 90, cy - 80), (cx + 240, cy - 280), (cx + 70, cy - 160)], fill=(20, 65, 40), outline=(0, 255, 170), width=4)

    # Face silhouette with glowing eyes and Dundie crest on forehead
    draw.ellipse([cx - 110, cy - 110, cx + 110, cy + 130], fill=(16, 32, 24), outline=(46, 204, 113), width=3)
    # Blazing Determined Eyes
    draw.ellipse([cx - 55, cy - 20, cx - 15, cy + 10], fill=(0, 255, 170))
    draw.ellipse([cx - 45, cy - 12, cx - 25, cy + 2], fill=(255, 255, 255))
    draw.ellipse([cx + 15, cy - 20, cx + 55, cy + 10], fill=(0, 255, 170))
    draw.ellipse([cx + 25, cy - 12, cx + 45, cy + 2], fill=(255, 255, 255))

    # Green magic crackling across cheekbones
    draw.line([(cx - 80, cy + 10), (cx - 40, cy + 40), (cx - 60, cy + 60)], fill=(120, 255, 200), width=3)
    draw.line([(cx + 80, cy + 10), (cx + 40, cy + 40), (cx + 60, cy + 60)], fill=(120, 255, 200), width=3)

    draw_letterbox(draw, "\"Por você, Michael... Por todos vocês em Scranton.\"")
    im.save(OUT_DIR / 'take4_face_determination.png')
    print("Take 4 saved.")

# --- TAKE 5: The Multiverse Loom Shatters (9.52s - 10.19s) ---
def render_take5():
    im = Image.new('RGBA', (W, H), (5, 8, 12, 255))
    draw = ImageDraw.Draw(im)

    # Central Loom explosion
    cx, cy = W // 2, H // 2
    # Expanding shockwave rings
    for r in [80, 160, 240, 340, 480]:
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(255, 240, 180, 160), width=4)
        draw.ellipse([cx - r - 20, cy - r - 20, cx + r + 20, cy + r + 20], outline=(46, 204, 113, 100), width=3)

    # Hundreds of dying timelines bursting out into cosmic void
    for i in range(70):
        angle = (i / 70.0) * math.tau
        dist = 220 + (i % 7) * 70
        ex = cx + math.cos(angle) * dist
        ey = cy + math.sin(angle) * dist
        # Curving timeline strand
        ctrl_x = cx + math.cos(angle + 0.3) * (dist * 0.5)
        ctrl_y = cy + math.sin(angle + 0.3) * (dist * 0.5)
        draw.line([(cx, cy), (ctrl_x, ctrl_y)], fill=(0, 255, 170, 180), width=3)
        draw.line([(ctrl_x, ctrl_y), (ex, ey)], fill=(180, 255, 210, 120), width=2)
        draw.ellipse([ex - 4, ey - 4, ex + 4, ey + 4], fill=(255, 255, 200))

    draw_letterbox(draw, "\"O Tear se rompeu! As linhas do tempo estão morrendo!\"")
    im.save(OUT_DIR / 'take5_loom_shatter.png')
    print("Take 5 saved.")

# --- TAKE 6: Hands Catching the Timelines (10.19s - 10.71s) ---
def render_take6():
    im = Image.new('RGBA', (W, H), (8, 16, 12, 255))
    draw = ImageDraw.Draw(im)

    # Close-up of glowing hands catching raw temporal ribbons
    # Left Hand reaching from bottom-left
    draw.polygon([(180, H), (260, H), (340, 440), (280, 420)], fill=(28, 48, 36))
    # Fingers grasping
    for fi in range(4):
        fx = 280 + fi * 22
        fy = 410 - fi * 8
        draw.rectangle([fx, fy, fx + 16, fy + 45], fill=(45, 80, 60))
        # Green electrical arcs on fingertips
        draw.line([(fx + 8, fy), (fx + 14, fy - 25), (fx + 2, fy - 40)], fill=(0, 255, 200), width=3)

    # Right Hand reaching from bottom-right
    draw.polygon([(W - 180, H), (W - 260, H), (W - 340, 440), (W - 280, 420)], fill=(28, 48, 36))
    for fi in range(4):
        fx = W - 340 + fi * 22
        fy = 410 - (3 - fi) * 8
        draw.rectangle([fx, fy, fx + 16, fy + 45], fill=(45, 80, 60))
        draw.line([(fx + 8, fy), (fx + 2, fy - 25), (fx + 14, fy - 40)], fill=(0, 255, 200), width=3)

    # Vibrant glowing timelines passing through the grasp
    for li in range(12):
        ly = 200 + li * 28
        draw.line([(0, ly - 50), (W // 2, ly), (W, ly - 30)], fill=(0, 255, 170, 220), width=5)
        draw.line([(0, ly - 50), (W // 2, ly), (W, ly - 30)], fill=(255, 255, 255, 180), width=2)

    draw_letterbox(draw, "\"Segurando cada ramo... Cada vida.\"")
    im.save(OUT_DIR / 'take6_hand_catch.png')
    print("Take 6 saved.")

# --- TAKE 7: THE BEAT DROP: Straining to Pull the Multiverse (10.71s - 12.76s) ---
def render_take7():
    im = Image.new('RGBA', (W, H), (6, 14, 10, 255))
    draw = ImageDraw.Draw(im)

    # Huge emerald shockwave & glowing temporal vortex
    cx, cy = W // 2, H // 2
    for r in range(500, 60, -40):
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(0, 255, 170, 10))

    # Giant bundle of timeline ropes converging into Hero's fists!
    # Left timeline bunch
    for bi in range(20):
        bx = (bi * 24)
        by = 80 + (bi * 28)
        draw.line([(0, by), (cx - 60, cy + 30)], fill=(0, 255, 150, 190), width=4)
        draw.line([(0, by), (cx - 60, cy + 30)], fill=(255, 255, 255, 140), width=1)

    # Right timeline bunch
    for bi in range(20):
        bx = W - (bi * 24)
        by = 80 + (bi * 28)
        draw.line([(W, by), (cx + 60, cy + 30)], fill=(0, 255, 150, 190), width=4)
        draw.line([(W, by), (cx + 60, cy + 30)], fill=(255, 255, 255, 140), width=1)

    # Hero pulling with supreme physical strain (Beat drop pose)
    # Head tilted back, horns glowing with incandescent power
    draw.polygon([(cx - 70, cy + 220), (cx + 70, cy + 220), (cx + 40, cy + 20), (cx - 40, cy + 20)], fill=(20, 60, 40))
    # Huge emerald horn crown blazing
    draw.polygon([(cx - 25, cy - 80), (cx - 110, cy - 200), (cx - 15, cy - 120)], fill=(10, 45, 28), outline=(0, 255, 170), width=4)
    draw.polygon([(cx + 25, cy - 80), (cx + 110, cy - 200), (cx + 15, cy - 120)], fill=(10, 45, 28), outline=(0, 255, 170), width=4)
    # Glowing head
    draw.ellipse([cx - 35, cy - 90, cx + 35, cy - 25], fill=(0, 255, 170))
    draw.ellipse([cx - 20, cy - 75, cx + 20, cy - 40], fill=(255, 255, 255))

    draw_letterbox(draw, "\"DRINK FROM ME, DRINK FROM ME...\"")
    im.save(OUT_DIR / 'take7_beat_drop_pull.png')
    print("Take 7 saved.")

# --- TAKE 8: Dragging the Braid of Timelines up the Steps (12.76s - 16.05s) ---
def render_take8():
    im = Image.new('RGBA', (W, H), (4, 10, 8, 255))
    draw = ImageDraw.Draw(im)

    # Giant stone/paper steps leading to the Citadel at the End of Time
    for si in range(12):
        sy = 300 + si * 35
        sx = W * 0.28 + si * 18
        sw = W * 0.44 - si * 36
        draw.rectangle([sx, sy, sx + sw, sy + 30], fill=(24, 28, 30), outline=(50, 65, 60))
        # Golden reams of paper scattered on steps
        draw.rectangle([sx + 30, sy - 8, sx + 75, sy + 6], fill=(220, 200, 150))

    # Throne in distant background at top of steps
    tx, ty = W // 2, 220
    draw.polygon([(tx - 65, ty + 70), (tx + 65, ty + 70), (tx + 50, ty - 60), (tx - 50, ty - 60)], fill=(40, 50, 45), outline=(255, 215, 0), width=3)
    # Giant Dundie Trophy silhouette on throne crest
    draw.rectangle([tx - 12, ty - 85, tx + 12, ty - 60], fill=(255, 215, 0))
    draw.ellipse([tx - 10, ty - 105, tx + 10, ty - 85], fill=(255, 215, 0))

    # Hero walking up steps in three-quarters back view
    # Dragging behind him a massive radiant emerald braid of multiverse branches!
    hx, hy = W * 0.46, 380
    draw.rectangle([hx - 22, hy - 40, hx + 22, hy + 50], fill=(16, 40, 28))
    # Glowing Horns
    draw.polygon([(hx - 14, hy - 50), (hx - 45, hy - 110), (hx - 8, hy - 65)], fill=(0, 255, 170))
    draw.polygon([(hx + 14, hy - 50), (hx + 45, hy - 110), (hx + 8, hy - 65)], fill=(0, 255, 170))

    # Massive braided cloak of glowing timelines trailing down all the steps
    for ti in range(35):
        ty_offset = hy + 30 + ti * 9
        tx_offset = hx + (ti % 4 - 2) * 16 - ti * 3
        draw.line([(hx, hy + 20), (tx_offset, ty_offset)], fill=(0, 255, 170, 200), width=5)
        draw.line([(hx, hy + 20), (tx_offset, ty_offset)], fill=(255, 255, 220, 160), width=2)

    draw_letterbox(draw, "\"Subindo os degraus até o Trono no Fim dos Tempos...\"")
    im.save(OUT_DIR / 'take8_dragging_timelines.png')
    print("Take 8 saved.")

# --- TAKE 9: The God of Stories / Yggdrasil Throne (16.05s - 17.92s) ---
def render_take9():
    im = Image.new('RGBA', (W, H), (2, 8, 5, 255))
    draw = ImageDraw.Draw(im)

    cx, cy = W // 2, H // 2 - 20

    # THE YGGDRASIL MULTIVERSE TREE OF TIMELINES
    # Vast living tree branches arching across the entire cosmic sky
    for bi in range(60):
        angle = (bi / 60.0) * math.tau
        dist = 260 + (bi % 9) * 55
        ex = cx + math.cos(angle) * dist
        ey = cy + math.sin(angle) * dist
        # Tree branch curve
        draw.line([(cx, cy + 20), (ex, ey)], fill=(0, 255, 150, 160), width=4)
        draw.line([(cx, cy + 20), (ex, ey)], fill=(200, 255, 220, 110), width=2)
        # Multiverse leaf nodes (Scranton branches: Stamford, Utica, Nashua, Corporate)
        draw.ellipse([ex - 6, ey - 6, ex + 6, ey + 6], fill=(255, 240, 150))

    # The Golden Dundie Throne
    draw.polygon([
        (cx - 95, cy + 180),
        (cx + 95, cy + 180),
        (cx + 80, cy - 70),
        (cx - 80, cy - 70)
    ], fill=(20, 32, 26), outline=(255, 215, 0), width=3)

    # Hero seated on the throne
    # Emerald mantle cascading down, hands resting peacefully on timeline roots
    draw.rectangle([cx - 45, cy - 50, cx + 45, cy + 90], fill=(14, 45, 30))
    # Grand Horn Crown of the God of Stories
    draw.polygon([(cx - 30, cy - 100), (cx - 130, cy - 240), (cx - 20, cy - 140)], fill=(12, 38, 25), outline=(0, 255, 170), width=4)
    draw.polygon([(cx + 30, cy - 100), (cx + 130, cy - 240), (cx + 20, cy - 140)], fill=(12, 38, 25), outline=(0, 255, 170), width=4)

    # Peaceful, serene, emotional face of the God of Scranton Stories
    draw.ellipse([cx - 35, cy - 105, cx + 35, cy - 45], fill=(22, 55, 38), outline=(0, 255, 170), width=2)
    # Gentle smiling eyes & mouth
    draw.ellipse([cx - 18, cy - 80, cx - 6, cy - 70], fill=(0, 255, 170))
    draw.ellipse([cx + 6, cy - 80, cx + 18, cy - 70], fill=(0, 255, 170))
    draw.arc([cx - 15, cy - 68, cx + 15, cy - 56], 0.2, math.pi - 0.2, fill=(200, 255, 220), width=2)

    # Dundie Trophy held in center
    draw.rectangle([cx - 10, cy + 15, cx + 10, cy + 50], fill=(255, 215, 0))
    draw.ellipse([cx - 8, cy - 2, cx + 8, cy + 14], fill=(255, 235, 120))

    draw_letterbox(draw, "\"O DEUS DAS HISTÓRIAS DE SCRANTON. Para sempre.\"")
    im.save(OUT_DIR / 'take9_yggdrasil_throne.png')
    print("Take 9 saved.")

if __name__ == '__main__':
    render_take1()
    render_take2()
    render_take3()
    render_take4()
    render_take5()
    render_take6()
    render_take7()
    render_take8()
    render_take9()
    print("All 9 cinematic takes generated successfully!")
