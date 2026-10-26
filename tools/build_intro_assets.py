#!/usr/bin/env python3
"""
Prepares all authentic cutscene frames and cards for the iconic
'THE OFFICE' opening sequence in Dead Cells pixel art style.
Generates:
- 01_scranton_sign.png (Scranton Welcomes You)
- 02_dunder_warehouse.png (Dunder Mifflin industrial plant)
- 03_paper_shredder.png (Paper shredder + rubber stamp DUNDER MIFFLIN)
- 04_michael_dundie.png (Michael with World's Best Boss mug & Dundie)
- 05_dwight_bobblehead.png (Dwight with his bobblehead & glare)
- 06_jim_camera_smirk.png (Jim looking at camera + Jell-O stapler)
- 07_pam_reception.png (Pam answering phone at reception)
- 08_bullpen_montage.png (Kevin with chili, Stanley with crosswords, Angela with cat)
- 09_the_office_cells_logo.png (Iconic Dunder Mifflin font logo with CELLS in gold)
"""

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

PROJECT_ROOT = Path('/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells')
INTRO_DIR = PROJECT_ROOT / 'assets' / 'sprites' / 'intro'
INTRO_DIR.mkdir(parents=True, exist_ok=True)

CODEX_DIR = Path('/home/samuel/.codex/generated_images/01a175b8-4543-71b0-a32d-6d60507188b8')
CAST_DIR = PROJECT_ROOT / 'assets' / 'sprites' / 'npcs' / 'cast_hd'

TARGET_W, TARGET_H = 1280, 720

def crop_and_fit(src_img: Image.Image, target_size=(TARGET_W, TARGET_H)) -> Image.Image:
    """Scales and centers an image preserving aspect ratio to fit 16:9 canvas."""
    tw, th = target_size
    sw, sh = src_img.size
    scale = max(tw / sw, th / sh)
    nw, nh = int(sw * scale), int(sh * scale)
    resized = src_img.resize((nw, nh), Image.LANCZOS)
    
    # Center crop
    left = (nw - tw) // 2
    top = (nh - th) // 2
    return resized.crop((left, top, left + tw, top + th))

