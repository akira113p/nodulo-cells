#!/usr/bin/env python3
"""Música e efeitos da Central de Chamados, sintetizados do zero com numpy (nenhuma amostra, nenhum trecho de outra obra), criação própria, CC0.

Trilha: Fá lídio, compasso 6/8, 96 BPM (colcheia = 0,208 s), 24 compassos = 30 s em laço sem emenda. O motivo é "hexagonal": seis notas,
uma por lado do hexágono (a Célula), F A C B G E, tocado por um sino FM no 1º compasso de cada frase de 4 compassos e devolvido ao
contrário (E G B C A F) por um pulso de 12,5% no 3º. Três camadas do mesmo tamanho: base (baixo triangular, pad, sino e pulso),
arp (arpejo em pulso de 25%) e perc (bumbo, caixa e chimbal de ruído); o jogo liga arp e perc conforme a tensão do problema.
Saída: assets/audio/conflito/tema_{base,arp,perc}.ogg (ffmpeg, libvorbis) e dez efeitos .wav mono de 44,1 kHz.
Uso: python3 tools/audio/gerar_conflito_audio.py"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/audio/conflito"
SR = 44100
RNG = np.random.default_rng(7)

BPM = 96.0
COLCHEIA = 60.0 / BPM / 3.0 * 1.0  # colcheia de 6/8 (a semínima pontuada vale 3 colcheias e marca 96 por minuto)
COMPASSO = COLCHEIA * 6
FRASES = 6  # 6 frases de 4 compassos = 24 compassos
F0 = 174.614  # Fá3


def nota(semitons):
    return F0 * 2.0 ** (semitons / 12.0)


# escala de Fá lídio em semitons a partir do Fá: F G A B C D E
LIDIO = [0, 2, 4, 6, 7, 9, 11]
MOTIVO = [0, 4, 7, 6, 2, 11]  # F A C B G E
# acordes (raiz, terça, quinta) em semitons a partir do Fá, uma progressão de 8 compassos
ACORDES = [(0, 4, 7), (2, 6, 9), (4, 7, 11), (0, 4, 7), (9, 12, 16), (2, 6, 9), (7, 11, 14), (0, 4, 7)]


def t_(n):
    return np.arange(n) / SR


def env_ar(n, a, r):
    t = t_(n)
    d = n / SR
    return np.minimum(1.0, t / max(a, 1e-4)) * np.minimum(1.0, (d - t) / max(r, 1e-4))


def pulso(f, dur, duty=0.25, vol=0.3, a=0.004, r=0.04):
    n = int(dur * SR)
    fase = (t_(n) * f) % 1.0
    return np.where(fase < duty, 1.0, -1.0) * vol * env_ar(n, a, r)


def triangulo(f, dur, vol=0.4, a=0.005, r=0.05):
    n = int(dur * SR)
    fase = (t_(n) * f) % 1.0
    return (4 * np.abs(fase - 0.5) - 1.0) * vol * env_ar(n, a, r)


def sino(f, dur, vol=0.3, indice=2.5):
    n = int(dur * SR)
    t = t_(n)
    mod = np.sin(2 * np.pi * f * 2.0 * t) * indice * np.exp(-t * 4.0)
    return np.sin(2 * np.pi * f * t + mod) * np.exp(-t * (3.0 / max(dur, 0.1))) * vol * env_ar(n, 0.002, 0.03)


def ruido(dur, vol=0.3, decay=40.0, passa_alta=False):
    n = int(dur * SR)
    x = RNG.uniform(-1, 1, n)
    if passa_alta:
        x = np.concatenate([[0.0], np.diff(x)]) * 0.6
    return x * np.exp(-t_(n) * decay) * vol


def bumbo(dur=0.16, vol=0.55):
    n = int(dur * SR)
    t = t_(n)
    freq = 110 * np.exp(-t * 24) + 42
    return np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-t * 18) * vol


class Faixa:
    def __init__(self, total):
        self.total = int(total * SR)
        self.x = np.zeros(self.total + 2 * SR)

    def add(self, t, sinal):
        i = int(round(t * SR))
        self.x[i:i + len(sinal)] += sinal[: len(self.x) - i]

    def laco(self):
        y = self.x[: self.total].copy()
        sobra = self.x[self.total:]
        y[: len(sobra)] += sobra[: self.total]  # a cauda do fim volta para o começo: laço sem emenda
        return y


def tema():
    total = FRASES * 4 * COMPASSO
    base, arp, perc = Faixa(total), Faixa(total), Faixa(total)
    for c in range(FRASES * 4):
        t0 = c * COMPASSO
        r, terca, quinta = ACORDES[c % 8]
        fr = c % 4
        # baixo: raiz nas colcheias 0 e 3, quinta na 2 e 5
        for e, semi in ((0, r - 12), (2, quinta - 12), (3, r - 12), (5, quinta - 12)):
            base.add(t0 + e * COLCHEIA, triangulo(nota(semi), COLCHEIA * 1.6, 0.34))
        # pad: acorde longo e suave
        for semi in (r, terca, quinta):
            base.add(t0, triangulo(nota(semi), COMPASSO * 1.05, 0.07, a=0.12, r=0.3))
        # motivo no 1º compasso da frase (sino) e retrógrado no 3º (pulso 12,5%)
        if fr == 0:
            for i, semi in enumerate(MOTIVO):
                base.add(t0 + i * COLCHEIA, sino(nota(semi + 12), COLCHEIA * 3.0, 0.22))
        if fr == 2:
            for i, semi in enumerate(reversed(MOTIVO)):
                base.add(t0 + i * COLCHEIA, pulso(nota(semi + 12), COLCHEIA * 0.9, 0.125, 0.12))
        # arpejo: raiz, terça, quinta, terça, oitava, quinta
        for e, semi in enumerate((r, terca, quinta, terca, r + 12, quinta)):
            arp.add(t0 + e * COLCHEIA, pulso(nota(semi + 12), COLCHEIA * 0.85, 0.25, 0.13, 0.003, 0.05))
        # percussão
        perc.add(t0, bumbo())
        perc.add(t0 + 3 * COLCHEIA, ruido(0.12, 0.30, 26.0))
        for e in range(6):
            perc.add(t0 + e * COLCHEIA, ruido(0.04, 0.16 if e % 3 else 0.22, 90.0, True))
    return [f.laco() for f in (base, arp, perc)]


def salvar_wav(caminho, x, ganho=0.9, pico=None):
    pico = pico if pico else max(1e-6, float(np.max(np.abs(x))))
    y = np.clip(x / pico * ganho, -1.0, 1.0)
    with wave.open(str(caminho), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((y * 32767).astype("<i2").tobytes())


def efeitos():
    s = {}
    s["escolher"] = pulso(880, 0.07, 0.125, 0.5, 0.002, 0.03)
    s["confirmar"] = np.concatenate([pulso(660, 0.07, 0.25, 0.5), pulso(990, 0.1, 0.25, 0.5, r=0.06)])
    n = int(0.28 * SR)
    t = t_(n)
    fq = 240 * np.exp(-t * 3.0) + 90
    s["erro"] = np.where((np.cumsum(fq) / SR) % 1.0 < 0.25, 1.0, -1.0) * 0.5 * env_ar(n, 0.003, 0.08)
    arp = [nota(m + 24) for m in (0, 4, 7, 11)]
    z = np.zeros(int(0.4 * SR))
    for i, f in enumerate(arp):
        p = sino(f, 0.18, 0.5)
        z[int(i * 0.06 * SR): int(i * 0.06 * SR) + len(p)] += p
    s["pista"] = z
    n = int(0.2 * SR)
    t = t_(n)
    s["hit"] = ruido(0.2, 0.7, 22.0) + np.sin(2 * np.pi * np.cumsum(140 * np.exp(-t * 14) + 50) / SR) * np.exp(-t * 12) * 0.8
    tick = pulso(1300, 0.03, 0.5, 0.45, 0.001, 0.02)
    z = np.zeros(int(0.2 * SR))
    z[: len(tick)] += tick
    z[int(0.12 * SR): int(0.12 * SR) + len(tick)] += tick * 0.8
    s["aviso"] = z
    n = int(0.22 * SR)
    t = t_(n)
    s["tensao"] = np.sin(2 * np.pi * np.cumsum(300 + 160 * (t / 0.22)) / SR) * env_ar(n, 0.01, 0.08) * 0.5
    s["texto"] = pulso(520, 0.035, 0.125, 0.5, 0.001, 0.015)
    z = np.zeros(int(1.8 * SR))
    for i, (semi, dur) in enumerate(((0, 0.18), (4, 0.18), (7, 0.18), (12, 0.8))):
        a_, b_ = sino(nota(semi + 12), dur + 0.2, 0.5), triangulo(nota(semi), dur + 0.1, 0.3)
        p = np.zeros(max(len(a_), len(b_)))
        p[: len(a_)] += a_
        p[: len(b_)] += b_
        z[int(i * 0.17 * SR): int(i * 0.17 * SR) + len(p)] += p
    s["resolvido"] = z
    z = np.zeros(int(1.6 * SR))
    for i, semi in enumerate((9, 4, 2, -3)):
        p = triangulo(nota(semi), 0.5, 0.5, a=0.02, r=0.3)
        z[int(i * 0.24 * SR): int(i * 0.24 * SR) + len(p)] += p
    s["esgotado"] = z
    return s


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    camadas = tema()
    pico = max(float(np.max(np.abs(c))) for c in camadas)
    with tempfile.TemporaryDirectory() as tmp:
        for nome, c in zip(("base", "arp", "perc"), camadas):
            wav = Path(tmp) / f"{nome}.wav"
            salvar_wav(wav, c, 0.8, pico)  # o mesmo ganho nas três: o equilíbrio entre camadas se mantém
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", "-q:a", "4", "-ac", "1", str(OUT / f"tema_{nome}.ogg")], check=True)
            print(f"tema_{nome}.ogg {len(c) / SR:.2f}s")
    for nome, x in efeitos().items():
        salvar_wav(OUT / f"{nome}.wav", x, 0.9)
        print(f"{nome}.wav {len(x) / SR:.2f}s")


if __name__ == "__main__":
    main()
