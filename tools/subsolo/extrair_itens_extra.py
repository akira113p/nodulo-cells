"""Itens do SSF2 que caem das rachaduras da realidade (Smash Ball, cogumelo, estrela, Pokébola, casco...) e o anel do Sonic,
renderizados dos próprios SWFs (identidade do .tar provada pelo REA). Saída: assets/rea/subsolo_itens."""
import hashlib
import json
import sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI.parent / "ssf2"))
import extract_ssf2 as X  # noqa: E402
import rea_ssf2 as R  # noqa: E402
import swf as S  # noqa: E402

ROOT = X.ROOT
DESTINO = ROOT / "assets/rea/subsolo_itens"
ITENS = ["smashball", "supermushroom", "starman", "pokeball", "fireFlower", "greenShell", "redShell", "maximumtomato", "heartContainer", "homerunbat", "explodingtag", "blastbox", "smartbomb", "freezie", "fan", "starrod", "mrsaturn", "masterball", "motionSensorBomb", "assistTrophy", "pitfall", "dekuNut"]


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def salvar(frames, nome: str, cat: dict) -> None:
    from PIL import Image
    n = len(frames)
    w, h = frames[0].size
    tira = Image.new("RGBA", (w * n, h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        tira.paste(f, (i * w, 0))
    DESTINO.mkdir(parents=True, exist_ok=True)
    tira.save(DESTINO / ("%s.png" % nome), optimize=True)
    cat[nome] = {"arquivo": "%s.png" % nome, "frames": n, "fps": 15.0, "w": w, "h": h}
    print(nome, n, w, h)


def main() -> None:
    cat = {}
    with R.abrir_tar() as tar:
        w, _ = R.carregar(tar, "itens")
        for nome in ITENS:
            try:
                fr = R.renderizar_simbolo(w, nome)[:24]
                if nome not in ("smashball", "homerunbat"):
                    fr = [f.crop((0, 9, f.width, f.height)) for f in fr]  # tira o marcador cinza de "pendurar" do quadro
                salvar(fr, nome, cat)
            except Exception as e:  # noqa: BLE001
                print("falhou", nome, e)
    (DESTINO / "catalogo_itens.json").write_text(json.dumps(cat, indent=1) + "\n")
    ssf = json.loads((ROOT / "assets/rea/ssf2/REA_PROVENIENCIA.json").read_text())
    arquivos = {str(p.relative_to(DESTINO)): sha(p) for p in sorted(DESTINO.rglob("*")) if p.is_file() and p.suffix in (".png", ".json") and p.name != "REA_PROVENIENCIA.json"}
    prov = {"ferramenta": "tools/subsolo/extrair_itens_extra.py (símbolos do DAT231 e do DAT35 do SSF2 via tools/ssf2/rea_ssf2.py; identidade do .tar provada pelo REA)",
            "origem": str(X.TAR_DEFAULT), "origem_sha256": ssf["origem_sha256"], "evidencias": ssf["evidencias"],
            "fontes": {"SSF2BetaLinux.v1.4.0.1.tar": {"sha256": ssf["origem_sha256"]}}, "arquivos": arquivos}
    (DESTINO / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
