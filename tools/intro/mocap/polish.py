#!/usr/bin/env python3
"""Acabamento do corpo ajustado (fit.py): no trecho escuro do começo (silhueta, dados ruins) a pose
passa por um filtro forte; os apoios são achados de novo no resultado e cada pé fica cravado no chão
por IK de dois ossos (sem deslizar); por fim um filtro leve de fase zero em tudo.
Uso: polish.py <rig.json> <corpo_fit.json> <saida.json>"""
import json
import sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Rot

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import retarget as R  # noqa: E402
from avaliar import load_asset  # noqa: E402

DARK_END = 66          # quadro do vídeo até onde ele é só silhueta
DARK_SIGMA = 6.0


def quat_smooth(D, sigma_of_frame):
    n = len(D)
    out = [dict(x) for x in D]
    for b in D[0]:
        q = np.array([Rot.from_matrix(D[i][b]).as_quat() for i in range(n)])
        for i in range(1, n):
            if np.dot(q[i], q[i - 1]) < 0:
                q[i] = -q[i]
        for sig in sorted(set(sigma_of_frame)):
            if sig <= 0:
                continue
            qs = gaussian_filter1d(q, sig, axis=0)
            for i in range(n):
                if sigma_of_frame[i] == sig:
                    v = qs[i] / np.linalg.norm(qs[i])
                    out[i][b] = Rot.from_quat(v).as_matrix()
    return out


def main():
    rig_p, src, dst = sys.argv[1:4]
    rig = R.Rig(rig_p)
    D, T, d = load_asset(rig, src)
    n = len(D)
    fr = np.arange(n) + R.FIRST
    # silhueta: filtro forte que some até DARK_END + 10
    sig = np.where(fr < DARK_END, DARK_SIGMA, np.where(fr < DARK_END + 10, 2.0, 0.0))
    D = quat_smooth(D, list(sig))
    T = T.copy()
    Ts = gaussian_filter1d(T, DARK_SIGMA, axis=0)
    w = np.clip((DARK_END + 10 - fr) / 10.0, 0, 1)[:, None]
    T = Ts * w + T * (1 - w)
    # porta fechada (depois de 6,4 s): o corpo fica na frente dela; recua ao longo do raio da câmera
    # (a posição na imagem não muda, só a distância)
    zmin = 0.2
    fac = np.ones(n)
    for i in range(n):
        if fr[i] >= 193 and T[i, 2] < zmin:
            fac[i] = (R.CAM[2] - zmin) / (R.CAM[2] - T[i, 2])
    fac = np.minimum(gaussian_filter1d(fac, 4.0), fac)
    fac = gaussian_filter1d(fac, 2.0)
    T = R.CAM + (T - R.CAM) * fac[:, None]
    # sentado no pé da cama (borda em z=1,98, colchão a 0,57): o quadril fica parado no colchão
    seat = np.array([float(np.median(T[fr >= 458, 0])), 0.62, 2.1])
    for i in range(n):
        if fr[i] >= 444:
            k = float(np.clip((fr[i] - 444) / 14.0, 0, 1))
            k = k * k * (3 - 2 * k)
            T[i] = T[i] * (1 - k) + seat * k
    D = R.seated_legs(rig, D, T, 458 - R.FIRST, 12)
    # apoios no resultado ajustado e pés cravados
    contacts, _ = R.find_contacts(rig, D, T, max_h=0.12, max_v=0.4, min_len=3)
    D = R.foot_lock(rig, D, T, contacts)
    # filtro final leve
    D = quat_smooth(D, [1.0] * n)
    D = R.foot_lock(rig, D, T, contacts)
    bones = d["bones"]
    frames = []
    for i in range(n):
        G, Pk = rig.fk(D[i], T[i])
        loc = {}
        for b in bones:
            k = rig.idx[b]; p = rig.parent[k]
            Lm = G[k] if p < 0 else G[p].T @ G[k]
            loc[b] = [round(float(x), 5) for x in Rot.from_matrix(Lm).as_quat()]
        frames.append({"pelvis": [round(float(x), 4) for x in T[i]], "rot": loc})
    d["frames"] = frames
    d["contacts"] = {s: [[a + R.FIRST, b + R.FIRST] for a, b in v] for s, v in contacts.items()}
    json.dump(d, open(dst, "w"), separators=(",", ":"))
    print("ok", dst, "apoios:", d["contacts"])


if __name__ == "__main__":
    main()
