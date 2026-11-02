#!/usr/bin/env python3
"""Confere o corpo final quadro a quadro contra o vídeo: erro 2D (px no quadro 576x1024) de cada
articulação visível, estalos (velocidade angular dos ossos) e pé deslizando nos apoios.
Uso: avaliar.py <pose.json> <rig.json> <mocap_corpo.json> [--csv saida.csv]"""
import json
import sys
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Rot

sys.path.insert(0, __file__.rsplit("/", 1)[0])
import retarget as R  # noqa: E402

GROUPS = {"ombros": ["sh_l", "sh_r"], "quadril": ["hip_l", "hip_r"], "cotovelos": ["el_l", "el_r"],
          "pulsos": ["wr_l", "wr_r"], "joelhos": ["kn_l", "kn_r"], "tornozelos": ["an_l", "an_r"],
          "cabeça": ["nose", "ear_l", "ear_r"]}


def load_asset(rig, path):
    d = json.load(open(path))
    bones = d["bones"]
    Ds, Ts = [], []
    for fr in d["frames"]:
        loc = {b: Rot.from_quat(fr["rot"][b]).as_matrix() for b in bones}
        G = [None] * len(rig.names)
        for i in rig.order:
            p = rig.parent[i]
            L = loc.get(rig.names[i], rig.LR[i])
            G[i] = L if p < 0 else G[p] @ L
        Ds.append({b: G[rig.idx[b]] @ rig.GR[rig.idx[b]].T for b in bones})
        Ts.append(np.array(fr["pelvis"]))
    return Ds, np.array(Ts), d


def main():
    pose, rigp, asset = sys.argv[1:4]
    rig = R.Rig(rigp)
    img, wor = R.load_pose(pose)
    room = R.to_room(wor[..., :3]); px = img.copy(); px[..., 0] *= R.IMW; px[..., 1] *= R.IMH
    px, room, _ = R.fix_flips(px, room)
    vis = gaussian_filter1d(np.nan_to_num(px[..., 3], nan=0.0), 1.0, axis=0)
    uv = R.lowpass(R.despike(R.fill_nan(px[..., :2])), 6.0)
    D, T, d = load_asset(rig, asset)
    R.MARKER_OFF["sh"] = np.array([0.0, 0.07, -0.005]); R.MARKER_OFF["hip"] = np.array([0.0, -0.06, 0.0])
    rel, _ = R.marker_rel(rig, D)
    pr = R.project(T[:, None, :] + rel)
    names = [m[0] for m in R.MARKERS]
    n = len(D)
    err = np.full((n, len(names)), np.nan)
    for m, (nm, c, b, j, w) in enumerate(R.MARKERS):
        ok = vis[:, j] > 0.6
        # pernas atrás da cama a partir de 352 não contam
        if j in (25, 26, 27, 28):
            ok &= (np.arange(n) + R.FIRST) < 352
        err[ok, m] = np.linalg.norm(pr[ok, m] - uv[ok, j], axis=1)
    print("erro 2D por grupo (px, quadro 576x1024): mediana / p90 / máx")
    for g, ms in GROUPS.items():
        e = err[:, [names.index(x) for x in ms]].ravel(); e = e[~np.isnan(e)]
        if len(e):
            print("  %-10s %5.1f %6.1f %6.1f  (n=%d)" % (g, np.median(e), np.percentile(e, 90), e.max(), len(e)))
    # trechos ruins: média por janela de 10 quadros
    per = np.nanmean(err, axis=1)
    print("janelas com erro médio > 18 px:")
    for i in range(0, n - 10, 10):
        w = np.nanmean(per[i:i + 10])
        if w > 18:
            worst = names[int(np.nanargmax(np.nanmean(err[i:i + 10], axis=0)))]
            print("  quadros %d-%d: %.1f px (pior: %s)" % (i + R.FIRST, i + 9 + R.FIRST, w, worst))
    # estalos: velocidade angular de cada osso (graus/quadro)
    print("estalos (velocidade angular > 14°/quadro):")
    bones = d["bones"]
    for b in bones:
        q = np.array([d["frames"][i]["rot"][b] for i in range(n)])
        dots = np.abs(np.sum(q[1:] * q[:-1], axis=1)).clip(0, 1)
        ang = np.degrees(2 * np.arccos(dots))
        bad = np.where(ang > 14)[0]
        if len(bad):
            print("  %-12s %d quadros, máx %.1f° em %d" % (b, len(bad), ang.max(), int(np.argmax(ang)) + R.FIRST))
    # pé deslizando nos apoios
    for s, segs in d.get("contacts", {}).items():
        for a, b in segs:
            ps = []
            for i in range(a - R.FIRST, b - R.FIRST + 1):
                G, Pk = rig.fk(D[i], T[i]); ps.append(Pk[rig.idx["foot_" + s]])
            ps = np.array(ps)
            slide = np.linalg.norm((ps.max(0) - ps.min(0))[[0, 2]])
            if slide > 0.02:
                print("  pé %s desliza %.1f cm nos quadros %d-%d" % (s, slide * 100, a, b))
    if "--csv" in sys.argv:
        out = sys.argv[sys.argv.index("--csv") + 1]
        with open(out, "w") as f:
            f.write("quadro," + ",".join(names) + "\n")
            for i in range(n):
                f.write("%d," % (i + R.FIRST) + ",".join("" if np.isnan(x) else "%.1f" % x for x in err[i]) + "\n")


if __name__ == "__main__":
    main()
