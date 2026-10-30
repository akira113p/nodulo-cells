#!/usr/bin/env python3
"""Sons sintetizados da fusão de realidades (nada gravado de jogo): buzina de duas notas,
pneu cantando, motor acelerando, bloco caindo no lugar, bloco quebrando, fumacinha, o "pop"
de quando uma peça do GTA carrega, o rangido de alguém escorregando no vidro da tela e o
zumbido grave do vigia. Python puro (sem numpy), 44,1 kHz, mono, 16 bits.

    python3 tools/fusao/sintetizar_sons.py
"""
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/audio/fusao"
SR = 44100


def save(name: str, s: list, gain: float = 0.9) -> None:
    peak = max(1e-6, max(abs(v) for v in s))
    k = gain / peak
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v * k)) * 32767)) for v in s))
    print(f"{name}.wav {len(s) / SR:.2f}s")


def env(i: int, n: int, a: float, r: float) -> float:
    t = i / SR
    d = n / SR
    return min(1.0, t / max(a, 1e-4)) * min(1.0, (d - t) / max(r, 1e-4))


def lowpass(s: list, cut: float) -> list:
    a = 1.0 - math.exp(-2.0 * math.pi * cut / SR)
    y = 0.0
    out = []
    for v in s:
        y += a * (v - y)
        out.append(y)
    return out


def highpass(s: list, cut: float) -> list:
    lp = lowpass(s, cut)
    return [v - l for v, l in zip(s, lp)]


def bandpass(s: list, lo: float, hi: float) -> list:
    return lowpass(highpass(s, lo), hi)


def saw(ph: float) -> float:
    return 2.0 * (ph % 1.0) - 1.0


def buzina(rng) -> list:
    """Duas notas (terça menor) com o ronco de buzina de carro velho: dente de serra saturada."""
    out = []
    for dur, gap in ((0.24, 0.07), (0.5, 0.0)):
        n = int(dur * SR)
        ph1 = ph2 = 0.0
        for i in range(n):
            wob = 1.0 + 0.004 * math.sin(2 * math.pi * 6.0 * i / SR)
            ph1 += 392.0 * wob / SR
            ph2 += 466.0 * wob / SR
            v = saw(ph1) + 0.8 * saw(ph2)
            v = math.tanh(2.4 * v)
            out.append(v * env(i, n, 0.012, 0.04))
        out.extend([0.0] * int(gap * SR))
    return bandpass(out, 220.0, 3200.0)


def pneu(rng) -> list:
    """Pneu cantando na derrapagem: chiado em banda estreita que oscila, com um tom agudo."""
    n = int(1.25 * SR)
    noise = [rng.uniform(-1, 1) for _ in range(n)]
    out = []
    b1 = bandpass(noise, 1500.0, 2600.0)
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = 1180.0 + 140.0 * math.sin(2 * math.pi * 7.5 * t) + 90.0 * math.sin(2 * math.pi * 2.1 * t)
        ph += f / SR
        tone = math.sin(2 * math.pi * ph) * (0.55 + 0.45 * math.sin(2 * math.pi * 13.0 * t))
        out.append((0.9 * b1[i] * 3.0 + 0.45 * tone) * env(i, n, 0.03, 0.35))
    return out


def motor(rng) -> list:
    """V8 cansado acelerando: pulso grave que sobe de giro, com ronco filtrado."""
    n = int(1.6 * SR)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        rpm = 46.0 + 110.0 * (1.0 - math.exp(-t * 2.2))
        ph += rpm / SR
        pulse = 1.0 if (ph % 1.0) < 0.28 else -0.35
        v = 0.7 * pulse + 0.3 * saw(ph * 2.0) + rng.uniform(-0.35, 0.35)
        out.append(v * env(i, n, 0.05, 0.4))
    return lowpass(lowpass(out, 900.0), 1400.0)


def bloco_por(rng, k: int) -> list:
    """Bloco caindo no lugar: baque surdo curto e um estalo de terra."""
    n = int(0.16 * SR)
    out = []
    f0 = 120.0 + 25.0 * k
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += (f0 * (1.0 + 2.5 * math.exp(-t * 60.0))) / SR
        thump = math.sin(2 * math.pi * ph) * math.exp(-t * 32.0)
        grit = rng.uniform(-1, 1) * math.exp(-t * 55.0) * 0.6
        out.append(thump + grit)
    return lowpass(out, 2400.0)


def bloco_quebra(rng, k: int) -> list:
    """Bloco quebrando: rajadas de terra e pedrinha (vários estalos curtos)."""
    n = int(0.32 * SR)
    out = [0.0] * n
    for _ in range(9 + k * 2):
        at = int(rng.uniform(0.0, 0.18) * SR)
        ln = int(rng.uniform(0.015, 0.05) * SR)
        amp = rng.uniform(0.4, 1.0)
        for i in range(ln):
            if at + i < n:
                out[at + i] += rng.uniform(-1, 1) * amp * math.exp(-i / (ln * 0.3))
    return bandpass(out, 300.0, 4200.0)


def poof(rng) -> list:
    n = int(0.42 * SR)
    noise = [rng.uniform(-1, 1) * env(i, n, 0.01, 0.38) * math.exp(-i / SR * 6.0) for i in range(n)]
    return bandpass(noise, 400.0, 2200.0)


