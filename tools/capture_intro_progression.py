#!/usr/bin/env python3
"""
Launches Godot window, captures screenshots of the opening sequence cuts, and saves them.
"""

import subprocess
import time
from pathlib import Path

GODOT_BIN = "/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64"
PROJECT_DIR = "/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells"
OUT_DIR = Path("/home/samuel/.gemini/antigravity/brain/cdf2e53c-158e-497e-851d-87570bbc211d")

print("Launching Godot process...")
proc = subprocess.Popen([GODOT_BIN, "--path", PROJECT_DIR])

time.sleep(1.8)
subprocess.run(["import", "-window", "root", str(OUT_DIR / "intro_shot1_scranton.png")])
print("Captured intro_shot1_scranton.png")

time.sleep(5.4) # at ~7.2s
subprocess.run(["import", "-window", "root", str(OUT_DIR / "intro_shot4_michael.png")])
print("Captured intro_shot4_michael.png")

time.sleep(7.5) # at ~14.7s
subprocess.run(["import", "-window", "root", str(OUT_DIR / "intro_shot8_bullpen.png")])
print("Captured intro_shot8_bullpen.png")

time.sleep(3.6) # at ~18.3s
subprocess.run(["import", "-window", "root", str(OUT_DIR / "intro_shot9_logo.png")])
print("Captured intro_shot9_logo.png")

time.sleep(4.5) # after intro ends into game
subprocess.run(["import", "-window", "root", str(OUT_DIR / "intro_gameplay.png")])
print("Captured intro_gameplay.png")

print("Terminating test process...")
proc.terminate()
proc.wait()
print("Done capturing opening sequence progression!")
