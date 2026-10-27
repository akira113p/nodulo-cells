#!/usr/bin/env python3
"""Isolated art spike: office props translated into a Dead Cells pixel language.

This script intentionally writes only to artifacts/asset_preview_v1. It does not
touch the game's assets, scene files, manifests, or layout scripts.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, "/home/samuel/.codex/skills/pixel-art-studio/scripts")
from pixelstudio import Sprite

OUT = Path(__file__).resolve().parent
OUT.mkdir(parents=True, exist_ok=True)

INK = "#111927"
DEEP = "#182437"
STEEL_D = "#34465a"
STEEL = "#718297"
STEEL_HI = "#b8c6cc"
PAPER = "#e4ddc9"
PAPER_HI = "#fff6d8"
WOOD_D = "#603b31"
WOOD = "#a86743"
WOOD_HI = "#d69a5e"
AMBER_D = "#7a4a22"
AMBER = "#f0a33a"
CYAN_D = "#145270"
CYAN = "#39c6d6"
GREEN = "#69b58a"
RED = "#cf5d5d"
SHADOW = "#0b101a"

PALETTE = [INK, DEEP, STEEL_D, STEEL, STEEL_HI, PAPER, PAPER_HI,
           WOOD_D, WOOD, WOOD_HI, AMBER_D, AMBER, CYAN_D, CYAN,
           GREEN, RED, SHADOW]


def base_sprite(w: int = 48, h: int = 48) -> Sprite:
    return Sprite(w, h, palette=PALETTE)


def save_prop(name: str, draw_fn, anchor: str, depth: str, footprint: tuple[int, int]):
    s = base_sprite()
    draw_fn(s)
    # One shared top-left light and a dark selout keep the set coherent.
    s.outline(INK, where="inside")
    one = OUT / f"{name}.png"
    six = OUT / f"{name}@6x.png"
    sil = OUT / f"{name}_silhouette.png"
    sw = OUT / f"{name}_swatch.png"
    s.save_png(one)
    s.save_png(six, scale=6)
    s.save_silhouette(sil)
    s.save_swatch(sw)
    return {
        "name": name,
        "source": str(one.relative_to(OUT)),
        "display": str(six.relative_to(OUT)),
        "silhouette": str(sil.relative_to(OUT)),
        "swatch": str(sw.relative_to(OUT)),
        "canvas": [48, 48],
        "anchor": anchor,
        "depth": depth,
        "footprint_px": list(footprint),
        "status": "preview_only_not_integrated",
    }


def paper_stack(s: Sprite):
    # Floor prop: a readable silhouette with three loose sheets and a red clip.
    s.ellipse(9, 37, 39, 43, SHADOW)
    s.polygon([(11, 29), (35, 27), (39, 36), (15, 39)], PAPER)
    s.polygon([(9, 25), (33, 23), (37, 33), (13, 36)], PAPER_HI)
    s.polygon([(13, 20), (37, 20), (39, 29), (16, 32)], PAPER)
    s.line(18, 24, 31, 23, STEEL_D)
    s.line(18, 27, 35, 26, STEEL_D)
    s.line(19, 30, 29, 29, STEEL_D)
    s.rect(28, 18, 34, 21, RED)
    s.line(29, 19, 33, 19, PAPER_HI)


def printer_terminal(s: Sprite):
    # Mid prop: printer/terminal hybrid, visibly interactable through cyan screen.
    s.ellipse(8, 37, 40, 43, SHADOW)
    s.rect(9, 18, 39, 37, STEEL_D)
    s.rect(12, 14, 36, 23, STEEL)
    s.rect(15, 11, 34, 18, INK)
    s.rect(17, 12, 32, 16, CYAN_D)
    s.rect(19, 13, 30, 14, CYAN)
    s.rect(14, 24, 35, 30, STEEL_HI)
    s.rect(17, 26, 32, 28, PAPER_HI)
    s.line(18, 29, 31, 29, STEEL)
    s.rect(12, 33, 36, 36, DEEP)
    s.rect(15, 34, 33, 35, STEEL)
    s.px(34, 20, GREEN)
    s.px(36, 20, RED)


def coffee_station(s: Sprite):
    # Mid prop: office coffee counter; no brand/logo, just a readable machine.
    s.ellipse(6, 37, 42, 43, SHADOW)
    s.rect(8, 24, 40, 38, WOOD_D)
    s.rect(9, 26, 39, 36, WOOD)
    s.line(10, 27, 38, 27, WOOD_HI)
    s.rect(12, 29, 20, 35, WOOD_D)
    s.rect(28, 29, 36, 35, WOOD_D)
    s.rect(14, 13, 24, 25, STEEL_D)
    s.rect(16, 11, 22, 17, INK)
    s.rect(17, 12, 21, 14, CYAN_D)
    s.rect(27, 15, 35, 24, STEEL)
    s.rect(29, 17, 33, 21, AMBER_D)
    s.rect(30, 17, 32, 19, AMBER)
    s.rect(20, 19, 23, 25, PAPER_HI)
    s.line(20, 21, 23, 21, STEEL_D)
    s.rect(13, 28, 16, 30, AMBER)
    s.rect(32, 28, 35, 30, AMBER)


def cable_bundle(s: Sprite):
    # Floor foreground clutter that still reads as a deliberate obstacle/cover.
    s.ellipse(7, 37, 41, 43, SHADOW)
    s.line(12, 35, 18, 28, CYAN_D)
    s.line(18, 28, 29, 34, CYAN_D)
    s.line(29, 34, 37, 25, CYAN_D)
    s.line(13, 36, 20, 29, CYAN)
    s.line(20, 29, 30, 35, CYAN)
    s.line(30, 35, 37, 26, CYAN)
    s.line(11, 33, 17, 22, RED)
    s.line(17, 22, 25, 31, RED)
    s.line(25, 31, 35, 22, RED)
    s.rect(9, 32, 15, 38, STEEL_D)
    s.rect(11, 34, 13, 37, STEEL_HI)
    s.rect(34, 20, 39, 27, STEEL_D)
    s.rect(35, 21, 38, 24, AMBER_D)
    s.px(36, 22, AMBER)


def access_sign(s: Sprite):
    # Wall prop: an amber/cyan sign that can anchor a room transition.
    s.ellipse(13, 33, 35, 41, SHADOW)
    s.rect(16, 8, 32, 35, INK)
    s.rect(18, 10, 30, 33, DEEP)
    s.rect(20, 12, 28, 17, AMBER_D)
    s.rect(21, 13, 27, 15, AMBER)
    s.line(22, 14, 26, 14, PAPER_HI)
    s.rect(20, 20, 28, 29, CYAN_D)
    s.rect(22, 22, 26, 27, CYAN)
    s.polygon([(24, 22), (27, 25), (24, 28)], PAPER_HI)
    s.rect(15, 33, 33, 36, STEEL_D)


PROPS = [
    ("paper_stack", paper_stack, "floor", "floor", (30, 16)),
    ("printer_terminal", printer_terminal, "floor", "mid", (30, 26)),
    ("coffee_station", coffee_station, "floor", "mid", (32, 28)),
    ("cable_bundle", cable_bundle, "floor", "front", (32, 18)),
    ("access_sign", access_sign, "wall", "back", (18, 28)),
]


def make_board(meta: list[dict]):
    W, H = 1120, 720
    bg = Image.new("RGBA", (W, H), "#0d1420")
    d = ImageDraw.Draw(bg)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 18)
        small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 14)
        title = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 28)
    except OSError:
        font = small = title = ImageFont.load_default()
    d.text((36, 26), "DEAD CELLS OFFICE — ASSET PASS / PREVIEW V1", fill="#f4f1d0", font=title)
    d.text((38, 64), "Isolated spike • not integrated into the game • approval gate", fill="#8da3b6", font=font)

    # Placement guide: each band communicates the intended depth/anchor.
    guide_x, guide_y, guide_w, guide_h = 38, 112, 1044, 176
    d.rounded_rectangle((guide_x, guide_y, guide_x + guide_w, guide_y + guide_h), 10, fill="#151f30", outline="#34465a", width=2)
    d.text((56, 126), "Placement guide (proposal)", fill="#f0a33a", font=font)
    bands = [("BACK / WALL", "#223044"), ("MID / INTERACTABLE", "#314558"), ("FLOOR / WALKABLE", "#4e3d3d"), ("FRONT / OCCLUSION", "#1b1720")]
    by = 164
    for label, col in bands:
        d.rectangle((60, by, 224, by + 22), fill=col)
        d.text((70, by + 2), label, fill="#e8e5d4", font=small)
        d.line((240, by + 11, 1046, by + 11), fill="#6e8094", width=1)
        by += 28
    d.text((55, 262), "Anchor rule: center X in room; floor props sit on the ground line; wall props hang inside the back band.", fill="#9fb0bd", font=small)

    # Asset cards.
    card_y = 318
    card_w, card_h, gap = 194, 350, 14
    for i, item in enumerate(meta):
        x = 38 + i * (card_w + gap)
        d.rounded_rectangle((x, card_y, x + card_w, card_y + card_h), 8, fill="#172334", outline="#334a60", width=2)
        d.text((x + 12, card_y + 12), item["name"].replace("_", " ").upper(), fill="#f0a33a", font=small)
        im = Image.open(OUT / item["source"]).convert("RGBA").resize((192, 192), Image.Resampling.NEAREST)
        bg.alpha_composite(im, (x + 1, card_y + 45))
        d.text((x + 12, card_y + 248), f"anchor: {item['anchor']}", fill="#d8e2e6", font=small)
        d.text((x + 12, card_y + 272), f"depth: {item['depth']}", fill="#d8e2e6", font=small)
        d.text((x + 12, card_y + 296), f"footprint: {item['footprint_px'][0]}×{item['footprint_px'][1]} px", fill="#9fb0bd", font=small)
        d.text((x + 12, card_y + 322), "preview only", fill="#69b58a", font=small)
    bg.save(OUT / "preview_board.png")


def main():
    meta = [save_prop(*args) for args in PROPS]
    (OUT / "preview_manifest.json").write_text(json.dumps({
        "preview_only": True,
        "integrated": False,
        "style": "Dead Cells-inspired pixel art with office props",
        "palette": PALETTE,
        "assets": meta,
    }, indent=2), encoding="utf-8")
    make_board(meta)
    print(f"Wrote {len(meta)} preview props to {OUT}")


if __name__ == "__main__":
    main()
