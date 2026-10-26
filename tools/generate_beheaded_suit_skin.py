#!/usr/bin/env python3
"""
Gera a skin oficial definitiva do Protagonista: The Executive Beheaded (Beheaded de Terno).
Mescla a cabeça de chama viva do Beheaded original de Dead Cells com o terno executivo de Scranton
(sem armas/tesoura), criando o protagonista corporativo autêntico.
"""
from pathlib import Path
from PIL import Image

PROJECT_ROOT = Path(__file__).resolve().parents[1]
BEHEADED_DIR = PROJECT_ROOT / "assets" / "sprites" / "skins" / "beheaded_original"
SUIT_DIR = PROJECT_ROOT / "assets" / "sprites" / "skins" / "banker_suit"
OUT_DIR = PROJECT_ROOT / "assets" / "sprites" / "skins" / "beheaded_suit"
OUT_DIR.mkdir(parents=True, exist_ok=True)

ANIMS = ["idle", "walk", "run", "jump", "fall", "land", "roll"]

def build_beheaded_suit():
    for anim in ANIMS:
        beh_path = BEHEADED_DIR / f"{anim}_strip.png"
        suit_path = SUIT_DIR / f"{anim}_strip.png"
        if not beh_path.exists() or not suit_path.exists():
            print(f"Skipping {anim}, not found.")
            continue

        im_beh = Image.open(beh_path).convert("RGBA")
        im_suit = Image.open(suit_path).convert("RGBA")
        w, h = im_suit.size

        # Cria nova imagem combinada
        merged = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        px_merged = merged.load()
        px_beh = im_beh.load()
        px_suit = im_suit.load()

        num_frames = w // 150
        for f in range(num_frames):
            fx_offset = f * 150
            for y in range(h):
                for lx in range(150):
                    x = fx_offset + lx
                    sb_r, sb_g, sb_b, sb_a = px_beh[x, y]
                    st_r, st_g, st_b, st_a = px_suit[x, y]

                    # Detecta região da cabeça / pescoço do Beheaded (y < 65 no espaço do frame)
                    # No Dead Cells, a chama e o olho do Beheaded ficam entre y=15 e y=62
                    # Zonas de chama (vermelho vivo / laranja / olho turquesa)
                    is_flame = (sb_r > 150 and sb_g < 100) or (sb_b > 120 and sb_g > 100) or (sb_r > 200 and sb_g > 100 and sb_b < 80)
                    
                    if y < 58:
                        if sb_a > 50 and is_flame:
                            px_merged[x, y] = (sb_r, sb_g, sb_b, sb_a)
                        elif sb_a > 50 and y < 52:
                            # Contorno e topo da cabeça de chama do Beheaded
                            px_merged[x, y] = (sb_r, sb_g, sb_b, sb_a)
                        elif st_a > 0:
                            # Colarinho do terno
                            px_merged[x, y] = (st_r, st_g, st_b, st_a)
                    else:
                        # Corpo: 100% terno executivo elegante
                        if st_a > 0:
                            px_merged[x, y] = (st_r, st_g, st_b, st_a)
                        elif sb_a > 0 and y < 65:
                            # Transição do pescoço
                            px_merged[x, y] = (sb_r, sb_g, sb_b, sb_a)

        out_file = OUT_DIR / f"{anim}_strip.png"
        merged.save(out_file)
        print(f"[OK] Skin Beheaded Suit gerada: {out_file} ({w}x{h})")

if __name__ == "__main__":
    build_beheaded_suit()
