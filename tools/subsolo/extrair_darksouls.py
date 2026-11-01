"""Dark Souls (PTDE) completo em ~/Downloads/DARK.SOULS.Prepare.To.Die.Edition.v1.1: lê o índice dvdbnd*.bhd5 (hash dos caminhos = h*37+c)
e os dados dvdbnd*.bdt, extrai os binders de personagem (chrbnd: FLVER + TPF) e as texturas de corpo (chrtpfbdt), e grava .glb
(pose do arquivo, sem animação) + catálogo + proveniência em assets/rea/subsolo_darksouls.
ACHADO: esta cópia do jogo só traz os modelos de 9 criaturas (c2232, c2520, c2680, c2731, c2780, c2790, c2900, c3421, c3491);
Solaire, Artorias e Siegmeyer NÃO estão nos arquivos (nenhum chrbnd deles no índice).
Uso: /tmp/venv_unity/bin/python tools/subsolo/extrair_darksouls.py   (precisa de soulstruct, trimesh e Pillow)"""
import hashlib
import io
import json
import struct
import zlib
from pathlib import Path

import numpy as np
import trimesh
from PIL import Image
from soulstruct.containers import Binder
from soulstruct.containers.tpf import TPF
from soulstruct.flver import FLVER

RAIZ = Path(__file__).resolve().parents[2]
DADOS = Path.home() / "Downloads/DARK.SOULS.Prepare.To.Die.Edition.v1.1/DATA"
SAIDA = RAIZ / "assets/rea/subsolo_darksouls"
# id: (modelo, [chrtpfbdt com as texturas do corpo])
MODELOS = {"c2232": ["c2239"], "c2520": [], "c2680": [], "c2780": [], "c2790": [], "c2900": [], "c3421": []}


def hash_caminho(p: str) -> int:
    x = 0
    for c in p.lower():
        x = (x * 37 + ord(c)) & 0xFFFFFFFF
    return x


def ler_indice() -> dict:
    tabelas = {}
    for i in range(4):
        b = (DADOS / f"dvdbnd{i}.bhd5").read_bytes()
        _, _, _, _, nb, boff = struct.unpack_from("<4sIIIII", b, 0)
        t = {}
        for k in range(nb):
            n, eo = struct.unpack_from("<II", b, boff + k * 8)
            for j in range(n):
                h, size, off = struct.unpack_from("<III", b, eo + j * 12)
                t[h] = (i, size, off)
        tabelas[i] = t
    return tabelas


def ler(tabelas: dict, caminho: str) -> bytes | None:
    h = hash_caminho(caminho)
    for i, t in tabelas.items():
        if h in t:
            _, size, off = t[h]
            with open(DADOS / f"dvdbnd{i}.bdt", "rb") as f:
                f.seek(off)
                return f.read(size)
    return None


def dcx(b: bytes) -> bytes:
    return zlib.decompress(b[0x4C:]) if b[:4] == b"DCX\0" else b


def png_da_textura(t) -> bytes:
    """DDS do TPF -> PNG com o Pillow (o soulstruct usaria o texconv.exe do Windows)."""
    im = t.get_dds()
    im = im if hasattr(im, "save") else Image.open(io.BytesIO(bytes(im)))
    buf = io.BytesIO()
    im.convert("RGBA").save(buf, "PNG")
    return buf.getvalue()


def tpfs_do_bdf3(b: bytes) -> dict:
    """TPFs soltos (cada um num bloco DCX) dentro de um .chrtpfbdt: stem -> PNG."""
    r = {}
    pos = 0
    while True:
        i = b.find(b"DCX\0", pos)
        if i < 0:
            break
        pos = i + 4
        try:
            d = zlib.decompress(b[i + 0x4C:])
        except Exception:
            continue
        if d[:4] == b"TPF\0":
            for t in TPF.from_bytes(d).textures:
                r[t.stem] = png_da_textura(t)
    return r


def modelo_glb(cid: str, tabelas: dict) -> tuple[trimesh.Scene, dict]:
    bnd = Binder.from_bytes(dcx(ler(tabelas, f"/chr/{cid}.chrbnd.dcx")))
    arq = {e.name.split("\\")[-1]: e.data for e in bnd.entries}
    fl = FLVER.from_bytes(arq[f"{cid}.flver"])
    texturas = {}
    tpf = TPF.from_bytes(arq[f"{cid}.tpf"]) if len(arq.get(f"{cid}.tpf", b"")) > 64 else None
    if tpf is not None:
        for t in tpf.textures:
            texturas[t.stem] = png_da_textura(t)
    for extra in MODELOS[cid]:
        b = ler(tabelas, f"/chr/{extra}.chrtpfbdt")
        if b:
            texturas.update(tpfs_do_bdf3(b))
    cena = trimesh.Scene()
    info = {"malhas": 0, "texturas": sorted(texturas)}
    for m in fl.meshes:
        va = m.vertex_arrays[0].array
        pos = np.stack([va["position"][:, 0], va["position"][:, 1], va["position"][:, 2]], axis=1).astype(np.float64)
        faces = []
        fs = m.face_sets[0]
        tri = fs.triangulate(uses_0xffff_separators=False)
        if tri is None:
            continue
        faces = np.asarray(tri).reshape(-1, 3)
        faces = faces[(faces < len(pos)).all(axis=1)]
        if len(faces) == 0:
            continue
        uv = np.asarray(va["uv_0"])[:, :2].astype(np.float64) if "uv_0" in va.dtype.names else None
        dif = next((t for t in m.material.textures if t.texture_type == "g_Diffuse" and t.path), None)
        stem = Path(dif.path.replace("\\", "/")).stem if dif else ""
        malha = trimesh.Trimesh(vertices=pos, faces=faces, process=False)
        if uv is not None and stem in texturas:
            uv = uv.copy()
            uv[:, 1] = 1.0 - uv[:, 1]
            img = Image.open(io.BytesIO(texturas[stem])).convert("RGBA")
            malha.visual = trimesh.visual.TextureVisuals(uv=uv, material=trimesh.visual.material.PBRMaterial(baseColorTexture=img, metallicFactor=0.0, roughnessFactor=0.9, doubleSided=True))
        cena.add_geometry(malha)
        info["malhas"] += 1
    return cena, info


def sha(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 22), b""):
            h.update(b)
    return h.hexdigest()


def main() -> None:
    tabelas = ler_indice()
    SAIDA.mkdir(parents=True, exist_ok=True)
    cat = {}
    for cid in MODELOS:
        cena, info = modelo_glb(cid, tabelas)
        pasta = SAIDA / cid
        pasta.mkdir(exist_ok=True)
        cena.export(pasta / f"{cid}.glb")
        cat[cid] = info
        print(cid, info["malhas"], "malhas", len(info["texturas"]), "texturas")
    (SAIDA / "catalogo_darksouls.json").write_text(json.dumps(cat, indent=1, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
