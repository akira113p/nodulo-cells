#!/usr/bin/env python3
"""Corpo da abertura: a captura (MediaPipe Pose) do vídeo de referência vira rotações dos ossos
do esqueleto game_engine do MPFB (o mesmo estagiário da cena final), já dentro do quarto 3D.

Uso: retarget.py <pose.json> <rig.json> <saida.json> [--debug <pasta>]

Etapas:
1. de costas para a câmera o detector às vezes o vê de frente: escolhe, quadro a quadro, entre o
   que veio e o espelho (lados trocados e profundidade invertida) pelo giro mais contínuo;
2. tira os saltos e o tremor (mediana + passa-baixas de fase zero);
3. monta cada osso pela direção dos segmentos (braço, antebraço, coxa...) e pelo plano do
   cotovelo/joelho; onde o membro está esticado o giro vem dos vizinhos;
4. acha a posição no quarto pela câmera calibrada: reprojeção dos pontos + pés no chão + suavidade;
5. puxa braços e pernas para caírem sobre os pontos 2D do vídeo (o raio da câmera);
6. trava os pés no chão enquanto apoiados (IK de dois ossos) e escreve as rotações locais.

Quarto: porta em z=0, x=0 no meio da porta, y=0 no chão, +z para a câmera (mesmo do Godot).
"""
import json
import sys
import numpy as np
from scipy.signal import butter, filtfilt, medfilt
from scipy.ndimage import gaussian_filter1d
from scipy.optimize import least_squares
from scipy.sparse import lil_matrix
from scipy.spatial.transform import Rotation as Rot, Slerp

FPS = 30.0
IMW, IMH = 576.0, 1024.0
# câmera do plano aberto (ver docs/intro/captura_movimento.md): o recorte vertical do vídeo não é
# centrado — o horizonte (eixo óptico) fica em v=705, achado pela altura de nariz/olhos/ombros em
# função da escala do corpo; altura 0,80 m pelo ator (olhos a 1,61 m); lente pela folha aberta a 70°
F_PX = 2247.0
CX, CY = 288.0, 705.0
CAM = np.array([-0.018, 0.69, 5.68])
FIRST, LAST = 38, 494          # quadros do vídeo com o corpo (o 495 já é o close)
UP = np.array([0.0, 1.0, 0.0])
LEFT = np.array([1.0, 0.0, 0.0])

PAIRS = [(1, 4), (2, 5), (3, 6), (7, 8), (9, 10), (11, 12), (13, 14), (15, 16), (17, 18), (19, 20),
         (21, 22), (23, 24), (25, 26), (27, 28), (29, 30), (31, 32)]
SWAP = list(range(33))
for _a, _b in PAIRS:
    SWAP[_a], SWAP[_b] = _b, _a


# ------------------------------------------------------------------ util

def nrm(v):
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(n, 1e-9)


def frame(p, s):
    p = nrm(p)
    s = nrm(s - p * np.dot(s, p))
    return np.stack([p, s, np.cross(p, s)], axis=1)


def align(a, b, A, B):
    return frame(A, B) @ frame(a, b).T


def swing(a, b):
    """Menor rotação que leva a direção a até b."""
    a = nrm(a); b = nrm(b)
    c = np.cross(a, b)
    s = np.linalg.norm(c)
    d = float(np.clip(np.dot(a, b), -1.0, 1.0))
    if s < 1e-8:
        if d > 0:
            return np.eye(3)
        axis = nrm(np.cross(a, LEFT if abs(a[0]) < 0.9 else UP))
        return Rot.from_rotvec(axis * np.pi).as_matrix()
    return Rot.from_rotvec(c / s * np.arctan2(s, d)).as_matrix()


def axis_angle(axis, ang):
    return Rot.from_rotvec(nrm(axis) * ang).as_matrix()


def signed_angle(u, v, axis):
    axis = nrm(axis)
    u = nrm(u - axis * np.dot(u, axis)); v = nrm(v - axis * np.dot(v, axis))
    return float(np.arctan2(np.dot(np.cross(u, v), axis), np.clip(np.dot(u, v), -1, 1)))


def ang_between(u, v):
    return float(np.arccos(np.clip(np.dot(nrm(u), nrm(v)), -1, 1)))


def slerp_m(A, B, k):
    r = Rot.from_matrix(np.stack([A, B]))
    return Slerp([0, 1], r)([k]).as_matrix()[0]


def clamp_rot(Mx, max_ang):
    rv = Rot.from_matrix(Mx).as_rotvec()
    a = np.linalg.norm(rv)
    if a > max_ang:
        rv *= max_ang / a
    return Rot.from_rotvec(rv).as_matrix()


def lowpass(x, fc, order=2):
    b, a = butter(order, fc / (FPS / 2.0))
    return filtfilt(b, a, x, axis=0, padlen=min(len(x) - 1, 30))


def fill_nan(x):
    """Interpola os buracos (NaN) de cada coluna no tempo."""
    x = x.copy()
    t = np.arange(len(x))
    flat = x.reshape(len(x), -1)
    for c in range(flat.shape[1]):
        col = flat[:, c]
        ok = ~np.isnan(col)
        if ok.sum() == 0:
            col[:] = 0.0
        elif (~ok).any():
            col[~ok] = np.interp(t[~ok], t[ok], col[ok])
    return flat.reshape(x.shape)


def despike(x, win=7, k=3.5):
    """Troca por mediana os pontos que saltam muito do vizinho (por coluna)."""
    flat = x.reshape(len(x), -1).copy()
    for c in range(flat.shape[1]):
        m = medfilt(flat[:, c], win)
        r = flat[:, c] - m
        mad = np.median(np.abs(r)) + 1e-6
        bad = np.abs(r) > k * 1.4826 * mad
        flat[bad, c] = m[bad]
    return flat.reshape(x.shape)


def project(P):
    """Quarto -> pixel do vídeo (576x1024)."""
    d = CAM[2] - P[..., 2]
    u = CX + F_PX * (P[..., 0] - CAM[0]) / d
    v = CY - F_PX * (P[..., 1] - CAM[1]) / d
    return np.stack([u, v], axis=-1)


def ray_dir(u, v):
    return nrm(np.array([(u - CX) / F_PX, -(v - CY) / F_PX, -1.0]))


# ------------------------------------------------------------------ dados

def load_pose(path):
    d = json.load(open(path))
    n = LAST - FIRST + 1
    img = np.full((n, 33, 5), np.nan)
    wor = np.full((n, 33, 4), np.nan)
    for k, v in d.items():
        i = int(k) - FIRST
        if 0 <= i < n and v is not None:
            img[i] = np.array(v["img"])
            wor[i] = np.array(v["world"])
    return img, wor


