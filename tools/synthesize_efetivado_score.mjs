// Port offline determinístico do score procedural observado em
// /home/samuel/Downloads/efetivado-cutscene/src/audio.js.
// Produz PCM próprio; não contém áudio do vídeo de referência.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const OUTPUT = path.join(ROOT, 'assets/audio/efetivado_score_original.wav');
const RATE = 44100;
const SOURCE_START = 2.7;
const DURATION = 143.8;
const FRAMES = Math.ceil(DURATION * RATE);

const CHORDS = [
  [2.7, [220, 261.6, 329.6, 493.9]],
  [12.0, [110, 164.8, 220, 246.9]],
  [29.0, [146.8, 220, 293.7, 349.2]],
  [48.3, [130.8, 196, 261.6, 329.6]],
  [59.0, [174.6, 261.6, 349.2, 440]],
  [77.0, [196, 293.7, 392, 493.9]],
  [96.5, [164.8, 246.9, 329.6, 415.3]],
  [114.4, [174.6, 220, 261.6, 349.2]],
  [131.0, [220, 277.2, 329.6, 440]],
];

const HITS = [
  [11.25, 'beep'], [42.95, 'big'], [57.0, 'tick'], [59.0, 'chime'],
  [89.6, 'mid'], [97.8, 'chime'], [99.3, 'chime'], [130.4, 'chime'], [131.0, 'big'],
];

const clamp = (value, low = 0, high = 1) => Math.min(high, Math.max(low, value));
const sr = (time, start, end) => {
  const x = clamp((time - start) / (end - start));
  return x * x * (3 - 2 * x);
};
const saw = (phase) => 2 * (phase - Math.floor(phase + 0.5));
const triangle = (phase) => 2 * Math.abs(2 * (phase - Math.floor(phase + 0.5))) - 1;

let noiseState = 0x19940324;
const noise = () => {
  noiseState = (Math.imul(noiseState, 1664525) + 1013904223) >>> 0;
  return noiseState / 0x80000000 - 1;
};

const left = new Float32Array(FRAMES);
const right = new Float32Array(FRAMES);
const dronePhase = [0, 0.17, 0.43];
const droneFreq = [55, 55.35, 82.4];
const padPhase = [0.05, 0.28, 0.51, 0.74];
const padPhase2 = [0.12, 0.36, 0.61, 0.87];
const shimmerPhase = [0.0, 0.31, 0.67];
const shimmerFreq = [1760, 2637, 3520];
let subPhase = 0;
let windFast = 0;
let windSlow = 0;
let chordIndex = 0;

for (let frame = 0; frame < FRAMES; frame++) {
  const time = frame / RATE;
  const vt = time + SOURCE_START;
  while (chordIndex + 1 < CHORDS.length && vt >= CHORDS[chordIndex + 1][0]) chordIndex++;
  const chord = CHORDS[chordIndex][1];
  const end = 1 - sr(vt, 145.5, 146.5);
  const storm = sr(vt, 12, 15.4) * (1 - sr(vt, 28.5, 30));
  const build = sr(vt, 29, 42.9) * (1 - sr(vt, 43, 47));
  const lit = sr(vt, 59, 62);
  const climb = sr(vt, 96.5, 131) * (1 - sr(vt, 131, 133));
  const tree = sr(vt, 131, 133);
  const stormGate = vt > 12 && vt < 30 ? 1 : 0;
  const whipGate = vt > 93 && vt < 96.5 ? 1 : 0;

  let drone = 0;
  for (let voice = 0; voice < droneFreq.length; voice++) {
    dronePhase[voice] = (dronePhase[voice] + droneFreq[voice] / RATE) % 1;
    drone += saw(dronePhase[voice]) * 0.25;
  }
  const droneLevel = end * (0.025 + 0.06 * storm + 0.10 * build + 0.03 * lit + 0.08 * climb + 0.02 * tree);

  subPhase = (subPhase + 36.7 / RATE) % 1;
  const subLevel = end * (0.12 * build + 0.12 * climb + 0.08 * tree);
  const sub = Math.sin(subPhase * Math.PI * 2) * subLevel;

  const white = noise();
  windFast += 0.10 * (white - windFast);
  windSlow += 0.012 * (white - windSlow);
  const windLevel = (0.06 + 0.26 * storm) * stormGate + 0.12 * whipGate;
  const wind = (windFast - windSlow) * windLevel;

  const padLevel = vt < 9.8 ? 0.06
    : vt < 12 ? 0.03
    : vt < 29 ? 0.02
    : vt < 48.3 ? 0.03 + 0.10 * build + 0.05 * (vt > 43 ? 1 : 0)
    : vt < 59 ? 0.025
    : 0.04 + 0.03 * lit + 0.06 * climb + 0.12 * tree;
  let pad = 0;
  for (let voice = 0; voice < 4; voice++) {
    padPhase[voice] = (padPhase[voice] + chord[voice] / RATE) % 1;
    padPhase2[voice] = (padPhase2[voice] + chord[voice] * 2.0008 / RATE) % 1;
    pad += triangle(padPhase[voice]) * 0.11 + Math.sin(padPhase2[voice] * Math.PI * 2) * 0.07;
  }

  const shimmerLevel = end * (0.01 * build + 0.006 * lit + 0.02 * tree + 0.01 * climb);
  let shimmer = 0;
  for (let voice = 0; voice < 3; voice++) {
    shimmerPhase[voice] = (shimmerPhase[voice] + shimmerFreq[voice] / RATE) % 1;
    shimmer += Math.sin(shimmerPhase[voice] * Math.PI * 2) * (0.11 + Math.sin(vt * (3 + shimmerFreq[voice] / 2000)) * 0.018);
  }

  const centered = drone * droneLevel + sub + pad * padLevel + shimmer * shimmerLevel;
  const fadeIn = sr(vt, 2.7, 3.15);
  left[frame] = (centered + wind * 0.82) * fadeIn;
  right[frame] = (centered + wind * 0.68) * fadeIn;
}

