#!/usr/bin/env python3
"""Rosto do close: os 52 blendshapes (padrão ARKit, do ponto de vista do ator — os mesmos nomes das
shape keys do estagiário) e a rotação da cabeça em relação à pose média, por quadro de 30 fps.
Piscadas ficam quase sem filtro (para não amolecer); o resto passa por um filtro leve.
Uso: face_to_asset.py <face.json> <saida.json>"""
import json
import sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Rot

src, out = sys.argv[1], sys.argv[2]
d = json.load(open(src))
frames = sorted(int(k) for k in d)
first, last = frames[0], frames[-1]
n = last - first + 1
names = None
for k in frames:
    if d[str(k)]:
        names = [x for x in d[str(k)]["bs"] if x != "_neutral"]
        break
vals = np.full((n, len(names)), np.nan)
rots = [None] * n
for k in frames:
    v = d[str(k)]
    if not v:
        continue
    i = k - first
    vals[i] = [v["bs"][x] for x in names]
    m = np.array(v["mat"])[:3, :3]
    u, _, vt = np.linalg.svd(m)            # tira a escala da matriz
    rots[i] = Rot.from_matrix(u @ vt)
# buracos (fade no fim): segura o último valor visto
last_ok = None
for i in range(n):
    if not np.isnan(vals[i, 0]):
        last_ok = i
    elif last_ok is not None:
        vals[i] = vals[last_ok]; rots[i] = rots[last_ok]
for i in range(n - 1, -1, -1):
    if rots[i] is None:
        vals[i] = vals[i + 1]; rots[i] = rots[i + 1]
for c, nm in enumerate(names):
    sig = 0.6 if nm.startswith("eyeBlink") else 1.3
    vals[:, c] = np.clip(gaussian_filter1d(vals[:, c], sig), 0, 1)
# cabeça: rotação relativa à média, em ângulos (pitch: baixa > 0, yaw: para a esquerda dele > 0)
q = np.array([r.as_quat() for r in rots])
for i in range(1, n):
    if np.dot(q[i], q[i - 1]) < 0:
        q[i] = -q[i]
q = gaussian_filter1d(q, 2.0, axis=0)
q /= np.linalg.norm(q, axis=1, keepdims=True)
mean = Rot.from_quat(q).mean()
eul = []
for i in range(n):
    rel = mean.inv() * Rot.from_quat(q[i])
    x, y, z = rel.as_euler("xyz")
    eul.append([round(float(-x), 4), round(float(y), 4), round(float(z), 4)])
json.dump({"fps": 30.0, "first_video_frame": first, "keys": names,
           "frames": [[round(float(x), 3) for x in row] for row in vals], "head": eul},
          open(out, "w"), separators=(",", ":"))
e = np.array(eul)
print("ok", n, "quadros; cabeça pitch %.1f..%.1f° yaw %.1f..%.1f° roll %.1f..%.1f°" % (
    *np.degrees([e[:, 0].min(), e[:, 0].max()]), *np.degrees([e[:, 1].min(), e[:, 1].max()]),
    *np.degrees([e[:, 2].min(), e[:, 2].max()])))
