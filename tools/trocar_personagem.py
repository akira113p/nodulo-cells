#!/usr/bin/env python3
"""
Utilitário rápido para trocar o Personagem Principal de THE OFFICE CELLS:
Opção 1 — Recolorir o sprite original do Beheaded (Dead Cells) com novas cores:
    python3 tools/trocar_personagem.py --camisa "#dbe9f6" --calca "#1d2432" --cabeca "#f4c29f"

Opção 2 — Importar qualquer imagem/spritesheet PNG como novo personagem principal:
    python3 tools/trocar_personagem.py --imagem /caminho/para/meu_sprite.png
"""
import argparse
import shutil
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ORIG_DIR = ROOT / "assets" / "sprites" / "beheaded_original"
CUSTOM_DIR = ROOT / "assets" / "custom_override" / "player"
ANIMS = ["idle", "walk", "run", "jump", "fall", "land", "roll"]


def hex_to_rgb(h: str):
    h = h.lstrip("#")
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def recolor_from_original(shirt_hex: str, pants_hex: str, head_hex: str):
    CUSTOM_DIR.mkdir(parents=True, exist_ok=True)
    shirt_rgb = hex_to_rgb(shirt_hex)
    pants_rgb = hex_to_rgb(pants_hex)
    head_rgb = hex_to_rgb(head_hex)

    for anim in ANIMS:
        src = ORIG_DIR / f"{anim}_strip.png"
        if not src.exists():
            continue
        img = Image.open(src).convert("RGBA")
        px = img.load()
        w, h = img.size
        for y in range(h):
            rel_y = y / float(h)
            for x in range(w):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
                if rel_y < 0.36:
                    target = head_rgb
                elif rel_y < 0.60:
                    target = shirt_rgb
                else:
                    target = pants_rgb
                nr = min(255, int(target[0] * (0.35 + 0.85 * lum)))
                ng = min(255, int(target[1] * (0.35 + 0.85 * lum)))
                nb = min(255, int(target[2] * (0.35 + 0.85 * lum)))
                px[x, y] = (nr, ng, nb, a)
        out = CUSTOM_DIR / f"{anim}_strip.png"
        img.save(out)
        print(f"[OK] Gerado: {out}")


def import_custom_png(img_path: str):
    CUSTOM_DIR.mkdir(parents=True, exist_ok=True)
    src = Path(img_path)
    if not src.exists():
        raise FileNotFoundError(f"Arquivo não encontrado: {src}")
    for anim in ANIMS:
        dst = CUSTOM_DIR / f"{anim}_strip.png"
        shutil.copy2(src, dst)
        print(f"[OK] Copiado para: {dst}")


def main():
    parser = argparse.ArgumentParser(description="Trocar ou recolorir o Personagem Principal")
    parser.add_argument("--imagem", help="Caminho para um PNG customizado (frame único ou strip horizontal)")
    parser.add_argument("--camisa", default="#f2f5f8", help="Cor hexadecimal da camisa (ex: #f2f5f8)")
    parser.add_argument("--calca", default="#222834", help="Cor hexadecimal da calça (ex: #222834)")
    parser.add_argument("--cabeca", default="#f1c5a0", help="Cor hexadecimal da cabeça/chama (ex: #f1c5a0)")
    parser.add_argument("--limpar", action="store_true", help="Remove overrides de assets/custom_override/player")
    args = parser.parse_args()

    if args.limpar:
        if CUSTOM_DIR.exists():
            for f in CUSTOM_DIR.glob("*.png"):
                f.unlink()
        print("[OK] Overrides removidos. O jogo voltará a usar a skin padrão.")
        return

    if args.imagem:
        import_custom_png(args.imagem)
    else:
        recolor_from_original(args.camisa, args.calca, args.cabeca)
    print("\nPronto! Pressione [F5] dentro do jogo (Godot) para ver a mudança na hora!")


if __name__ == "__main__":
    main()
