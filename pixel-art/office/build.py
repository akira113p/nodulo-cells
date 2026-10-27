#!/usr/bin/env python3
"""Assets de escritório em pixel art (Nódulo Cells), desenhados pixel a pixel.

Escala: 1 px aqui = 1 px do Dead Cells (o jogo desenha em 2x). Luz principal de cima
à esquerda (teto quente), contorno frio à direita. Cada sprite sai com um mapa de
normais (_n.png) gerado do relevo, para a luz 2D do Godot.

Uso: python3 build.py   (gera em assets/sprites/dc_office/office/ e preview.png aqui)
"""
import json
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageFilter

sys.path.insert(0, "/home/samuel/.claude/skills/pixel-art-studio/scripts")
from pixelstudio import Sprite, mix, ramp  # noqa: E402

HERE = Path(__file__).parent
ROOT = HERE.parent.parent
OUT = ROOT / "assets/sprites/dc_office/office"
MANIFEST = ROOT / "assets/sprites/dc_office/manifest.json"

# ------------------------------------------------------------------ paleta
WOOD = ramp("#8b5a3b", 5)
WOOD_D = ramp("#5b3527", 5)
METAL = ramp("#7c889a", 5, hue_shift=8)
STEEL = ramp("#434b5c", 5, hue_shift=8)
PLAST = ramp("#30343f", 5, hue_shift=6)
TEAL = ramp("#2f6574", 5)
GRAYF = ramp("#58626f", 5, hue_shift=8)
RED = ramp("#b8323c", 5)
GREEN = ramp("#3f8f4c", 5, hue_shift=18)
POT = ramp("#3e3b4a", 5)
WATER = ramp("#4aa3dc", 5)
WHITE = ramp("#c4cad3", 5, hue_shift=6)
GOLD = ramp("#c99a3c", 5)
ARC = ramp("#3d2f63", 5)
LEATHER = ramp("#64232f", 5)
WALL = ramp("#2f4049", 5, hue_shift=10)
PAPER = "#ebe5d3"
INK = "#12131a"
SCREEN_D = "#123a48"
SCREEN = "#4fd8ee"
WARM = "#ffd27a"
NEON_M = "#ff52d9"
NEON_C = "#52f2ff"
BINDERS = [RED[2], "#3b6fb6", TEAL[3], GOLD[2], GRAYF[3], "#7a4fa8", GREEN[2]]

ASSETS = {}


def new(w, h):
    return Sprite(w, h)


