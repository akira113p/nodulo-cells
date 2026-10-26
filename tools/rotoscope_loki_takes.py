#!/usr/bin/env python3
"""
Rotoscopes and stylizes the 9 takes from 'lokmi video 1.mp4' into
'The Office Cells: The God of Scranton Stories' cinematic ending.
"""

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageFont, ImageColor

ROOT = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells')
OUT_DIR = ROOT / 'assets' / 'sprites' / 'loki_cutscene'
OUT_DIR.mkdir(parents=True, exist_ok=True)
REF_DIR = ROOT / 'assets' / 'loki_edit_ref'

W, H = 1280, 720

try:
    FONT_TITLE = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 24)
    FONT_SUB = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 16)
    FONT_QUOTE = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Oblique.ttf", 19)
except:
    FONT_TITLE = FONT_SUB = FONT_QUOTE = ImageFont.load_default()

def letterbox(im, quote=""):
    draw = ImageDraw.Draw(im)
    bar_h = 75
    draw.rectangle([0, 0, W, bar_h], fill=(0, 0, 0, 255))
    draw.rectangle([0, H - bar_h, W, H], fill=(0, 0, 0, 255))
    draw.line([(0, bar_h), (W, bar_h)], fill=(15, 35, 25), width=2)
    draw.line([(0, H - bar_h), (W, H - bar_h)], fill=(15, 35, 25), width=2)
    if quote:
        bbox = draw.textbbox((0, 0), quote, font=FONT_QUOTE)
        tw = bbox[2] - bbox[0]
        # Shadow
        draw.text(((W - tw) / 2 + 1, H - bar_h + 26), quote, fill=(0, 20, 10), font=FONT_QUOTE)
        draw.text(((W - tw) / 2, H - bar_h + 25), quote, fill=(210, 255, 225), font=FONT_QUOTE)

def add_flaming_eye(im, cx, cy, rad=24, color_glow=(0, 255, 180), color_core=(255, 255, 240)):
    """Overlays the iconic Dead Cells flame head / eye glow onto the character"""
    glow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    
    # Multilayered ethereal flame
    for r in range(rad * 3, rad, -4):
        alpha = int(45 * (1.0 - r / (rad * 3)))
        gdraw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(color_glow[0], color_glow[1], color_glow[2], alpha))
    
    # Flame tendrils rising upward
    for i in range(8):
        fx = cx + (i - 3.5) * (rad * 0.4)
        fy = cy - rad * 1.5 - (i % 3) * (rad * 0.6)
        gdraw.ellipse([fx - rad*0.4, fy - rad*0.6, fx + rad*0.4, fy + rad*0.6], fill=(color_glow[0], color_glow[1], color_glow[2], 80))
    
    # Bright center core
    gdraw.ellipse([cx - rad * 0.7, cy - rad * 0.7, cx + rad * 0.7, cy + rad * 0.7], fill=(color_glow[0], color_glow[1], color_glow[2], 220))
    gdraw.ellipse([cx - rad * 0.35, cy - rad * 0.35, cx + rad * 0.35, cy + rad * 0.35], fill=(color_core[0], color_core[1], color_core[2], 255))
    
    glow = glow.filter(ImageFilter.GaussianBlur(radius=2))
    im.alpha_composite(glow)

def add_horns(im, cx, cy, span=160, height=220, color_outer=(0, 255, 170), color_inner=(15, 60, 40)):
    """Overlays the iconic curved God of Stories horns onto the head"""
    overlay = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    odraw = ImageDraw.Draw(overlay)
    
    # Left Horn
    pts_left = [
        (cx - 25, cy - 20),
        (cx - span * 0.6, cy - height * 0.45),
        (cx - span, cy - height),
        (cx - span * 0.82, cy - height * 0.85),
        (cx - span * 0.45, cy - height * 0.35),
        (cx - 15, cy - 35)
    ]
    odraw.polygon(pts_left, fill=(color_inner[0], color_inner[1], color_inner[2], 240), outline=(color_outer[0], color_outer[1], color_outer[2], 255))
    
    # Right Horn
    pts_right = [
        (cx + 25, cy - 20),
        (cx + span * 0.6, cy - height * 0.45),
        (cx + span, cy - height),
        (cx + span * 0.82, cy - height * 0.85),
        (cx + span * 0.45, cy - height * 0.35),
        (cx + 15, cy - 35)
    ]
    odraw.polygon(pts_right, fill=(color_inner[0], color_inner[1], color_inner[2], 240), outline=(color_outer[0], color_outer[1], color_outer[2], 255))
    
    # Horn Glow
    glow = overlay.filter(ImageFilter.GaussianBlur(radius=6))
    im.alpha_composite(glow)
    im.alpha_composite(overlay)

