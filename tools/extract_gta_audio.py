#!/usr/bin/env python3
"""Passos originais do CJ, tirados dos bancos de som do GTA San Andreas do autor.

O áudio do SA fica em audio/SFX/<pak> (FEET, GENRL, PAIN_A...). audio/CONFIG/PakFiles.dat
lista os paks (52 bytes por nome) e BankLkup.dat descreve cada banco (12 bytes: índice do
pak, 3 bytes de enchimento, posição e tamanho). Cada banco começa com um cabeçalho de
4804 bytes: quantidade de sons (u16), enchimento (u16) e 400 entradas de 12 bytes
(posição do som no banco, ponto de laço, taxa de amostragem, folga). Depois vem PCM de
16 bits mono. O banco 0 do pak FEET é o passo em chão duro (9 variações).

Saída: assets/audio/gta_cameo/sa_step_<n>.wav
GTA San Andreas © Rockstar Games — uso acadêmico, sem fins lucrativos (CREDITOS.md).
Uso: python3 tools/extract_gta_audio.py [pasta_do_gta]
"""
import struct
import sys
import wave
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parents[1]
GTA = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(
    "/home/samuel/Documents/Codex/2026-10-25/cha/work/gta_sa_thirore_extracted")
OUT = PROJECT_ROOT / "assets/audio/gta_cameo"
HEADER = 4804


def banks():
    d = (GTA / "audio/CONFIG/PakFiles.dat").read_bytes()
    paks = [d[i:i + 52].split(b"\0")[0].decode() for i in range(0, len(d), 52)]
    lk = (GTA / "audio/CONFIG/BankLkup.dat").read_bytes()
    out = []
    for i in range(0, len(lk), 12):
        pak = lk[i]
        off, size = struct.unpack_from("<II", lk, i + 4)
        out.append((paks[pak], off, size))
    return out


def sounds(pak, off, size):
    with open(GTA / "audio/SFX" / pak, "rb") as f:
        f.seek(off)
        hdr = f.read(HEADER)
        n = struct.unpack_from("<H", hdr, 0)[0]
        ents = [struct.unpack_from("<IiHH", hdr, 4 + 12 * k) for k in range(n)]
        for k, (boff, _loop, rate, _head) in enumerate(ents):
            end = ents[k + 1][0] if k + 1 < n else size - HEADER
            f.seek(off + HEADER + boff)
            yield rate, f.read(max(0, end - boff))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    feet = [b for b in banks() if b[0] == "FEET"]
    count = 0
    for i, (rate, pcm) in enumerate(sounds(*feet[0])):
        with wave.open(str(OUT / f"sa_step_{i + 1}.wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(rate)
            w.writeframes(pcm)
        count += 1
    print("ok,", count, "passos em", OUT)


if __name__ == "__main__":
    main()
