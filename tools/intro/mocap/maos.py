#!/usr/bin/env python3
"""Mãos do corpo da abertura (entre polish.py e fingers.py). O detector do corpo dá só três pontos
por mão e erra muito a orientação quando a mão é pequena e escura, então o pulso passa por limites
de anatomia antes dos dedos:
- o giro da mão em volta do antebraço vai para o antebraço (pronação acontece no antebraço; no
  pulso a malha torce como papel de bala);
- flexão de -20° (para trás) a +22° (para a palma) e desvio lateral de ±10° (com a malha do
  estagiário, mais que isso no pulso já parece quebrado);
- onde a mão não foi detectada (run_hands.py), o pulso volta para uma leve flexão relaxada em vez
  de seguir o chute;
- o giro do antebraço (para onde a palma olha) sai de um alvo de anatomia: palma para o corpo com o
  braço caído, para baixo e para dentro com o braço à frente. Os três pontos da mão do detector do
  corpo dão giros ao acaso (palma para cima ao pôr a chave na cômoda), e a normal da palma do
  detector de mãos troca de sinal de um quadro para o outro, então nenhum dos dois manda no giro.
Uso: maos.py <hands.json> <rig.json> <mocap_corpo.json>"""
import json
import sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation as Rot

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import retarget as R  # noqa: E402
from avaliar import load_asset  # noqa: E402

FLEX = (np.radians(-20), np.radians(22))
DEV = np.radians(10)
RELAXED_FLEX = np.radians(8)


def hand_axes(rig, s):
    """Eixos da mão no repouso: ao longo do antebraço, lateral (do mínimo ao indicador) e normal da palma."""
    fa = R.nrm(rig.gp("hand_" + s) - rig.gp("lowerarm_" + s))
    lat = rig.gp("index_01_" + s) - rig.gp("pinky_01_" + s)
    lat = R.nrm(lat - fa * np.dot(lat, fa))
    pn = np.cross(fa, lat)
    if np.dot(rig.gp("thumb_03_" + s) - rig.gp("middle_01_" + s), pn) < 0:
        pn = -pn
    return fa, lat, pn