def to_room(w):
    return np.stack([w[..., 0], -w[..., 1], -w[..., 2]], axis=-1)


def torso_yaw(P):
    left = (P[11] - P[12]) + (P[23] - P[24])
    fwd = np.cross(left, UP)
    return np.arctan2(fwd[0], fwd[2])


def fix_flips(img, room):
    """Viterbi em dois estados (como veio / espelhado) pelo giro mais contínuo do tronco."""
    n = len(room)
    has = ~np.isnan(room[:, 0, 0])
    yaw = np.zeros((n, 2))
    for i in range(n):
        if has[i]:
            yaw[i, 0] = torso_yaw(room[i])
            f = room[i][SWAP].copy(); f[:, 2] *= -1
            yaw[i, 1] = torso_yaw(f)
    cost = np.zeros((n, 2)); back = np.zeros((n, 2), dtype=int)
    cost[0] = [0.0, 0.3]
    last = 0
    for i in range(1, n):
        if not has[i]:
            cost[i] = cost[i - 1]; back[i] = [0, 1]
            continue
        for s in range(2):
            best = None
            for p in range(2):
                dy = np.angle(np.exp(1j * (yaw[i, s] - yaw[last, p])))
                c = cost[i - 1, p] + (dy / 0.35) ** 2 + (0.05 if s == 1 else 0.0)
                if best is None or c < best[0]:
                    best = (c, p)
            cost[i, s] = best[0]; back[i, s] = best[1]
        last = i
    states = np.zeros(n, dtype=int)
    states[-1] = int(np.argmin(cost[-1]))
    for i in range(n - 1, 0, -1):
        states[i - 1] = back[i, states[i]]
    img2 = img.copy(); room2 = room.copy()
    for i in range(n):
        if has[i] and states[i] == 1:
            room2[i] = room[i][SWAP]; room2[i][:, 2] *= -1
            img2[i] = img[i][SWAP]
    return img2, room2, states


# ------------------------------------------------------------------ esqueleto

class Rig:
    def __init__(self, path):
        d = json.load(open(path))
        self.names = [b["name"] for b in d["bones"]]
        self.idx = {n: i for i, n in enumerate(self.names)}
        self.parent = [b["parent"] for b in d["bones"]]
        self.rest_q = [np.array(b["rest_q"]) for b in d["bones"]]
        self.rest_o = [np.array(b["rest_o"]) for b in d["bones"]]
        self.GR = [Rot.from_quat(b["grest_q"]).as_matrix() for b in d["bones"]]
        self.GP = [np.array(b["grest_o"]) for b in d["bones"]]
        self.LR = [Rot.from_quat(q).as_matrix() for q in self.rest_q]
        order, done = [], set()
        while len(order) < len(self.names):
            for i, p in enumerate(self.parent):
                if i not in done and (p < 0 or p in done):
                    order.append(i); done.add(i)
        self.order = order

    def gp(self, n):
        return self.GP[self.idx[n]]

    def fk(self, D, root_pos):
        """D: delta global por osso (nome -> 3x3) para os ossos comandados; o resto segue o pai."""
        n = len(self.names)
        G = [None] * n; P = [None] * n
        for i in self.order:
            p = self.parent[i]
            nm = self.names[i]
            if nm in D:
                G[i] = D[nm] @ self.GR[i]
            elif p >= 0:
                G[i] = G[p] @ self.LR[i]
            else:
                G[i] = self.GR[i]
            if nm == "pelvis":
                P[i] = root_pos.copy()
            elif p >= 0:
                P[i] = P[p] + G[p] @ self.rest_o[i]
            else:
                P[i] = self.GP[i].copy()
        return G, P


# offsets na cabeça (pose de repouso, relativos ao osso head) do nariz e das orelhas
NOSE_OFF = np.array([0.0, 0.014, 0.113])
EAR_OFF = {"l": np.array([0.075, 0.03, -0.017]), "r": np.array([-0.075, 0.03, -0.017])}
HEAD_PITCH_FIX = np.radians(13.0)   # o nariz fica abaixo da linha das orelhas com a cabeça reta

ARM = {"l": (11, 13, 15, 17, 19), "r": (12, 14, 16, 18, 20)}
LEG = {"l": (23, 25, 27, 29, 31), "r": (24, 26, 28, 30, 32)}


