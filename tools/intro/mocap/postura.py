#!/usr/bin/env python3
"""Postura do corpo da abertura (entre polish.py e maos.py). Uma câmera só não mede bem a
profundidade, e o ajuste 2D aceita poses que batem no vídeo mas ficam tortas em 3D. Esta etapa
corrige o que um corpo de verdade não faz:
- entrada: até o quadro 66 o vídeo é só silhueta, e o ajuste dava um corpo dobrado, agachado e
  dentro do quarto antes de a porta abrir. No vídeo ele fica em pé na soleira. A entrada vira uma
  pose em pé limpa (tronco reto, pernas sob o quadril, braços caídos) com o peso mudando de leve e
  se funde na captura entre os quadros 66 e 80;
- torção: ombros contra quadril limitados a ±40°, inclinação lateral do tronco a ±12°. A correção é
  suavizada no tempo e dividida pelas três vértebras;
- braço atrás das costas com ele de frente para a câmera: frente e trás dão a mesma imagem, e o
  ajuste às vezes escolhe trás (capacete "segurado" atrás do corpo). A mão e o cotovelo andam ao
  longo do raio da câmera até a frente do plano do ombro (quase o mesmo pixel no vídeo): o braço
  gira inteiro no ombro;
- cabeça: inclinação para o ombro limitada a ±10° em relação ao peito;
- base: com os dois pés no chão, a distância entre os tornozelos fica em até 30 cm; os pés são
  cravados de novo por IK.
Uso: postura.py <rig.json> <mocap_corpo.json>"""
import json
import sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Rot

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import retarget as R  # noqa: E402
from avaliar import load_asset  # noqa: E402

ENTRY_HOLD = 66        # até aqui a pose limpa da soleira
ENTRY_JOIN = 80        # daqui em diante só a captura
ENTRY_REF = 80         # quadro que dá o lugar e o rumo dele na soleira
TWIST_MAX = np.radians(40)
SIDE_MAX = np.radians(12)
STANCE_MAX = 0.30
HEAD_ROLL_MAX = np.radians(10)
FRONT_UNTIL = 290      # depois disso ele tira a mochila: as mãos vão mesmo para as costas
UP = np.array([0.0, 1.0, 0.0])
SPINE = ["spine_01", "spine_02", "spine_03"]


def subtree(rig, bone):
    out = [bone]
    for i in rig.order:
        p = rig.parent[i]
        if p >= 0 and rig.names[p] in out and rig.names[i] not in out:
            out.append(rig.names[i])
    return out


def rotate_subtree(D, names, Rm):
    for b in names:
        if b in D:
            D[b] = Rm @ D[b]


def flat(v):
    v = np.array([v[0], 0.0, v[2]])
    return R.nrm(v)


def clean_pose(rig, yaw_R, sway):
    """Em pé, reto, de frente para yaw_R: tronco e pernas no repouso, braços caídos e soltos."""
    D = {}
    for b in rig.names:
        D[b] = yaw_R.copy()
    for s, side in (("l", 1.0), ("r", -1.0)):
        ua = rig.gp("lowerarm_" + s) - rig.gp("upperarm_" + s)
        fa = rig.gp("hand_" + s) - rig.gp("lowerarm_" + s)
        left = R.nrm(rig.gp("thigh_l") - rig.gp("thigh_r"))
        fwd = np.cross(left, UP)
        if np.dot(fwd, rig.gp("ball_l") - rig.gp("foot_l")) < 0:
            fwd = -fwd
        want_u = R.nrm(-UP + side * left * 0.16 + fwd * 0.04)
        want_f = R.nrm(-UP + side * left * 0.06 + fwd * 0.28)
        Su = R.swing(ua, want_u)
        D["upperarm_" + s] = yaw_R @ Su
        Sf = R.swing(Su @ fa, want_f) @ Su
        D["lowerarm_" + s] = yaw_R @ Sf
        D["hand_" + s] = yaw_R @ Sf
    # respiração e peso: o quadril balança um pouco, o tronco acompanha ao contrário
    roll = R.axis_angle(yaw_R @ np.array([0, 0, 1.0]), sway * 0.6)
    for b in SPINE:
        rotate_subtree(D, [b], roll)
    return D