def main():
    hands_p, rig_p, body_p = sys.argv[1:4]
    hands = json.load(open(hands_p))
    rig = R.Rig(rig_p)
    D, T, d = load_asset(rig, body_p)
    n = len(D)
    fr = np.arange(n) + R.FIRST
    for s, side in (("l", 1.0), ("r", -1.0)):
        det = np.array([1.0 if (hands.get(str(f), {}).get(s, {}).get("score", 0) >= 0.5 and f < 440) else 0.0 for f in fr])
        w_det = np.clip(gaussian_filter1d(det, 4.0) * 3.0, 0, 0.8)
        fa0, lat0, pn0 = hand_axes(rig, s)
        # sinal da flexão: girar em volta da lateral leva os dedos para a palma?
        flex_sign = 1.0 if np.dot(np.cross(lat0, fa0), pn0) > 0 else -1.0
        twist = np.zeros(n); flex = np.zeros(n); dev = np.zeros(n)
        for i in range(n):
            Dfa = D[i]["lowerarm_" + s]
            rel = Rot.from_matrix(D[i]["hand_" + s] @ Dfa.T).as_rotvec()
            fa, lat, pn = Dfa @ fa0, Dfa @ lat0, Dfa @ pn0
            twist[i] = np.dot(rel, fa); flex[i] = np.dot(rel, lat) * flex_sign; dev[i] = np.dot(rel, pn)
        twist = gaussian_filter1d(np.clip(twist, -np.radians(80), np.radians(80)), 2.0)
        flex = np.clip(flex, *FLEX); dev = np.clip(dev, -DEV, DEV)
        flex = w_det * flex + (1 - w_det) * (0.35 * flex + 0.65 * RELAXED_FLEX)
        dev = w_det * dev + (1 - w_det) * 0.3 * dev
        flex = gaussian_filter1d(flex, 2.5); dev = gaussian_filter1d(dev, 2.5)
        wants = np.zeros((n, 3)); wgt = np.zeros(n)
        for i in range(n):
            Dfa = R.axis_angle(D[i]["lowerarm_" + s] @ fa0, twist[i]) @ D[i]["lowerarm_" + s]
            D[i]["lowerarm_" + s] = Dfa
            fa, lat, pn = Dfa @ fa0, Dfa @ lat0, Dfa @ pn0
            D[i]["hand_" + s] = Rot.from_rotvec(lat * flex[i] * flex_sign + pn * dev[i]).as_matrix() @ Dfa
            G, Pk = rig.fk(D[i], T[i])
            fdir = R.nrm(Pk[rig.idx["hand_" + s]] - Pk[rig.idx["lowerarm_" + s]])
            inward = -side * (D[i]["spine_03"] @ np.array([1.0, 0, 0]))
            want = inward + np.array([0.0, -1.0, 0.0])
            want = want - fdir * np.dot(want, fdir)
            wgt[i] = np.linalg.norm(want); wants[i] = want
        # o alvo da palma vira um ângulo num referencial transportado ao longo do caminho do antebraço
        # (sem girar à toa), com peso: quando o antebraço passa perto da direção do alvo o alvo
        # projetado não diz nada (peso ~0) e a palma segue os vizinhos em vez de virar de uma vez
        fdirs = np.zeros((n, 3))
        for i in range(n):
            G, Pk = rig.fk(D[i], T[i])
            fdirs[i] = R.nrm(Pk[rig.idx["hand_" + s]] - Pk[rig.idx["lowerarm_" + s]])
        ref = np.zeros((n, 3)); ref[0] = R.nrm(wants[0] if wgt[0] > 0.3 else np.cross(fdirs[0], [0, 1.0, 0]))
        for i in range(1, n):
            r = R.swing(fdirs[i - 1], fdirs[i]) @ ref[i - 1]
            ref[i] = R.nrm(r - fdirs[i] * np.dot(r, fdirs[i]))
        phi = np.array([R.signed_angle(ref[i], wants[i], fdirs[i]) if wgt[i] > 1e-6 else 0.0 for i in range(n)])
        w = np.clip(wgt, 0, 1) ** 2
        # chute inicial seguindo o alvo com passo limitado, para o ajuste não começar com a virada
        theta = np.zeros(n); theta[0] = phi[0]
        for i in range(1, n):
            dd = np.angle(np.exp(1j * (phi[i] - theta[i - 1])))
            theta[i] = theta[i - 1] + np.clip(dd * w[i], -0.2, 0.2)
        # ajuste com continuidade de velocidade e aceleração: a palma pode girar rápido quando o
        # braço gira, mas nunca vira de uma vez (passar de um lado para o outro custa a curva toda)
        def resid(th):
            dd = th - phi
            return np.concatenate([np.sqrt(w) * 2 * np.sin(dd / 2) / 0.35, np.diff(th) / 0.12,
                                   np.diff(th, 2) / 0.05])
        theta = least_squares(resid, theta, method="trf", max_nfev=200).x
        phi = theta
        amt = np.zeros(n)
        for i in range(n):
            target = R.axis_angle(fdirs[i], phi[i]) @ ref[i]
            amt[i] = R.signed_angle(D[i]["hand_" + s] @ pn0, target, fdirs[i])
            Rt = R.axis_angle(fdirs[i], amt[i])
            D[i]["lowerarm_" + s] = Rt @ D[i]["lowerarm_" + s]
            D[i]["hand_" + s] = Rt @ D[i]["hand_" + s]
        print("mão %s: giro corrigido mediano %.0f°" % (s, np.degrees(np.median(np.abs(amt)))))
        print("mão %s: flexão %.0f..%.0f°, giro no antebraço até %.0f°" % (
            s, np.degrees(flex.min()), np.degrees(flex.max()), np.degrees(np.abs(twist).max())))
    for i in range(n):
        G, Pk = rig.fk(D[i], T[i])
        for b in d["bones"]:
            if b.startswith(("lowerarm", "hand")):
                k = rig.idx[b]
                Lm = G[rig.parent[k]].T @ G[k]
                d["frames"][i]["rot"][b] = [round(float(x), 5) for x in Rot.from_matrix(Lm).as_quat()]
    json.dump(d, open(body_p, "w"), separators=(",", ":"))
    print("ok mãos:", body_p)


if __name__ == "__main__":
    main()