def solve_rotations(rig, P, vis):
    """P: (n,33,3) pontos do quarto centrados no quadril; devolve lista de dicts de deltas."""
    n = len(P)
    out = [dict() for _ in range(n)]
    # eixos de repouso
    th_mid = (rig.gp("thigh_l") + rig.gp("thigh_r")) / 2
    ua_mid = (rig.gp("upperarm_l") + rig.gp("upperarm_r")) / 2
    torso_rest = nrm(ua_mid - th_mid)
    hip_rest = nrm(rig.gp("thigh_l") - rig.gp("thigh_r"))
    sh_rest = nrm(rig.gp("upperarm_l") - rig.gp("upperarm_r"))
    limb = {}
    for s in "lr":
        a = nrm(rig.gp("lowerarm_" + s) - rig.gp("upperarm_" + s))
        f = nrm(rig.gp("hand_" + s) - rig.gp("lowerarm_" + s))
        h = nrm(rig.gp("middle_01_" + s) - rig.gp("hand_" + s))
        lat = nrm(rig.gp("index_01_" + s) - rig.gp("pinky_01_" + s))
        limb["arm" + s] = (a, f, nrm(np.cross(a, f)), h, lat)
        t = nrm(rig.gp("calf_" + s) - rig.gp("thigh_" + s))
        c = nrm(rig.gp("foot_" + s) - rig.gp("calf_" + s))
        ft = nrm(rig.gp("ball_" + s) - rig.gp("foot_" + s))
        limb["leg" + s] = (t, c, nrm(np.cross(t, c)), ft)
    # 1) tronco e cabeça
    for i in range(n):
        p = P[i]
        mid_hip = (p[23] + p[24]) / 2
        mid_sh = (p[11] + p[12]) / 2
        torso = nrm(mid_sh - mid_hip)
        hip_l = p[23] - p[24]
        sh_l = p[11] - p[12]
        pel_up = nrm(UP * 0.7 + torso * 0.3)
        D_p = align(UP, hip_rest, pel_up, hip_l)
        D_c = align(torso_rest, sh_rest, torso, sh_l)
        ear_l, ear_r = p[7], p[8]
        mid_ear = (ear_l + ear_r) / 2
        h_left = nrm(ear_l - ear_r)
        h_fwd = nrm(p[0] - mid_ear)
        h_fwd = axis_angle(h_left, -HEAD_PITCH_FIX) @ h_fwd
        h_up = nrm(np.cross(h_fwd, h_left))
        D_h = align(UP, LEFT, h_up, h_left)
        # a cabeça não gira mais que o pescoço aguenta em relação ao peito
        rel = clamp_rot(D_h @ D_c.T, np.radians(75))
        # de costas o rosto não aparece e o detector inventa o nariz virado para a câmera: a cabeça
        # acompanha o peito, um pouco baixa (ele vai cabisbaixo para a cama)
        fwd = np.cross(sh_l + hip_l, UP)
        yaw = abs(np.degrees(np.arctan2(fwd[0], fwd[2])))
        w_back = float(np.clip((yaw - 95.0) / 30.0, 0, 1))
        if w_back > 0:
            bowed = axis_angle(D_c @ LEFT, np.radians(22))
            rel = slerp_m(rel, bowed, w_back)
        D_h = rel @ D_c
        out[i]["pelvis"] = D_p
        out[i]["spine_01"] = slerp_m(D_p, D_c, 0.35)
        out[i]["spine_02"] = slerp_m(D_p, D_c, 0.7)
        out[i]["spine_03"] = D_c
        out[i]["neck_01"] = slerp_m(D_c, D_h, 0.45)
        out[i]["head"] = D_h
    # 2) braços e pernas: giro (twist) do plano do cotovelo/joelho, com os vizinhos onde o membro estica
    for s in "lr":
        a, f, n_rest, h_rest, lat_rest = limb["arm" + s]
        sh, el, wr, pk, ix = ARM[s]
        phi = np.zeros(n); rel = np.zeros(n)
        for i in range(n):
            A = P[i][el] - P[i][sh]; Fv = P[i][wr] - P[i][el]
            S = swing(a, A)
            bend = ang_between(A, Fv)
            nt = np.cross(nrm(A), nrm(Fv))
            phi[i] = signed_angle(S @ n_rest, nt, A) if bend > 1e-3 else 0.0
            rel[i] = np.clip((np.degrees(bend) - 12.0) / 25.0, 0, 1) * min(vis[i][el], vis[i][wr], 1.0)
        phi = fill_twist(phi, rel)
        # pronação do antebraço pela mão (indicador - mindinho)
        psi = np.zeros(n); relh = np.zeros(n)
        Dua_all = []
        for i in range(n):
            A = P[i][el] - P[i][sh]; Fv = P[i][wr] - P[i][el]
            Dua = axis_angle(A, phi[i]) @ swing(a, A)
            Dua_all.append(Dua)
            Dfa0 = swing(Dua @ f, Fv) @ Dua
            lat_t = P[i][ix] - P[i][pk]
            psi[i] = signed_angle(Dfa0 @ lat_rest, lat_t, Fv)
            relh[i] = min(vis[i][ix], vis[i][pk], vis[i][wr]) * np.clip(np.linalg.norm(lat_t) / 0.05, 0, 1)
        psi = fill_twist(psi, relh, sigma=8.0)
        psi = np.clip(psi, np.radians(-95), np.radians(95))
        for i in range(n):
            A = P[i][el] - P[i][sh]; Fv = P[i][wr] - P[i][el]
            Dua = Dua_all[i]
            Dfa = axis_angle(Fv, psi[i]) @ swing(Dua @ f, Fv) @ Dua
            H = (P[i][ix] + P[i][pk]) / 2 - P[i][wr]
            sw = clamp_rot(swing(Dfa @ h_rest, H), np.radians(55))
            sw = slerp_m(np.eye(3), sw, float(relh[i]))
            out[i]["upperarm_" + s] = Dua
            out[i]["lowerarm_" + s] = Dfa
            out[i]["hand_" + s] = sw @ Dfa
        t_rest, c_rest, kn_rest, ft_rest = limb["leg" + s]
        hp, kn, an, he, toe = LEG[s]
        phi = np.zeros(n); rel = np.zeros(n)
        for i in range(n):
            A = P[i][kn] - P[i][hp]; C = P[i][an] - P[i][kn]
            S = swing(t_rest, A)
            bend = ang_between(A, C)
            ft = P[i][toe] - P[i][he]
            nt_bend = np.cross(nrm(A), nrm(C))
            nt_foot = np.cross(nrm(ft - nrm(A) * np.dot(ft, nrm(A))), nrm(A))
            w = np.clip((np.degrees(bend) - 10.0) / 20.0, 0, 1)
            nt = nrm(nrm(nt_bend) * w + nrm(nt_foot) * (1 - w) + 1e-9)
            phi[i] = signed_angle(S @ kn_rest, nt, A)
            rel[i] = min(vis[i][kn], vis[i][an], 1.0) * (0.4 + 0.6 * w)
        phi = fill_twist(phi, rel, sigma=10.0)
        # o joelho não gira para dentro/fora mais que ~35° do repouso
        phi = np.clip(phi, np.radians(-35), np.radians(35))
        for i in range(n):
            A = P[i][kn] - P[i][hp]; C = P[i][an] - P[i][kn]
            Dth = axis_angle(A, phi[i]) @ swing(t_rest, A)
            Dca = swing(Dth @ c_rest, C) @ Dth
            FT = P[i][toe] - P[i][an]
            Dft = clamp_rot(swing(Dca @ ft_rest, FT), np.radians(45)) @ Dca
            out[i]["thigh_" + s] = Dth
            out[i]["calf_" + s] = Dca
            out[i]["foot_" + s] = Dft
    return out


def fill_twist(phi, rel, sigma=6.0):
    """Desdobra o ângulo e, onde a confiança é baixa, usa a média ponderada dos vizinhos."""
    phi = np.unwrap(phi)
    w = np.clip(rel, 0, 1) + 1e-4
    num = gaussian_filter1d(phi * w, sigma)
    den = gaussian_filter1d(w, sigma)
    interp = num / den
    out = rel * phi + (1 - rel) * interp
    return gaussian_filter1d(out, 1.5)


# ------------------------------------------------------------------ posição no quarto

