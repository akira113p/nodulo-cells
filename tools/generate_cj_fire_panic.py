#!/usr/bin/env python3
"""
Gera o spritesheet de alta fidelidade do CJ (Carl Johnson - GTA San Andreas)
em fuga desesperada pegando fogo (baseado em CTaskComplexOnFire / FIRE_panic de gta-reversed).
Traduzido 100% para a linguagem visual e pixel-art volumétrico de Dead Cells (150x150, 8 frames).
"""
import math
import os
from pathlib import Path
from PIL import Image, ImageDraw

PROJECT_ROOT = Path(__file__).resolve().parents[1]
OUTPUT_DIR = PROJECT_ROOT / "assets" / "sprites" / "easter_eggs"
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

FRAME_W = 150
FRAME_H = 150
NUM_FRAMES = 8

def generate_cj_frames():
    frames = []

    SKIN_BASE = (138, 86, 54, 255)
    SKIN_SHADOW = (86, 50, 32, 255)
    SKIN_HIGHLIGHT = (175, 114, 76, 255)
    
    TANK_BASE = (220, 222, 226, 255)
    TANK_SHADOW = (150, 155, 165, 255)
    TANK_HIGHLIGHT = (250, 252, 255, 255)
    
    JEANS_BASE = (42, 68, 112, 255)
    JEANS_SHADOW = (24, 38, 68, 255)
    JEANS_HIGHLIGHT = (65, 98, 152, 255)
    
    SHOE_BASE = (26, 26, 30, 255)
    SHOE_SOLE = (210, 215, 220, 255)

    FLAME_CORE = (255, 255, 180, 255)
    FLAME_MID = (255, 160, 30, 255)
    FLAME_OUTER = (220, 45, 20, 230)
    FLAME_SMOKE = (60, 45, 55, 160)
    SPARK_COL = (255, 230, 110, 255)

    for i in range(NUM_FRAMES):
        phase = (i / float(NUM_FRAMES)) * math.tau
        img = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
        draw = ImageDraw.Draw(img)

        cx = 75
        cy = 96
        bob = abs(math.sin(phase)) * 6.0 - 3.0
        cy += bob

        leg_l_angle = math.sin(phase) * 1.15
        leg_r_angle = math.sin(phase + math.pi) * 1.15

        arm_l_phase = math.sin(phase * 1.5) * 0.45
        arm_r_phase = math.cos(phase * 1.5) * 0.45

        # Perna de trás
        hip_rx = cx + 5
        hip_ry = cy + 10
        knee_rx = hip_rx + math.sin(leg_r_angle) * 18 + 8
        knee_ry = hip_ry + math.cos(leg_r_angle) * 16
        foot_rx = knee_rx + math.sin(leg_r_angle + 0.3) * 16 + 6
        foot_ry = min(142, knee_ry + math.cos(leg_r_angle + 0.3) * 16)
        
        draw.line([(hip_rx, hip_ry), (knee_rx, knee_ry)], fill=JEANS_SHADOW, width=7)
        draw.line([(knee_rx, knee_ry), (foot_rx, foot_ry)], fill=JEANS_SHADOW, width=6)
        draw.ellipse([foot_rx - 4, foot_ry - 3, foot_rx + 7, foot_ry + 3], fill=SHOE_BASE)
        draw.line([(foot_rx - 3, foot_ry + 2), (foot_rx + 6, foot_ry + 2)], fill=SHOE_SOLE, width=2)

        # Braço de trás (para o alto, balançando em pânico)
        shoulder_rx = cx + 8
        shoulder_ry = cy - 14
        elbow_rx = shoulder_rx + math.cos(1.2 + arm_r_phase) * 18 - 4
        elbow_ry = shoulder_ry - math.sin(1.2 + arm_r_phase) * 18
        hand_rx = elbow_rx + math.cos(1.8 - arm_r_phase) * 16 - 2
        hand_ry = elbow_ry - math.sin(1.8 - arm_r_phase) * 16

        draw.line([(shoulder_rx, shoulder_ry), (elbow_rx, elbow_ry)], fill=SKIN_SHADOW, width=5)
        draw.line([(elbow_rx, elbow_ry), (hand_rx, hand_ry)], fill=SKIN_SHADOW, width=4)
        draw.ellipse([hand_rx - 3, hand_ry - 3, hand_rx + 3, hand_ry + 3], fill=SKIN_SHADOW)

        # Tronco do CJ (regata branca)
        torso_tilt = 5
        draw.polygon([
            (cx - 8 + torso_tilt, cy - 18),
            (cx + 9 + torso_tilt, cy - 18),
            (cx + 7, cy + 10),
            (cx - 7, cy + 10)
        ], fill=TANK_BASE)
        draw.polygon([
            (cx - 8 + torso_tilt, cy - 18),
            (cx - 2 + torso_tilt, cy - 18),
            (cx - 3, cy + 10),
            (cx - 7, cy + 10)
        ], fill=TANK_SHADOW)
        draw.line([(cx - 7 + torso_tilt, cy - 18), (cx - 7 + torso_tilt, cy - 12)], fill=TANK_HIGHLIGHT, width=2)
        draw.line([(cx + 8 + torso_tilt, cy - 18), (cx + 8 + torso_tilt, cy - 12)], fill=TANK_HIGHLIGHT, width=2)
        draw.arc([cx - 4 + torso_tilt, cy - 20, cx + 5 + torso_tilt, cy - 12], 0, 180, fill=SKIN_BASE, width=2)
        draw.line([(cx - 7, cy + 10), (cx + 7, cy + 10)], fill=(70, 45, 28, 255), width=2)

        # Cabeça do CJ (boca aberta gritando em pânico)
        head_x = cx + torso_tilt + 2
        head_y = cy - 26
        draw.ellipse([head_x - 7, head_y - 9, head_x + 7, head_y + 7], fill=SKIN_BASE)
        draw.arc([head_x - 7, head_y - 9, head_x + 7, head_y + 7], 160, 340, fill=(30, 20, 15, 255), width=2)
        draw.ellipse([head_x + 2, head_y + 1, head_x + 6, head_y + 6], fill=(40, 10, 10, 255))
        draw.point((head_x + 4, head_y + 2), fill=(240, 240, 240, 255))
        draw.point((head_x + 3, head_y - 3), fill=(255, 255, 255, 255))
        draw.point((head_x + 4, head_y - 3), fill=(20, 20, 20, 255))

        # Perna da frente
        hip_lx = cx - 4
        hip_ly = cy + 10
        knee_lx = hip_lx + math.sin(leg_l_angle) * 18 + 8
        knee_ly = hip_ly + math.cos(leg_l_angle) * 16
        foot_lx = knee_lx + math.sin(leg_l_angle + 0.3) * 16 + 6
        foot_ly = min(142, knee_ly + math.cos(leg_l_angle + 0.3) * 16)

        draw.line([(hip_lx, hip_ly), (knee_lx, knee_ly)], fill=JEANS_BASE, width=8)
        draw.line([(knee_lx, knee_ly), (foot_lx, foot_ly)], fill=JEANS_HIGHLIGHT, width=7)
        draw.ellipse([foot_lx - 5, foot_ly - 3, foot_lx + 7, foot_ly + 3], fill=SHOE_BASE)
        draw.line([(foot_lx - 4, foot_ly + 2), (foot_lx + 7, foot_ly + 2)], fill=SHOE_SOLE, width=2)

        # Braço da frente (chacoalhando no ar)
        shoulder_lx = cx - 4 + torso_tilt
        shoulder_ly = cy - 14
        elbow_lx = shoulder_lx + math.cos(1.5 + arm_l_phase) * 18 - 2
        elbow_ly = shoulder_ly - math.sin(1.5 + arm_l_phase) * 18
        hand_lx = elbow_lx + math.cos(1.2 - arm_l_phase) * 17
        hand_ly = elbow_ly - math.sin(1.2 - arm_l_phase) * 17

        draw.line([(shoulder_lx, shoulder_ly), (elbow_lx, elbow_ly)], fill=SKIN_BASE, width=6)
        draw.line([(elbow_lx, elbow_ly), (hand_lx, hand_ly)], fill=SKIN_HIGHLIGHT, width=5)
        draw.ellipse([hand_lx - 3, hand_ly - 3, hand_lx + 4, hand_ly + 4], fill=SKIN_HIGHLIGHT)
        draw.line([(hand_lx, hand_ly - 3), (hand_lx + 2, hand_ly - 6)], fill=SKIN_HIGHLIGHT, width=1)
        draw.line([(hand_lx - 2, hand_ly - 2), (hand_lx - 3, hand_ly - 5)], fill=SKIN_HIGHLIGHT, width=1)

        # Chamas volumétricas de Dead Cells
        flame_anchors = [
            (cx - 2, cy - 2, 14, 24),
            (head_x, head_y - 2, 12, 18),
            (elbow_lx, elbow_ly, 9, 14),
            (elbow_rx, elbow_ry, 9, 14),
            (knee_lx, knee_ly, 10, 16),
            (knee_rx, knee_ry, 9, 15),
        ]

        for fx, fy, fw, fh in flame_anchors:
            flame_wobble = math.sin(phase * 3.0 + fx * 0.1) * 4.0
            draw.ellipse([fx - fw + flame_wobble, fy - fh, fx + fw + flame_wobble, fy + fh * 0.4], fill=FLAME_OUTER)
            draw.ellipse([fx - fw * 0.65 + flame_wobble * 0.8, fy - fh * 0.85, fx + fw * 0.65 + flame_wobble * 0.8, fy + fh * 0.25], fill=FLAME_MID)
            draw.ellipse([fx - fw * 0.35 + flame_wobble * 0.5, fy - fh * 0.65, fx + fw * 0.35 + flame_wobble * 0.5, fy + fh * 0.1], fill=FLAME_CORE)

        for s in range(6):
            sp_x = cx - 18 - s * 6 + int(math.sin(phase + s) * 5)
            sp_y = cy - 10 - s * 5 + int(math.cos(phase * 2 + s) * 7)
            draw.ellipse([sp_x - 3, sp_y - 3, sp_x + 4, sp_y + 4], fill=FLAME_SMOKE)
            draw.point((sp_x + 2, sp_y - 1), fill=SPARK_COL)

        frames.append(img)

    strip = Image.new("RGBA", (FRAME_W * NUM_FRAMES, FRAME_H), (0, 0, 0, 0))
    for idx, f in enumerate(frames):
        strip.paste(f, (idx * FRAME_W, 0))

    out_path = OUTPUT_DIR / "cj_fire_panic_strip.png"
    strip.save(out_path)
    print(f"[OK] CJ Fire Panic Strip gerado: {out_path} ({strip.size})")

if __name__ == "__main__":
    generate_cj_frames()
