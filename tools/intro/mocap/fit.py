"""Ajuste completo por quadro (etapa final do retarget): todos os ossos comandados e a raiz são
otimizados juntos para cada marcador cair no ponto 2D do vídeo, com a pose 3D anterior como guia,
continuidade de velocidade com os quadros anteriores (movimento fluido, sem estalo), coluna
curvando por igual, joelho/cotovelo só dobrando para o lado certo e pés presos nos apoios.
Resolve para a frente e para trás a partir de um quadro âncora bom."""
import numpy as np
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation as Rot

BONES = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head",
         "upperarm_l", "lowerarm_l", "hand_l", "upperarm_r", "lowerarm_r", "hand_r",
         "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]
SIG_PRIOR = {"pelvis": 0.25, "spine_01": 0.25, "spine_02": 0.25, "spine_03": 0.25, "neck_01": 0.35,
             "head": 0.35, "upperarm_l": 0.45, "lowerarm_l": 0.5, "hand_l": 0.6, "upperarm_r": 0.45,
             "lowerarm_r": 0.5, "hand_r": 0.6, "thigh_l": 0.35, "calf_l": 0.4, "foot_l": 0.5,
             "thigh_r": 0.35, "calf_r": 0.4, "foot_r": 0.5}


def rodrigues(w):
    th = np.linalg.norm(w, axis=1)[:, None, None]
    k = w / np.maximum(th[:, :, 0], 1e-12)
    K = np.zeros((len(w), 3, 3))
    K[:, 0, 1], K[:, 0, 2], K[:, 1, 2] = -k[:, 2], k[:, 1], -k[:, 0]
    K[:, 1, 0], K[:, 2, 0], K[:, 2, 1] = k[:, 2], -k[:, 1], k[:, 0]
    I = np.eye(3)[None]
    return I + np.sin(th) * K + (1 - np.cos(th)) * (K @ K)


def logm(Rm):
    return Rot.from_matrix(Rm).as_rotvec()


class FastFK:
    """FK só da cadeia que importa (sem dedos)."""

    def __init__(self, rig):
        self.rig = rig
        keep = set(BONES) | {"Root", "clavicle_l", "clavicle_r", "ball_l", "ball_r"}
        self.order = [i for i in rig.order if rig.names[i] in keep]
        self.slot = {rig.names[i]: k for k, i in enumerate(self.order)}
        self.par = [self.slot.get(rig.names[rig.parent[i]], -1) if rig.parent[i] >= 0 else -1 for i in self.order]
        self.drv = [BONES.index(rig.names[i]) if rig.names[i] in BONES else -1 for i in self.order]
        self.GR = [rig.GR[i] for i in self.order]
        self.LR = [rig.LR[i] for i in self.order]
        self.ro = [rig.rest_o[i] for i in self.order]
        self.is_pelvis = [rig.names[i] == "pelvis" for i in self.order]

    def run(self, Dm, T):
        """Dm: (18,3,3) deltas globais na ordem de BONES."""
        n = len(self.order)
        G = [None] * n; P = [None] * n
        for k in range(n):
            p = self.par[k]
            d = self.drv[k]
            if d >= 0:
                G[k] = Dm[d] @ self.GR[k]
            elif p >= 0:
                G[k] = G[p] @ self.LR[k]
            else:
                G[k] = self.GR[k]
            if self.is_pelvis[k]:
                P[k] = T
            elif p >= 0:
                P[k] = P[p] + G[p] @ self.ro[k]
            else:
                P[k] = np.zeros(3)
        return G, P


