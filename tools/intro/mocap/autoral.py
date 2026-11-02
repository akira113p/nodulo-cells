#!/usr/bin/env python3
"""Corpo autoral da abertura (entre postura.py e maos.py). Mantém da captura só o que ela faz bem:
o trajeto do quadril, as pernas e para onde as mãos vão (os objetos dependem disso). O resto é feito
à mão, em regras simples, no estilo do jogo:
- tronco: sem torção e sem inclinação lateral; só dobra para a frente ou para trás em volta do eixo
  esquerdo do corpo, dividido entre as três vértebras, e segue o giro do quadril;
- pescoço e cabeça: ficam mais retos que o tronco e olham um pouco para baixo, sem rolar;
- clavículas: acompanham o peito;
- braços: IK de dois ossos até onde a mão estava na captura, com o cotovelo sempre para baixo, para
  trás e para fora (nunca atravessa o corpo).
Uso: autoral.py <rig.json> <mocap_corpo.json>  (reescreve o arquivo)"""
import json
import sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Rot

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import retarget as R  # noqa: E402
from avaliar import load_asset  # noqa: E402

UP = np.array([0.0, 1.0, 0.0])
FINGER = ("index", "middle", "ring", "pinky", "thumb")
TILT_MIN, TILT_MAX = np.radians(-12), np.radians(70)
SIT_FROM = 440
SPINE = [("spine_01", 0.25), ("spine_02", 0.6), ("spine_03", 1.0)]


def flat(v):
    v = np.array([v[0], 0.0, v[2]])
    return R.nrm(v)


