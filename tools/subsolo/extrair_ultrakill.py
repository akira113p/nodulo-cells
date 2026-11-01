#!/usr/bin/env python3
"""Personagens do ULTRAKILL (V1, V2, Gabriel, Minos Prime) extraídos dos bundles Unity do jogo: o prefab, o esqueleto, a malha
com pesos de pele, a textura e a pose do primeiro quadro do clipe "Idle" do próprio Animator, assada num .glb estático
(sem inventar pose: o quadro vem do clipe do jogo). Precisa do UnityPy num venv fora do projeto:

    python3 -m venv /tmp/venv_unity && /tmp/venv_unity/bin/pip install UnityPy numpy Pillow
    /tmp/venv_unity/bin/python tools/subsolo/extrair_ultrakill.py

ULTRAKILL © Hakita / New Blood Interactive: uso acadêmico, sem fins lucrativos (ver CREDITOS.md).
"""
import hashlib
import io
import json
import struct
import sys
import zlib
from pathlib import Path

import numpy as np
import UnityPy

RAIZ = Path(__file__).resolve().parents[2]
JOGO = Path("/home/samuel/Downloads/ULTRAKILL-SteamRIP.com/ULTRAKILL/ULTRAKILL_Data/StreamingAssets/aa/StandaloneWindows64")
DESTINO = RAIZ / "assets/rea/subsolo_ultrakill"
BUNDLES = ["gameprefabs_assets_all.bundle", "assets_assets_assets/models.bundle", "assets_assets_assets/materials.bundle",
           "assets_assets_assets/textures.bundle", "assets_assets_assets/animations.bundle"]
# id → (nome do prefab, clipe do Animator para a pose, nomes de nós a ignorar)
BUNDLE_SONS = "assets_assets_assets/sounds.bundle"
# nome no catálogo → nome do AudioClip no jogo
SONS = {"explosao_grande": "BigExplosion02", "explosao_funda": "DeepExplosion02", "explosao_minos": "Minos Prime Explosion",
        "eletricidade": "ElectricityBig", "surto_eletrico": "ElectricitySurgeContinuous", "fogo": "FireBig"}
NOMES = {"gabriel": "Gabriel", "v2": "V2", "minos_prime": "Minos Prime", "v1": "V1"}
# o REA (inspect_byte_entropy nos bundles usados): resumo e registro de cada um, exportados em docs/rea
EVIDENCIA = "docs/rea/subsolo_ultrakill_evidence.json"
EVIDENCIAS = [
    "ev_6f14ceed61eaa7fcc51c33abcadd08083b924f8206429d5b5ef5b9cb26b3c991", "ev_51079d7d7e63accd9d1f26d0891554cb97f1b63857aac7e3c3a8552664c23660",
    "ev_6a66f9c916e10aea087ba7a6c3ee782341647b1df9b148a97a7cc3b3e8c73212", "ev_72e6b74400263c8694b7395ef91ae215929b440a84ea0b6bf89fe16b819324ee",
    "ev_fcdc93f0887ff87de596cae0ec2d81215737290406838f7d7ee66e951d4e5e7f", "ev_25f97ac6656a54d5548640af9b33d8294ba655e71d48dc0bed5c16aff73093ad",
    "ev_252b78f6e0bab988596cd8ef03c278e542b69c4f2b7ec3a2f984f6ac93890821", "ev_45e58953a1f3a46e129180a2dda131a12c0ee6a63d8fcdfb1dfbdff70acb3536",
    "ev_62ca3745c1252acd3f5abd9c749c84f8b28ed76ba5b4cfa3f40a967c7d7dc46d", "ev_8f587f681a1394b02042a73ba13da17caef8d7d70aa018082c7a85961719c33e",
    "ev_c1a3736455a1bfe2ddd7fbeca6d39576a853b2bdde42532ba1f34ac4a416624b", "ev_4c3fccb328cff728b373c969419877be42d732187b0dd586371582616cb92a0f",
]
PERSONAGENS = {
    "gabriel": ("Gabriel", "Idle", ("Seasonal Hats", "Pumpkin", "Halloween", "Christmas", "Easter")),
    "v2": ("V2", "Idle", ("Seasonal Hats", "Pumpkin", "Halloween", "Christmas", "Easter"), ("v2_mdl",)),
    "minos_prime": ("MinosPrime", "Idle", ()),
    "v1": (("v1_combined", "v1_mdl", "V1"), "Idle", ("Seasonal Hats", "Pumpkin", "Halloween", "Christmas", "Easter")),
}