# marcadores: (nome, osso que o carrega, osso cuja cabeça é a base, índice MediaPipe, peso)
# o "ombro" do MediaPipe fica em cima do ombro (acima da cabeça do úmero) e o "quadril" um pouco
# abaixo da cabeça do fêmur do MPFB: os deslocamentos verticais saem da calibração (calibrate_markers)
MARKERS = [("sh_l", "clavicle_l", "upperarm_l", 11, 1.0), ("sh_r", "clavicle_r", "upperarm_r", 12, 1.0),
           ("hip_l", "pelvis", "thigh_l", 23, 1.0), ("hip_r", "pelvis", "thigh_r", 24, 1.0),
           ("el_l", "upperarm_l", "lowerarm_l", 13, 0.5), ("el_r", "upperarm_r", "lowerarm_r", 14, 0.5),
           ("wr_l", "lowerarm_l", "hand_l", 15, 0.35), ("wr_r", "lowerarm_r", "hand_r", 16, 0.35),
           ("kn_l", "thigh_l", "calf_l", 25, 0.6), ("kn_r", "thigh_r", "calf_r", 26, 0.6),
           ("an_l", "calf_l", "foot_l", 27, 0.6), ("an_r", "calf_r", "foot_r", 28, 0.6),
           ("nose", "head", "head", 0, 0.8), ("ear_l", "head", "head", 7, 0.5), ("ear_r", "head", "head", 8, 0.5)]
MARKER_OFF = {"sh": np.array([0.0, 0.06, -0.005]), "hip": np.array([0.0, -0.035, 0.0])}


def marker_offsets():
    off = {}
    for nm, carrier, base, j, w in MARKERS:
        if nm == "nose":
            off[nm] = NOSE_OFF
        elif nm.startswith("ear"):
            off[nm] = EAR_OFF[nm[-1]]
        elif nm.startswith("sh"):
            off[nm] = MARKER_OFF["sh"]
        elif nm.startswith("hip"):
            off[nm] = MARKER_OFF["hip"]
        else:
            off[nm] = np.zeros(3)
    return off


def marker_rel(rig, D, off=None):
    """(n, M, 3): marcadores relativos ao pelvis com as rotações resolvidas; e (n,) pé mais baixo."""
    off = off or marker_offsets()
    n = len(D)
    rel = np.zeros((n, len(MARKERS), 3)); low = np.zeros(n)
    for i in range(n):
        G, Pk = rig.fk(D[i], np.zeros(3))
        for m, (nm, carrier, base, j, w) in enumerate(MARKERS):
            c = rig.idx[carrier]
            local = rig.GR[c].T @ off[nm]
            rel[i, m] = Pk[rig.idx[base]] + G[c] @ local
        low[i] = min(Pk[rig.idx["foot_l"]][1] - 0.07, Pk[rig.idx["foot_r"]][1] - 0.07,
                     Pk[rig.idx["ball_l"]][1] - 0.008, Pk[rig.idx["ball_r"]][1] - 0.008)
    return rel, low


def marker_obs(img, vis):
    n = len(img)
    obs = np.zeros((n, len(MARKERS), 2)); w = np.zeros((n, len(MARKERS), 2))
    for m, (nm, carrier, base, j, wt) in enumerate(MARKERS):
        obs[:, m] = img[:, j, :2]
        v = vis[:, j]
        w[:, m, 0] = np.where(v > 0.45, wt * v, 0.0)
        w[:, m, 1] = w[:, m, 0]
        if nm.startswith("sh") or nm.startswith("hip"):
            # o x de cada ombro/quadril depende da largura do corpo (diferente do ator): pesa pouco
            w[:, m, 0] *= 0.25
    return obs, w


def solve_root(rel, low, obs, w, T0, standing, sig_px=5.0, sig_acc=0.0035, sig_floor=0.015, nfev=200,
               depth_prior=None, depth_sig=None):
    """Posição do pelvis por quadro: reprojeção + chão (quando em pé) + aceleração pequena
    (+ distância à câmera vinda dos pés, quando há)."""
    n = len(rel)
    sw = np.sqrt(w) / sig_px
    stand = standing.astype(float)
    dp = np.zeros(n) if depth_prior is None else depth_prior
    ds = np.full(n, 1e9) if depth_sig is None else depth_sig

    def resid(x):
        T = x.reshape(n, 3)
        pr = project(T[:, None, :] + rel)
        r1 = ((pr - obs) * sw).ravel()
        r2 = (T[:, 1] + low) / sig_floor * stand
        r4 = ((CAM[2] - T[:, 2]) - dp) / ds
        r3 = ((T[2:] - 2 * T[1:-1] + T[:-2]) / sig_acc).ravel()
        return np.concatenate([r1, r2, r4, r3])

    M = rel.shape[1]
    m = n * M * 2 + 2 * n + 3 * (n - 2)
    J = lil_matrix((m, 3 * n), dtype=int)
    for i in range(n):
        J[i * M * 2:(i + 1) * M * 2, 3 * i:3 * i + 3] = 1
        J[n * M * 2 + i, 3 * i + 1] = 1
        J[n * M * 2 + n + i, 3 * i + 2] = 1
    base = n * M * 2 + 2 * n
    for i in range(n - 2):
        for c in range(3):
            for d in range(3):
                J[base + 3 * i + c, 3 * (i + d) + c] = 1
    res = least_squares(resid, T0.ravel(), jac_sparsity=J, method="trf", x_scale=0.1, max_nfev=nfev)
    T = res.x.reshape(n, 3)
    pr = project(T[:, None, :] + rel)
    e = np.linalg.norm(pr - obs, axis=-1)
    e = e[w[..., 1] > 0]
    return T, float(np.median(e)), float(np.percentile(e, 90))


def floor_depth(img, vis):
    """Distância à câmera do ponto entre os pés, pelos calcanhares/pontas no chão quando aparecem
    (fora da cama e dentro do quadro). Devolve (n,) distância e (n,) confiança."""
    n = len(img)
    Z = np.zeros(n); c = np.zeros(n)
    for i in range(n):
        zs = []
        for j in (29, 30, 31, 32):
            u, v = img[i][j][0], img[i][j][1]
            if not (900 <= v <= 1020):
                continue
            if u > 200 and v > 770:      # atrás da cama (vista da câmera)
                continue
            zs.append(F_PX * (CAM[1] - 0.03) / (v - CY))
        if len(zs) >= 2 and vis[i][29] + vis[i][30] > 0.12:
            Z[i] = np.median(zs) - 0.06    # o quadril fica um pouco à frente dos calcanhares
            c[i] = min(1.0, (vis[i][29] + vis[i][30] + vis[i][31] + vis[i][32]) / 1.2)
    return Z, c