def box(s, x0, y0, x1, y1, R, rim=True):
    """Caixa com luz de cima/esquerda, sombra embaixo/direita e contorno do material."""
    s.rect(x0, y0, x1, y1, R[2])
    s.line(x0, y0, x1, y0, R[4])
    if y1 - y0 > 3:
        s.line(x0, y0 + 1, x1, y0 + 1, R[3])
    s.line(x0, y0, x0, y1, R[3])
    s.line(x1, y0, x1, y1, R[0])
    s.line(x0, y1, x1, y1, R[0])
    if x1 - x0 > 4:
        s.line(x1 - 1, y0 + 1, x1 - 1, y1 - 1, R[1])
    if rim and y1 - y0 > 6 and x1 - x0 > 6:
        s.line(x1 - 1, y0 + 2, x1 - 1, y0 + (y1 - y0) // 2, mix(R[3], "#9fe8ff", 0.35))


def screen_rect(s, x0, y0, x1, y1, base=SCREEN_D):
    s.rect(x0, y0, x1, y1, base)
    s.line(x0, y0, x1, y0, mix(base, "#ffffff", 0.25))
    for yy in range(y0 + 2, y1, 2):
        s.line(x0 + 1, yy, x0 + 1 + ((yy * 7) % max(2, (x1 - x0 - 3))), yy, mix(base, SCREEN, 0.55))


def monitor(s, x, y, w=22, h=15, meta=None):
    """Monitor com o canto superior esquerdo em (x, y); pé embaixo."""
    box(s, x, y, x + w - 1, y + h - 1, PLAST)
    screen_rect(s, x + 2, y + 2, x + w - 3, y + h - 3)
    cx = x + w // 2
    s.rect(cx - 1, y + h, cx, y + h + 3, PLAST[1])
    s.rect(cx - 4, y + h + 4, cx + 3, y + h + 4, PLAST[3])
    if meta is not None:
        meta.setdefault("screens", []).append([x + 2, y + 2, w - 4, h - 4])


def desk_base(s, x0, top, x1, floor, wood=WOOD, pedestal=True):
    box(s, x0, top, x1, top + 3, wood)
    s.line(x0 + 1, top + 4, x1 - 1, top + 4, wood[0])
    s.rect(x0 + 2, top + 4, x0 + 4, floor, METAL[1])
    s.line(x0 + 2, top + 4, x0 + 2, floor, METAL[3])
    if pedestal:
        px0 = x1 - 22
        box(s, px0, top + 4, x1 - 2, floor, wood)
        for k, dy in enumerate((7, 14)):
            s.line(px0 + 1, top + 4 + dy, x1 - 3, top + 4 + dy, wood[0])
        for dy in (3, 10, 17):
            s.rect(px0 + 8, top + 4 + dy, px0 + 13, top + 4 + dy, GOLD[3])
    else:
        s.rect(x1 - 4, top + 4, x1 - 2, floor, METAL[1])
        s.line(x1 - 4, top + 4, x1 - 4, floor, METAL[3])


def desk(variant):
    s = new(76, 48)
    meta = {}
    top, floor = 21, 47
    desk_base(s, 1, top, 74, floor)
    if variant == "a":
        monitor(s, 22, 1, meta=meta)
        s.rect(46, 19, 59, 20, PLAST[3])
        s.line(46, 19, 59, 19, PLAST[4])
        s.rect(64, 15, 67, 20, RED[2])
        s.line(64, 15, 67, 15, RED[4])
        s.px(68, 17, RED[1])
        s.px(68, 18, RED[1])
        s.rect(4, 17, 15, 20, PAPER)
        s.line(4, 17, 15, 17, "#ffffff")
        s.line(5, 19, 13, 19, WHITE[1])
    elif variant == "b":
        monitor(s, 8, 3, 20, 14, meta)
        monitor(s, 30, 1, 24, 16, meta)
        s.rect(56, 19, 69, 20, PLAST[3])
        s.line(56, 19, 69, 19, PLAST[4])
        s.rect(2, 13, 6, 20, GREEN[1])
        s.circle(4, 12, 3, GREEN[2], fill=True)
        s.circle(3, 11, 1, GREEN[4], fill=True)
    else:
        # notebook aberto, luminária e caneca
        s.rect(26, 19, 43, 20, PLAST[2])
        s.line(26, 19, 43, 19, PLAST[4])
        s.polygon([(29, 18), (31, 6), (45, 6), (43, 18)], PLAST[1])
        s.polygon([(31, 16), (33, 8), (43, 8), (41, 16)], SCREEN_D)
        s.line(33, 9, 42, 9, mix(SCREEN_D, SCREEN, 0.6))
        meta.setdefault("screens", []).append([33, 8, 9, 8])
        s.rect(6, 19, 13, 20, STEEL[2])
        s.line(9, 19, 12, 7, STEEL[3])
        s.line(12, 7, 17, 9, STEEL[3])
        s.polygon([(14, 6), (21, 9), (19, 13), (13, 10)], STEEL[2])
        s.line(14, 6, 21, 9, STEEL[4])
        s.px(18, 12, WARM)
        s.px(19, 12, WARM)
        meta["lights"] = [[18, 13, "#ffcf80", 0.8, 70]]
        s.rect(56, 15, 59, 20, WHITE[3])
        s.line(56, 15, 59, 15, WHITE[4])
        s.px(60, 17, WHITE[2])
        s.rect(62, 18, 71, 20, PAPER)
    ASSETS["desk_" + variant] = (s, meta)


def chair():
    s = new(26, 38)
    box(s, 15, 1, 21, 19, TEAL)
    s.line(16, 2, 16, 17, TEAL[4])
    s.rect(18, 19, 19, 22, PLAST[1])
    box(s, 3, 20, 22, 23, TEAL)
    s.line(5, 15, 15, 15, PLAST[3])
    s.rect(5, 16, 6, 19, PLAST[2])
    s.rect(12, 24, 13, 30, METAL[2])
    s.line(12, 24, 12, 30, METAL[4])
    s.line(3, 31, 22, 31, PLAST[2])
    s.line(3, 32, 22, 32, PLAST[0])
    for wx in (4, 12, 21):
        s.circle(wx, 34, 1, INK, fill=True)
    ASSETS["chair"] = (s, {})


def cabinet():
    s = new(26, 46)
    box(s, 1, 1, 24, 45, METAL)
    for y in (15, 30):
        s.line(2, y, 23, y, METAL[0])
        s.line(2, y + 1, 23, y + 1, METAL[3])
    for y0 in (2, 17, 32):
        s.rect(9, y0 + 4, 16, y0 + 6, METAL[1])
        s.rect(10, y0 + 5, 15, y0 + 5, PAPER)
        s.rect(10, y0 + 9, 15, y0 + 9, METAL[4])
        s.rect(10, y0 + 10, 15, y0 + 10, METAL[0])
    ASSETS["cabinet"] = (s, {})


def bookshelf():
    s = new(48, 68)
    rng = random.Random(4)
    box(s, 1, 1, 46, 67, WOOD_D)
    s.rect(4, 4, 43, 64, mix(WOOD_D[0], INK, 0.5))
    for sy in (18, 34, 50, 64):
        s.rect(3, sy, 44, sy + 2, WOOD_D[3])
        s.line(3, sy, 44, sy, WOOD_D[4])
    for bottom in (17, 33, 49):
        x = 5
        while x < 42:
            w = rng.choice((3, 3, 4, 2))
            h = rng.randint(9, 12)
            if rng.random() < 0.12:
                x += 3
                continue
            col = ramp(rng.choice(BINDERS), 3, hue_shift=10)
            x1 = min(42, x + w - 1)
            s.rect(x, bottom - h, x1, bottom, col[1])
            s.line(x, bottom - h, x, bottom, col[2])
            if w >= 3:
                s.rect(x + 1, bottom - h + 3, x1 - 1, bottom - h + 4, PAPER)
            x += w
    # prateleira de baixo: caixas
    box(s, 6, 54, 20, 63, ramp("#a77b4a", 5))
    s.line(13, 54, 13, 63, "#8a6238")
    box(s, 24, 57, 36, 63, ramp("#a77b4a", 5))
    ASSETS["bookshelf"] = (s, {})


def water_cooler():
    s = new(18, 48)
    box(s, 2, 21, 15, 47, WHITE)
    s.rect(5, 26, 12, 27, PLAST[1])
    s.px(6, 28, "#3b7be0")
    s.px(11, 28, RED[2])
    s.rect(5, 33, 12, 44, WHITE[1])
    s.rect(7, 18, 10, 20, WHITE[1])
    s.ellipse(3, 1, 14, 18, WATER[2])
    s.ellipse(3, 1, 14, 18, WATER[1], fill=False)
    s.line(5, 4, 5, 15, WATER[4])
    s.line(6, 3, 6, 6, "#e6f6ff")
    s.dither(4, 12, 13, 17, "keep", WATER[1], mix=0.5, only=WATER[2])
    s.line(3, 9, 14, 9, WATER[3])
    ASSETS["water_cooler"] = (s, {"lights": [[9, 10, "#7fd0ff", 0.35, 60]]})


def plant(tall=True):
    if tall:
        s = new(26, 52)
        rng = random.Random(9)
        s.polygon([(6, 38), (19, 38), (17, 51), (8, 51)], POT[2])
        s.line(6, 38, 19, 38, POT[4])
        s.rect(5, 36, 20, 38, POT[3])
        s.line(5, 36, 20, 36, POT[4])
        s.line(17, 39, 16, 51, POT[0])
        s.line(8, 39, 9, 51, POT[3])
        leaves = [(12, 4, -1), (8, 10, -3), (16, 8, 3), (5, 18, -5), (19, 15, 4), (11, 14, 0), (14, 20, 2)]
        for tx, ty, lean in leaves:
            base_x = 12 + lean // 2
            col = GREEN[rng.choice((1, 2, 2, 3))]
            s.polygon([(base_x - 2, 37), (base_x + 2, 37), (tx + 1, ty), (tx - 1, ty)], col)
            s.line(base_x - 2, 36, tx - 1, ty + 1, GREEN[4] if lean <= 0 else GREEN[3])
            s.line(base_x + 2, 36, tx + 1, ty + 1, GREEN[0])
        s.noise(4, 4, 22, 35, GREEN[4], density=0.04, seed=3, only=GREEN[2])
        ASSETS["plant_tall"] = (s, {})
    else:
        s = new(14, 18)
        s.rect(3, 11, 10, 17, POT[2])
        s.line(3, 11, 10, 11, POT[4])
        s.line(10, 12, 10, 17, POT[0])
        for cx, cy, r in ((7, 6, 4), (4, 8, 3), (10, 8, 3)):
            s.circle(cx, cy, r, GREEN[2], fill=True)
        s.circle(6, 5, 2, GREEN[3], fill=True)
        s.px(5, 4, GREEN[4])
        s.line(8, 10, 11, 9, GREEN[0])
        ASSETS["plant_small"] = (s, {})


def printer():
    s = new(40, 36)
    box(s, 3, 19, 36, 35, STEEL)
    s.line(19, 20, 19, 34, STEEL[0])
    s.rect(15, 26, 16, 27, METAL[3])
    s.rect(22, 26, 23, 27, METAL[3])
    box(s, 2, 6, 37, 18, WHITE)
    s.rect(0, 12, 6, 13, WHITE[1])
    s.rect(5, 3, 30, 5, WHITE[2])
    s.line(5, 3, 30, 3, WHITE[4])
    s.rect(8, 1, 24, 2, PAPER)
    s.rect(26, 8, 34, 11, PLAST[1])
    s.rect(27, 9, 31, 10, "#2ee089")
    s.px(33, 10, "#ff5a4a")
    s.rect(9, 13, 24, 14, PLAST[1])
    ASSETS["printer"] = (s, {"leds": [[33, 10, "#ff5a4a"], [29, 9, "#2ee089"]]})


def whiteboard():
    s = new(74, 48)
    box(s, 0, 0, 73, 43, METAL)
    s.rect(2, 2, 71, 41, WHITE[4])
    s.gradient_dither(2, 2, 71, 41, [WHITE[4], WHITE[3]], axis="v")
    blue, red, green = "#3a6fd8", "#d84a4a", "#3aa86a"
    # esboço de fase de plataforma
    s.rect(6, 30, 26, 33, blue, fill=False)
    s.rect(30, 22, 42, 25, blue, fill=False)
    s.rect(46, 14, 58, 17, blue, fill=False)
    s.line(10, 28, 10, 24, green)
    s.circle(10, 22, 1, green)
    s.line(14, 26, 32, 18, red)
    s.line(32, 18, 30, 17, red)
    s.line(32, 18, 31, 20, red)
    for y in (6, 10):
        s.line(6, y, 6 + (y * 3) % 30 + 12, y, "#30343f")
    s.line(50, 30, 66, 30, "#30343f")
    s.line(50, 34, 62, 34, "#30343f")
    s.circle(64, 7, 3, red)
    s.rect(6, 44, 66, 45, METAL[2])
    s.line(6, 44, 66, 44, METAL[4])
    for i, c in enumerate((blue, red, green, "#30343f")):
        s.rect(12 + i * 8, 43, 16 + i * 8, 43, c)
    ASSETS["whiteboard"] = (s, {})


def vending():
    s = new(40, 72)
    box(s, 1, 1, 38, 71, RED)
    s.rect(4, 4, 27, 55, INK)
    s.rect(5, 5, 26, 54, "#1d2433")
    snack = ["#f2c14e", "#e2553f", "#4fb3e8", "#7ad15c", "#c45fd8", "#f08a3c"]
    for row in range(5):
        y = 8 + row * 9
        s.line(5, y + 6, 26, y + 6, METAL[1])
        for col in range(4):
            c = ramp(snack[(row * 3 + col) % len(snack)], 3, hue_shift=10)
            x = 7 + col * 5
            s.rect(x, y, x + 3, y + 5, c[1])
            s.line(x, y, x + 3, y, c[2])
    s.line(6, 6, 6, 52, "#5c6f8c")
    s.rect(30, 6, 35, 9, "#2ee0c0")
    for ky in range(4):
        for kx in range(3):
            s.px(30 + kx * 2, 14 + ky * 3, METAL[3])
    s.rect(31, 30, 34, 36, PLAST[0])
    s.rect(32, 31, 33, 35, GOLD[3])
    s.rect(5, 59, 26, 66, INK)
    s.line(5, 59, 26, 59, RED[0])
    ASSETS["vending"] = (s, {"glow": [5, 5, 22, 50], "lights": [[16, 30, "#9fe8ff", 0.6, 120]]})


def arcade():
    s = new(36, 72)
    s.polygon([(4, 0), (31, 0), (31, 12), (33, 36), (33, 71), (2, 71), (2, 36), (4, 12)], ARC[1])
    s.polygon([(4, 0), (31, 0), (31, 12), (33, 36), (33, 71), (2, 71), (2, 36), (4, 12)], ARC[0], fill=False)
    s.line(5, 1, 5, 11, ARC[3])
    s.line(3, 37, 3, 70, ARC[3])
    # letreiro aceso
    s.rect(5, 2, 30, 10, "#2a1240")
    s.rect(6, 3, 29, 9, NEON_M)
    s.rect(7, 4, 28, 8, "#ffd1f6")
    s.polygon([(15, 8), (17, 3), (18, 6), (20, 3), (21, 8)], "#ff7a2f")
    s.px(18, 7, "#ffe07a")
    # tela
    s.rect(6, 13, 29, 34, INK)
    s.rect(8, 15, 27, 32, "#0b1626")
    # painel de controle
    s.polygon([(3, 37), (32, 37), (34, 42), (1, 42)], ARC[2])
    s.line(3, 37, 32, 37, ARC[4])
    s.line(8, 34, 8, 37, METAL[2])
    s.circle(8, 33, 1, RED[3], fill=True)
    for i, c in enumerate(("#4ff0ff", "#ffe14f", NEON_M)):
        s.rect(15 + i * 5, 38, 17 + i * 5, 39, c)
    # porta de fichas
    s.rect(11, 50, 24, 62, ARC[0])
    s.rect(13, 53, 15, 56, "#ff9a2f")
    s.rect(20, 53, 22, 56, "#ff9a2f")
    s.line(33, 40, 33, 70, NEON_C)
    s.line(2, 43, 2, 70, NEON_M)
    ASSETS["arcade"] = (s, {"screens": [[8, 15, 20, 18]], "glow": [6, 3, 24, 7],
                            "lights": [[18, 6, "#ff6ae0", 0.9, 130], [18, 24, "#6ad8ff", 0.7, 110]]})


def partition():
    s = new(64, 30)
    box(s, 0, 2, 63, 29, GRAYF)
    s.dither(2, 4, 61, 27, "keep", GRAYF[1], mix=0.18, only=GRAYF[2])
    s.rect(0, 0, 63, 2, METAL[3])
    s.line(0, 0, 63, 0, METAL[4])
    s.line(31, 3, 31, 28, GRAYF[0])
    s.rect(8, 8, 15, 15, PAPER)
    s.px(11, 8, RED[3])
    s.rect(40, 10, 45, 15, "#f2e27a")
    ASSETS["partition"] = (s, {})


def door_office():
    s = new(40, 74)
    box(s, 0, 0, 39, 73, WOOD)
    for x in (6, 14, 22, 30):
        s.line(x, 2, x + 1, 71, WOOD[1])
    s.rect(24, 8, 33, 34, INK)
    s.rect(25, 9, 32, 33, "#6fa8c8")
    s.line(26, 10, 31, 15, "#c8ecff")
    s.rect(4, 38, 7, 40, GOLD[3])
    s.line(4, 38, 7, 38, GOLD[4])
    s.rect(1, 64, 38, 72, METAL[2])
    s.line(1, 64, 38, 64, METAL[4])
    ASSETS["door_office"] = (s, {})
    f = new(50, 80)
    s2 = f
    s2.rect(0, 0, 49, 79, STEEL[2])
    s2.rect(5, 6, 44, 79, None)
    s2.line(0, 0, 49, 0, STEEL[4])
    s2.line(0, 0, 0, 79, STEEL[3])
    s2.line(49, 0, 49, 79, STEEL[0])
    s2.line(5, 6, 44, 6, STEEL[0])
    s2.rect(17, 1, 32, 4, GOLD[2])
    s2.line(17, 1, 32, 1, GOLD[4])
    ASSETS["door_frame"] = (s2, {})


def door_glass():
    s = new(44, 76)
    s.rect(0, 0, 43, 75, METAL[2], fill=False)
    s.rect(1, 1, 42, 74, METAL[3], fill=False)
    s.rect(2, 2, 41, 73, (120, 190, 220, 110))
    for i in range(6):
        s.line(8 + i, 6, 30 + i, 40, (220, 245, 255, 70))
    s.rect(3, 40, 40, 42, METAL[2])
    s.line(3, 40, 40, 40, METAL[4])
    s.rect(2, 66, 41, 73, METAL[1])
    ASSETS["door_glass"] = (s, {})


def elevator():
    """Batente com a cabine por dentro (a luz quente aparece quando as portas abrem)."""
    s = new(70, 88)
    box(s, 0, 0, 69, 87, STEEL)
    s.rect(24, 2, 45, 9, INK)
    s.rect(25, 3, 44, 8, "#2a0d0d")
    s.rect(5, 12, 64, 87, "#3a2a1c")
    cab = ramp("#9a7046", 5)
    s.rect(6, 13, 63, 86, cab[1])
    for x0 in (8, 26, 44):
        s.rect(x0, 18, x0 + 15, 66, cab[2])
        s.line(x0, 18, x0 + 15, 18, cab[3])
        s.line(x0 + 15, 19, x0 + 15, 66, cab[0])
    s.rect(6, 13, 63, 15, "#ffe6b0")
    s.line(6, 16, 63, 16, cab[3])
    s.rect(6, 52, 63, 53, METAL[3])
    s.line(6, 52, 63, 52, METAL[4])
    s.rect(6, 80, 63, 86, cab[0])
    s.line(6, 80, 63, 80, cab[2])
    ASSETS["elevator"] = (s, {"screens": [[25, 3, 20, 6]], "doorway": [5, 12, 60, 76]})
    leaf = new(30, 76)
    box(leaf, 0, 0, 29, 75, METAL)
    for x in range(3, 27, 4):
        leaf.line(x, 2, x, 73, METAL[3] if x % 8 else METAL[1])
    leaf.line(0, 37, 29, 37, METAL[1])
    ASSETS["elevator_leaf"] = (leaf, {})
    p = new(8, 18)
    box(p, 0, 0, 7, 17, METAL)
    p.circle(3, 5, 1, "#ffd27a", fill=True)
    p.circle(3, 12, 1, METAL[1], fill=True)
    ASSETS["elevator_panel"] = (p, {"lights": [[3, 5, "#ffd27a", 0.4, 40]]})


def reception():
    s = new(128, 44)
    box(s, 2, 0, 125, 5, WOOD)
    s.polygon([(0, 6), (127, 6), (127, 43), (0, 43)], WOOD_D[2])
    s.line(0, 6, 127, 6, WOOD_D[4])
    s.line(0, 7, 127, 7, WOOD_D[3])
    s.line(127, 6, 127, 43, WOOD_D[0])
    s.line(0, 43, 127, 43, WOOD_D[0])
    s.line(0, 6, 0, 43, WOOD_D[3])
    for x in range(8, 124, 12):
        s.rect(x, 12, x + 8, 38, WOOD_D[1])
        s.line(x, 12, x + 8, 12, WOOD_D[0])
        s.line(x, 38, x + 8, 38, WOOD_D[3])
    s.rect(34, 16, 93, 29, INK)
    s.rect(35, 17, 92, 28, GOLD[1])
    s.line(35, 17, 92, 17, GOLD[3])
    s.line(0, 40, 127, 40, GOLD[3])
    ASSETS["reception"] = (s, {"logo": [35, 17, 58, 12]})


def sofa():
    s = new(68, 32)
    box(s, 6, 3, 61, 19, TEAL)
    box(s, 4, 17, 63, 25, TEAL)
    for x in (6, 24, 42):
        s.rect(x, 16, x + 17, 19, TEAL[3])
        s.line(x, 16, x + 17, 16, TEAL[4])
        s.line(x + 17, 16, x + 17, 19, TEAL[1])
    box(s, 0, 11, 8, 25, TEAL)
    box(s, 59, 11, 67, 25, TEAL)
    s.rect(6, 26, 8, 30, WOOD_D[1])
    s.rect(59, 26, 61, 30, WOOD_D[1])
    ASSETS["sofa"] = (s, {})


def coffee_bar():
    s = new(66, 54)
    box(s, 0, 26, 65, 53, WOOD)
    s.line(32, 28, 32, 52, WOOD[0])
    s.rect(28, 38, 30, 41, GOLD[3])
    s.rect(34, 38, 36, 41, GOLD[3])
    s.rect(0, 24, 65, 26, WHITE[3])
    s.line(0, 24, 65, 24, WHITE[4])
    box(s, 5, 4, 21, 23, STEEL)
    s.rect(8, 8, 18, 11, INK)
    s.px(9, 9, "#ff4a3a")
    s.rect(11, 15, 14, 16, METAL[2])
    s.rect(11, 19, 14, 23, WHITE[4])
    s.line(11, 19, 14, 19, "#ffffff")
    box(s, 33, 11, 57, 23, WHITE)
    s.rect(36, 14, 49, 21, INK)
    s.rect(37, 15, 48, 20, "#3a2a10")
    s.rect(52, 14, 55, 21, PLAST[1])
    for i in range(3):
        s.rect(24 + i * 0, 19 - i * 3, 28, 22 - i * 3, WHITE[3 if i % 2 else 4])
    ASSETS["coffee_bar"] = (s, {"lights": [[9, 9, "#ff6a4a", 0.3, 40]], "glow": [37, 15, 12, 6]})


def server_rack():
    s = new(30, 68)
    box(s, 0, 0, 29, 67, PLAST)
    s.rect(3, 3, 26, 64, INK)
    leds = []
    rng = random.Random(21)
    for u in range(8):
        y = 5 + u * 7
        s.rect(4, y, 25, y + 5, PLAST[1])
        s.line(4, y, 25, y, PLAST[3])
        for k in range(4):
            col = rng.choice(("#3cff8a", "#3cff8a", "#ffb43c", "#3ccbff"))
            x = 6 + k * 3
            s.px(x, y + 3, col)
            leds.append([x, y + 3, col])
        s.line(18, y + 2, 24, y + 2, PLAST[0])
        s.line(18, y + 4, 24, y + 4, PLAST[0])
    ASSETS["server_rack"] = (s, {"leds": leds, "lights": [[15, 30, "#3cff8a", 0.35, 70]]})


def small_stuff():
    # pendente industrial: cúpula de metal, refletor dourado por dentro e lâmpada à mostra
    lamp = new(26, 22)
    shell = ramp("#3a4150", 5, hue_shift=8)
    lamp.rect(11, 0, 14, 3, shell[1])
    lamp.line(11, 0, 14, 0, shell[3])
    lamp.polygon([(9, 3), (16, 3), (24, 14), (1, 14)], shell[2])
    lamp.line(9, 3, 1, 14, shell[4])
    lamp.line(10, 3, 3, 13, shell[3])
    lamp.line(16, 3, 24, 14, shell[0])
    lamp.line(1, 14, 24, 14, shell[1])
    lamp.line(1, 15, 24, 15, GOLD[3])
    lamp.line(3, 16, 22, 16, GOLD[2])
    lamp.ellipse(8, 14, 17, 21, "#ffd98a")
    lamp.ellipse(10, 15, 15, 20, "#fff4d6", only="opaque")
    lamp.rect(12, 16, 13, 18, "#ffffff")
    ASSETS["lamp_pendant"] = (lamp, {"bulb": [12, 18], "lights": [[12, 18, "#ffd28a", 1.0, 150]]})
    # pendente linear de LED (recepção e diretoria)
    lin = new(76, 9)
    lin.rect(0, 0, 75, 4, shell[2])
    lin.line(0, 0, 75, 0, shell[4])
    lin.line(0, 4, 75, 4, shell[0])
    lin.rect(2, 5, 73, 6, "#fff1cf")
    lin.line(4, 7, 71, 7, "#ffd98a")
    lin.rect(0, 0, 1, 4, shell[1])
    lin.rect(74, 0, 75, 4, shell[1])
    ASSETS["lamp_linear"] = (lin, {"bulb": [38, 6]})
    clock = new(16, 16)
    clock.circle(7, 7, 7, PLAST[1], fill=True)
    clock.circle(7, 7, 6, WHITE[4], fill=True)
    clock.line(7, 7, 7, 3, INK)
    clock.line(7, 7, 10, 8, INK)
    clock.px(7, 7, RED[2])
    ASSETS["clock"] = (clock, {})
    ex = new(24, 12)
    ex.rect(0, 0, 23, 11, "#0e5a2c")
    ex.rect(1, 1, 22, 10, "#1fae55")
    ex.circle(6, 3, 1, "#eaffea", fill=True)
    ex.line(6, 4, 5, 7, "#eaffea")
    ex.line(5, 7, 3, 9, "#eaffea")
    ex.line(5, 7, 8, 9, "#eaffea")
    ex.line(6, 5, 9, 5, "#eaffea")
    ex.line(12, 5, 20, 5, "#eaffea")
    ex.line(18, 3, 20, 5, "#eaffea")
    ex.line(18, 7, 20, 5, "#eaffea")
    ASSETS["exit_sign"] = (ex, {"glow": [1, 1, 22, 10], "lights": [[12, 6, "#3cff7a", 0.35, 60]]})
    bin_ = new(12, 14)
    bin_.polygon([(1, 2), (10, 2), (9, 13), (2, 13)], STEEL[2])
    bin_.line(1, 2, 10, 2, STEEL[4])
    bin_.dither(2, 4, 9, 12, "keep", STEEL[0], mix=0.3, only=STEEL[2])
    bin_.rect(3, 0, 7, 2, PAPER)
    ASSETS["trash_bin"] = (bin_, {})
    bx = new(28, 24)
    card = ramp("#a77b4a", 5)
    box(bx, 1, 9, 26, 23, card)
    box(bx, 5, 0, 22, 9, card)
    bx.line(13, 9, 13, 23, "#d8c58a")
    bx.line(13, 0, 13, 9, "#d8c58a")
    ASSETS["boxes"] = (bx, {})
    bean = new(28, 18)
    bean.ellipse(1, 3, 26, 17, RED[1])
    bean.ellipse(2, 2, 24, 15, RED[2], only="opaque")
    bean.ellipse(4, 3, 16, 9, RED[3], only="opaque")
    bean.px(7, 4, RED[4])
    bean.px(8, 4, RED[4])
    ASSETS["beanbag"] = (bean, {})
    shelf = new(64, 8)
    box(shelf, 0, 0, 63, 3, WOOD_D)
    for x in (6, 56):
        shelf.polygon([(x, 4), (x + 2, 4), (x + 2, 7), (x, 5)], METAL[2])
    ASSETS["wall_shelf"] = (shelf, {})


def executive():
    s = new(100, 40)
    box(s, 0, 12, 99, 16, WOOD_D)
    s.line(0, 12, 99, 12, GOLD[3])
    s.rect(3, 17, 96, 39, WOOD_D[1])
    s.line(3, 17, 96, 17, WOOD_D[0])
    for x0 in (8, 52):
        s.rect(x0, 20, x0 + 38, 35, WOOD_D[2])
        s.rect(x0 + 2, 22, x0 + 36, 33, WOOD_D[1])
        s.line(x0, 20, x0 + 38, 20, WOOD_D[3])
    s.line(96, 17, 96, 39, WOOD_D[0])
    # luminária verde de banqueiro e plaquinha
    s.rect(12, 9, 19, 11, GOLD[2])
    s.line(15, 4, 15, 9, GOLD[3])
    s.polygon([(9, 4), (22, 4), (20, 1), (11, 1)], "#2f7a4a")
    s.line(11, 1, 20, 1, "#6fd08f")
    s.line(10, 5, 21, 5, WARM)
    s.rect(40, 9, 55, 11, GOLD[3])
    s.line(40, 9, 55, 9, GOLD[4])
    s.rect(66, 10, 82, 11, PLAST[2])
    s.polygon([(68, 9), (70, 1), (84, 1), (82, 9)], PLAST[1])
    s.polygon([(70, 8), (71, 2), (82, 2), (81, 8)], SCREEN_D)
    ASSETS["exec_desk"] = (s, {"screens": [[71, 2, 10, 6]], "lights": [[15, 6, "#ffd88a", 0.9, 110]]})
    c = new(30, 48)
    box(c, 15, 1, 25, 25, LEATHER)
    c.line(16, 3, 16, 23, LEATHER[4])
    for y in (8, 15):
        c.line(17, y, 24, y, LEATHER[1])
    box(c, 3, 25, 26, 29, LEATHER)
    c.rect(4, 19, 13, 20, LEATHER[3])
    c.rect(13, 30, 14, 37, METAL[2])
    c.line(3, 38, 25, 38, PLAST[2])
    for wx in (4, 14, 24):
        c.circle(wx, 40, 1, INK, fill=True)
    ASSETS["exec_chair"] = (c, {})


def catwalk():
    s = new(24, 22)
    s.rect(0, 0, 23, 3, STEEL[3])
    s.line(0, 0, 23, 0, STEEL[4])
    for x in range(1, 23, 3):
        s.px(x, 2, STEEL[0])
    s.line(0, 4, 23, 4, STEEL[0])
    s.line(0, 5, 11, 11, STEEL[1])
    s.line(12, 11, 23, 5, STEEL[1])
    s.line(0, 11, 23, 11, STEEL[2])
    ASSETS["catwalk"] = (s, {})
    r = new(24, 16)
    r.line(0, 0, 23, 0, METAL[3])
    r.line(0, 1, 23, 1, METAL[1])
    r.line(0, 8, 23, 8, METAL[2])
    for x in (1, 13):
        r.rect(x, 0, x + 1, 15, METAL[2])
        r.line(x, 0, x, 15, METAL[4])
    ASSETS["railing"] = (r, {})


# ------------------------------------------------------------------ texturas grandes

def wall_tile():
    w, h = 64, 268
    s = new(w, h)
    s.rect(0, 0, w - 1, h - 1, WALL[2])
    s.noise(0, 0, w - 1, h - 70, WALL[1], density=0.05, seed=5)
    s.noise(0, 0, w - 1, h - 70, WALL[3], density=0.03, seed=6)
    s.gradient_dither(0, 0, w - 1, 40, [WALL[1], WALL[2]], axis="v")
    rail = h - 68
    s.rect(0, rail, w - 1, rail + 3, WOOD[2])
    s.line(0, rail, w - 1, rail, WOOD[4])
    s.line(0, rail + 3, w - 1, rail + 3, WOOD[0])
    s.rect(0, rail + 4, w - 1, h - 1, WOOD_D[1])
    for x0 in (3, 35):
        s.rect(x0, rail + 9, x0 + 25, h - 14, WOOD_D[2])
        s.line(x0, rail + 9, x0 + 25, rail + 9, WOOD_D[0])
        s.line(x0, rail + 9, x0, h - 14, WOOD_D[0])
        s.line(x0 + 25, rail + 10, x0 + 25, h - 14, WOOD_D[3])
        s.line(x0 + 1, h - 14, x0 + 25, h - 14, WOOD_D[3])
    s.rect(0, h - 8, w - 1, h - 1, PLAST[1])
    s.line(0, h - 8, w - 1, h - 8, PLAST[3])
    ASSETS["wall_tile"] = (s, {})


def floor_tile():
    w, h = 64, 76
    s = new(w, h)
    s.rect(0, 0, w - 1, 2, "#3b4658")
    s.line(0, 0, w - 1, 0, "#6c7a90")
    s.dither(0, 1, w - 1, 2, "keep", "#2c3442", mix=0.4)
    s.rect(0, 3, w - 1, 16, "#5a5f68")
    s.noise(0, 3, w - 1, 16, "#4a4e56", density=0.18, seed=8)
    s.noise(0, 3, w - 1, 16, "#6e737c", density=0.06, seed=9)
    s.line(0, 16, w - 1, 16, "#2e3138")
    s.rect(0, 17, w - 1, h - 1, "#14171e")
    s.rect(0, 22, w - 1, 25, "#2a3140")
    s.line(0, 22, w - 1, 22, "#3c4558")
    s.circle(20, 34, 3, "#232a36", fill=True)
    s.line(0, 34, w - 1, 34, "#1c222c")
    for x in range(4, w, 16):
        s.rect(x, 26, x + 1, 29, "#2a3140")
    s.rect(0, h - 10, w - 1, h - 1, "#0e1016")
    ASSETS["floor_tile"] = (s, {})


def ceiling_tile():
    w, h = 64, 20
    s = new(w, h)
    s.rect(0, 0, w - 1, 11, "#4a4e56")
    s.noise(0, 0, w - 1, 11, "#3c4048", density=0.2, seed=12)
    s.rect(0, 12, w - 1, h - 1, "#262b35")
    s.line(0, 12, w - 1, 12, "#1a1e26")
    s.line(0, h - 1, w - 1, h - 1, "#5a6070")
    s.line(31, 13, 31, h - 2, "#1a1e26")
    s.line(63, 13, 63, h - 2, "#1a1e26")
    ASSETS["ceiling_tile"] = (s, {})


def concrete_tile():
    """Concreto aparente: placas de fôrma, furos de tirante e manchas escorridas."""
    w = h = 64
    s = new(w, h)
    C = ramp("#6c727b", 5, hue_shift=6)
    s.rect(0, 0, w - 1, h - 1, C[2])
    s.noise(0, 0, w - 1, h - 1, C[1], density=0.10, seed=41)
    s.noise(0, 0, w - 1, h - 1, C[3], density=0.05, seed=42)
    rng = random.Random(43)
    for _ in range(5):
        x = rng.randint(2, w - 3)
        y0 = rng.randint(0, h // 2)
        s.line(x, y0, x, min(h - 1, y0 + rng.randint(10, 26)), C[1])
    for y in (0, 32):
        s.line(0, y, w - 1, y, C[0])
        s.line(0, y + 1, w - 1, y + 1, C[3])
    s.line(31, 0, 31, h - 1, C[1])
    for cx, cy in ((8, 9), (40, 9), (8, 41), (40, 41), (24, 25), (56, 25), (24, 57), (56, 57)):
        s.rect(cx, cy, cx + 1, cy + 1, C[0])
        s.px(cx + 2, cy, C[3])
        s.px(cx, cy + 2, C[3])
    ASSETS["concrete_tile"] = (s, {})


def city_layer(name, w, h, seed, base_hex, min_h, max_h, win_rate, detail, gap=(2, 10), lights=True):
    s = new(w, h)
    rng = random.Random(seed)
    base = ramp(base_hex, 5, hue_shift=8)
    meta = {"lights": [], "billboards": []}
    x = 0
    while x < w:
        bw = rng.randint(24, 70) if detail else rng.randint(16, 44)
        bh = rng.randint(min_h, max_h)
        top = h - bh
        x1 = min(w - 1, x + bw - 1)
        s.rect(x, top, x1, h - 1, base[1])
        s.line(x, top, x1, top, base[3])
        if detail:
            s.line(x1, top, x1, h - 1, base[0])
            s.line(x, top, x, h - 1, base[2])
            if rng.random() < 0.5:
                ax = x + rng.randint(4, max(5, bw - 6))
                s.line(ax, top - 18, ax, top - 1, base[2])
                meta["lights"].append([ax, top - 18])
            if rng.random() < 0.35:
                s.rect(x + 3, top - 9, x + 12, top - 1, base[0])
                s.rect(x + 4, top - 8, x + 11, top - 6, base[2])
        step_x, step_y = (6, 8) if detail else (4, 6)
        for wy in range(top + 5, h - 4, step_y):
            for wx in range(x + 3, x1 - 3, step_x):
                r = rng.random()
                if lights and r < win_rate:
                    col = rng.choice(("#f6c76b", "#f6c76b", "#9ff0ff", "#ffdf9a", "#ff9d7a"))
                    if detail:
                        s.rect(wx, wy, wx + 2, wy + 3, col)
                    else:
                        s.px(wx, wy, mix(col, base[1], 0.45))
                elif detail and r < win_rate + 0.25:
                    s.rect(wx, wy, wx + 2, wy + 3, base[2])
        x += bw + rng.randint(*gap)
    ASSETS[name] = (s, meta)


def sky_stuff():
    moon = new(30, 30)
    moon.circle(14, 14, 13, "#e8e4d4", fill=True)
    moon.circle(16, 12, 12, "#f8f4e6", fill=True, only="opaque")
    for cx, cy, r in ((9, 10, 3), (18, 19, 4), (20, 8, 2), (8, 19, 2)):
        moon.circle(cx, cy, r, "#d4ceb8", fill=True, only="opaque")
    ASSETS["moon"] = (moon, {})
    for i, (w, h) in enumerate(((150, 30), (110, 24), (190, 36))):
        c = new(w, h)
        rng = random.Random(60 + i)
        for _ in range(9):
            cx = rng.randint(14, w - 14)
            cy = rng.randint(h // 2, h - 8)
            r = rng.randint(6, h // 2)
            c.circle(cx, cy, r, "#2b2c4a", fill=True)
        c.rect(6, h - 9, w - 7, h - 2, "#2b2c4a")
        c.noise(0, 0, w - 1, h // 2, "#4a4870", density=0.25, seed=70 + i, only="#2b2c4a")
        ASSETS["cloud_%d" % i] = (c, {})
    # rua vista do térreo: postes, árvores e calçada
    st = new(480, 96)
    rng = random.Random(88)
    lights = []
    st.rect(0, 84, 479, 95, "#1a1d26")
    st.line(0, 84, 479, 84, "#3a4050")
    for x in range(20, 480, 120):
        st.rect(x, 22, x + 1, 84, "#2a2f3c")
        st.line(x, 22, x + 10, 18, "#2a2f3c")
        st.rect(x + 8, 16, x + 14, 18, "#2a2f3c")
        st.rect(x + 9, 19, x + 13, 19, "#fff0c0")
        lights.append([x + 11, 20])
    for x in range(70, 480, 120):
        h = rng.randint(34, 48)
        st.rect(x + 9, 84 - 16, x + 11, 83, "#1c1f28")
        for k in range(6):
            st.circle(x + rng.randint(2, 18), 84 - 16 - rng.randint(4, h - 16), rng.randint(6, 10), "#141a20", fill=True)
    ASSETS["street"] = (st, {"lights": lights})


def city(near):
    w = 480
    h = 210 if near else 150
    s = new(w, h)
    rng = random.Random(77 if near else 31)
    base = ramp("#1f2a40" if near else "#161d30", 5, hue_shift=8)
    x = 0
    windows = []
    while x < w:
        bw = rng.randint(28, 64) if near else rng.randint(20, 48)
        bh = rng.randint(90, h - 10) if near else rng.randint(40, h - 20)
        top = h - bh
        x1 = min(w - 1, x + bw - 1)
        s.rect(x, top, x1, h - 1, base[1] if near else base[0])
        s.line(x, top, x1, top, base[3] if near else base[2])
        if near:
            s.line(x1, top, x1, h - 1, base[0])
            s.line(x, top, x, h - 1, base[2])
            if rng.random() < 0.4:
                s.rect(x + 4, top - 8, x + 9, top - 1, base[1])
                s.line(x + 6, top - 16, x + 6, top - 9, base[2])
        else:
            if rng.random() < 0.3:
                s.line(x + bw // 2, top - 10, x + bw // 2, top - 1, base[1])
        step_x, step_y = (6, 8) if near else (5, 7)
        for wy in range(top + 6, h - 6, step_y):
            for wx in range(x + 3, x1 - 3, step_x):
                r = rng.random()
                if r < (0.22 if near else 0.12):
                    col = rng.choice(("#f6c76b", "#f6c76b", "#9ff0ff", "#ffdf9a"))
                    if near:
                        s.rect(wx, wy, wx + 2, wy + 3, col)
                    else:
                        s.rect(wx, wy, wx + 1, wy + 1, mix(col, base[0], 0.35))
                elif near and r < 0.5:
                    s.rect(wx, wy, wx + 2, wy + 3, base[2])
        x += bw + (rng.randint(0, 6) if not near else rng.randint(2, 10))
    if near:
        s.rect(180, 40, 252, 76, INK)
        s.rect(182, 42, 250, 74, "#0b1626")
        windows.append([182, 42, 69, 33])
    ASSETS["city_near" if near else "city_far"] = (s, {"billboards": windows})


# ------------------------------------------------------------------ normais e exportação

def normal_map(img):
    """Relevo a partir do alfa borrado (bisel) + luminância, em convenção OpenGL."""
    w, h = img.size
    a = img.getchannel("A")
    lum = img.convert("L")
    hmap = Image.blend(a.filter(ImageFilter.GaussianBlur(1.6)), lum.filter(ImageFilter.GaussianBlur(0.6)), 0.35)
    hp = hmap.load()
    ap = a.load()
    out = Image.new("RGBA", (w, h))
    op = out.load()
    k = 2.2
    for y in range(h):
        for x in range(w):
            if ap[x, y] == 0:
                op[x, y] = (128, 128, 255, 0)
                continue
            l = hp[max(0, x - 1), y]
            r = hp[min(w - 1, x + 1), y]
            u = hp[x, max(0, y - 1)]
            d = hp[x, min(h - 1, y + 1)]
            nx = -(r - l) / 255.0 * k
            ny = (d - u) / 255.0 * k
            nz = 1.0
            ln = math.sqrt(nx * nx + ny * ny + nz * nz)
            op[x, y] = (int((nx / ln * 0.5 + 0.5) * 255), int((ny / ln * 0.5 + 0.5) * 255), int((nz / ln * 0.5 + 0.5) * 255), 255)
    return out


def build_all():
    for v in ("a", "b", "c"):
        desk(v)
    chair()
    cabinet()
    bookshelf()
    water_cooler()
    plant(True)
    plant(False)
    printer()
    whiteboard()
    vending()
    arcade()
    partition()
    door_office()
    door_glass()
    elevator()
    reception()
    sofa()
    coffee_bar()
    server_rack()
    small_stuff()
    executive()
    catwalk()
    wall_tile()
    floor_tile()
    ceiling_tile()
    city(False)
    city(True)
    concrete_tile()
    city_layer("city_haze", 480, 120, 5, "#2a2f4e", 30, 100, 0.10, False, gap=(0, 3))
    city_layer("city_close", 480, 300, 9, "#141a28", 150, 290, 0.16, True, gap=(40, 110))
    sky_stuff()


def export():
    OUT.mkdir(parents=True, exist_ok=True)
    entries = {}
    no_normals = {"city_far", "city_near", "city_haze", "city_close", "street", "moon", "cloud_0", "cloud_1", "cloud_2", "door_glass"}
    for name, (s, meta) in ASSETS.items():
        img = s.composite()
        img.save(OUT / f"{name}.png")
        e = {"file": f"office/{name}.png", "w": img.width, "h": img.height}
        if name not in no_normals:
            normal_map(img).save(OUT / f"{name}_n.png")
            e["normal"] = f"office/{name}_n.png"
        e.update(meta)
        entries[name] = e
    m = json.loads(MANIFEST.read_text(encoding="utf-8")) if MANIFEST.exists() else {}
    m["office"] = entries
    MANIFEST.write_text(json.dumps(m, indent=1, ensure_ascii=False), encoding="utf-8")
    print("exportados", len(entries), "sprites de escritório")


def preview(scale=3):
    items = [(n, s.composite()) for n, (s, _) in ASSETS.items() if not n.startswith("city") and n not in ("wall_tile",)]
    W = 1500
    x = y = 8
    row_h = 0
    placed = []
    for n, im in items:
        w, h = im.width * scale, im.height * scale
        if x + w > W:
            x = 8
            y += row_h + 22
            row_h = 0
        placed.append((n, im, x, y))
        x += w + 14
        row_h = max(row_h, h)
    H = y + row_h + 30
    sheet = Image.new("RGBA", (W, H), (58, 64, 74, 255))
    from PIL import ImageDraw
    d = ImageDraw.Draw(sheet)
    for n, im, x, y in placed:
        big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        sheet.alpha_composite(big, (x, y))
        d.text((x, y + big.height + 2), n, fill=(255, 225, 140, 255))
    sheet.save(HERE / "preview.png")
    wall = ASSETS["wall_tile"][0].composite()
    city_n = ASSETS["city_near"][0].composite()
    city_f = ASSETS["city_far"][0].composite()
    bg = Image.new("RGBA", (480 * 2, 268 * 2), (12, 16, 28, 255))
    bg.alpha_composite(city_f.resize((960, 300), Image.NEAREST), (0, 120))
    bg.alpha_composite(city_n.resize((960, 420), Image.NEAREST), (0, 116))
    for i in range(3):
        bg.alpha_composite(wall.resize((128, 536), Image.NEAREST), (i * 128, 0))
    bg.save(HERE / "preview_bg.png")


if __name__ == "__main__":
    build_all()
    export()
    preview()
