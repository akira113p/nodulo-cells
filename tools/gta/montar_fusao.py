#!/usr/bin/env python3
"""Monta as folhas de sprite da fusão a partir dos quadros que o Blender renderizou
(tools/gta/render_fusao_blender.py): recorte comum (a âncora no chão vale para todos os
quadros), alfa binário, contorno escuro de 1 px e a grade. Atualiza o manifest.json.

    python3 tools/gta/montar_fusao.py <jobs.json> <manifest.json>
"""
import json
import math
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def crop_common(paths: list) -> tuple:
    imgs = [Image.open(p).convert("RGBA") for p in paths]
    box = None
    for im in imgs:
        b = im.getchannel("A").point(lambda v: 255 if v >= 110 else 0).getbbox()
        if b is None:
            continue
        box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    box = box or (0, 0, 1, 1)
    box = (max(0, box[0] - 1), max(0, box[1] - 1), min(imgs[0].width, box[2] + 1), min(imgs[0].height, box[3] + 1))
    return [im.crop(box) for im in imgs], box


def binarize_alpha(im: Image.Image) -> Image.Image:
    im.putalpha(im.getchannel("A").point(lambda v: 255 if v >= 110 else 0))
    return im


def outline(im: Image.Image) -> Image.Image:
    """Contorno escuro de 1 px (o corredor é escuro; sem ele o sprite some no fundo)."""
    a = im.getchannel("A")
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    edge = Image.new("RGBA", im.size, (14, 12, 16, 210))
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        shifted = Image.new("L", im.size, 0)
        shifted.paste(a, (dx, dy))
        out.paste(edge, (0, 0), shifted)
    out.alpha_composite(im)
    return out


def janela_motorista(frame: Image.Image) -> list:
    """Ponto da janela do motorista: centróide dos pixels opacos bem escuros (o vidro) na metade
    de cima do quadro. Serve de ponto de fixação para quem é arremessado do carro."""
    w, h = frame.size
    px = frame.load()
    sx = sy = n = 0
    for y in range(h // 2):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a and 0.299 * r + 0.587 * g + 0.114 * b < 24:
                sx += x
                sy += y
                n += 1
    if n == 0:
        return [round(w * 0.5, 1), round(h * 0.3, 1)]
    return [round(sx / n, 1), round(sy / n, 1)]


def main() -> None:
    jobs = json.loads(Path(sys.argv[1]).read_text())
    mpath = Path(sys.argv[2])
    manifest = json.loads(mpath.read_text())
    for job in jobs:
        frames, box = crop_common(job["quadros"])
        frames = [binarize_alpha(f) for f in frames]
        ax, ay = job["ancora"]
        # a origem dos props e dos pedestres do GTA não fica no chão (fica no meio do poste, na
        # pélvis): a linha do chão é a última linha opaca do quadro de referência (parado)
        ref = job["extra"].pop("ancora_quadro", None)
        if ref is not None:
            bb = frames[int(ref)].getchannel("A").getbbox()
            if bb is not None:
                ay = bb[3] + box[1]
        # a janela se mede antes do contorno (que também é escuro) e só no quadro de roda parada
        janela = None
        if "headings" in job["extra"]:
            fase = int(job["extra"].get("wheel_phases", 1))
            janela = [janela_motorista(frames[i * fase]) for i in range(len(job["extra"]["headings"]))]
        frames = [outline(f) for f in frames]
        fw, fh = frames[0].size
        cols = min(int(job["colunas"]), len(frames))
        rows = int(math.ceil(len(frames) / cols))
        sheet = Image.new("RGBA", (fw * cols, fh * rows), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            sheet.alpha_composite(f, ((i % cols) * fw, (i // cols) * fh))
        dest = Path(job["destino"])
        dest.parent.mkdir(parents=True, exist_ok=True)
        sheet.save(dest)
        info = {"png": "res://" + str(dest.relative_to(ROOT)), "w": fw, "h": fh, "cols": cols, "rows": rows,
                "frames": len(frames), "anchor": [round(ax - box[0], 1), round(ay - box[1], 1)]}
        extra = dict(job["extra"])
        if "topo_px_bruto" in extra:
            extra["topo_px"] = round(extra.pop("topo_px_bruto") - box[1], 1)
        info.update(extra)
        if janela is not None:
            info["janela"] = janela
        if job["secao"]:
            manifest.setdefault(job["secao"], {})[job["chave"]] = info
        else:
            manifest[job["chave"]] = info
        print(f"montar_fusao {job['chave']}: {len(frames)} quadros {fw}x{fh} -> {dest.name}")
    mpath.write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