def fk_feet(rig, D, T):
    G, P = rig.fk(D, T)
    return P[rig.idx["foot_l"]], P[rig.idx["foot_r"]]


REST_FWD = np.array([0.0, 0.0, 1.0])


def leg_ik(rig, D, T, s, goal):
    th, ca, ft = "thigh_" + s, "calf_" + s, "foot_" + s
    G, Pk = rig.fk(D, T)
    a = Pk[rig.idx[th]]; b = Pk[rig.idx[ca]]; c = Pk[rig.idx[ft]]
    # o joelho aponta para onde já aponta, mais um pouco para a frente do quadril: com a perna
    # esticada a dobra some e o polo sozinho virava o joelho de lado de um quadro para o outro
    pole = b - (a + c) / 2 + 0.03 * R.nrm(D["pelvis"] @ REST_FWD)
    nb, nc = R.two_bone_ik(a, b, c, goal, pole)
    R1 = R.swing(b - a, nb - a)
    for x in (th, ca, ft, "ball_" + s):
        if x in D:
            D[x] = R1 @ D[x]
    G, Pk = rig.fk(D, T)
    b2 = Pk[rig.idx[ca]]; c2 = Pk[rig.idx[ft]]
    R2 = R.swing(c2 - b2, nc - b2)
    for x in (ca, ft, "ball_" + s):
        if x in D:
            D[x] = R2 @ D[x]


