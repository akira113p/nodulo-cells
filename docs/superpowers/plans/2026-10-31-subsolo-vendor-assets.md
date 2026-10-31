# Subsolo Vendor Assets Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Integrar ao Data Center os kits industriais e os fogos pixel-art aprovados, preservando a geometria e o gameplay existentes.

**Architecture:** Pacotes externos entram isolados em `assets/vendor/subsolo/` com recibos de origem, licença e SHA-256. Um normalizador reproduzível recorta, recolore e monta somente os sprites usados em `assets/sprites/subsolo/vendor/`; `subsolo_assets.gd` carrega o manifesto normalizado, enquanto `subsolo.gd` compõe arquitetura e `subsolo_vfx.gd` desenha a parede de fogo em camadas.

**Tech Stack:** Godot 4.7.2, GDScript, Python 3, Pillow, PNG, JSON.

**Spec:** `docs/superpowers/specs/2026-10-31-subsolo-visual-pass-design.md`

## Global Constraints

- Não alterar colisões, spawns, plataformas, saídas, checkpoints, puzzles ou dificuldade do Subsolo.
- Usar `TEXTURE_FILTER_NEAREST` e escala inteira para todos os sprites pixel-art.
- Não importar conteúdo sem licença e procedência explícitas.
- Preservar todas as alterações locais existentes fora dos arquivos listados neste plano.
- O pacote pago Super Pixel Laboratory só entra quando o usuário fornecer o arquivo adquirido; não simular nem redistribuir seu conteúdo.
- A parede de fogo continua usando `fuga.fogo_x(t)` como única fonte da posição de perigo.

## Review Focus

- Pacote ausente ou ZIP alterado deve falhar com diagnóstico de procedência, sem quebrar a inicialização do jogo.
- Texturas maiores que o limite da GPU devem ser divididas no atlas normalizado.
- A parede de fogo deve permanecer contínua em alturas de 720 e maiores sem criar um nó por chama.
- O modo de efeitos reduzidos deve remover distorção/partículas secundárias sem esconder a frente de perigo.
- A geometria de `data/subsolo_mapa.json` deve permanecer byte-equivalente nos campos de gameplay congelados.

---

### Task 1: Admitir e registrar os pacotes externos

**Files:**
- Create: `tests/test_subsolo_vendor_assets.py`
- Create: `assets/vendor/subsolo/industrial_punk/`
- Create: `assets/vendor/subsolo/0x72_industrial/`
- Create: `assets/vendor/subsolo/stealthix_fires/`
- Create: `assets/vendor/subsolo/devkidd_fire_v3/`
- Create: `assets/vendor/subsolo/ben_hickling_fire/`
- Create: `assets/vendor/subsolo/LOCK.json`

**Interfaces:**
- Produces: pacote fechado com `SOURCE.md`, `LICENSE.txt`, arquivos originais e hashes em `LOCK.json`.

- [ ] **Step 1: Write the failing vendor integrity test**
- [ ] **Step 2: Run `python3 -m unittest tests.test_subsolo_vendor_assets -v` and verify missing-package failure**
- [ ] **Step 3: Download only the official free package files and record license/provenance/hash receipts**
- [ ] **Step 4: Run the vendor test and verify all packages pass**
- [ ] **Step 5: Commit only vendor receipts, package files and the test**

### Task 2: Normalizar o kit aprovado para a escala do jogo

**Files:**
- Create: `tools/subsolo/build_vendor_assets.py`
- Create: `assets/sprites/subsolo/vendor/manifest.json`
- Create: `assets/sprites/subsolo/vendor/*.png`
- Modify: `tests/test_subsolo_vendor_assets.py`

**Interfaces:**
- Consumes: pacotes fechados da Task 1.
- Produces: `build(output_root: Path) -> dict` e manifesto com `path`, `w`, `h`, `frames`, `fps`, `source` e `role`.

- [ ] **Step 1: Write failing tests for deterministic output, palette/alpha limits and manifest schema**
- [ ] **Step 2: Run the tests and verify the normalizer is missing**
- [ ] **Step 3: Implement deterministic crop, palette lock, alpha hardening and atlas output**
- [ ] **Step 4: Run focused and full Python suites**
- [ ] **Step 5: Commit the normalizer and normalized outputs**

### Task 3: Compor chão, plataformas e profundidade por área

**Files:**
- Create: `scripts/subsolo/subsolo_assets.gd`
- Create: `tests/test_subsolo_visual_assets.gd`
- Modify: `scripts/subsolo/subsolo.gd`
- Modify: `data/subsolo_mapa.json` (visual metadata only)

**Interfaces:**
- Consumes: `SubsoloAssets.texture(id: String) -> Texture2D`, `SubsoloAssets.entry(id: String) -> Dictionary`.
- Produces: compositor visual por área sem alterar `game.active_platforms`.

- [ ] **Step 1: Write failing Godot tests for manifest loading, area identity and frozen gameplay fields**
- [ ] **Step 2: Run the focused Godot tests and verify failure**
- [ ] **Step 3: Implement the loader and layered renderer using the normalized assets**
- [ ] **Step 4: Run all `test_subsolo_*` checks and capture all seven areas**
- [ ] **Step 5: Commit the visual compositor and metadata**

### Task 4: Substituir a parede de fogo por composição animada

**Files:**
- Modify: `scripts/subsolo/subsolo_vfx.gd`
- Modify: `scripts/subsolo/subsolo.gd`
- Modify: `tests/test_subsolo_vfx.gd`
- Create: `tests/test_subsolo_fire_wall.gd`

**Interfaces:**
- Produces: `parede_fogo(x: float, altura: float, tempo: float) -> void` e `definir_parede_fogo(ativa: bool, x: float, altura: float) -> void` sem alterar a API de dano de `Fuga`.

- [ ] **Step 1: Write failing tests for continuity, deterministic phases, reduced mode and unchanged hazard position**
- [ ] **Step 2: Run the tests and verify the layered wall API is missing**
- [ ] **Step 3: Implement layered flames, smoke, embers, local glow and scorched wake with shared atlases**
- [ ] **Step 4: Remove the old orange rectangles and 0.12-second random flame spawning**
- [ ] **Step 5: Run all Subsolo tests and commit**

### Task 5: Importar, capturar e validar a versão jogável

**Files:**
- Modify: `tools/subsolo/fotos_areas.gd`
- Create: `artifacts/subsolo_visual_pass/`
- Modify: `CREDITOS.md`

**Interfaces:**
- Consumes: compositor e parede de fogo das Tasks 3–4.
- Produces: folha de contato antes/depois, logs de importação e resultados dos testes.

- [ ] **Step 1: Run Project Doctor and the Godot 4.7.2 import**
- [ ] **Step 2: Run every `test_subsolo_*` test and the full Python suite**
- [ ] **Step 3: Capture all seven areas and inspect filtering, seams, readability and fire motion**
- [ ] **Step 4: Record credits and remaining paid-package slot**
- [ ] **Step 5: Commit verification artifacts and perform whole-branch review**
