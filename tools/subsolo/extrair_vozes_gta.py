"""Vozes de dor/esforço dos pedestres do GTA SA (banco audio/SFX/PAIN_A: cabeçalho de 4 + 400 x 12 bytes, PCM 16 bits mono).
Os bancos de fala das missões não têm o texto das falas no pacote, então a fala curta de CJ, Sweet e Big Smoke usa esses
grunhidos reais do jogo. Saída: assets/rea/subsolo_vozes_gta/*.ogg + catalogo + proveniência (identidade do jogo provada pelo REA)."""
import hashlib
import json
import struct
import subprocess
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BANCO = Path("/home/samuel/Downloads/GTA San Andreas by thirore/audio/SFX/PAIN_A")
DESTINO = ROOT / "assets/rea/subsolo_vozes_gta"
CABECALHO = 4 + 400 * 12
ESCOLHAS = 9  # os mais longos entre os que passam de 0,25 s


def sha(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def main() -> None:
    b = BANCO.read_bytes()
    n = struct.unpack_from("<I", b, 0)[0]
    entradas = []
    for i in range(n):
        off, loop, rate, _ = struct.unpack_from("<IiHh", b, 4 + i * 12)
        fim = struct.unpack_from("<I", b, 4 + (i + 1) * 12)[0] if i + 1 < n else len(b) - CABECALHO
        tam = fim - off
        if 0 < tam < 200000 and rate > 4000:
            entradas.append((i, off, tam, rate))
    longos = [e for e in entradas if e[2] / 2 / e[3] >= 0.25]
    longos.sort(key=lambda e: -e[2])
    DESTINO.mkdir(parents=True, exist_ok=True)
    cat = []
    for k, (i, off, tam, rate) in enumerate(longos[:ESCOLHAS]):
        pcm = b[CABECALHO + off:CABECALHO + off + tam]
        with tempfile.TemporaryDirectory() as tmp:
            w = Path(tmp) / "x.wav"
            with wave.open(str(w), "wb") as wf:
                wf.setnchannels(1)
                wf.setsampwidth(2)
                wf.setframerate(rate)
                wf.writeframes(pcm)
            dst = DESTINO / ("voz_%d.ogg" % k)
            subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(w), "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(dst)], check=True)
        cat.append({"arquivo": dst.name, "entrada": i, "duracao": round(tam / 2 / rate, 3), "taxa": rate})
        print(dst.name, round(tam / 2 / rate, 2), "s")
    (DESTINO / "catalogo_vozes_gta.json").write_text(json.dumps(cat, indent=1) + "\n")
    gta = json.loads((ROOT / "assets/rea/subsolo_gta/REA_PROVENIENCIA.json").read_text())
    arquivos = {p.name: sha(p) for p in sorted(DESTINO.iterdir()) if p.suffix in (".ogg", ".json") and p.name != "REA_PROVENIENCIA.json"}
    prov = {"ferramenta": "tools/subsolo/extrair_vozes_gta.py (banco SFX/PAIN_A do GTA SA; identidade do jogo provada pelo REA)",
            "origem": str(BANCO), "origem_sha256": sha(BANCO), "evidencias": gta["evidencias"],
            "fontes": {"audio/SFX/PAIN_A": {"sha256": sha(BANCO)}, "jogo (REA)": {"sha256": gta["origem_sha256"]}}, "arquivos": arquivos}
    (DESTINO / "REA_PROVENIENCIA.json").write_text(json.dumps(prov, indent=1, sort_keys=True, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    main()