def sha256(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def seguro(p):
    """Lê o objeto apontado; referências a recursos embutidos do Unity (fora dos bundles) viram None."""
    try:
        return p.read() if p else None
    except Exception:
        return None


def comps(go):
    out = []
    for c in go.m_Components:
        try:
            out.append(c.read() if not hasattr(c, "component") else c.component.read())
        except Exception:
            pass
    return out


def tipo(c) -> str:
    return c.__class__.__name__


def quat_matriz(q):
    x, y, z, w = q
    n = x * x + y * y + z * z + w * w
    s = 2.0 / n if n else 0.0
    return np.array([
        [1 - s * (y * y + z * z), s * (x * y - z * w), s * (x * z + y * w), 0],
        [s * (x * y + z * w), 1 - s * (x * x + z * z), s * (y * z - x * w), 0],
        [s * (x * z - y * w), s * (y * z + x * w), 1 - s * (x * x + y * y), 0],
        [0, 0, 0, 1]])


def trs(p, q, s):
    m = quat_matriz(q)
    m[:3, :3] = m[:3, :3] * np.array(s)[None, :]
    m[:3, 3] = p
    return m


def euler_quat(e):
    # Unity: rotação Z, depois X, depois Y (graus)
    ex, ey, ez = np.radians(e)
    cx, sx, cy, sy, cz, sz = np.cos(ex / 2), np.sin(ex / 2), np.cos(ey / 2), np.sin(ey / 2), np.cos(ez / 2), np.sin(ez / 2)
    qx = np.array([sx, 0, 0, cx])
    qy = np.array([0, sy, 0, cy])
    qz = np.array([0, 0, sz, cz])

    def mul(a, b):
        ax, ay, az, aw = a
        bx, by, bz, bw = b
        return np.array([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx,
                         aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz])
    return mul(mul(qy, qx), qz)


class No:
    def __init__(self, tr, pai, ignorar):
        self.tr = tr
        self.go = tr.m_GameObject.read()
        self.nome = self.go.m_Name
        self.pai = pai
        self.pos = np.array([tr.m_LocalPosition.x, tr.m_LocalPosition.y, tr.m_LocalPosition.z], float)
        self.rot = np.array([tr.m_LocalRotation.x, tr.m_LocalRotation.y, tr.m_LocalRotation.z, tr.m_LocalRotation.w], float)
        self.esc = np.array([tr.m_LocalScale.x, tr.m_LocalScale.y, tr.m_LocalScale.z], float)
        self.path = self.nome if pai is None else (pai.path + "/" + self.nome)
        self.filhos = []
        self.ignorado = pai is not None and (pai.ignorado or any(k in self.nome for k in ignorar)) or (pai is None and False)
        self.comps = comps(self.go)
        self.mundo = None

    def calcular(self):
        local = trs(self.pos, self.rot, self.esc)
        self.mundo = local if self.pai is None else self.pai.mundo @ local
        for f in self.filhos:
            f.calcular()


def construir(tr, pai, ignorar, por_id, todos):
    n = No(tr, pai, ignorar)
    por_id[tr.object_reader.path_id] = n
    todos.append(n)
    for ch in tr.m_Children:
        n.filhos.append(construir(ch.read(), n, ignorar, por_id, todos))
    return n


def transform_de(go):
    for c in comps(go):
        if tipo(c) == "Transform":
            return c
    return None


def primeiro_quadro(clip):
    """Valores dos curvas no primeiro quadro do clipe (streamed + denso + constante), indexados pela ordem dos bindings."""
    c = clip.m_MuscleClip.m_Clip.data
    valores = {}
    sc = c.m_StreamedClip
    dados = list(sc.data)
    if dados:
        buf = struct.pack("<%dI" % len(dados), *dados)
        tempo, n = struct.unpack_from("<fI", buf, 0)
        off = 8
        for _ in range(n):
            idx = struct.unpack_from("<I", buf, off)[0]
            coef = struct.unpack_from("<4f", buf, off + 4)
            valores[idx] = coef[3]
            off += 20
    base = int(sc.curveCount)
    dc = c.m_DenseClip
    for k in range(int(dc.m_CurveCount)):
        valores[base + k] = dc.m_SampleArray[k] if dc.m_SampleArray else 0.0
    base += int(dc.m_CurveCount)
    for k, v in enumerate(c.m_ConstantClip.data):
        valores[base + k] = v
    return valores


def aplicar_clipe(raiz, por_id, clip):
    """Troca pos/rot/escala dos nós que o clipe anima (primeiro quadro). Os caminhos do clipe são relativos a algum nó do
    prefab (o do Animator ou um filho, como o "gabrielRigged"): vale o nó que acerta mais bindings. Devolve quantos nós mudou."""
    vals = primeiro_quadro(clip)
    bindings = list(clip.m_ClipBindingConstant.genericBindings)
    alvo = {int(b.path) & 0xFFFFFFFF for b in bindings}
    melhor, melhor_hash = None, {}
    for base in por_id.values():
        por_hash = {}
        for n in por_id.values():
            if n.path == base.path or n.path.startswith(base.path + "/"):
                rel = n.path[len(base.path) + 1:] if n is not base else ""
                por_hash[zlib.crc32(rel.encode())] = n
        acertos = len(alvo & set(por_hash))
        if melhor is None or acertos > melhor[0]:
            melhor, melhor_hash = (acertos, base), por_hash
    i = 0
    mudou = set()
    qtd = {1: 3, 2: 4, 3: 3, 4: 3}
    for b in bindings:
        n_curvas = qtd.get(int(b.attribute), 1) if int(b.typeID) == 4 else 1
        no = melhor_hash.get(int(b.path) & 0xFFFFFFFF)
        if int(b.typeID) == 4 and no is not None:
            v = [vals.get(i + k, 0.0) for k in range(n_curvas)]
            a = int(b.attribute)
            if a == 1:
                no.pos = np.array(v)
            elif a == 2:
                no.rot = np.array(v)
            elif a == 3:
                no.esc = np.array(v)
            elif a == 4:
                no.rot = euler_quat(v)
            mudou.add(no.path)
        i += n_curvas
    return len(mudou)


def achar_prefab(env, nome):
    if isinstance(nome, tuple):
        for n in nome:
            go, k = achar_prefab(env, n)
            if go is not None and k > 0:
                return go, k
        return None, -1
    melhor, melhor_n = None, -1
    for o in env.objects:
        if o.type.name != "GameObject":
            continue
        go = o.read()
        if go.m_Name != nome:
            continue
        tr = transform_de(go)
        if tr is None or (tr.m_Father and tr.m_Father.path_id != 0):
            continue
        n = sum(1 for x in tr.m_Children)
        total = 0
        stack = [tr]
        while stack:
            t = stack.pop()
            for c in comps(t.m_GameObject.read()):
                if tipo(c) == "SkinnedMeshRenderer":
                    total += 1
            stack.extend(ch.read() for ch in t.m_Children)
        if total > melhor_n:
            melhor, melhor_n = go, total
    return melhor, melhor_n


def textura_principal(mat):
    props = {k: v for k, v in mat.m_SavedProperties.m_TexEnvs}
    for k in ("_MainTex", "_BaseMap", "_Albedo", "_BaseColorMap"):
        t = props.get(k)
        if t is not None and t.m_Texture and t.m_Texture.path_id != 0:
            tex = seguro(t.m_Texture)
            if tex is not None:
                return tex
    return None


def malhas(raiz_no, por_id, todos):
    """Lista de peças: (nome, vértices Nx3 já na pose, normais, uvs, índices por submalha, materiais)."""
    from UnityPy.helpers.MeshHelper import MeshHandler
    pecas = []
    for no in todos:
        if no.ignorado:
            continue
        for c in no.comps:
            t = tipo(c)
            if t == "SkinnedMeshRenderer":
                if not c.m_Enabled or not c.m_Mesh or c.m_Mesh.path_id == 0:
                    continue
                mesh = seguro(c.m_Mesh)
                if mesh is None:
                    continue
                h = MeshHandler(mesh)
                h.process()
                if not h.m_Vertices:
                    continue
                v = np.array(h.m_Vertices, float)
                nrm = np.array([n[:3] for n in h.m_Normals], float) if h.m_Normals else np.zeros_like(v)
                uv = np.array(h.m_UV0, float) if h.m_UV0 else np.zeros((len(v), 2))
                if h.m_BoneWeights is not None and h.m_BoneIndices is not None and len(c.m_Bones):
                    B = []
                    for k, bp in enumerate(c.m_Bones):
                        bn = por_id.get(bp.path_id) if bp else None
                        bind = mesh.m_BindPose[k]
                        bm = np.array([[getattr(bind, "e%d%d" % (r, q)) for q in range(4)] for r in range(4)], float)
                        B.append((bn.mundo if bn is not None else np.eye(4)) @ bm)
                    B = np.array(B)
                    w = np.array(h.m_BoneWeights, float)
                    ix = np.array(h.m_BoneIndices, int)
                    vh = np.concatenate([v, np.ones((len(v), 1))], axis=1)
                    nh = np.concatenate([nrm, np.zeros((len(v), 1))], axis=1)
                    pv = np.zeros_like(vh)
                    pn = np.zeros_like(nh)
                    for k in range(min(ix.shape[1], w.shape[1])):
                        M = B[np.clip(ix[:, k], 0, len(B) - 1)]
                        pv += w[:, k, None] * np.einsum("nij,nj->ni", M, vh)
                        pn += w[:, k, None] * np.einsum("nij,nj->ni", M, nh)
                    v, nrm = pv[:, :3], pn[:, :3]
                else:
                    vh = np.concatenate([v, np.ones((len(v), 1))], axis=1)
                    v = (vh @ no.mundo.T)[:, :3]
                    nrm = nrm @ no.mundo[:3, :3].T
                tris = h.get_triangles()
                mats = [seguro(p) for p in c.m_Materials]
                pecas.append((no.nome, v, nrm, uv, tris, mats))
            elif t == "MeshRenderer":
                mf = next((x for x in no.comps if tipo(x) == "MeshFilter"), None)
                if mf is None or not mf.m_Mesh or mf.m_Mesh.path_id == 0 or not c.m_Enabled:
                    continue
                mesh = seguro(mf.m_Mesh)
                if mesh is None:
                    continue
                h = MeshHandler(mesh)
                h.process()
                if not h.m_Vertices:
                    continue
                v = np.array(h.m_Vertices, float)
                vh = np.concatenate([v, np.ones((len(v), 1))], axis=1)
                v = (vh @ no.mundo.T)[:, :3]
                nrm = (np.array([n[:3] for n in h.m_Normals], float) @ no.mundo[:3, :3].T) if h.m_Normals else np.zeros_like(v)
                uv = np.array(h.m_UV0, float) if h.m_UV0 else np.zeros((len(v), 2))
                pecas.append((no.nome, v, nrm, uv, h.get_triangles(), [seguro(p) for p in c.m_Materials]))
    return pecas


def escrever_glb(pecas, destino: Path, tex_fallback=None):
    """glTF 2.0 binário: uma primitiva por submalha, com a textura principal do material embutida. Unity (esquerda) →
    glTF (direita): x negado e a ordem dos triângulos invertida."""
    bin_ = bytearray()
    views, accs, meshes, mats, texs, imgs = [], [], [], [], [], []
    mat_idx = {}
    tex_fallback = tex_fallback or {}

    def add(dados: bytes, alvo=None):
        while len(bin_) % 4:
            bin_.append(0)
        views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(dados), **({"target": alvo} if alvo else {})})
        bin_.extend(dados)
        return len(views) - 1

    def material(m):
        chave = m.m_Name if m is not None else "_"
        if chave in mat_idx:
            return mat_idx[chave]
        pbr = {"metallicFactor": 0.0, "roughnessFactor": 0.9}
        tex = textura_principal(m) if m is not None else None
        if tex is None and tex_fallback:
            low = chave.lower()
            if "wing" in low:
                tex = tex_fallback.get("v1_wingcolour_tex")
            elif low in ("v2tex", "v1"):
                tex = tex_fallback.get("v1colour_tex")
        if tex is not None:
            b = io.BytesIO()
            tex.image.convert("RGBA").save(b, "PNG")
            vi = add(b.getvalue())
            imgs.append({"bufferView": vi, "mimeType": "image/png"})
            texs.append({"source": len(imgs) - 1})
            pbr["baseColorTexture"] = {"index": len(texs) - 1}
        else:
            cor = None
            if m is not None:
                for k, c in m.m_SavedProperties.m_Colors:
                    if k in ("_Color", "_BaseColor"):
                        cor = [c.r, c.g, c.b, 1.0]
            pbr["baseColorFactor"] = cor or [0.55, 0.55, 0.58, 1.0]
        mats.append({"name": chave, "pbrMetallicRoughness": pbr, "doubleSided": True})
        mat_idx[chave] = len(mats) - 1
        return mat_idx[chave]

    for nome, v, nrm, uv, tris, ms in pecas:
        pos = (v * np.array([-1.0, 1.0, 1.0])).astype("<f4")
        nr = (nrm * np.array([-1.0, 1.0, 1.0])).astype("<f4")
        uvs = np.stack([uv[:, 0], 1.0 - uv[:, 1]], axis=1).astype("<f4")
        pv = add(pos.tobytes(), 34962)
        nv = add(nr.tobytes(), 34962)
        tv = add(uvs.tobytes(), 34962)
        accs.append({"bufferView": pv, "componentType": 5126, "count": len(pos), "type": "VEC3",
                     "min": pos.min(axis=0).tolist(), "max": pos.max(axis=0).tolist()})
        a_pos = len(accs) - 1
        accs.append({"bufferView": nv, "componentType": 5126, "count": len(nr), "type": "VEC3"})
        a_nor = len(accs) - 1
        accs.append({"bufferView": tv, "componentType": 5126, "count": len(uvs), "type": "VEC2"})
        a_uv = len(accs) - 1
        prims = []
        for i, t in enumerate(tris):
            if not t:
                continue
            idx = np.array([(c, b, a) for a, b, c in t if len(t[0]) == 3], dtype="<u4").reshape(-1)
            iv = add(idx.tobytes(), 34963)
            accs.append({"bufferView": iv, "componentType": 5125, "count": len(idx), "type": "SCALAR"})
            prims.append({"attributes": {"POSITION": a_pos, "NORMAL": a_nor, "TEXCOORD_0": a_uv}, "indices": len(accs) - 1,
                          "material": material(ms[i] if i < len(ms) else None)})
        if prims:
            meshes.append({"name": nome, "primitives": prims})
    nos = [{"mesh": i, "name": m["name"]} for i, m in enumerate(meshes)]
    js = {"asset": {"version": "2.0", "generator": "tools/subsolo/extrair_ultrakill.py"}, "scene": 0,
          "scenes": [{"nodes": list(range(len(nos)))}], "nodes": nos, "meshes": meshes, "materials": mats, "textures": texs,
          "images": imgs, "buffers": [{"byteLength": len(bin_)}], "bufferViews": views, "accessors": accs}
    j = json.dumps(js, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    while len(bin_) % 4:
        bin_.append(0)
    total = 12 + 8 + len(j) + 8 + len(bin_)
    destino.write_bytes(b"glTF" + struct.pack("<II", 2, total) + struct.pack("<I4s", len(j), b"JSON") + j +
                        struct.pack("<I4s", len(bin_), b"BIN\x00") + bytes(bin_))


def main(ids):
    env = UnityPy.load(*[str(JOGO / b) for b in BUNDLES])
    tex_fallback = {}
    clips_soltos = []
    for o in env.objects:
        if o.type.name == "Texture2D":
            d = o.read()
            if d.m_Name in ("v1colour_tex", "v1_wingcolour_tex"):
                tex_fallback[d.m_Name] = d
        elif o.type.name == "AnimationClip":
            d = o.read()
            if "idle" in d.m_Name.lower():
                clips_soltos.append(d)
    saida = {}
    for pid in ids:
        prefab, clip_nome, ignorar, *resto = PERSONAGENS[pid]
        so_pecas = resto[0] if resto else None
        rotulo = prefab if isinstance(prefab, str) else prefab[0]
        go, n_smr = achar_prefab(env, prefab)
        if go is None:
            print(pid, "prefab não encontrado")
            continue
        por_id, todos = {}, []
        raiz = construir(transform_de(go), None, ignorar, por_id, todos)
        raiz.calcular()
        clipe_usado, mudou = None, 0
        animadores = [c for no in todos for c in no.comps if tipo(c) == "Animator" and c.m_Controller and c.m_Controller.path_id != 0]
        for animator in animadores:
            try:
                clips = [p.read() for p in animator.m_Controller.read().m_AnimationClips]
            except Exception:
                continue
            alvo = next((c for c in clips if c.m_Name == clip_nome), None) or next((c for c in clips if "idle" in c.m_Name.lower()), None)
            if alvo is not None:
                mudou = aplicar_clipe(raiz, por_id, alvo)
                if mudou:
                    clipe_usado = alvo.m_Name
                    break
        if mudou == 0 and clips_soltos:
            melhor_c, melhor_m = None, 0
            for c in clips_soltos:
                por_id_t, todos_t = {}, []
                raiz_t = construir(transform_de(go), None, ignorar, por_id_t, todos_t)
                m = aplicar_clipe(raiz_t, por_id_t, c)
                if m > melhor_m:
                    melhor_c, melhor_m = c, m
            if melhor_c is not None and melhor_m > 0:
                mudou = aplicar_clipe(raiz, por_id, melhor_c)
                clipe_usado = melhor_c.m_Name
        raiz.calcular()
        pecas = [p for p in malhas(raiz, por_id, todos) if so_pecas is None or p[0] in so_pecas]
        pasta = DESTINO / pid
        pasta.mkdir(parents=True, exist_ok=True)
        escrever_glb(pecas, pasta / (pid + ".glb"), tex_fallback)
        gesto = {"origem": "Animator do prefab '%s': clipe '%s', quadro inicial" % (rotulo, clipe_usado) if clipe_usado else
                 "pose do prefab '%s' (sem clipe)" % rotulo, "clipe": clipe_usado, "nos_animados": mudou, "pecas": len(pecas)}
        (pasta / "gesto.json").write_text(json.dumps(gesto, indent=1, ensure_ascii=False) + "\n")
        saida[pid] = gesto
        print(pid, gesto)
    return saida


def sha256_arquivo(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for bloco in iter(lambda: f.read(1 << 20), b""):
            h.update(bloco)
    return h.hexdigest()


def exportar_sons() -> dict:
    env = UnityPy.load(str(JOGO / BUNDLE_SONS))
    quer = {v: k for k, v in SONS.items()}
    saida = {}
    (DESTINO / "sons").mkdir(parents=True, exist_ok=True)
    for o in env.objects:
        if o.type.name != "AudioClip":
            continue
        clip = o.read()
        if clip.m_Name in quer:
            for nome, dados in clip.samples.items():
                rel = "sons/%s.wav" % quer[clip.m_Name]
                (DESTINO / rel).write_bytes(dados)
                saida[quer[clip.m_Name]] = {"arquivo": rel, "fonte": "ULTRAKILL sounds.bundle: AudioClip '%s'" % clip.m_Name,
                                            "evidencia": EVIDENCIA}
                break
    return saida


def gravar_catalogo_e_proveniencia(personagens: dict, sons: dict) -> None:
    cat = {"personagens": {}, "sons": sons}
    for pid, g in personagens.items():
        cat["personagens"][pid] = {"nome": NOMES[pid], "jogo": "ULTRAKILL", "formato": "3d", "glb": "%s/%s.glb" % (pid, pid),
                                   "gesto": g, "evidencia": EVIDENCIA}
    (DESTINO / "catalogo_ultrakill.json").write_text(json.dumps(cat, indent=1, sort_keys=True, ensure_ascii=False) + "\n")
    prov_path = DESTINO / "REA_PROVENIENCIA.json"
    fontes = None
    if prov_path.is_file():
        try:
            fontes = json.loads(prov_path.read_text()).get("fontes")
        except Exception:
            fontes = None
    if not fontes:
        fontes = {b: {"sha256": sha256_arquivo(JOGO / b)} for b in BUNDLES + [BUNDLE_SONS]}
    arquivos = {str(p.relative_to(DESTINO)): sha256_arquivo(p) for p in sorted(DESTINO.rglob("*"))
                if p.is_file() and p.name != "REA_PROVENIENCIA.json" and not p.name.endswith(".import")}
    prov = {"ferramenta": "tools/subsolo/extrair_ultrakill.py (bundles Unity lidos com UnityPy; identidade dos bundles provada pelo REA)",
            "origem": str(JOGO), "origem_sha256": fontes["gameprefabs_assets_all.bundle"]["sha256"], "evidencias": EVIDENCIAS,
            "fontes": fontes, "arquivos": arquivos}
    prov_path.write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    ids = sys.argv[1:] or list(PERSONAGENS)
    personagens = main(ids)
    cat_antigo = json.loads((DESTINO / "catalogo_ultrakill.json").read_text()) if (DESTINO / "catalogo_ultrakill.json").is_file() else {}
    sons = cat_antigo.get("sons") or exportar_sons()
    for pid in PERSONAGENS:
        g = DESTINO / pid / "gesto.json"
        if pid not in personagens and g.is_file():
            personagens[pid] = json.loads(g.read_text())
    gravar_catalogo_e_proveniencia(personagens, sons)
    print("%d personagens, %d sons" % (len(personagens), len(sons)))
