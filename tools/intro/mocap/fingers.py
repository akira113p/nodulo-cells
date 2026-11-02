#!/usr/bin/env python3
"""Dedos do corpo da abertura: a flexão de cada falange vem dos 21 pontos 3D da mão (run_hands.py)
onde a mão foi achada; entre as detecções, a pegada do que ele segura naquele momento do vídeo
(chaves, objeto branco, capacete, alça e mochila) ou a mão relaxada. Grava a rotação local de cada
osso de dedo no mesmo JSON do corpo.
Uso: fingers.py <hands.json> <rig.json> <mocap_corpo.json>"""
import json
import sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Rot

FINGERS = ["thumb", "index", "middle", "ring", "pinky"]
# pontos do MediaPipe por dedo: (base, junta1, junta2, ponta) e o pulso 0
MP = {"thumb": (1, 2, 3, 4), "index": (5, 6, 7, 8), "middle": (9, 10, 11, 12), "ring": (13, 14, 15, 16),
      "pinky": (17, 18, 19, 20)}
# flexão máxima (rad) de cada falange com a mão fechada (curl = 1)
FULL = {"thumb": (0.55, 0.75, 0.7), "index": (1.35, 1.55, 1.0), "middle": (1.4, 1.6, 1.05),
        "ring": (1.4, 1.6, 1.05), "pinky": (1.35, 1.5, 1.0)}
RELAX = 0.33
# polegar, indicador, médio, anelar, mínimo
CASCADE = np.array([0.0, -0.06, 0.0, 0.05, 0.1])
# a base do dedo dobra antes das pontas na mão quase aberta (expoente por falange)
SYN = (0.85, 1.0, 1.2)
# pegadas por trecho (quadro do vídeo, curl), lado anatômico
GRIP = {
    "r": [(38, 0.55), (70, 0.55), (74, 0.12), (82, 0.15), (88, 0.45), (100, 0.4), (110, 0.3), (116, 0.7),
          (128, 0.7), (133, 0.15), (150, RELAX), (252, 0.6), (270, 0.6), (278, 0.85), (316, 0.85),
          (322, RELAX), (494, 0.4)],
    "l": [(38, 0.85), (150, 0.85), (156, 0.15), (172, 0.15), (178, 0.85), (252, 0.65), (270, 0.6),
          (276, RELAX), (316, RELAX), (320, 0.9), (344, 0.9), (350, RELAX), (494, 0.4)],
}


def angle(u, v):
    return float(np.arccos(np.clip(np.dot(u, v) / (np.linalg.norm(u) * np.linalg.norm(v) + 1e-9), -1, 1)))


def main():
    hands_p, rig_p, body_p = sys.argv[1:4]
    hands = json.load(open(hands_p))
    rig = json.load(open(rig_p))
    body = json.load(open(body_p))
    bones = {b["name"]: b for b in rig["bones"]}
    first = body["first_video_frame"]
    n = len(body["frames"])
    frames = np.arange(n) + first
    out_names = []
    for s in "lr":
        g = np.array(GRIP[s], float)
        base_curl = np.interp(frames, g[:, 0], g[:, 1])
        # ângulos por quadro: (n, 5 dedos, 3 falanges)
        ang = np.zeros((n, 5, 3))
        for fi, f in enumerate(FINGERS):
            for k in range(3):
                ang[:, fi, k] = base_curl * FULL[f][k]
        # a detecção entra como um fechamento por dedo (soma das três falanges), não junta por junta:
        # junta isolada do detector numa mão de 20 px vira garra; a sinergia natural do dedo, não
        det = np.full((n, 5), np.nan)
        for i, fr in enumerate(frames):
            h = hands.get(str(fr), {}).get(s)
            if not h or h["score"] < 0.5 or fr >= 440:   # de costas, os lados da mão ficam ambíguos
                continue
            W = np.array(h["world"])
            for fi, f in enumerate(FINGERS):
                a, b, c, d = MP[f]
                tot = (angle(W[a] - W[0], W[b] - W[a]) * (0.7 if f == "thumb" else 1.0)
                       + angle(W[b] - W[a], W[c] - W[b]) + angle(W[c] - W[b], W[d] - W[c]))
                det[i, fi] = np.clip(tot / sum(FULL[f]), 0.08, 0.8)
        ok = ~np.isnan(det[:, 0])
        w = np.clip(gaussian_filter1d(ok.astype(float), 4.0) * 3.0, 0, 0.6) if ok.any() else np.zeros(n)
        curl = np.repeat(base_curl[:, None], 5, axis=1)
        if ok.sum() >= 2:
            idx = np.where(ok)[0]
            for fi in range(5):
                interp = gaussian_filter1d(np.interp(np.arange(n), idx, det[idx, fi]), 2.0)
                curl[:, fi] = w * interp + (1 - w) * curl[:, fi]
        # cascata de mão relaxada: o mínimo fecha mais que o indicador; some quando a mão aperta
        loose = np.clip((0.75 - curl) / 0.5, 0, 1)
        curl = np.clip(curl + loose * CASCADE[None, :], 0, 1)
        for fi, f in enumerate(FINGERS):
            for k in range(3):
                ang[:, fi, k] = FULL[f][k] * curl[:, fi] ** SYN[k]
        ang = gaussian_filter1d(ang, 1.5, axis=0)
        # eixo de dobra de cada falange no repouso (para o lado da palma, onde fica o polegar)
        hand = np.array(bones["hand_" + s]["grest_o"])
        mid = np.array(bones["middle_01_" + s]["grest_o"])
        lat = np.array(bones["index_01_" + s]["grest_o"]) - np.array(bones["pinky_01_" + s]["grest_o"])
        nrm = np.cross(mid - hand, lat); nrm /= np.linalg.norm(nrm)
        if np.dot(np.array(bones["thumb_03_" + s]["grest_o"]) - mid, nrm) < 0:
            nrm = -nrm
        for fi, f in enumerate(FINGERS):
            for k in range(3):
                nm = "%s_%02d_%s" % (f, k + 1, s)
                b = bones[nm]
                p0 = np.array(b["grest_o"])
                child = "%s_%02d_%s" % (f, k + 2, s) if k < 2 else None
                if child:
                    dvec = np.array(bones[child]["grest_o"]) - p0
                else:
                    dvec = p0 - np.array(bones["%s_%02d_%s" % (f, k, s)]["grest_o"])
                dvec /= np.linalg.norm(dvec)
                axis = np.cross(dvec, nrm)
                if f == "thumb":
                    palm = (np.array(bones["middle_01_" + s]["grest_o"]) + np.array(bones["index_01_" + s]["grest_o"])) / 2 + nrm * 0.02
                    axis = np.cross(dvec, palm - p0)
                axis /= np.linalg.norm(axis)
                GR = Rot.from_quat(b["grest_q"]).as_matrix()
                LR = Rot.from_quat(b["rest_q"])
                ax_local = GR.T @ axis
                for i in range(n):
                    q = (LR * Rot.from_rotvec(ax_local * ang[i, fi, k])).as_quat()
                    body["frames"][i]["rot"][nm] = [round(float(x), 5) for x in q]
                out_names.append(nm)
        print("mão %s: %d quadros com dedos detectados" % (s, int(ok.sum())))
    body["bones"] = list(body["bones"]) + [x for x in out_names if x not in body["bones"]]
    json.dump(body, open(body_p, "w"), separators=(",", ":"))
    print("ok: dedos gravados em", body_p)


if __name__ == "__main__":
    main()
