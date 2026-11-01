"""Vozes reais do ULTRAKILL (sounds.bundle, AudioClips lidos com UnityPy; identidade dos bundles provada pelo REA):
Gabriel (provocações), Minos Prime ("Judgement") e a voz robótica usada para o V2. Saída: assets/rea/subsolo_vozes_ultrakill."""
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

import UnityPy

ROOT = Path(__file__).resolve().parents[2]
BASE = Path("/home/samuel/Downloads/ULTRAKILL-SteamRIP.com/ULTRAKILL/ULTRAKILL_Data/StreamingAssets/aa/StandaloneWindows64")
BUNDLE = BASE / "assets_assets_assets/sounds.bundle"
DESTINO = ROOT / "assets/rea/subsolo_vozes_ultrakill"
CLIPES = {
    "gabriel": ["gab_Taunt1", "gab_Taunt4", "gab2nd_TauntAngry1"],
    "minos_prime": ["mp_judgement", "mp_judgement2"],
    "v2": ["SW003_Robot_Voices_Creature_36_Robot_Speaking_Talking_Gibberish_Babbling_Medium_Register_Cute_Constant_Pitch",
           "SW003_Robot_Voices_Creature_24_Robot_Speaking_Talking_Gibberish_Babbling_Low_Register_Constant_Pitch"],
}


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def main() -> None:
    env = UnityPy.load(str(BUNDLE))
    clipes = {}
    for o in env.objects:
        if o.type.name == "AudioClip":
            c = o.read()
            clipes[c.m_Name] = c
    DESTINO.mkdir(parents=True, exist_ok=True)
    cat = {}
    for pid, nomes in CLIPES.items():
        cat[pid] = []
        for i, nome in enumerate(nomes):
            c = clipes[nome]
            amostras = c.samples  # {nome.wav: bytes}
            wav = next(iter(amostras.values()))
            with tempfile.TemporaryDirectory() as tmp:
                w = Path(tmp) / "x.wav"
                w.write_bytes(wav)
                dst = DESTINO / pid / ("%d.ogg" % i)
                dst.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(w), "-t", "3", "-ac", "1", "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(dst)], check=True)
            cat[pid].append({"arquivo": "%s/%d.ogg" % (pid, i), "clipe": nome})
            print(pid, i, nome[:40])
    (DESTINO / "catalogo_vozes_ultrakill.json").write_text(json.dumps(cat, indent=1) + "\n")
    uk = json.loads((ROOT / "assets/rea/subsolo_ultrakill/REA_PROVENIENCIA.json").read_text())
    arquivos = {str(p.relative_to(DESTINO)): sha(p) for p in sorted(DESTINO.rglob("*")) if p.is_file() and p.suffix in (".ogg", ".json") and p.name != "REA_PROVENIENCIA.json"}
    prov = {"ferramenta": "tools/subsolo/extrair_vozes_ultrakill.py (AudioClips do sounds.bundle com UnityPy; identidade dos bundles provada pelo REA)",
            "origem": str(BASE), "origem_sha256": uk["origem_sha256"], "evidencias": uk["evidencias"],
            "fontes": {"sounds.bundle": {"sha256": sha(BUNDLE)}}, "arquivos": arquivos}
    (DESTINO / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
