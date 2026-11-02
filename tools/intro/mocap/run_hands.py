"""Dedos (MediaPipe Hand Landmarker, 21 pontos por mão): no quadro inteiro a mão tem ~30 px, então
cada mão é procurada num recorte ampliado e clareado em volta do pulso que o corpo já achou.
uso: run_hands.py <pasta_quadros> <hand_landmarker.task> <pose.json> <saida.json> <primeiro> <último>"""
import json
import sys
import cv2
import numpy as np
import mediapipe as mp
from mediapipe.tasks.python import vision, BaseOptions

FRAMES, MODEL, POSE, OUT = sys.argv[1:5]
first, last = int(sys.argv[5]), int(sys.argv[6])
pose = json.load(open(POSE))
opts = vision.HandLandmarkerOptions(base_options=BaseOptions(model_asset_path=MODEL),
                                    running_mode=vision.RunningMode.IMAGE, num_hands=2,
                                    min_hand_detection_confidence=0.15, min_hand_presence_confidence=0.15)
hl = vision.HandLandmarker.create_from_options(opts)
CROP, UP = 150, 3
out = {}
for n in range(first, last + 1):
    p = pose.get(str(n))
    img = cv2.imread("%s/f_%04d.png" % (FRAMES, n))
    if p is None or img is None:
        continue
    I = p["img"]
    rec = {}
    for side, (wr, ix, pk) in (("l", (15, 19, 17)), ("r", (16, 20, 18))):
        w = np.array([I[wr][0] * 576, I[wr][1] * 1024])
        tip = (np.array([I[ix][0] * 576, I[ix][1] * 1024]) + np.array([I[pk][0] * 576, I[pk][1] * 1024])) / 2
        c = w + (tip - w) * 0.6
        x0 = int(np.clip(c[0] - CROP / 2, 0, 576 - CROP)); y0 = int(np.clip(c[1] - CROP / 2, 0, 1024 - CROP))
        crop = img[y0:y0 + CROP, x0:x0 + CROP].astype(np.float32)
        m = max(crop.mean(), 1.0)
        crop = np.clip((crop / 255.0) ** 0.6 * 255.0 * min(2.5, 110.0 / m), 0, 255).astype(np.uint8)
        crop = cv2.resize(crop, None, fx=UP, fy=UP, interpolation=cv2.INTER_CUBIC)
        r = hl.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=cv2.cvtColor(crop, cv2.COLOR_BGR2RGB)))
        best = None
        for k, lms in enumerate(r.hand_landmarks):
            pts = np.array([[x0 + l.x * CROP, y0 + l.y * CROP] for l in lms])
            d = np.linalg.norm(pts[0] - w)
            score = r.handedness[k][0].score
            if best is None or d < best[0]:
                best = (d, k, pts, score)
        if best is not None and best[0] < 40:
            d, k, pts, score = best
            wl = r.hand_world_landmarks[k]
            rec[side] = {"px": pts.round(1).tolist(), "world": [[l.x, l.y, l.z] for l in wl],
                         "dist": round(float(d), 1), "score": round(float(score), 3)}
    out[n] = rec
    if n % 50 == 0:
        print(n, list(rec.keys()), flush=True)
json.dump(out, open(OUT, "w"))
print("done", sum(len(v) for v in out.values()), "mãos em", len(out), "quadros")
