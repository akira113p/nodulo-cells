"""Pontos do corpo (MediaPipe Pose Landmarker, modelo heavy) em cada quadro do vídeo de referência."""
import sys, json, numpy as np, cv2, mediapipe as mp
from mediapipe.tasks.python import vision, BaseOptions
# uso: run_pose.py <pasta_quadros> <pose_landmarker_heavy.task> <saida.json> <primeiro> <último>
FRAMES, MODEL, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
first, last = int(sys.argv[4]), int(sys.argv[5])
boost = "auto"
opts = vision.PoseLandmarkerOptions(
    base_options=BaseOptions(model_asset_path=MODEL),
    running_mode=vision.RunningMode.VIDEO, num_poses=1,
    min_pose_detection_confidence=0.2, min_pose_presence_confidence=0.2, min_tracking_confidence=0.2,
    output_segmentation_masks=False)
lm = vision.PoseLandmarker.create_from_options(opts)
out = {}
for n in range(first, last + 1):
    img = cv2.imread("%s/f_%04d.png" % (FRAMES, n))
    lum = img.mean()
    if boost == "auto" and lum < 60:
        # quadros escuros: realça a silhueta (gama + CLAHE) para o detector
        g = np.clip(((img / 255.0) ** 0.45) * 255 * 1.4, 0, 255).astype(np.uint8)
        lab = cv2.cvtColor(g, cv2.COLOR_BGR2LAB)
        cl = cv2.createCLAHE(clipLimit=3.0, tileGridSize=(8, 8))
        lab[:, :, 0] = cl.apply(lab[:, :, 0])
        img = cv2.cvtColor(lab, cv2.COLOR_LAB2BGR)
    rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
    im = mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)
    r = lm.detect_for_video(im, int((n - 1) * 1000 / 30))
    if r.pose_landmarks:
        p = r.pose_landmarks[0]; w = r.pose_world_landmarks[0]
        out[n] = {"lum": float(lum),
                  "img": [[l.x, l.y, l.z, l.visibility, l.presence] for l in p],
                  "world": [[l.x, l.y, l.z, l.visibility] for l in w]}
    else:
        out[n] = None
    if n % 50 == 0:
        print(n, "ok" if out[n] else "none", flush=True)
json.dump(out, open(OUT, "w"))
print("done", sum(1 for v in out.values() if v))
