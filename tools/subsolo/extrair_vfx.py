#!/usr/bin/env python3
"""VFX e sons do Subsolo extraídos do res.pak do Dead Cells (Motion Twin / Evil Empire, uso acadêmico, ver CREDITOS.md).

A identidade do res.pak (sha256) é provada pelo REA (docs/rea/subsolo_vfx_evidence.json). Cada efeito vira uma tira
horizontal de quadros em assets/rea/subsolo/vfx/<nome>_strip.png; cada som, o .ogg que o jogo já guarda com extensão
.wav. Saída: assets/rea/subsolo/{vfx,sons}/, catalogo_subsolo.json e REA_PROVENIENCIA.json (que tools/rea/catalogo.py
junta ao assets/rea/catalogo.json).

Uso: python3 tools/subsolo/extrair_vfx.py
"""
import hashlib
import json
import sys
from pathlib import Path

from PIL import Image

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent))
from extract_and_reskin import PAK_PATH, PROJECT_ROOT  # noqa: E402
from extract_dc_office import Pak  # noqa: E402

DESTINO = PROJECT_ROOT / "assets/rea/subsolo"
EVIDENCIA = "docs/rea/subsolo_vfx_evidence.json"
# o REA (inspect_byte_entropy no res.pak): o resumo e o registro de origem
EVIDENCIAS = [
    "ev_a814ddcd68d8e292ee7f6337c225296bd730ef597e1d20e5b3705ec8ac8d32f8",
    "ev_75896fc5c1998906a1fd4957a6487a7fb5571517ef17cfcd3dda093ceafc5ffc",
]

# nome → (atlas, prefixo dos quadros ou chave única, fps, uso)
VFX = {
    "explosao_a": ("fxCommon", "explosion", 30, "explosão média (racks, fuga)"),
    "explosao_b": ("fxAdele", "fxAtkexplosion_end/FXAtkExplosion", 30, "explosão grande (sobrecarga, Núcleo)"),
    "fogo": ("fxLevelFire", "fxLHFire1/fxLHFire1", 24, "chama em laço, máscara branco e preto (desenhar aditivo e tingido de laranja)"),
    "fumaca": ("fxCommon", "fxDistillerySmoke/fxDistillerySmoke", 20, "fumaça que sobe (tingir de cinza no jogo)"),
    "curto_eletrico": ("fxCommon", "collectorElectricA/collectorElectricA", 30, "arco elétrico (curto nos racks)"),
    "faisca_a": ("fxCommon", "DLCPurple/particlesSparks", 20, "chuva de faíscas"),
    "faisca_b": ("fxCommon", "collectorElectricB/collectorElectricB", 30, "faísca elétrica curta"),
    "luz_emergencia": ("fxCommon", "fxFireHalo0", 1, "halo para a luz de emergência (tingido de vermelho no jogo)"),
}
# nome → caminho dentro do res.pak (os .wav do Dead Cells são Ogg Vorbis por dentro)
SONS = {
    "explosao": "sfx/env/explode.wav",
    "faisca": "sfx/env/trap_electric_tp.wav",
    "curto": "sfx/env/trap_electric_loop.wav",
    "fogo_loop": "sfx/weapon/fire_spell2_loop.wav",
    "desabamento": "sfx/hero/stomp_floorbreak.wav",
}


def sha256(dados: bytes) -> str:
    return hashlib.sha256(dados).hexdigest()


def quadros(pk: Pak, atlas: str, prefixo: str) -> list:
    chaves = pk.anim_keys(atlas, prefixo) or [pk.key(atlas, prefixo)]
    imgs = [pk.cell(atlas, k) for k in chaves]
    return [i for i in imgs if i is not None]


LARGURA_MAX = 8192  # a textura de uma tira cabe em qualquer GPU


def recortar(imgs: list) -> list:
    """Corta todos os quadros na união das áreas visíveis (o transparente em volta só pesa)."""
    caixas = [i.getbbox() for i in imgs if i.getbbox()]
    if not caixas:
        return imgs
    x0 = min(c[0] for c in caixas)
    y0 = min(c[1] for c in caixas)
    x1 = max(c[2] for c in caixas)
    y1 = max(c[3] for c in caixas)
    return [i.crop((x0, y0, x1, y1)) for i in imgs]


def amostrar(imgs: list, fps: float) -> tuple:
    """Se a tira passar da largura máxima, usa um quadro a cada k (e o fps cai na mesma proporção)."""
    k = 1
    while (len(imgs[::k]) * imgs[0].width) > LARGURA_MAX:
        k += 1
    return imgs[::k], fps / k


def tira(imgs: list) -> Image.Image:
    w = max(i.width for i in imgs)
    h = max(i.height for i in imgs)
    t = Image.new("RGBA", (w * len(imgs), h), (0, 0, 0, 0))
    for k, i in enumerate(imgs):
        t.paste(i, (k * w + (w - i.width) // 2, (h - i.height) // 2))
    return t


def main() -> None:
    (DESTINO / "vfx").mkdir(parents=True, exist_ok=True)
    (DESTINO / "sons").mkdir(parents=True, exist_ok=True)
    pk = Pak()
    arquivos, catalogo, fontes = {}, {"vfx": {}, "sons": {}}, {}
    for nome, (atlas, prefixo, fps, uso) in VFX.items():
        imgs = quadros(pk, atlas, prefixo)
        if not imgs:
            raise SystemExit("sem quadros: %s %s" % (atlas, prefixo))
        imgs, fps = amostrar(recortar(imgs), fps)
        t = tira(imgs)
        rel = "vfx/%s_strip.png" % nome
        t.save(DESTINO / rel)
        arquivos[rel] = sha256((DESTINO / rel).read_bytes())
        catalogo["vfx"][nome] = {"fps": fps, "frames": len(imgs), "w": t.width // len(imgs), "h": t.height, "strip": rel,
                                  "fonte": "Dead Cells res.pak atlas %s: %s" % (atlas, prefixo), "uso": uso,
                                  "evidencia": EVIDENCIA}
        fontes[nome] = {"atlas": atlas, "quadros": prefixo}
    for nome, caminho in SONS.items():
        dados = pk.raw(caminho)
        rel = "sons/%s.ogg" % nome
        (DESTINO / rel).write_bytes(dados)
        arquivos[rel] = sha256(dados)
        catalogo["sons"][nome] = {"arquivo": rel, "fonte": "Dead Cells res.pak: %s" % caminho, "evidencia": EVIDENCIA}
        fontes["som:" + nome] = {"caminho": caminho}
    (DESTINO / "catalogo_subsolo.json").write_text(json.dumps(catalogo, indent=1, sort_keys=True, ensure_ascii=False) + "\n")
    arquivos["catalogo_subsolo.json"] = sha256((DESTINO / "catalogo_subsolo.json").read_bytes())
    prov = {
        "ferramenta": "tools/subsolo/extrair_vfx.py (atlas e sons do res.pak lidos pelo projeto; identidade do res.pak provada pelo REA)",
        "origem": str(PAK_PATH),
        "origem_sha256": "d675bb57e410038ee461ef909dc7370991b7e2b7f73b5398eee16b369c80624f",
        "evidencias": EVIDENCIAS,
        "fontes": fontes,
        "arquivos": dict(sorted(arquivos.items())),
    }
    (DESTINO / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")
    print("%d efeitos, %d sons" % (len(VFX), len(SONS)))


if __name__ == "__main__":
    main()