for (const [videoTime, kind] of HITS) {
  const start = Math.floor((videoTime - SOURCE_START) * RATE);
  const length = Math.floor((kind === 'beep' ? 0.22 : kind === 'tick' ? 1.1 : 3.1) * RATE);
  for (let offset = 0; offset < length && start + offset < FRAMES; offset++) {
    const t = offset / RATE;
    let hit = 0;
    if (kind === 'beep') {
      hit = (Math.sin(t * 1320 * Math.PI * 2) >= 0 ? 1 : -1) * 0.045 * Math.exp(-t * 26);
    } else if (kind === 'tick' || kind === 'chime') {
      const base = kind === 'tick' ? 660 : 1046.5;
      const amp = kind === 'tick' ? 0.035 : 0.075;
      hit = (Math.sin(t * base * Math.PI * 2) + Math.sin(t * base * 1.5 * Math.PI * 2) * 0.45 + Math.sin(t * base * 2 * Math.PI * 2) * 0.25) * amp * Math.exp(-t * (kind === 'tick' ? 7 : 1.7));
    } else {
      const big = kind === 'big';
      const startFrequency = big ? 90 : 70;
      const frequency = startFrequency * Math.pow(28 / startFrequency, clamp(t / 1.8));
      hit = Math.sin(t * frequency * Math.PI * 2) * (big ? 0.72 : 0.42) * Math.exp(-t * 1.7);
      hit += noise() * (big ? 0.24 : 0.14) * Math.exp(-t * 2.0);
    }
    left[start + offset] += hit;
    right[start + offset] += hit * 0.96;
  }
}

const delayA = Math.floor(RATE * 0.19);
const delayB = Math.floor(RATE * 0.37);
const delayC = Math.floor(RATE * 0.61);
const wav = Buffer.allocUnsafe(44 + FRAMES * 4);
wav.write('RIFF', 0);
wav.writeUInt32LE(36 + FRAMES * 4, 4);
wav.write('WAVEfmt ', 8);
wav.writeUInt32LE(16, 16);
wav.writeUInt16LE(1, 20);
wav.writeUInt16LE(2, 22);
wav.writeUInt32LE(RATE, 24);
wav.writeUInt32LE(RATE * 4, 28);
wav.writeUInt16LE(4, 32);
wav.writeUInt16LE(16, 34);
wav.write('data', 36);
wav.writeUInt32LE(FRAMES * 4, 40);

for (let frame = 0; frame < FRAMES; frame++) {
  const reverberatedLeft = left[frame]
    + (frame >= delayA ? right[frame - delayA] * 0.22 : 0)
    + (frame >= delayB ? left[frame - delayB] * 0.14 : 0)
    + (frame >= delayC ? right[frame - delayC] * 0.09 : 0);
  const reverberatedRight = right[frame]
    + (frame >= delayA ? left[frame - delayA] * 0.22 : 0)
    + (frame >= delayB ? right[frame - delayB] * 0.14 : 0)
    + (frame >= delayC ? left[frame - delayC] * 0.09 : 0);
  const sampleLeft = Math.tanh(reverberatedLeft * 1.35) * 0.82;
  const sampleRight = Math.tanh(reverberatedRight * 1.35) * 0.82;
  wav.writeInt16LE(Math.round(clamp(sampleLeft, -1, 1) * 32767), 44 + frame * 4);
  wav.writeInt16LE(Math.round(clamp(sampleRight, -1, 1) * 32767), 46 + frame * 4);
}

fs.mkdirSync(path.dirname(OUTPUT), { recursive: true });
fs.writeFileSync(OUTPUT, wav);
console.log(`EFETIVADO_SCORE_WAV=${OUTPUT}`);
console.log(`EFETIVADO_SCORE_SECONDS=${DURATION}`);
