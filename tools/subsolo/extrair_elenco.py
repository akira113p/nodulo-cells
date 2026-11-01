#!/usr/bin/env python3
"""Elenco 2D da homenagem do Subsolo: os personagens principais dos jogos extraídos, cada um com a tira parada ("idle") e a
tira do gesto do próprio jogo ("gesto"), em assets/rea/subsolo_elenco/.

- Dead Cells: Colecionador, Guilhermina, Mestre Forja e Lia (as tiras de NPC que o jogo já extraiu do res.pak) e o Decapitado
  (atlas "beheaded" do res.pak). Esses só têm a animação parada: o gesto é ela mesma.
- Super Smash Flash 2: Mario, Link, Samus, Kirby, Pikachu, Donkey Kong, Meta Knight e Ganondorf, renderizados dos DATs do
  .tar com a paleta do figurino padrão: "stand" e o "taunt_neutral" (o gesto do jogo).
- Minecraft: o Steve, montado com as faces da frente da skin do jogo (assets/minecraft/textures/entity/player/wide/steve.png).

Uso: python3 tools/subsolo/extrair_elenco.py
"""
import hashlib
import json
import shutil
import sys
import tarfile
from pathlib import Path

from PIL import Image

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent))
sys.path.insert(0, str(AQUI.parent / "ssf2"))
import extract_ssf2 as X  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
DESTINO = ROOT / "assets/rea/subsolo_elenco"
SSF2 = [  # id, nome, DAT, símbolo, figurino
    ("mario", "Mario", "DAT357", "mario", "mario"), ("link", "Link", "DAT370", "link", "link"),
    ("samus", "Samus", "DAT323", "samus", "samus"), ("kirby", "Kirby", "DAT117", "kirby", "kirby"),
    ("pikachu", "Pikachu", "DAT362", "pikachu", "pikachu"), ("donkey_kong", "Donkey Kong", "DAT114", "dkong", "donkeykong"),
    ("meta_knight", "Meta Knight", "DAT162", "meta_knight", "metaknight"), ("ganondorf", "Ganondorf", "DAT230", "ganondorf", "ganondorf"),
    ("sonic", "Sonic", "DAT35", "sonicremastered", "sonic"), ("fox", "Fox", "DAT325", "fox", "fox"),
    ("falco", "Falco", "DAT198", "falco", "falco"), ("bowser", "Bowser", "DAT222", "bowser", "bowser"),
    ("luigi", "Luigi", "DAT118", "luigi", "luigi"),
]
DEADCELLS = [  # id, nome, entrada do manifesto de NPCs
    ("colecionador", "O Colecionador", "npc_collector"), ("guilhermina", "Guilhermina", "npc_librarian"),
    ("mestre_forja", "Mestre Forja", "npc_blacksmith"), ("lia", "Lia", "npc_gamer"),
]
EVIDENCIAS_DEADCELLS = ["ev_a814ddcd68d8e292ee7f6337c225296bd730ef597e1d20e5b3705ec8ac8d32f8", "ev_75896fc5c1998906a1fd4957a6487a7fb5571517ef17cfcd3dda093ceafc5ffc"]
EVID_DC = "docs/rea/subsolo_vfx_evidence.json"
STEVE = ROOT / "assets/rea/minecraft/assets/minecraft/textures/entity/player/wide/steve.png"