def build_intro_assets():
    print("Building Intro Cutscene Assets...")
    
    # 1. Montage source (Warehouse, Scranton sign, Stapler in Jell-O)
    montage_path = CODEX_DIR / 'exec-e4c76f94-71de-4a27-8a81-fda8ce3245ff.png'
    if montage_path.exists():
        montage = Image.open(montage_path).convert('RGB')
        # Panel 1: Dunder Mifflin warehouse
        p1 = montage.crop((0, 0, 724, 724))
        crop_and_fit(p1).save(INTRO_DIR / '02_dunder_warehouse.png')
        print("Created 02_dunder_warehouse.png")
        
        # Panel 2: Scranton Welcomes You highway sign
        p2 = montage.crop((724, 0, 1448, 724))
        crop_and_fit(p2).save(INTRO_DIR / '01_scranton_sign.png')
        print("Created 01_scranton_sign.png")
        
        # Panel 3: Jim's desk with Stapler in Jell-O & phone
        p3 = montage.crop((1448, 0, 2172, 724))
        crop_and_fit(p3).save(INTRO_DIR / '06_jello_stapler.png')
        print("Created 06_jello_stapler.png")

    # Office background for character cards
    office_bg_path = CODEX_DIR / 'exec-aaf89c9c-537f-4889-bd24-2ea63b6fedfa.png'
    office_bg = Image.open(office_bg_path).convert('RGB') if office_bg_path.exists() else None

    # Helper to compose character portrait on blurred/warm office background
    def make_character_card(char_name: str, out_filename: str, caption_title: str, caption_sub: str, bg_crop_box=None, char_scale=1.55, char_offset=(780, 80)):
        card = Image.new('RGB', (TARGET_W, TARGET_H), (15, 20, 32))
        
        if office_bg:
            if bg_crop_box is None:
                bg_crop_box = (200, 100, 1400, 775)
            sub_bg = office_bg.crop(bg_crop_box).resize((TARGET_W, TARGET_H), Image.BILINEAR)
            # Add cinematic warm vignette / darkening
            tint = Image.new('RGB', (TARGET_W, TARGET_H), (12, 16, 26))
            sub_bg = Image.blend(sub_bg, tint, 0.42)
            card.paste(sub_bg, (0, 0))
            
        draw = ImageDraw.Draw(card)
        
        # Overlay character sprite
        char_p = CAST_DIR / f'{char_name}.png'
        if char_p.exists():
            cimg = Image.open(char_p).convert('RGBA')
            cw, ch = cimg.size
            nw, nh = int(cw * char_scale), int(ch * char_scale)
            cimg_scaled = cimg.resize((nw, nh), Image.LANCZOS)
            
            # Ground shadow
            shadow = Image.new('RGBA', (nw, nh), (0, 0, 0, 0))
            s_draw = ImageDraw.Draw(shadow)
            s_draw.ellipse([nw * 0.2, nh - 25, nw * 0.8, nh - 2], fill=(0, 0, 0, 140))
            card.paste(shadow, char_offset, shadow)
            card.paste(cimg_scaled, char_offset, cimg_scaled)
            
        # Left cinematic caption card (Mockumentary Lower Third / Dead Cells style)
        banner_w = 540
        banner_h = 130
        bx = 80
        by = TARGET_H - 190
        
        # Semitransparent black backing with gold accent bar
        overlay = Image.new('RGBA', (TARGET_W, TARGET_H), (0, 0, 0, 0))
        odraw = ImageDraw.Draw(overlay)
        odraw.rectangle([bx, by, bx + banner_w, by + banner_h], fill=(12, 16, 26, 225))
        odraw.rectangle([bx, by, bx + 6, by + banner_h], fill=(255, 216, 77, 255))
        odraw.rectangle([bx, by, bx + banner_w, by + 3], fill=(255, 216, 77, 255))
        
        card.paste(Image.alpha_composite(card.convert('RGBA'), overlay).convert('RGB'), (0, 0))
        draw = ImageDraw.Draw(card)
        
        # Text
        draw.text((bx + 30, by + 22), caption_title, fill=(255, 255, 255))
        draw.text((bx + 30, by + 68), caption_sub, fill=(255, 216, 77))
        
        card.save(INTRO_DIR / out_filename)
        print(f"Created {out_filename}")

    # 4. Michael Scott: Regional Manager
    # Office crop in Michael's corner office
    make_character_card(
        'michael',
        '04_michael_dundie.png',
        "MICHAEL SCOTT",
        "Regional Manager  •  'World's Best Boss'",
        bg_crop_box=(1100, 200, 1650, 600),
        char_scale=1.55,
        char_offset=(720, 65)
    )
    
    # 5. Dwight Schrute: Assistant TO the Regional Manager
    make_character_card(
        'dwight',
        '05_dwight_bobblehead.png',
        "DWIGHT SCHRUTE",
        "Assistant to the Regional Manager  •  Security & Beats",
        bg_crop_box=(300, 200, 950, 600),
        char_scale=1.55,
        char_offset=(760, 60)
    )
    
    # 6. Jim Halpert: Sales Representative & Prankster
    make_character_card(
        'jim',
        '06_jim_smirk.png',
        "JIM HALPERT",
        "Sales Representative  •  Camera Smirker & Prank Specialist",
        bg_crop_box=(300, 200, 950, 600),
        char_scale=1.55,
        char_offset=(780, 60)
    )
    
    # 7. Pam Beesly: Receptionist & Heart of Scranton
    make_character_card(
        'pam',
        '07_pam_reception.png',
        "PAM BEESLY",
        "Receptionist  •  Scranton Front Desk & Artist",
        bg_crop_box=(30, 200, 500, 600),
        char_scale=1.65,
        char_offset=(780, 80)
    )

    # 8. Paper Shredder & Stamp Animation Card
    shredder_card = Image.new('RGB', (TARGET_W, TARGET_H), (20, 24, 34))
    sdraw = ImageDraw.Draw(shredder_card)
    # Office desk texture
    sdraw.rectangle([0, 0, TARGET_W, TARGET_H], fill=(28, 35, 48))
    # Big Paper Document passing through
    sdraw.rectangle([TARGET_W // 2 - 260, 60, TARGET_W // 2 + 260, TARGET_H - 120], fill=(245, 246, 250), outline=(210, 215, 225), width=3)
    # Stamped text in bold red: DUNDER MIFFLIN
    sdraw.rectangle([TARGET_W // 2 - 220, 180, TARGET_W // 2 + 220, 290], fill=(255, 255, 255), outline=(195, 34, 45), width=4)
    sdraw.text((TARGET_W // 2 - 190, 210), "DUNDER MIFFLIN", fill=(195, 34, 45))
    sdraw.text((TARGET_W // 2 - 130, 250), "PAPER COMPANY, INC.", fill=(195, 34, 45))
    
    # Bottom shredder blades effect
    for sy in range(TARGET_H - 220, TARGET_H - 40, 18):
        sdraw.line([(TARGET_W // 2 - 250, sy), (TARGET_W // 2 + 250, sy)], fill=(18, 22, 30), width=3)
    for sx in range(TARGET_W // 2 - 240, TARGET_W // 2 + 240, 16):
        sdraw.line([(sx, TARGET_H - 210), (sx, TARGET_H - 40)], fill=(225, 228, 235), width=7)
    shredder_card.save(INTRO_DIR / '03_paper_shredder.png')
    print("Created 03_paper_shredder.png")

    # 9. Bullpen Montage (Kevin with Chili, Stanley with Crosswords, Angela with Cat)
    bullpen = Image.new('RGB', (TARGET_W, TARGET_H), (16, 20, 30))
    if office_bg:
        sub = office_bg.crop((100, 250, 1550, 750)).resize((TARGET_W, TARGET_H), Image.BILINEAR)
        tint = Image.new('RGB', (TARGET_W, TARGET_H), (14, 18, 28))
        bullpen = Image.blend(sub, tint, 0.45)
        
    # Paste Angela (left), Kevin (center), Stanley (right)
    angela_p = CAST_DIR / 'angela.png'
    kevin_p = CAST_DIR / 'kevin.png'
    stanley_p = CAST_DIR / 'stanley.png'
    
    if angela_p.exists():
        aimg = Image.open(angela_p).convert('RGBA')
        aimg = aimg.resize((int(aimg.width * 1.35), int(aimg.height * 1.35)), Image.LANCZOS)
        bullpen.paste(aimg, (110, 150), aimg)
        
    if kevin_p.exists():
        kimg = Image.open(kevin_p).convert('RGBA')
        kimg = kimg.resize((int(kimg.width * 1.4), int(kimg.height * 1.4)), Image.LANCZOS)
        bullpen.paste(kimg, (490, 120), kimg)
        
    if stanley_p.exists():
        simg = Image.open(stanley_p).convert('RGBA')
        simg = simg.resize((int(simg.width * 1.4), int(simg.height * 1.4)), Image.LANCZOS)
        bullpen.paste(simg, (870, 200), simg)
        
    # Caption: The Scranton Accounting & Sales Department
    overlay = Image.new('RGBA', (TARGET_W, TARGET_H), (0, 0, 0, 0))
    odraw = ImageDraw.Draw(overlay)
    odraw.rectangle([80, TARGET_H - 120, TARGET_W - 80, TARGET_H - 30], fill=(12, 16, 26, 230))
    odraw.rectangle([80, TARGET_H - 120, TARGET_W - 80, TARGET_H - 117], fill=(255, 216, 77, 255))
    bullpen.paste(Image.alpha_composite(bullpen.convert('RGBA'), overlay).convert('RGB'), (0, 0))
    bdraw = ImageDraw.Draw(bullpen)
    bdraw.text((120, TARGET_H - 95), "SCRANTON BRANCH  •  Angela, Kevin & Stanley", fill=(255, 255, 255))
    bdraw.text((120, TARGET_H - 65), "Accounting  •  Famous Chili  •  Crosswords", fill=(255, 216, 77))
    bullpen.save(INTRO_DIR / '08_bullpen_montage.png')
    print("Created 08_bullpen_montage.png")

    # 10. Grand Title Card: "THE OFFICE CELLS"
    logo_card = Image.new('RGB', (TARGET_W, TARGET_H), (242, 240, 235))
    ldraw = ImageDraw.Draw(logo_card)
    
    # Elegant mockumentary corporate background with subtle office window grid
    for gx in range(0, TARGET_W, 80):
        ldraw.line([(gx, 0), (gx, TARGET_H)], fill=(232, 230, 222), width=1)
    for gy in range(0, TARGET_H, 80):
        ldraw.line([(0, gy), (TARGET_W, gy)], fill=(232, 230, 222), width=1)
        
    # Blue corporate horizontal rule
    ldraw.rectangle([140, TARGET_H // 2 + 35, TARGET_W - 140, TARGET_H // 2 + 40], fill=(28, 88, 142))
    
    # Vignette border
    ldraw.rectangle([20, 20, TARGET_W - 20, TARGET_H - 20], outline=(200, 195, 185), width=2)
    logo_card.save(INTRO_DIR / '09_the_office_cells_logo.png')
    print("Created 09_the_office_cells_logo.png")

if __name__ == '__main__':
    build_intro_assets()
