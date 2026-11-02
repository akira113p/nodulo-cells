#!/usr/bin/env python3
"""Sons do subsolo e da passagem para o 3D (o final "alguém tem que ficar"):

  queda_energia.wav  - piscada de energia no corredor: zumbido elétrico, estalo do relé e as
                       luzes caindo e voltando
  apagao.wav         - o apagão na chegada ao subsolo: o disjuntor caindo, a turbina morrendo
                       e o gerador de emergência pegando, com as lâmpadas tiquetaqueando
  nucleo_chamado.wav - o Núcleo chamando (2,3 s): grave crescendo, pulsos como um coração
                       acelerando, um brilho agudo subindo e o vidro "ao contrário" puxando
                       para a quebra
  ruptura.wav        - a quebra do mundo 2D: estrondo grave, o vidro estilhaçando (sons de
                       vidro do GTA San Andreas, pak GENRL banco 32, os mesmos do pulo do CJ,
                       mais graves para ficar enorme), o ar passando com a câmera e os cacos
                       caindo longe

Sintetizado aqui, a não ser as amostras de vidro do GTA SA (uso acadêmico, CREDITOS.md).
Uso: <python com numpy> tools/synthesize_nucleo_audio.py [pasta_do_gta]
     (o Python do Blender tem numpy: ~/.local/opt/blender-5.2/5.2/python/bin/python3.13)
Saída: assets/audio/sacrificio/
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mix_cj_janela_audio as mix  # noqa: E402

mix.OUT = Path(__file__).resolve().parents[1] / "assets/audio/sacrificio"
R = mix.R
rng = np.random.default_rng(77)


def tone(freqs, seconds):
    """Soma de senos com a frequência (Hz) variando no tempo (arrays ou números)."""
    n = int(seconds * R)
    out = np.zeros(n)
    for f, amp in freqs:
        fr = np.broadcast_to(np.asarray(f, dtype=np.float64), (n,))
        out += np.sin(2 * np.pi * np.cumsum(fr) / R) * amp
    return out


def env(seconds, points):
    """Envelope linear por pontos [(t, valor), ...]."""
    t = np.arange(int(seconds * R)) / R
    xs, ys = zip(*points)
    return np.interp(t, xs, ys)


def noise(seconds):
    return rng.standard_normal(int(seconds * R))


def queda_energia():
    n = 0.75
    t = np.arange(int(n * R)) / R
    # zumbido da rede elétrica caindo de tom, com crepitação
    hum = tone([(120 - 50 * t, 0.5), (240 - 100 * t, 0.3), (360 - 150 * t, 0.2)], n)
    crackle = mix.highpass(noise(n), 2500) * (rng.random(len(t)) < 0.03) * 3.0
    buzz = (hum + crackle * 0.4) * env(n, [(0, 0), (0.01, 1), (0.35, 0.8), (0.55, 0.0), (0.75, 0)])
    # estalo do relé e as luzes voltando
    click = mix.highpass(noise(0.02), 1200) * np.linspace(1, 0, int(0.02 * R))
    whine = tone([(np.linspace(1100, 300, int(n * R)), 0.25)], n) * env(n, [(0, 0), (0.05, 0.6), (0.5, 0.0), (0.75, 0)])
    mix_ = np.zeros((2, int(1.4 * R)))
    mix.place(mix_, buzz, 0.0, -2.0)
    mix.place(mix_, whine, 0.0, -8.0, -0.2)
    mix.place(mix_, click, 0.0, -4.0, 0.3)
    mix.place(mix_, click, 0.62, -8.0, -0.3)
    wet = mix.convolve(mix_[0] + mix_[1], mix.reverb(1.0, 0.3, 3000, 21))[:, : mix_.shape[1]]
    mix.save("queda_energia.wav", mix_ + wet * 0.3, -3.0)


def apagao():
    total = 2.6
    mix_ = np.zeros((2, int(total * R)))
    # o disjuntor caindo: pancada grave
    t = np.arange(int(0.6 * R)) / R
    thunk = np.sin(2 * np.pi * (55 + 60 * np.exp(-t / 0.03)) * t) * np.exp(-t / 0.15)
    mix.place(mix_, thunk, 0.0, 0.0)
    mix.place(mix_, mix.lowpass(noise(0.08), 1800) * np.linspace(1, 0, int(0.08 * R)), 0.0, -6.0)
    # a turbina/ventilação morrendo (tom descendo, harmônicos)
    d = 1.3
    f = 1300 * np.exp(-np.arange(int(d * R)) / R / 0.45) + 60
    whine = tone([(f, 0.5), (f * 2.01, 0.2), (f * 0.5, 0.3)], d) * env(d, [(0, 0.9), (0.9, 0.4), (1.3, 0)])
    mix.place(mix_, whine, 0.02, -7.0, 0.15)
    # gerador de emergência pegando: tranco, ronco subindo e as lâmpadas tiquetaqueando
    g = 1.2
    gen = tone([(np.linspace(30, 60, int(g * R)), 0.6), (np.linspace(60, 120, int(g * R)), 0.3)], g) * env(g, [(0, 0), (0.2, 1), (1.2, 0.7)])
    mix.place(mix_, gen, 1.35, -6.0)
    mix.place(mix_, thunk[: int(0.3 * R)] * 0.6, 1.33, -6.0)
    for k, at in enumerate([1.55, 1.7, 1.78, 2.0, 2.06, 2.3]):
        tick = mix.highpass(noise(0.015), 3000) * np.linspace(1, 0, int(0.015 * R))
        mix.place(mix_, tick, at, -10.0 - k, (-1) ** k * 0.4)
    wet = mix.convolve(mix_[0] + mix_[1], mix.reverb(2.0, 0.6, 2200, 23))[:, : mix_.shape[1]]
    mix.save("apagao.wav", mix_ + wet * 0.35, -1.5)


def nucleo_chamado():
    n = 2.4
    t = np.arange(int(n * R)) / R
    rise = (t / n) ** 1.6
    # grave crescendo (ruído grave filtrado + sub)
    rumble = mix.lowpass(noise(n), 90 + 140 * rise) * (0.3 + 1.4 * rise)
    sub = np.sin(2 * np.pi * np.cumsum(32 + 18 * rise) / R) * (0.2 + 0.8 * rise)
    # pulsos como um coração que acelera
    beats = np.zeros(len(t))
    at = 0.15
    gap = 0.62
    while at < n - 0.1:
        for off, amp in ((0.0, 1.0), (0.16, 0.6)):
            s = int((at + off) * R)
            m = min(len(t) - s, int(0.25 * R))
            if m > 0:
                tt = np.arange(m) / R
                beats[s:s + m] += np.sin(2 * np.pi * 48 * tt) * np.exp(-tt / 0.07) * amp
        at += gap
        gap = max(0.2, gap * 0.78)
    # brilho agudo subindo (energia carregando) com tremolo
    sweep = 380 * 2 ** (2.6 * rise)
    shimmer = tone([(sweep, 0.4), (sweep * 1.5, 0.25), (sweep * 2.0, 0.15)], n)
    shimmer *= (0.5 + 0.5 * np.sin(2 * np.pi * (6 + 18 * rise) * t)) * rise ** 1.5
    # o vidro ao contrário puxando para a quebra (estouro do SA invertido no fim)
    glass = mix.sa("GENRL", 32, 71)[::-1].copy()
    mix_ = np.zeros((2, int((n + 0.3) * R)))
    mix.place(mix_, rumble, 0.0, -3.0)
    mix.place(mix_, sub, 0.0, -4.0)
    mix.place(mix_, beats, 0.0, -2.0)
    mix.place(mix_, shimmer, 0.0, -14.0, 0.2)
    mix.place(mix_, shimmer[::-1].copy() * rise[::-1], 0.0, -22.0, -0.3)
    mix.place(mix_, glass, n - len(glass) / R, -6.0)
    wet = mix.convolve(mix_[0] + mix_[1], mix.reverb(1.6, 0.5, 4000, 25))[:, : mix_.shape[1]]
    mix.save("nucleo_chamado.wav", mix_ + wet * 0.3, -1.0)


def ruptura():
    total = 4.2
    mix_ = np.zeros((2, int(total * R)))
    # estrondo grave
    t = np.arange(int(1.6 * R)) / R
    boom = np.sin(2 * np.pi * np.cumsum(28 + 70 * np.exp(-t / 0.08)) / R) * np.exp(-t / 0.55)
    boom = np.tanh(boom * 2.2) / np.tanh(2.2)
    mix.place(mix_, boom, 0.0, 0.0)
    mix.place(mix_, mix.lowpass(noise(0.4), 700) * np.exp(-np.arange(int(0.4 * R)) / R / 0.09), 0.0, -3.0)
    # o vidro estilhaçando, enorme (camadas do SA mais graves) e o estalo cristalino
    mix.place(mix_, mix.fade(mix.sa("GENRL", 32, 11)), 0.0, -2.0)
    mix.place(mix_, mix.fade(mix.resample(mix.sa("GENRL", 32, 71), 0.62)), 0.004, -1.0, -0.45)
    mix.place(mix_, mix.fade(mix.resample(mix.sa("GENRL", 32, 69), 0.7)), 0.02, -2.0, 0.45)
    mix.place(mix_, mix.fade(mix.resample(mix.sa("GENRL", 32, 70), 0.8)), 0.05, -3.0)
    mix.place(mix_, mix.fade(mix.sa("GENRL", 32, 71)), 0.012, -4.0, 0.1)
    # o ar passando com a câmera voando para dentro da sala
    w = 2.2
    tw = np.arange(int(w * R)) / R
    swell = np.sin(np.pi * np.clip(tw / w, 0, 1)) ** 1.5
    whoosh = mix.lowpass(noise(w), 300 + 2600 * swell) * swell
    mix.place(mix_, whoosh, 0.35, -5.0, -0.3)
    mix.place(mix_, whoosh[::-1].copy() * swell, 0.4, -9.0, 0.35)
    # cacos caindo longe, cada vez mais baixo
    at = 0.5
    for k, s in enumerate([5, 7, 9, 6, 53, 5, 68, 9, 7, 6]):
        x = mix.resample(mix.sa("GENRL", 32, s), rng.uniform(0.9, 1.3))
        mix.place(mix_, mix.fade(x), at, -12.0 - k * 1.6, rng.uniform(-0.9, 0.9))
        at += rng.uniform(0.12, 0.26)
    wet = mix.convolve(mix.highpass(mix_[0] + mix_[1], 200.0), mix.reverb(3.0, 0.9, 3800, 27))[:, : mix_.shape[1]]
    mix.save("ruptura.wav", mix_ + wet * 0.4, -0.8)


if __name__ == "__main__":
    queda_energia()
    apagao()
    nucleo_chamado()
    ruptura()