def sha(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def sub_rotulo(w, main_id, base="taunt", preferido="taunt_neutral"):
    st = X.stance_of(w, main_id, base)
    sp = w.sprite(st.char)
    if preferido in sp.labels:
        return preferido
    return sorted(sp.labels.items(), key=lambda kv: kv[1])[0][0]


def ssf2(tar, costumes, saida: list) -> None:
    for cid, nome, dat, sym, fig in SSF2:
        w = S.SWF(S.ssf_to_swf(X.read_member(tar, "./data/data/%s.ssf" % dat)))
        main_id = w.symbols[sym]
        looks = costumes[fig]
        base = next((c for c in looks if c.get("base")), None)
        palette = base["paletteSwap"] if base and "paletteSwap" in base else None  # DK: figurinos por filtro de cor, sem troca de paleta
        st = X.stance_of(w, main_id, "stand")
        base_scale = (st.matrix[0] ** 2 + st.matrix[1] ** 2) ** 0.5
        idle, fps_i, _ = X.render_anim(w, main_id, ("stand", 0, "end"), palette, base_scale)
        sub = sub_rotulo(w, main_id)
        gesto, fps_g, (a, b) = X.render_anim(w, main_id, ("taunt", sub, None), palette, base_scale)
        corrida = None
        if cid == "sonic":
            corrida, fps_c, _ = X.render_anim(w, main_id, ("run", 0, "end"), palette, base_scale)
        box = X.union_bbox(idle + gesto + (corrida or []))
        half = max(X.ORIGIN[0] - box[0], box[2] - X.ORIGIN[0])
        box = (X.ORIGIN[0] - half, box[1], X.ORIGIN[0] + half, max(box[3], X.ORIGIN[1]))
        pasta = DESTINO / "ssf2" / cid
        pasta.mkdir(parents=True, exist_ok=True)
        meta = {"escala": round(X.PX * base_scale / 1.1, 4), "pe": [X.ORIGIN[0] - box[0], X.ORIGIN[1] - box[1]]}
        arq = {}
        for tipo, frames, fps in (("idle", idle, fps_i), ("gesto", gesto, fps_g)) + ((("corrida", corrida, fps_c),) if corrida else ()):
            img, fw, fh = X.strip(frames, box)
            img.save(pasta / ("%s_strip.png" % tipo), optimize=True)
            arq[tipo] = {"arquivo": "ssf2/%s/%s_strip.png" % (cid, tipo), "frames": len(frames), "fps": fps, "w": fw, "h": fh}
        saida.append({"id": cid, "nome": nome, "jogo": "Super Smash Flash 2", "formato": "2d", "arquivos": arq, **meta,
                      "gesto": {"origem": "SSF2 %s.ssf, símbolo '%s': rótulo 'taunt' > '%s' (quadros %d-%d)" % (dat, sym, sub, a, b - 1),
                                "clipe": "taunt", "sub_rotulo": sub, "duracao": round(len(gesto) / fps_g, 3)},
                      "evidencia": "docs/rea/ssf2_audio_evidence.json"})
        print("ssf2", cid, len(idle), len(gesto))


def deadcells(saida: list) -> None:
    man = json.loads((ROOT / "assets/sprites/dc_office/manifest.json").read_text())["anims"]
    for cid, nome, chave in DEADCELLS:
        e = man[chave]
        pasta = DESTINO / "deadcells" / cid
        pasta.mkdir(parents=True, exist_ok=True)
        shutil.copy(ROOT / "assets/sprites/dc_office" / e["file"], pasta / "idle_strip.png")
        pe = [e["ox"] + e["w"] // 2, e["oy"] + e["h"]]
        saida.append({"id": cid, "nome": nome, "jogo": "Dead Cells", "formato": "2d", "escala": 2.0, "pe": pe,
                      "arquivos": {"idle": {"arquivo": "deadcells/%s/idle_strip.png" % cid, "frames": e["frames"], "fps": e["fps"], "w": e["w"], "h": e["h"]},
                                   "gesto": {"arquivo": "deadcells/%s/idle_strip.png" % cid, "frames": e["frames"], "fps": e["fps"], "w": e["w"], "h": e["h"]}},
                      "gesto": {"origem": "Dead Cells res.pak: animação parada do NPC '%s' (o jogo não tem gesto de respeito)" % chave,
                                "clipe": "idle", "duracao": round(e["frames"] / e["fps"], 3)}, "evidencia": EVID_DC})
        print("deadcells", cid)
    # o Decapitado: a tira colorida que o projeto já extraiu do atlas "beheaded" do res.pak (o atlas guarda só máscaras de cor)
    orig = Image.open(ROOT / "assets/sprites/skins/beheaded_original/idle_strip.png").convert("RGBA")
    n = orig.width // 150
    imgs = [orig.crop((k * 150, 0, (k + 1) * 150, orig.height)) for k in range(n)]
    caixas = [i.getbbox() for i in imgs if i.getbbox()]
    box = (min(c[0] for c in caixas), min(c[1] for c in caixas), max(c[2] for c in caixas), max(c[3] for c in caixas))
    w, h = box[2] - box[0], box[3] - box[1]
    tira = Image.new("RGBA", (w * n, h), (0, 0, 0, 0))
    for i, im in enumerate(imgs):
        tira.alpha_composite(im.crop(box), (i * w, 0))
    pasta = DESTINO / "deadcells" / "decapitado"
    pasta.mkdir(parents=True, exist_ok=True)
    tira.save(pasta / "idle_strip.png")
    a = {"arquivo": "deadcells/decapitado/idle_strip.png", "frames": n, "fps": 12, "w": w, "h": h}
    saida.append({"id": "decapitado", "nome": "O Decapitado", "jogo": "Dead Cells", "formato": "2d", "escala": 2.0, "pe": [w // 2, h],
                  "arquivos": {"idle": a, "gesto": a},
                  "gesto": {"origem": "Dead Cells res.pak: atlas 'beheaded', animação 'idle' (tira original do projeto, tools/extract_and_reskin.py)",
                            "clipe": "idle", "duracao": round(n / 12, 3)}, "evidencia": EVID_DC})
    print("deadcells decapitado", n)


def steve(saida: list) -> None:
    sk = Image.open(STEVE).convert("RGBA")

    def face(x, y, w, h):
        return sk.crop((x, y, x + w, y + h))
    s = Image.new("RGBA", (16, 32), (0, 0, 0, 0))
    s.alpha_composite(face(8, 8, 8, 8), (4, 0))
    s.alpha_composite(face(40, 8, 8, 8), (4, 0))
    s.alpha_composite(face(20, 20, 8, 12), (4, 8))
    s.alpha_composite(face(20, 36, 8, 12), (4, 8))
    s.alpha_composite(face(44, 20, 4, 12), (0, 8))
    s.alpha_composite(face(36, 52, 4, 12), (12, 8))
    s.alpha_composite(face(4, 20, 4, 12), (4, 20))
    s.alpha_composite(face(20, 52, 4, 12), (8, 20))
    s = s.resize((16 * 8, 32 * 8), Image.NEAREST)
    pasta = DESTINO / "minecraft" / "steve"
    pasta.mkdir(parents=True, exist_ok=True)
    s.save(pasta / "idle_strip.png")
    a = {"arquivo": "minecraft/steve/idle_strip.png", "frames": 1, "fps": 1, "w": 128, "h": 256}
    saida.append({"id": "steve", "nome": "Steve", "jogo": "Minecraft", "formato": "2d", "escala": 0.5, "pe": [64, 256],
                  "arquivos": {"idle": a, "gesto": a},
                  "gesto": {"origem": "skin do jogo (steve.png): faces da frente montadas; o jogo não tem animação 2D de respeito",
                            "clipe": "pose parada", "duracao": 1.0}, "evidencia": "docs/rea/minecraft_26.3_evidence.json.gz"})
    print("steve")


def main() -> None:
    DESTINO.mkdir(parents=True, exist_ok=True)
    saida = []
    with tarfile.open(X.TAR_DEFAULT) as tar:
        eng = X.engine_manifest(tar)
        _, costumes = X.costume_data(tar, eng)
        ssf2(tar, costumes, saida)
    deadcells(saida)
    steve(saida)
    (DESTINO / "elenco.json").write_text(json.dumps(saida, indent=1, ensure_ascii=False) + "\n")
    ssf = json.loads((ROOT / "assets/rea/ssf2/REA_PROVENIENCIA.json").read_text())
    mc = json.loads((ROOT / "assets/rea/minecraft/REA_PROVENIENCIA.json").read_text())
    arquivos = {str(p.relative_to(DESTINO)): sha(p) for p in sorted(DESTINO.rglob("*")) if p.is_file() and p.name != "REA_PROVENIENCIA.json" and not p.name.endswith(".import")}
    prov = {"ferramenta": "tools/subsolo/extrair_elenco.py (SWFs do SSF2, atlas do Dead Cells e a skin do Minecraft lidos pelo projeto; identidades provadas pelo REA)",
            "origem": str(X.TAR_DEFAULT), "origem_sha256": ssf["origem_sha256"],
            "evidencias": ssf["evidencias"] + EVIDENCIAS_DEADCELLS + mc["evidencias"],
            "fontes": {"SSF2BetaLinux.v1.4.0.1.tar": {"sha256": ssf["origem_sha256"]},
                       "Dead Cells res.pak": {"sha256": "d675bb57e410038ee461ef909dc7370991b7e2b7f73b5398eee16b369c80624f"},
                       "Minecraft 26.3.jar": {"sha256": mc["origem_sha256"]}},
            "arquivos": arquivos}
    (DESTINO / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")
    print(len(saida), "personagens")


if __name__ == "__main__":
    main()