def main():
    rig_p, body_p = sys.argv[1:3]
    rig = R.Rig(rig_p)
    D, T, d = load_asset(rig, body_p)
    n = len(D)
    fr = np.arange(n) + R.FIRST
    global REST_FWD
    rest_fwd = flat(rig.gp("ball_l") - rig.gp("foot_l") + rig.gp("ball_r") - rig.gp("foot_r"))
    REST_FWD = rest_fwd
    trees = {b: subtree(rig, b) for b in SPINE}
    # ---------------- entrada
    iref = ENTRY_REF - R.FIRST
    fwd_ref = flat(D[iref]["pelvis"] @ rest_fwd)
    yaw_R = R.swing(rest_fwd, fwd_ref)
    pel_rest = rig.gp("pelvis")
    Tref = T[iref].copy()
    for i in range(n):
        f = fr[i]
        if f >= ENTRY_JOIN:
            break
        sway = np.sin(2 * np.pi * f / 75.0)
        Dc = clean_pose(rig, yaw_R, np.radians(1.2) * sway)
        # só os ossos gravados no arquivo (o Root fica no repouso no Godot)
        Dc = {b: Dc[b] for b in D[i]}
        left = yaw_R @ R.nrm(rig.gp("thigh_l") - rig.gp("thigh_r"))
        Tc = np.array([Tref[0], pel_rest[1] - 0.012, Tref[2]]) + left * 0.012 * sway
        # pés parados sob o quadril (o quadril balança, os pés não)
        for s in "lr":
            foot0 = np.array([Tref[0], rig.gp("foot_" + s)[1], Tref[2]]) \
                + yaw_R @ ((rig.gp("foot_" + s) - pel_rest) * np.array([1.0, 0, 1.0]))
            leg_ik(rig, Dc, Tc, s, foot0)
        if f <= ENTRY_HOLD:
            D[i] = Dc; T[i] = Tc
        else:
            k = (f - ENTRY_HOLD) / float(ENTRY_JOIN - ENTRY_HOLD)
            k = k * k * (3 - 2 * k)
            for b in D[i]:
                D[i][b] = R.slerp_m(Dc[b], D[i][b], k)
            T[i] = Tc * (1 - k) + T[i] * k
    # ---------------- torção e inclinação lateral
    need_tw = np.zeros(n); need_sd = np.zeros(n)
    for i in range(n):
        G, P = rig.fk(D[i], T[i]); g = lambda b: P[rig.idx[b]]
        hips = flat(g("thigh_l") - g("thigh_r")); sh = flat(g("upperarm_l") - g("upperarm_r"))
        tw = R.signed_angle(hips, sh, UP)
        need_tw[i] = np.sign(tw) * max(0.0, abs(tw) - TWIST_MAX)
        up = R.nrm(g("neck_01") - g("spine_01"))
        fwd = np.cross(hips, UP)
        sd = R.signed_angle(UP, up - fwd * np.dot(up, fwd), fwd)
        need_sd[i] = np.sign(sd) * max(0.0, abs(sd) - SIDE_MAX)
    need_tw = gaussian_filter1d(need_tw, 3.0); need_sd = gaussian_filter1d(need_sd, 3.0)
    for i in range(n):
        if abs(need_tw[i]) < 1e-4 and abs(need_sd[i]) < 1e-4:
            continue
        for b in SPINE:
            G, P = rig.fk(D[i], T[i])
            hips = flat(P[rig.idx["thigh_l"]] - P[rig.idx["thigh_r"]])
            fwd = np.cross(hips, UP)
            Rm = R.axis_angle(UP, -need_tw[i] / 3.0) @ R.axis_angle(fwd, -need_sd[i] / 3.0)
            rotate_subtree(D[i], trees[b], Rm)
    # ---------------- braço à frente do corpo
    def along_ray(p, sh, f):
        """Ponto no mesmo raio da câmera, espelhado para a frente do plano do ombro."""
        r = R.nrm(p - R.CAM)
        den = float(np.dot(r, f))
        dep = float(np.dot(p - sh, f))
        if dep >= 0 or abs(den) < 0.35:
            return p
        g = float(np.clip((abs(den) - 0.35) / 0.25, 0, 1))   # sem degrau quando ele vira de lado
        return p + r * (-2.0 * dep / den) * g
    for side in "lr":
        ws = np.zeros(n)
        for i in range(n):
            G, P = rig.fk(D[i], T[i])
            f = flat(D[i]["pelvis"] @ rest_fwd)
            sh = P[rig.idx["upperarm_" + side]]; wr = P[rig.idx["hand_" + side]]
            facing = abs(float(np.dot(R.nrm(wr - R.CAM), f)))
            depth = np.dot(wr - sh, f)
            ws[i] = float(np.clip((-depth - 0.03) / 0.06, 0, 1)) * float(np.clip((facing - 0.45) / 0.25, 0, 1)) \
                * float(np.clip((FRONT_UNTIL - fr[i]) / 12.0, 0, 1))
        ws = gaussian_filter1d(ws, 4.0)
        # quanto a mão anda no raio, suavizado no tempo (o alvo espelhado muda rápido com o giro)
        delta = np.zeros((n, 3))
        for i in range(n):
            if ws[i] < 1e-3:
                continue
            G, P = rig.fk(D[i], T[i])
            f = flat(D[i]["pelvis"] @ rest_fwd)
            sh = P[rig.idx["upperarm_" + side]]; wr = P[rig.idx["hand_" + side]]
            delta[i] = (along_ray(wr, sh, f) - wr) * ws[i]
        delta = gaussian_filter1d(delta, 3.0, axis=0)
        for i in range(n):
            if np.linalg.norm(delta[i]) < 1e-3:
                continue
            G, P = rig.fk(D[i], T[i])
            sh = P[rig.idx["upperarm_" + side]]; wr = P[rig.idx["hand_" + side]]
            wr_t = wr + delta[i]
            # o braço gira inteiro no ombro até a mão apontar para o lugar novo (cotovelo e mão
            # juntos; um IK aqui trocava o cotovelo de lado quando o braço ficava esticado)
            rotate_subtree(D[i], subtree(rig, "upperarm_" + side), R.swing(wr - sh, wr_t - sh))
        print("braço %s levado para a frente em %d quadros" % (side, int((ws > 0.05).sum())))
    # ---------------- cabeça sem pender para o ombro
    roll = np.zeros(n)
    for i in range(n):
        G, P = rig.fk(D[i], T[i])
        chest_l = D[i]["spine_03"] @ R.nrm(rig.gp("upperarm_l") - rig.gp("upperarm_r"))
        head_l = D[i]["head"] @ R.nrm(rig.gp("upperarm_l") - rig.gp("upperarm_r"))
        hf = D[i]["head"] @ rest_fwd
        r = R.signed_angle(chest_l, head_l, hf)
        roll[i] = np.sign(r) * max(0.0, abs(r) - HEAD_ROLL_MAX)
    roll = gaussian_filter1d(roll, 3.0)
    for i in range(n):
        if abs(roll[i]) > 1e-4:
            rotate_subtree(D[i], subtree(rig, "head"), R.axis_angle(D[i]["head"] @ rest_fwd, -roll[i]))
    print("cabeça endireitada em %d quadros" % int((np.abs(roll) > np.radians(1)).sum()))
    # ---------------- base e pés cravados
    contacts, pos = R.find_contacts(rig, D, T, max_h=0.12, max_v=0.4, min_len=3)
    both = np.zeros(n, bool)
    on = {s: np.zeros(n, bool) for s in "lr"}
    for s in "lr":
        for a, b in contacts[s]:
            on[s][a:b + 1] = True
    both = on["l"] & on["r"]
    anchors = {}
    for s, o in (("l", "r"), ("r", "l")):
        anchors[s] = []
        for a, b in contacts[s]:
            p = np.median(pos[s][a:b + 1], axis=0)
            mid = slice(a, b + 1)
            if both[mid].mean() > 0.5:
                q = np.median(pos[o][mid][both[mid]], axis=0)
                dv = (p - q) * np.array([1, 0, 1.0])
                dist = np.linalg.norm(dv)
                if dist > STANCE_MAX:
                    p = p - dv / dist * (dist - STANCE_MAX) / 2
            p[1] = max(0.07, min(p[1], 0.09))
            anchors[s].append((a, b, p))
    moved = 0
    for s in "lr":
        w = np.zeros(n); tgt = np.zeros((n, 3))
        for a, b, p in anchors[s]:
            for i in range(max(0, a - 4), min(n, b + 5)):
                k = 1.0 if a <= i <= b else 1 - (a - i if i < a else i - b) / 5.0
                if k > w[i]:
                    w[i] = k; tgt[i] = p
        # entre dois apoios colados (o pé mal sai do chão) o alvo vai de um para o outro sem saltar
        segs = anchors[s]
        for (a1, b1, p1), (a2, b2, p2) in zip(segs, segs[1:]):
            if 1 < a2 - b1 <= 8:
                for i in range(b1 + 1, a2):
                    k = (i - b1) / float(a2 - b1)
                    w[i] = 1.0; tgt[i] = p1 * (1 - k) + p2 * k
        for i in range(n):
            if w[i] <= 0:
                continue
            c = fk_feet(rig, D[i], T[i])[0 if s == "l" else 1]
            leg_ik(rig, D[i], T[i], s, c + (tgt[i] - c) * w[i])
            moved += 1
    # ---------------- grava
    bones = d["bones"]
    for i in range(n):
        G, Pk = rig.fk(D[i], T[i])
        loc = {}
        for b in bones:
            k = rig.idx[b]; p = rig.parent[k]
            Lm = G[k] if p < 0 else G[p].T @ G[k]
            loc[b] = [round(float(x), 5) for x in Rot.from_matrix(Lm).as_quat()]
        d["frames"][i]["pelvis"] = [round(float(x), 4) for x in T[i]]
        d["frames"][i]["rot"] = loc
    d["contacts"] = {s: [[a + R.FIRST, b + R.FIRST] for a, b, _ in anchors[s]] for s in "lr"}
    json.dump(d, open(body_p, "w"), separators=(",", ":"))
    print("ok postura: torção corrigida em %d quadros, lateral em %d, pés cravados em %d" % (
        int((np.abs(need_tw) > np.radians(1)).sum()), int((np.abs(need_sd) > np.radians(1)).sum()), moved))


if __name__ == "__main__":
    main()
