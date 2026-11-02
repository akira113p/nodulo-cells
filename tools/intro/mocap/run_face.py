"""Rosto do close (MediaPipe Face Landmarker): 52 blendshapes no padrão ARKit, matriz da cabeça e pontos."""
import sys, json, numpy as np, cv2, mediapipe as mp
from mediapipe.tasks.python import vision, BaseOptions
# uso: run_face.py <pasta_quadros> <face_landmarker.task> <saida.json> <primeiro> <último>
FRAMES, MODEL, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
FIRST, LAST = int(sys.argv[4]), int(sys.argv[5])
opts = vision.FaceLandmarkerOptions(
    base_options=BaseOptions(model_asset_path=MODEL),
    running_mode=vision.RunningMode.VIDEO, num_faces=1,
    output_face_blendshapes=True, output_facial_transformation_matrixes=True,
    min_face_detection_confidence=0.2, min_face_presence_confidence=0.2, min_tracking_confidence=0.2)
fl = vision.FaceLandmarker.create_from_options(opts)
out = {}
for n in range(FIRST, LAST + 1):
    img = cv2.imread("%s/f_%04d.png" % (FRAMES, n))
    lum = img.mean()
    if lum < 60:
        k = 70.0 / max(lum, 1.0)
        img = np.clip(img.astype(np.float32) * k, 0, 255).astype(np.uint8)
    rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
    r = fl.detect_for_video(mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb), int((n - 1) * 1000 / 30))
    if r.face_landmarks:
        lm = r.face_landmarks[0]
        out[n] = {"lum": float(lum),
                  "bs": {c.category_name: c.score for c in r.face_blendshapes[0]},
                  "mat": np.array(r.facial_transformation_matrixes[0]).tolist(),
                  # íris (468-477), cantos dos olhos, nariz, queixo, testa
                  "pts": {i: [lm[i].x, lm[i].y, lm[i].z] for i in [1, 4, 10, 33, 133, 152, 159, 145, 263, 362, 386, 374, 468, 473, 61, 291, 13, 14]}}
    else:
        out[n] = None
json.dump(out, open(OUT, "w"))
print("done", sum(1 for v in out.values() if v), "of", len(out))
