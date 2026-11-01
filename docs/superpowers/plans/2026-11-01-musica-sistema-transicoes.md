# Música, sistema, transições e exportação — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (inline). Steps use checkbox (`- [ ]`) syntax.

**Goal:** trilha por andar, menu/save/pausa/opções, transições entre universos e um executável exportado.

**Architecture:** nós e lógica pura em `scripts/sistema/` (testes headless), dados em JSON, ganchos mínimos no `game.gd` e no menu (patches em `docs/sistema/`).

**Tech Stack:** Godot 4.7.2 (GDScript), Python 3 (extração do `res.pak`), ffmpeg (medição).

**Spec:** `docs/superpowers/specs/2026-11-01-musica-sistema-transicoes-design.md`

## Global Constraints

- Assets de outros jogos só do arquivo original (proveniência com SHA-256). `game.gd` e o menu (`scripts/intro/`, sem rastreio) só recebem ganchos em patch; nunca commitar trechos soltos de `game.gd`.
- Suite verde (`tools/glitch/rodar_testes.sh`), flashes ≤ 3/s, estagiário só com a skin social.

## Review Focus

- Save corrompido ou de versão antiga: o jogo abre o menu sem "Continuar" e não trava.
- Pausa durante desafio, luta, notebook, elevador ou cena: não abre.
- Troca de andar rápida (admin/elevador): a música não empilha faixas.
- Volume 0 nas opções: silêncio de verdade; o valor persiste.

### Task 1: Extração das faixas e mapa por andar
Create `tools/extrair_dc_musica.py`, `assets/audio/dc_musica/*`, `assets/audio/dc_musica/REA_PROVENIENCIA.json`, `data/musica_andares.json`; Test `tests/test_dc_musica.py` (arquivos existem, são Ogg, proveniência confere, mapa só cita faixas existentes).
### Task 2: Buses e tocador de música
Create `scripts/sistema/barramentos.gd`, `scripts/sistema/musica.gd`; Test `tests/test_musica.gd` (buses criados uma vez, intro→loop, crossfade sem empilhar, ducking e passa-baixa voltam ao normal). Gancho: criar o nó e tocar a faixa do andar em `load_room`.
### Task 3: Save e opções (lógica pura)
Create `scripts/sistema/salvar.gd`, `scripts/sistema/opcoes.gd`; Test `tests/test_salvar.gd` (ida e volta, arquivo ausente/corrompido/versão errada, nenhum estado do final).
### Task 4: Pausa e painel de opções
Create `scripts/sistema/pausa.gd`; Test `tests/test_pausa.gd`. Gancho no `game.gd`.
### Task 5: Menu com Continuar/Opções, autosave e tutorial
Gancho no `intro_quarto.gd` (`MENU_ITEMS` dinâmico) e no `game.gd` (autosave, `continuar()`); `scripts/sistema/tutorial.gd`; Test `tests/test_continuar.gd`.
### Task 6: Troca de gênero, relógio do Dia 1 e célula voando
Create `scripts/sistema/transicao_genero.gd`, `scripts/sistema/relogio.gd`; Test `tests/test_transicao.gd`.
### Task 7: Abertura 3D→2D em mosaico e certificado em PNG
### Task 8: Exportação
Baixar os templates, `export_presets.cfg`, `build/`, `LEIAME_ENTREGA.md`.
### Task 9: Fechamento
Suite inteira, patches, LEIAME `docs/sistema/LEIAME.md`, vídeo, memória.
