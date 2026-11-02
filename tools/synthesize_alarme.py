#!/usr/bin/env python3
"""Alarme de falha crítica do Data Center (dois tons, laço de 2 s), sintetizado do zero.

Uso: python3 tools/synthesize_alarme.py  ->  assets/audio/sacrificio/alarme.wav
"""
import math
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets/audio/sacrificio/alarme.wav"
RATE = 22050


def tone(freq, dur, amp):
    n = int(dur * RATE)
    out = []
    for i in range(n):
        t = i / RATE
        env = min(1.0, i / (0.012 * RATE), (n - i) / (0.02 * RATE))
        vib = 1.0 + 0.004 * math.sin(2 * math.pi * 6.0 * t)
        ph = 2 * math.pi * freq * vib * t
        # quase quadrada (harmônicos ímpares), menos estridente que uma quadrada pura
        s = math.sin(ph) + math.sin(3 * ph) / 3.2 + math.sin(5 * ph) / 6.5 + math.sin(7 * ph) / 12.0
        out.append(s * amp * env)
    return out


def main():
    cycle = tone(740.0, 0.46, 0.2) + [0.0] * int(0.04 * RATE) + tone(554.0, 0.46, 0.2) + [0.0] * int(0.04 * RATE)
    samples = cycle * 2
    # passa-baixa de um polo para tirar o chiado
    y, k, filt = 0.0, 0.32, []
    for s in samples:
        y += k * (s - y)
        filt.append(y)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32000)) for v in filt))
    print("OK", OUT, len(filt), "amostras")


if __name__ == "__main__":
    main()