def fit_all(R, rig, D, T, uv, vis, mask, standing, contacts, anchor, log=print):
    """D: lista de dicts (deltas iniciais), T: (n,3). mask: (n, M) pesos extras por marcador.
    contacts: {'l': [(i0,i1)...]} em índices. Devolve D, T ajustados e o erro 2D por quadro."""
    n = len(D)
    fk = FastFK(rig)
    off = R.marker_offsets()
    mk = []
    for (nm, carrier, base, j, w) in R.MARKERS:
        c = fk.slot[carrier]
        mk.append((fk.slot[base], c, rig.GR[rig.idx[carrier]].T @ off[nm], j, w))
    ft = {s: fk.slot["foot_" + s] for s in "lr"}
    bl = {s: fk.slot["ball_" + s] for s in "lr"}
    th = {s: fk.slot["thigh_" + s] for s in "lr"}
    ca = {s: fk.slot["calf_" + s] for s in "lr"}
    ua = {s: fk.slot["upperarm_" + s] for s in "lr"}
    la = {s: fk.slot["lowerarm_" + s] for s in "lr"}
    hd = {s: fk.slot["hand_" + s] for s in "lr"}
    # âncora de cada apoio: posição inicial do tornozelo
    anch = {}
    for s in "lr":
        for (a, b) in contacts.get(s, []):
            ps = []
            for i in range(a, b + 1):
                Dm = np.stack([D[i][x] for x in BONES])
                G, P = fk.run(Dm, T[i])
                ps.append(P[ft[s]])
            pa = np.median(np.array(ps), axis=0); pa[1] = 0.075
            for i in range(a, b + 1):
                anch[(i, s)] = pa
    D0 = [np.stack([D[i][x] for x in BONES]) for i in range(n)]
    sigp = np.array([SIG_PRIOR[b] for b in BONES])
    out_D = [None] * n; out_T = [None] * n; err = np.full(n, np.nan)

    def solve(i, prev, prev2):
        obs = []
        for m, (b, c, o, j, w) in enumerate(mk):
            wt = w * mask[i, m] * (vis[i, j] if vis[i, j] > 0.5 else 0.0)
            if wt > 0:
                obs.append((m, uv[i, j], np.sqrt(wt) / 4.0))
        pri_scale = 1.0 if prev is None else 1.0

        def res(x):
            W = x[:54].reshape(18, 3)
            Dm = rodrigues(W) @ D0[i]
            Ti = T[i] + x[54:]
            G, P = fk.run(Dm, Ti)
            r = []
            for (m, o2, s2) in obs:
                b, c, o, j, w = mk[m]
                q = P[b] + G[c] @ o
                r.extend((R.project(q) - o2) * s2)
            r.extend((W / sigp[:, None]).ravel() * 0.7 * pri_scale)
            # a raiz fica perto da posição já resolvida (pés + reprojeção): a profundidade não escorrega
            r.extend(x[54:] / np.array([0.05, 0.04, 0.07]))
            if prev is not None:
                Dp, Tp = prev
                v = Rot.from_matrix(Dm @ Dp.transpose(0, 2, 1)).as_rotvec()
                r.extend((v / 0.12).ravel())
                r.extend((Ti - Tp) / 0.035)
                if prev2 is not None:
                    Dq, Tq = prev2
                    v2 = Rot.from_matrix(Dp @ Dq.transpose(0, 2, 1)).as_rotvec()
                    r.extend(((v - v2) / 0.035).ravel())
                    r.extend((Ti - 2 * Tp + Tq) / 0.006)
            # coluna curvando por igual
            r1 = logm(Dm[2] @ Dm[1].T); r2 = logm(Dm[3] @ Dm[2].T)
            r.extend((r1 - r2) / 0.12)
            # joelho e cotovelo só dobram para a frente
            for s in "lr":
                a, b_, c_ = P[th[s]], P[ca[s]], P[ft[s]]
                axis = G[th[s]] @ (rig.GR[rig.idx["thigh_" + s]].T @ np.array([1.0, 0, 0]))
                bend = np.dot(np.cross(b_ - a, c_ - b_), axis)
                r.append(max(0.0, -bend) * 40.0)
                a, b_, c_ = P[ua[s]], P[la[s]], P[hd[s]]
                nrest = np.cross(rig.gp("lowerarm_" + s) - rig.gp("upperarm_" + s), rig.gp("hand_" + s) - rig.gp("lowerarm_" + s))
                axis = Dm[BONES.index("upperarm_" + s)] @ nrest
                bend = np.dot(np.cross(b_ - a, c_ - b_), axis / max(np.linalg.norm(axis), 1e-9))
                r.append(max(0.0, -bend) * 40.0)
            # chão e apoios
            if standing[i]:
                low = min(P[ft["l"]][1] - 0.07, P[ft["r"]][1] - 0.07, P[bl["l"]][1] - 0.008, P[bl["r"]][1] - 0.008)
                r.append(low / 0.012)
            for s in "lr":
                if (i, s) in anch:
                    r.extend((P[ft[s]] - anch[(i, s)]) / 0.01)
                elif standing[i]:
                    r.append(min(0.0, P[ft[s]][1] - 0.065) / 0.01)   # não afunda no chão
            return np.array(r)

        x0 = np.zeros(57)
        if prev is not None:
            # parte da solução vizinha
            x0[:54] = Rot.from_matrix(prev[0] @ D0[i].transpose(0, 2, 1)).as_rotvec().ravel()
            x0[54:] = prev[1] - T[i]
        sol = least_squares(res, x0, method="trf", max_nfev=14, x_scale=0.2)
        W = sol.x[:54].reshape(18, 3)
        Dm = rodrigues(W) @ D0[i]
        Ti = T[i] + sol.x[54:]
        G, P = fk.run(Dm, Ti)
        e = [np.linalg.norm(R.project(P[mk[m][0]] + G[mk[m][1]] @ mk[m][2]) - o2) for (m, o2, s2) in obs]
        return Dm, Ti, (float(np.median(e)) if e else np.nan)

    for direction in (1, -1):
        rng = range(anchor, n) if direction == 1 else range(anchor - 1, -1, -1)
        for i in rng:
            p1 = i - direction; p2 = i - 2 * direction
            prev = (out_D[p1], out_T[p1]) if 0 <= p1 < n and out_D[p1] is not None else None
            prev2 = (out_D[p2], out_T[p2]) if 0 <= p2 < n and out_D[p2] is not None else None
            out_D[i], out_T[i], err[i] = solve(i, prev, prev2)
            if i % 50 == 0:
                log("  ajuste quadro %d: %.1f px" % (i + R.FIRST, err[i]))
    D2 = [{b: out_D[i][k] for k, b in enumerate(BONES)} for i in range(n)]
    return D2, np.array(out_T), err