def calibrate_markers(rig, D, img, vis, T0, standing):
    """Procura os deslocamentos verticais dos marcadores de ombro e quadril que melhor encaixam."""
    sub = np.arange(0, len(D), 1)
    obs, w = marker_obs(img, vis)
    best = None
    for sh in (0.03, 0.05, 0.07, 0.09):
        for hp in (-0.06, -0.035, -0.01, 0.015):
            MARKER_OFF["sh"] = np.array([0.0, sh, -0.005]); MARKER_OFF["hip"] = np.array([0.0, hp, 0.0])
            rel, low = marker_rel(rig, D)
            T, e50, e90 = solve_root(rel, low, obs, w, T0, standing, nfev=40)
            print("  calib sh=%.3f hip=%+.3f -> mediana %.1f p90 %.1f" % (sh, hp, e50, e90))
            if best is None or e50 < best[0]:
                best = (e50, sh, hp)
    MARKER_OFF["sh"] = np.array([0.0, best[1], -0.005]); MARKER_OFF["hip"] = np.array([0.0, best[2], 0.0])
    return best


# ------------------------------------------------------------------ ajuste 2D e pés

def sphere_ray(center, radius, u, v, prior):
    """Ponto no raio da câmera (u,v) a 'radius' de 'center'; das duas soluções, a mais perto de prior."""
    o = CAM; d = ray_dir(u, v)
    oc = o - center
    b = np.dot(d, oc); c = np.dot(oc, oc) - radius * radius
    disc = b * b - c
    if disc < 0:
        t = -b
        p = o + d * t
        return center + nrm(p - center) * radius
    s = np.sqrt(disc)
    cands = [o + d * (-b - s), o + d * (-b + s)]
    return min(cands, key=lambda q: np.linalg.norm(q - prior))


def refine_2d(rig, D, T, img, vis, occluded, amount=0.85):
    """Gira braço/antebraço e coxa/canela para os pontos 2D, mantendo a profundidade como guia."""
    n = len(D)
    chains = [("upperarm_l", "lowerarm_l", "hand_l", 13, 15), ("upperarm_r", "lowerarm_r", "hand_r", 14, 16),
              ("thigh_l", "calf_l", "foot_l", 25, 27), ("thigh_r", "calf_r", "foot_r", 26, 28)]
    for i in range(n):
        for b0, b1, b2, j1, j2 in chains:
            for bone, child, jt in ((b0, b1, j1), (b1, b2, j2)):
                if vis[i][jt] < 0.55 or occluded(i, jt):
                    continue
                G, Pk = rig.fk(D[i], T[i])
                p0 = Pk[rig.idx[bone]]; p1 = Pk[rig.idx[child]]
                L = np.linalg.norm(p1 - p0)
                u, v = img[i][jt][:2]
                tgt = sphere_ray(p0, L, u, v, p1)
                k = amount * float(np.clip((vis[i][jt] - 0.55) / 0.3, 0, 1))
                R = slerp_m(np.eye(3), swing(p1 - p0, tgt - p0), k)
                # gira o osso e os filhos comandados juntos (mantém o cotovelo/joelho)
                for nm in (bone, child, b2) if bone == b0 else (bone, b2):
                    D[i][nm] = R @ D[i][nm]
    return D


def refine_chain_2d(rig, D, T, img, vis, amount=0.8):
    """Curva a coluna para os ombros caírem nos pontos 2D e o pescoço para a cabeça (meio das
    orelhas) cair no dela; a rotação se espalha pelos ossos da coluna (1/3, 2/3, 1)."""
    n = len(D)
    off = marker_offsets()
    spine_kids = ["spine_03", "neck_01", "head", "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r",
                  "lowerarm_r", "hand_r"]
    for i in range(n):
        for _ in range(2):
            G, Pk = rig.fk(D[i], T[i])
            c_l = rig.idx["clavicle_l"]; c_r = rig.idx["clavicle_r"]
            m_l = Pk[rig.idx["upperarm_l"]] + G[c_l] @ (rig.GR[c_l].T @ off["sh_l"])
            m_r = Pk[rig.idx["upperarm_r"]] + G[c_r] @ (rig.GR[c_r].T @ off["sh_r"])
            cur = (m_l + m_r) / 2
            if min(vis[i][11], vis[i][12]) < 0.5:
                break
            uv = (img[i][11][:2] + img[i][12][:2]) / 2
            piv = Pk[rig.idx["spine_01"]]
            tgt = sphere_ray(piv, np.linalg.norm(cur - piv), uv[0], uv[1], cur)
            R = swing(cur - piv, tgt - piv)
            rv = Rot.from_matrix(R).as_rotvec() * amount
            for nm, f in (("spine_01", 1 / 3), ("spine_02", 2 / 3)):
                D[i][nm] = Rot.from_rotvec(rv * f).as_matrix() @ D[i][nm]
            Rf = Rot.from_rotvec(rv).as_matrix()
            for nm in spine_kids:
                D[i][nm] = Rf @ D[i][nm]
        # cabeça: meio das orelhas no 2D (ou o nariz, de frente, quando as orelhas somem no cabelo)
        G, Pk = rig.fk(D[i], T[i])
        h = rig.idx["head"]
        if min(vis[i][7], vis[i][8]) >= 0.5:
            cur = Pk[h] + G[h] @ (rig.GR[h].T @ ((EAR_OFF["l"] + EAR_OFF["r"]) / 2))
            uv = (img[i][7][:2] + img[i][8][:2]) / 2
        elif vis[i][0] >= 0.6:
            fwd = G[rig.idx["spine_03"]] @ np.linalg.solve(rig.GR[rig.idx["spine_03"]], np.array([0, 0, 1.0]))
            if abs(np.degrees(np.arctan2(fwd[0], fwd[2]))) > 70:
                continue
            cur = Pk[h] + G[h] @ (rig.GR[h].T @ NOSE_OFF)
            uv = img[i][0][:2]
        else:
            continue
        piv = Pk[rig.idx["neck_01"]]
        tgt = sphere_ray(piv, np.linalg.norm(cur - piv), uv[0], uv[1], cur)
        rv = Rot.from_matrix(swing(cur - piv, tgt - piv)).as_rotvec() * amount
        rv = rv * min(1.0, np.radians(35) / max(np.linalg.norm(rv), 1e-6))
        D[i]["neck_01"] = Rot.from_rotvec(rv * 0.5).as_matrix() @ D[i]["neck_01"]
        D[i]["head"] = Rot.from_rotvec(rv).as_matrix() @ D[i]["head"]
    return D