def carrega(rng) -> list:
    """O "pop" de uma peça entrando no mundo: um blip curto subindo, bem discreto."""
    n = int(0.11 * SR)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        ph += (520.0 + 2600.0 * t) / SR
        out.append(math.sin(2 * math.pi * ph) * env(i, n, 0.004, 0.06) * 0.8 + rng.uniform(-0.1, 0.1))
    return out


def rangido(rng) -> list:
    """Mão e cara escorregando no vidro: rangido de borracha com o tom tremendo."""
    n = int(1.1 * SR)
    out = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = 610.0 + 160.0 * math.sin(2 * math.pi * 3.3 * t) + rng.uniform(-30, 30)
        ph += f / SR
        stick = 0.5 + 0.5 * math.sin(2 * math.pi * 23.0 * t)
        v = (saw(ph) * 0.6 + math.sin(2 * math.pi * ph * 2.0) * 0.4) * stick
        out.append(v * env(i, n, 0.05, 0.25))
    return bandpass(out, 350.0, 3000.0)


def zumbido(rng) -> list:
    """Grave de presença do vigia: duas senoides graves batendo e um chiado distante."""
    n = int(3.0 * SR)
    out = []
    for i in range(n):
        t = i / SR
        v = math.sin(2 * math.pi * 55.0 * t) + 0.7 * math.sin(2 * math.pi * 57.3 * t) + 0.25 * math.sin(2 * math.pi * 110.0 * t)
        v += rng.uniform(-0.12, 0.12)
        out.append(v * env(i, n, 0.8, 1.2))
    return lowpass(out, 600.0)


# ------------------------------------------------------------------ ambientes em laço (6 s)
AMB_N = 6 * SR
AMB_XF = int(0.3 * SR)


def laco(s: list) -> list:
    """Laço sem emenda: a ponta final (0,3 s a mais) é misturada com o começo por crossfade."""
    n = AMB_N
    out = s[:n]
    for i in range(AMB_XF):
        k = i / AMB_XF
        out[i] = s[i] * k + s[n + i] * (1.0 - k)
    return out


def ruido(rng, n: int) -> list:
    return [rng.uniform(-1, 1) for _ in range(n)]


def amb_cidade(rng) -> list:
    n = AMB_N + AMB_XF
    base = lowpass(ruido(rng, n), 180.0)
    out = [v * 3.0 + 0.5 * math.sin(2 * math.pi * 48.0 * i / SR) for i, v in enumerate(base)]
    ph = 0.0
    for i in range(n):
        t = i / SR
        # sirene distante: uma varredura 600 -> 900 -> 600 Hz entre 1,5 s e 4,5 s
        if 1.5 <= t <= 4.5:
            u = (t - 1.5) / 3.0
            f = 600.0 + 300.0 * math.sin(math.pi * u)
            ph += f / SR
            out[i] += math.sin(2 * math.pi * ph) * math.sin(math.pi * u) ** 2 * 0.12
    return laco(out)


def amb_blocos(rng) -> list:
    n = AMB_N + AMB_XF
    vento = bandpass(ruido(rng, n), 300.0, 900.0)
    out = [v * (0.6 + 0.4 * math.sin(2 * math.pi * 0.5 * i / SR)) * 2.0 for i, v in enumerate(vento)]
    for t0 in (0.9, 2.1, 3.4, 4.8):  # pios curtos de passarinho
        f0 = rng.uniform(2200.0, 3200.0)
        m = int(0.09 * SR)
        ph = 0.0
        for j in range(m):
            ph += (f0 + 900.0 * j / m) / SR
            out[int(t0 * SR) + j] += math.sin(2 * math.pi * ph) * env(j, m, 0.01, 0.05) * 0.35
    return laco(out)


def amb_plateia(rng) -> list:
    n = AMB_N + AMB_XF
    out = [0.0] * n
    for lo, hi, am in ((300, 600, 4.3), (500, 900, 5.6), (800, 1200, 6.4), (1000, 1500, 4.9)):
        band = bandpass(ruido(rng, n), float(lo), float(hi))
        ph = rng.uniform(0, 6.28)
        for i in range(n):
            out[i] += band[i] * (0.55 + 0.45 * math.sin(2 * math.pi * am * i / SR + ph))
    return laco(out)


def main() -> None:
    rng = random.Random(1337)
    save("buzina", buzina(rng))
    save("pneu", pneu(rng), 0.7)
    save("motor", motor(rng), 0.8)
    for k in range(3):
        save(f"bloco_por_{k}", bloco_por(rng, k), 0.8)
        save(f"bloco_quebra_{k}", bloco_quebra(rng, k), 0.75)
    save("poof", poof(rng), 0.6)
    save("carrega", carrega(rng), 0.5)
    save("rangido", rangido(rng), 0.6)
    save("zumbido", zumbido(rng), 0.7)
    save("amb_cidade", amb_cidade(rng), 0.5)
    save("amb_blocos", amb_blocos(rng), 0.5)
    save("amb_plateia", amb_plateia(rng), 0.5)


if __name__ == "__main__":
    main()