def add_timeline_strands(im, strands):
    """Draws glowing multiverse timeline ribbons with core and aura"""
    glow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    core = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    cdraw = ImageDraw.Draw(core)
    
    for (pts, width, col_glow, col_core) in strands:
        # Outer glow
        gdraw.line(pts, fill=col_glow, width=width * 3)
        # Inner vibrant strand
        cdraw.line(pts, fill=col_core, width=width)
        
    glow = glow.filter(ImageFilter.GaussianBlur(radius=4))
    im.alpha_composite(glow)
    im.alpha_composite(core)

# Map the 9 cuts
TAKES_CONFIG = [
    {
        "name": "take1_blast_door.png",
        "ref": "frame_001.png",
        "quote": "\"O Tear Temporal de Scranton está colapsando...\"",
        "eye": (640, 310, 14),
        "horns": None,
        "tint": (1.05, 0.95, 0.75), # Golden amber TVA blast door
        "strands": []
    },
    {
        "name": "take2_gangway_walk.png",
        "ref": "frame_004.png",
        "quote": "\"Eu sei o que tenho que fazer...\"",
        "eye": (675, 235, 18),
        "horns": None,
        "tint": (1.0, 1.05, 0.9),
        "strands": []
    },
    {
        "name": "take3_metamorphosis.png",
        "ref": "frame_007.png",
        "quote": "\"Eu sei o tipo de chefe... o tipo de estagiário que preciso ser.\"",
        "eye": (660, 240, 18),
        "horns": (660, 240, 110, 150),
        "tint": (0.85, 1.25, 0.95), # Emerald metamorphosis
        "strands": [
            ([(660, 240), (750, 480), (900, 700)], 4, (0, 255, 170, 180), (220, 255, 240, 240)),
            ([(640, 260), (500, 500), (320, 720)], 4, (0, 255, 170, 180), (220, 255, 240, 240)),
        ]
    },
    {
        "name": "take4_face_determination.png",
        "ref": "frame_013.png",
        "quote": "\"Por você, Michael... Por todos vocês em Scranton.\"",
        "eye": (640, 340, 26),
        "horns": (640, 280, 190, 240),
        "tint": (0.9, 1.2, 1.0),
        "strands": []
    },
    {
        "name": "take5_loom_shatter.png",
        "ref": "frame_015.png",
        "quote": "\"O Tear se rompeu! As linhas do tempo estão morrendo!\"",
        "eye": None,
        "horns": None,
        "tint": (0.7, 1.3, 1.1),
        "strands": [
            ([(640, 360), (200, 180), (0, 150)], 5, (0, 255, 170, 200), (255, 255, 255, 255)),
            ([(640, 360), (1080, 180), (1280, 150)], 5, (0, 255, 170, 200), (255, 255, 255, 255)),
            ([(640, 360), (300, 550), (0, 600)], 6, (0, 255, 150, 200), (255, 255, 255, 255)),
            ([(640, 360), (980, 550), (1280, 600)], 6, (0, 255, 150, 200), (255, 255, 255, 255)),
        ]
    },
    {
        "name": "take6_hand_catch.png",
        "ref": "frame_017.png",
        "quote": "\"Segurando cada ramo... Cada vida.\"",
        "eye": None,
        "horns": None,
        "tint": (0.8, 1.3, 1.0),
        "strands": [
            ([(0, 320), (450, 390), (800, 420), (1280, 300)], 7, (0, 255, 170, 240), (255, 255, 255, 255)),
            ([(0, 420), (480, 430), (840, 440), (1280, 410)], 6, (0, 255, 170, 220), (255, 255, 255, 255)),
        ]
    },
    {
        "name": "take7_beat_drop_pull.png",
        "ref": "frame_020.png",
        "quote": "\"DRINK FROM ME, DRINK FROM ME...\"",
        "eye": (640, 320, 22),
        "horns": (640, 290, 180, 250),
        "tint": (0.8, 1.35, 1.15),
        "strands": [
            ([(0, 180), (350, 280), (640, 380)], 8, (0, 255, 170, 250), (255, 255, 255, 255)),
            ([(0, 320), (380, 360), (640, 380)], 8, (0, 255, 170, 250), (255, 255, 255, 255)),
            ([(0, 520), (420, 440), (640, 380)], 8, (0, 255, 170, 250), (255, 255, 255, 255)),
            ([(1280, 180), (930, 280), (640, 380)], 8, (0, 255, 170, 250), (255, 255, 255, 255)),
            ([(1280, 320), (900, 360), (640, 380)], 8, (0, 255, 170, 250), (255, 255, 255, 255)),
            ([(1280, 520), (860, 440), (640, 380)], 8, (0, 255, 170, 250), (255, 255, 255, 255)),
        ]
    },
    {
        "name": "take8_dragging_timelines.png",
        "ref": "frame_023.png",
        "quote": "\"Subindo os degraus até o Trono no Fim dos Tempos...\"",
        "eye": (610, 365, 16),
        "horns": (610, 350, 90, 130),
        "tint": (0.85, 1.25, 1.05),
        "strands": [
            ([(610, 420), (620, 520), (590, 620), (550, 720)], 10, (0, 255, 170, 240), (255, 255, 255, 255)),
            ([(610, 420), (640, 530), (660, 630), (680, 720)], 8, (0, 255, 170, 240), (255, 255, 255, 255)),
            ([(610, 420), (580, 500), (520, 600), (460, 720)], 8, (0, 255, 170, 240), (255, 255, 255, 255)),
        ]
    },
    {
        "name": "take9_yggdrasil_throne.png",
        "ref": "frame_026.png",
        "quote": "\"O DEUS DAS HISTÓRIAS DE SCRANTON. Para sempre.\"",
        "eye": (640, 325, 20),
        "horns": (640, 270, 190, 260),
        "tint": (0.8, 1.35, 1.1),
        "strands": [
            ([(640, 360), (400, 180), (100, 80)], 6, (0, 255, 170, 220), (255, 255, 255, 255)),
            ([(640, 360), (880, 180), (1180, 80)], 6, (0, 255, 170, 220), (255, 255, 255, 255)),
            ([(640, 360), (280, 340), (0, 320)], 7, (0, 255, 170, 220), (255, 255, 255, 255)),
            ([(640, 360), (1000, 340), (1280, 320)], 7, (0, 255, 170, 220), (255, 255, 255, 255)),
            ([(640, 360), (450, 560), (150, 720)], 8, (0, 255, 170, 220), (255, 255, 255, 255)),
            ([(640, 360), (830, 560), (1130, 720)], 8, (0, 255, 170, 220), (255, 255, 255, 255)),
        ]
    }
]