def settle_on_floor(rig, D, T, standing):
    """Em pé, o pé mais baixo encosta no chão (o resto da altura vem da pose)."""
    n = len(D)
    dy = np.zeros(n)
    for i in range(n):
        if not standing[i]:
            continue
        G, Pk = rig.fk(D[i], T[i])
        low = min(Pk[rig.idx["foot_l"]][1] - 0.07, Pk[rig.idx["foot_r"]][1] - 0.07,
                  Pk[rig.idx["ball_l"]][1] - 0.008, Pk[rig.idx["ball_r"]][1] - 0.008)
        dy[i] = -low
    # sem degrau na troca para sentado: a correção some em 10 quadros
    w = standing.astype(float)
    w = gaussian_filter1d(w, 3.0)
    dy = gaussian_filter1d(dy, 2.0) * w
    T = T.copy(); T[:, 1] += dy
    return T


def face_yaw(rig, D, T, i0, i1, target_deg, ramp=10):
    """Gira o corpo todo em torno do quadril para o peito olhar target_deg (0 = câmera) entre
    i0 e i1, entrando e saindo em 'ramp' quadros."""
    n = len(D)
    for i in range(max(0, i0 - ramp), min(n, i1 + 1)):
        G, Pk = rig.fk(D[i], T[i])
        c = rig.idx["spine_03"]
        fwd = G[c] @ np.linalg.solve(rig.GR[c], np.array([0, 0, 1.0]))
        cur = np.degrees(np.arctan2(fwd[0], fwd[2]))
        dlt = (target_deg - cur + 180.0) % 360.0 - 180.0
        k = 1.0 if i >= i0 else (i - (i0 - ramp)) / float(ramp)
        Ry = axis_angle(UP, np.radians(dlt * k))
        for nm in D[i]:
            D[i][nm] = Ry @ D[i][nm]
    return D


def hold_seat(T, i0, ramp, seat_y=0.62):
    """Sentado o quadril não anda: fica na mediana da fase, na altura do colchão afundado."""
    T = T.copy()
    n = len(T)
    p = np.median(T[i0:], axis=0)
    p[1] = seat_y
    for i in range(max(0, i0 - ramp), n):
        k = 1.0 if i >= i0 else (i - (i0 - ramp)) / float(ramp)
        k = k * k * (3 - 2 * k)
        T[i] = T[i] * (1 - k) + p * k
    return T


def seated_legs(rig, D, T, i0, ramp):
    """Pernas de quem senta na beira da cama: pés no chão à frente, joelhos para a frente."""
    n = len(D)
    for i in range(max(0, i0 - ramp), n):
        k = 1.0 if i >= i0 else (i - (i0 - ramp)) / float(ramp)
        G, Pk = rig.fk(D[i], T[i])
        pel = rig.idx["pelvis"]
        fwd = G[pel] @ np.linalg.solve(rig.GR[pel], np.array([0, 0, 1.0])); fwd[1] = 0; fwd = nrm(fwd)
        left = np.cross(UP, fwd)
        for s, side in (("l", 1.0), ("r", -1.0)):
            th, ca, ft = "thigh_" + s, "calf_" + s, "foot_" + s
            a = Pk[rig.idx[th]]; b = Pk[rig.idx[ca]]; c = Pk[rig.idx[ft]]
            goal = np.array([a[0], 0.075, a[2]]) + fwd * 0.42 + left * side * 0.05
            goal = c + (goal - c) * k
            nb, nc = two_bone_ik(a, b, c, goal, fwd + UP * 0.3)
            R1 = swing(b - a, nb - a)
            for nm in (th, ca, ft):
                D[i][nm] = R1 @ D[i][nm]
            G, Pk = rig.fk(D[i], T[i])
            b2 = Pk[rig.idx[ca]]; c2 = Pk[rig.idx[ft]]
            R2 = swing(c2 - b2, nc - b2)
            for nm in (ca, ft):
                D[i][nm] = R2 @ D[i][nm]
            # pé plano no chão
            G, Pk = rig.fk(D[i], T[i])
            c3 = Pk[rig.idx[ft]]; bl = Pk[rig.idx["ball_" + s]]
            flat = bl.copy(); flat[1] = 0.008
            R3 = slerp_m(np.eye(3), swing(bl - c3, nrm(flat - c3) * np.linalg.norm(bl - c3)), k)
            D[i][ft] = R3 @ D[i][ft]
    return D


def relax_unseen_arms(rig, D, vis):
    """Braço que o detector não enxerga (escondido atrás do corpo, roupa escura) cai solto ao lado
    do corpo, cotovelo um pouco dobrado, em vez de ir para onde o chute mandar."""
    n = len(D)
    for s, j_el, j_wr, side in (("l", 13, 15, 1.0), ("r", 14, 16, -1.0)):
        seen = np.minimum(vis[:, j_el], vis[:, j_wr])
        w = 1.0 - np.clip((seen - 0.15) / 0.3, 0, 1)
        w = np.clip(gaussian_filter1d(w, 3.0), 0, 1)
        a = nrm(rig.gp("lowerarm_" + s) - rig.gp("upperarm_" + s))
        f = nrm(rig.gp("hand_" + s) - rig.gp("lowerarm_" + s))
        n_rest = nrm(np.cross(a, f))
        for i in range(n):
            if w[i] < 0.01:
                continue
            Dc = D[i]["spine_03"]
            up, lf, fw = Dc @ UP, Dc @ LEFT, Dc @ np.array([0, 0, 1.0])
            hang = nrm(-up + lf * side * 0.12 + fw * 0.06)
            Dua = align(a, n_rest, hang, -lf)
            fdir = nrm(hang * np.cos(np.radians(16)) + fw * np.sin(np.radians(16)))
            Dfa = swing(Dua @ f, fdir) @ Dua
            for nm, tgt in (("upperarm_" + s, Dua), ("lowerarm_" + s, Dfa), ("hand_" + s, Dfa)):
                D[i][nm] = slerp_m(D[i][nm], tgt, float(w[i]))
    return D


def head_bow(D, keys, blend=0.8):
    """Cabeça baixa nos trechos em que o rosto some (escuro, virado para o chão): keys é
    [(quadro, graus)], interpolado; a curvatura vai 35% no pescoço e o resto na cabeça."""
    n = len(D)
    fr = np.array([k[0] for k in keys], float) - FIRST
    ang = np.array([k[1] for k in keys], float)
    for i in range(n):
        if i < fr[0] or i > fr[-1]:
            continue
        a = np.radians(np.interp(i, fr, ang))
        w = blend * float(np.clip(min(i - fr[0], fr[-1] - i) / 8.0, 0, 1))
        if w <= 0:
            continue
        Dc = D[i]["spine_03"]
        lf = Dc @ LEFT
        neck = axis_angle(lf, a * 0.35) @ Dc
        head = axis_angle(lf, a) @ Dc
        D[i]["neck_01"] = slerp_m(D[i]["neck_01"], neck, w)
        D[i]["head"] = slerp_m(D[i]["head"], head, w)
    return D