def main():
    rig_p, body_p = sys.argv[1:3]
    rig = R.Rig(rig_p)
    Dm, T, d = load_asset(rig, body_p)
    n = len(Dm)
    rest_fwd = flat(rig.gp("ball_l") - rig.gp("foot_l") + rig.gp("ball_r") - rig.gp("foot_r"))
    left0 = R.nrm(rig.gp("thigh_l") - rig.gp("thigh_r"))
    # posições da captura (alvo das mãos e inclinação do tronco)
    Pm = []
    for i in range(n):
        G, P = rig.fk(Dm[i], T[i])
        Pm.append(P)
    pos = lambda b: np.array([Pm[i][rig.idx[b]] for i in range(n)])
    # giro do quadril, suavizado e sem saltos de 360°
    yaw = np.unwrap([np.arctan2(*(flat(Dm[i]["pelvis"] @ rest_fwd)[[0, 2]])) for i in range(n)])
    rest_yaw = np.arctan2(rest_fwd[0], rest_fwd[2])
    yaw = gaussian_filter1d(yaw, 3.0)
    # inclinação do quadril e do tronco no plano de frente/cima
    fwd_p = np.array([[np.sin(y), 0, np.cos(y)] for y in yaw])
    pel_up = np.array([Dm[i]["pelvis"] @ UP for i in range(n)])
    th_p = np.arctan2((pel_up * fwd_p).sum(1), pel_up[:, 1])
    m = pos("neck_01") - pos("pelvis")
    th_t = np.arctan2((m * fwd_p).sum(1), m[:, 1])
    th_t = gaussian_filter1d(np.clip(th_t, TILT_MIN, TILT_MAX), 2.0)
    th_p = gaussian_filter1d(th_p, 2.0)
    total = th_t - th_p
    hand_t = {s: gaussian_filter1d(pos("hand_" + s), 1.5, axis=0) for s in "lr"}
    # sentado no fim: as mãos descansam sobre os joelhos (o vídeo corta antes e a captura aí é ruim)
    for s, side in (("l", 1.0), ("r", -1.0)):
        knee = pos("calf_" + s)
        for i in range(n):
            k = float(np.clip((i + R.FIRST - SIT_FROM) / 16.0, 0, 1)); k = k * k * (3 - 2 * k)
            if k > 0:
                f = fwd_p[i]
                rest_pt = knee[i] + UP * 0.1 + f * 0.1 - side * np.cross(UP, f) * 0.02
                hand_t[s][i] = hand_t[s][i] * (1 - k) + rest_pt * k
    legs = [b for b in d["bones"] if b.split("_")[0] in ("thigh", "calf", "foot", "ball")]
    driven = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "clavicle_r"] \
        + [x + s for s in ("_l", "_r") for x in ("upperarm", "lowerarm", "hand")] + legs
    driven = [b for b in driven if b in d["bones"]]
    Dn = []
    for i in range(n):
        D = {b: Dm[i][b] for b in legs}
        D["pelvis"] = Dm[i]["pelvis"]
        yaw_R = R.axis_angle(UP, yaw[i] - rest_yaw)
        left = yaw_R @ left0
        breath = 0.012 * np.sin(2 * np.pi * (i + R.FIRST) / 110.0)
        tilt = {}
        for b, f in SPINE:
            tilt[b] = th_p[i] + f * total[i] + (breath if b == "spine_03" else 0.0)
            D[b] = R.axis_angle(left, tilt[b]) @ yaw_R
        for b in ("clavicle_l", "clavicle_r"):
            D[b] = D["spine_03"]
        head_t = 0.3 * tilt["spine_03"] + 0.1
        neck_t = 0.5 * (tilt["spine_03"] + head_t)
        D["neck_01"] = R.axis_angle(left, neck_t) @ yaw_R
        D["head"] = R.axis_angle(left, head_t) @ yaw_R
        # braços
        G, P = rig.fk(D, T[i])
        fwd = yaw_R @ rest_fwd
        for s, side in (("l", 1.0), ("r", -1.0)):
            ua, la, hd = "upperarm_" + s, "lowerarm_" + s, "hand_" + s
            sh = P[rig.idx[ua]]
            ua_dir0 = R.nrm(rig.gp(la) - rig.gp(ua)); fa_dir0 = R.nrm(rig.gp(hd) - rig.gp(la))
            l1 = np.linalg.norm(rig.gp(la) - rig.gp(ua)); l2 = np.linalg.norm(rig.gp(hd) - rig.gp(la))
            tgt = hand_t[s][i]
            # só o alcance: a mão nunca passa do braço esticado
            dv = tgt - sh
            dist = np.linalg.norm(dv)
            if dist > (l1 + l2) * 0.985:
                tgt = sh + dv / dist * (l1 + l2) * 0.985
            pole = -UP * 0.55 + side * left * 0.25 - fwd * 0.45
            b0 = sh + ua_dir0 * l1
            nb, nc = R.two_bone_ik(sh, b0, b0 + fa_dir0 * l2, tgt, pole)
            Dua = R.swing(ua_dir0, nb - sh)
            Dla = R.swing(Dua @ fa_dir0, nc - nb) @ Dua
            D[ua] = Dua; D[la] = Dla; D[hd] = Dla
        Dn.append(D)
    # suaviza os braços no tempo (quaternions alinhados) para o cotovelo nunca estalar
    for b in [x + s for s in ("_l", "_r") for x in ("upperarm", "lowerarm", "hand")]:
        q = np.array([Rot.from_matrix(Dn[i][b]).as_quat() for i in range(n)])
        for i in range(1, n):
            if np.dot(q[i], q[i - 1]) < 0:
                q[i] = -q[i]
        q = gaussian_filter1d(q, 1.5, axis=0)
        for i in range(n):
            Dn[i][b] = Rot.from_quat(q[i] / np.linalg.norm(q[i])).as_matrix()
    # grava (só os ossos conduzidos; dedos ficam como estão e fingers.py refaz)
    for i in range(n):
        G, P = rig.fk(Dn[i], T[i])
        for b in driven:
            k = rig.idx[b]; p = rig.parent[k]
            Lm = G[k] if p < 0 else G[p].T @ G[k]
            d["frames"][i]["rot"][b] = [round(float(x), 5) for x in Rot.from_matrix(Lm).as_quat()]
    json.dump(d, open(body_p, "w"), separators=(",", ":"))
    print("ok autoral: tronco entre %.0f° e %.0f°, quadril %d quadros" % (
        np.degrees(th_t.min()), np.degrees(th_t.max()), n))


if __name__ == "__main__":
    main()