def rotoscope_all():
    print("Rotoscoping all 9 takes from reference video...")
    
    for cfg in TAKES_CONFIG:
        ref_path = REF_DIR / cfg["ref"]
        if not ref_path.exists():
            print(f"Warning: {ref_path} not found!")
            continue
            
        base = Image.open(ref_path).convert('RGB')
        # Scale to 1280x720 keeping center crop
        bw, bh = base.size
        target_ratio = W / H
        current_ratio = bw / bh
        
        if current_ratio > target_ratio:
            # Crop width
            new_w = int(bh * target_ratio)
            left = (bw - new_w) // 2
            base = base.crop((left, 0, left + new_w, bh))
        else:
            # Crop height
            new_h = int(bw / target_ratio)
            top = (bh - new_h) // 2
            base = base.crop((0, top, bw, top + new_h))
            
        im = base.resize((W, H), Image.Resampling.LANCZOS).convert('RGBA')
        
        # Color grading and cinematic contrast
        enhancer_col = ImageEnhance.Color(im)
        im = enhancer_col.enhance(1.25)
        enhancer_con = ImageEnhance.Contrast(im)
        im = enhancer_con.enhance(1.18)
        
        # Apply emerald / temporal tint
        tint = cfg["tint"]
        r, g, b, a = im.split()
        r = r.point(lambda i: min(255, int(i * tint[0])))
        g = g.point(lambda i: min(255, int(i * tint[1])))
        b = b.point(lambda i: min(255, int(i * tint[2])))
        im = Image.merge('RGBA', (r, g, b, a))
        
        # Add Glowing Timeline Strands
        if cfg["strands"]:
            add_timeline_strands(im, cfg["strands"])
            
        # Add Horns if applicable
        if cfg["horns"]:
            hx, hy, span, height = cfg["horns"]
            add_horns(im, hx, hy, span=span, height=height)
            
        # Add Flaming Eye / Dead Cells core if applicable
        if cfg["eye"]:
            ex, ey, erad = cfg["eye"]
            add_flaming_eye(im, ex, ey, rad=erad)
            
        # Subtle pixel art dithering / texture
        # Letterbox with Subtitle Quote
        letterbox(im, cfg["quote"])
        
        out_file = OUT_DIR / cfg["name"]
        im.save(out_file, format='PNG')
        print(f"Saved: {out_file.name}")

if __name__ == '__main__':
    rotoscope_all()