def two_bone_ik(a, b, c, target, pole):
    """a=quadril, b=joelho, c=tornozelo; devolve novos b, c com c em target e o joelho para pole."""
    l1 = np.linalg.norm(b - a); l2 = np.linalg.norm(c - b)
    dvec = target - a
    dist = np.clip(np.linalg.norm(dvec), 1e-4, (l1 + l2) * 0.9995)
    dn = nrm(dvec)
    cos_a = np.clip((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
    pdir = nrm(pole - dn * np.dot(pole, dn))
    nb = a + dn * (l1 * cos_a) + pdir * (l1 * np.sqrt(max(0.0, 1 - cos_a * cos_a)))
    nc = a + dn * dist
    return nb, nc


def foot_lock(rig, D, T, contacts):
    """contacts: {'l': [(i0,i1),...], 'r': [...]}: trava o tornozelo e deixa o pé plano no chão."""
    n = len(D)
    for s in "lr":
        th, ca, ft, ba = "thigh_" + s, "calf_" + s, "foot_" + s, "ball_" + s
        w = np.zeros(n); tgt = np.zeros((n, 3))
        for (i0, i1) in contacts[s]:
            pos = []
            for i in range(i0, i1 + 1):
                G, Pk = rig.fk(D[i], T[i])
                pos.append(Pk[rig.idx[ft]])
            anchor = np.median(np.array(pos), axis=0)
            anchor[1] = max(0.07, min(anchor[1], 0.09))
            for i in range(max(0, i0 - 3), min(n, i1 + 4)):
                k = 1.0
                if i < i0:
                    k = 1 - (i0 - i) / 4.0
                elif i > i1:
                    k = 1 - (i - i1) / 4.0
                if k > w[i]:
                    w[i] = k; tgt[i] = anchor
        for i in range(n):
            if w[i] <= 0:
                continue
            G, Pk = rig.fk(D[i], T[i])
            a = Pk[rig.idx[th]]; b = Pk[rig.idx[ca]]; c = Pk[rig.idx[ft]]
            goal = c + (tgt[i] - c) * w[i]
            pole = (b - (a + c) / 2)
            if np.linalg.norm(pole) < 1e-3:
                pole = G[rig.idx[th]] @ np.array([0, 0, 1.0])
            nb, nc = two_bone_ik(a, b, c, goal, pole)
            R1 = swing(b - a, nb - a)
            D[i][th] = R1 @ D[i][th]
            D[i][ca] = R1 @ D[i][ca]
            D[i][ft] = R1 @ D[i][ft]
            G, Pk = rig.fk(D[i], T[i])
            b2 = Pk[rig.idx[ca]]; c2 = Pk[rig.idx[ft]]
            R2 = swing(c2 - b2, nc - b2)
            D[i][ca] = R2 @ D[i][ca]
            D[i][ft] = R2 @ D[i][ft]
            # pé plano: a ponta (ball) desce até o chão girando o pé em torno do tornozelo
            G, Pk = rig.fk(D[i], T[i])
            c3 = Pk[rig.idx[ft]]; bl = Pk[rig.idx[ba]]
            flat = bl.copy(); flat[1] = 0.008
            v0 = bl - c3; v1 = flat - c3
            v1 = nrm(v1) * np.linalg.norm(v0)
            R3 = slerp_m(np.eye(3), swing(v0, v1), w[i])
            D[i][ft] = R3 @ D[i][ft]
    return D


def find_contacts(rig, D, T, max_h=0.13, max_v=0.35, min_len=4, occl=None):
    n = len(D)
    pos = {s: np.zeros((n, 3)) for s in "lr"}
    for i in range(n):
        G, Pk = rig.fk(D[i], T[i])
        for s in "lr":
            pos[s][i] = Pk[rig.idx["foot_" + s]]
    out = {}
    for s in "lr":
        p = pos[s]
        vel = np.zeros(n)
        vel[1:-1] = np.linalg.norm((p[2:] - p[:-2])[:, [0, 2]], axis=1) * FPS / 2
        on = (p[:, 1] < max_h) & (vel < max_v)
        segs = []; i = 0
        while i < n:
            if on[i]:
                j = i
                while j + 1 < n and on[j + 1]:
                    j += 1
                if j - i + 1 >= min_len:
                    segs.append((i, j))
                i = j + 1
            else:
                i += 1
        out[s] = segs
    return out, pos


# ------------------------------------------------------------------ principal

def main():
    pose_path, rig_path, out_path = sys.argv[1:4]
    debug = sys.argv[sys.argv.index("--debug") + 1] if "--debug" in sys.argv else None
    rig = Rig(rig_path)
    img, wor = load_pose(pose_path)
    n = len(img)
    room = to_room(wor[..., :3])
    img_px = img.copy()
    img_px[..., 0] *= IMW; img_px[..., 1] *= IMH
    img_px, room, states = fix_flips(img_px, room)
    vis = np.nan_to_num(img_px[..., 3], nan=0.0)
    print("quadros espelhados:", int(states.sum()), "de", n)
    # limpeza: buracos, saltos, tremor
    room = fill_nan(room); uv = fill_nan(img_px[..., :2])
    room = despike(room); uv = despike(uv)
    room = lowpass(room, 5.0); uv = lowpass(uv, 6.0)
    vis = gaussian_filter1d(vis, 1.0, axis=0)
    img_s = np.concatenate([uv, vis[..., None]], axis=-1)
    # rotações
    D = solve_rotations(rig, room, vis)
    # posição inicial: quadril 2D + escala (profundidade) do tronco
    T0 = np.zeros((n, 3))
    for i in range(n):
        hip2 = (uv[i][23] + uv[i][24]) / 2
        sh2 = (uv[i][11] + uv[i][12]) / 2
        L2 = np.linalg.norm(sh2 - hip2)
        L3 = np.linalg.norm((room[i][11] + room[i][12]) / 2 - (room[i][23] + room[i][24]) / 2) * 1.05
        Z = F_PX * L3 / max(L2, 1.0)
        z = CAM[2] - Z
        x = CAM[0] + (hip2[0] - CX) * Z / F_PX
        y = CAM[1] - (hip2[1] - CY) * Z / F_PX
        T0[i] = [x, y, z]
    T0 = lowpass(T0, 2.0)
    # em pé até ele começar a sentar (14,6 s = quadro 439)
    sit_from = 439 - FIRST
    standing = np.array([i < sit_from for i in range(n)])
    if "--calibrar" in sys.argv:
        best = calibrate_markers(rig, D, img_s, vis, T0, standing)
        print("marcadores: ombro +%.3f quadril %+.3f (mediana %.1f px)" % (best[1], best[2], best[0]))
    else:
        MARKER_OFF["sh"] = np.array([0.0, 0.07, -0.005]); MARKER_OFF["hip"] = np.array([0.0, -0.06, 0.0])
    rel, low = marker_rel(rig, D)
    obs, w = marker_obs(img_s, vis)
    T_r, e50, e90 = solve_root(rel, low, obs, w, T0, standing, nfev=80)
    print("só reprojeção: mediana %.1f px" % e50)
    # os pés no chão dizem a distância; onde não aparecem, corrige a profundidade da reprojeção
    # pela razão medida onde aparecem (o estagiário não tem as proporções do ator)
    Zf, cf = floor_depth(uv, vis)
    Zr = CAM[2] - T_r[:, 2]
    ok = cf > 0.15
    ratio = float(np.median(Zf[ok] / Zr[ok])) if ok.sum() > 10 else 1.0
    print("profundidade pelos pés em %d quadros; razão pés/reprojeção %.3f" % (ok.sum(), ratio))
    prior = Zr * ratio
    prior[ok] = (Zf[ok] * cf[ok] + prior[ok] * 0.3) / (cf[ok] + 0.3)
    prior = gaussian_filter1d(prior, 4.0)
    sig = np.where(ok, 0.05, 0.10)
    T0b = CAM + (T_r - CAM) * (prior / Zr)[:, None]
    T, e50, e90 = solve_root(rel, low, obs, w, T0b, standing, depth_prior=prior, depth_sig=sig)
    print("reprojeção (px): mediana %.1f  p90 %.1f" % (e50, e90))
    T = lowpass(T, 4.0)

    # pernas atrás da cama (da câmera) a partir de ~12 s: não puxa para o 2D
    def occluded(i, j):
        fr = i + FIRST
        return j in (25, 26, 27, 28) and fr >= 352
    # sentado no pé da cama, de costas, de frente para a porta (o detector o vê meio de lado)
    D = face_yaw(rig, D, T, 452 - FIRST, n - 1, -172.0, ramp=12)
    D = refine_chain_2d(rig, D, T, img_s, vis)
    D = refine_2d(rig, D, T, img_s, vis, occluded)
    D = relax_unseen_arms(rig, D, vis)
    D = head_bow(D, [(352, 8), (370, 28), (388, 42), (410, 46), (430, 40), (446, 30)])
    T = settle_on_floor(rig, D, T, standing)
    T = hold_seat(T, 458 - FIRST, 10)
    D = seated_legs(rig, D, T, 456 - FIRST, 12)
    contacts, fpos = find_contacts(rig, D, T)
    print("apoios:", {s: [(a + FIRST, b + FIRST) for a, b in v] for s, v in contacts.items()})
    D = foot_lock(rig, D, T, contacts)
    # ajuste completo por quadro: cada articulação no ponto do vídeo, com continuidade
    import fit as FIT
    names = [m[0] for m in MARKERS]
    mask = np.ones((n, len(MARKERS)))
    for i in range(n):
        fr = i + FIRST
        G, Pk = rig.fk(D[i], T[i])
        c = rig.idx["spine_03"]
        fwd = G[c] @ np.linalg.solve(rig.GR[c], np.array([0, 0, 1.0]))
        away = abs(np.degrees(np.arctan2(fwd[0], fwd[2]))) > 95
        for m, nm in enumerate(names):
            if nm.startswith(("kn", "an")) and fr >= 352:
                mask[i, m] = 0.0
            if nm in ("nose", "ear_l", "ear_r") and (away or 352 <= fr <= 446):
                mask[i, m] = 0.0
            if nm.startswith("hip") and fr >= 340:
                mask[i, m] = 0.0 if fr >= 446 else 0.3
    D, T, ferr = FIT.fit_all(sys.modules[__name__], rig, D, T, uv, vis, mask, standing, contacts, 80 - FIRST)
    print("ajuste: erro mediano %.1f px, p90 %.1f" % (np.nanmedian(ferr), np.nanpercentile(ferr, 90)))
    # suavização final das rotações (quaternions, passa-baixas leve)
    bones = sorted(D[0].keys())
    Q = {b: np.array([Rot.from_matrix(D[i][b]).as_quat() for i in range(n)]) for b in bones}
    for b in bones:
        q = Q[b]
        for i in range(1, n):
            if np.dot(q[i], q[i - 1]) < 0:
                q[i] = -q[i]
        q = lowpass(q, 7.0)
        Q[b] = q / np.linalg.norm(q, axis=1, keepdims=True)
    for i in range(n):
        for b in bones:
            D[i][b] = Rot.from_quat(Q[b][i]).as_matrix()
    # locais do Godot
    frames = []
    for i in range(n):
        G, Pk = rig.fk(D[i], T[i])
        loc = {}
        for b in bones:
            k = rig.idx[b]
            p = rig.parent[k]
            Lm = G[k] if p < 0 else G[p].T @ G[k]
            q = Rot.from_matrix(Lm).as_quat()
            loc[b] = [round(float(x), 5) for x in q]
        frames.append({"pelvis": [round(float(x), 4) for x in T[i]], "rot": loc})
    out = {"fps": FPS, "first_video_frame": FIRST, "camera": {"pos": CAM.tolist(), "f_px": F_PX, "size": [IMW, IMH]},
           "bones": bones, "frames": frames,
           "contacts": {s: [[a + FIRST, b + FIRST] for a, b in v] for s, v in contacts.items()}}
    json.dump(out, open(out_path, "w"), separators=(",", ":"))
    print("ok:", out_path, n, "quadros")
    if debug:
        dump_debug(debug, rig, D, T, img_s)


def dump_debug(folder, rig, D, T, img_s):
    import os
    os.makedirs(folder, exist_ok=True)
    rows = []
    for i in range(len(D)):
        G, Pk = rig.fk(D[i], T[i])
        pts = {nm: project(Pk[rig.idx[nm]]).tolist() for nm in
               ["pelvis", "head", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r",
                "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r", "neck_01", "spine_03"]}
        rows.append({"frame": i + FIRST, "pts": pts, "obs": img_s[i][:, :2].tolist(), "T": T[i].tolist()})
    json.dump(rows, open(folder + "/proj.json", "w"))


if __name__ == "__main__":
    main()
