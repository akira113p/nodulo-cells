# PLAN — cena dos glitches v2

Spec: o prompt mestre (seções 0–23) + `docs/superpowers/specs/2026-10-28-colisao-de-mundos-design.md`
(Parte 1). Mapa do projeto e beats existentes: `NOTES.md`. Decisões: `DECISIONS.md`.

## Arquitetura (Godot 4.7, GDScript)

Tudo novo em `scripts/glitch/`; dados em `assets/glitch/*.json`; um nó `GlitchManager` filho de
`game.gd`, criado só quando `GLITCH_V2` está ligado.

| Arquivo | Papel |
|---|---|
| `glitch_manager.gd` | núcleo: intensidade 0..1 com rampa, `request(id, opts)`, orçamento (teto 100), cooldown, grupos exclusivos, pesados, concorrência, tier, modo reduzido, RNG com seed, relógio próprio (glitchTime), `dispose()`; preenche o estado que os outros sistemas leem |
| `glitch_defs.gd` | catálogo de efeitos (id, grupo, pesado, custo, tier, i mínimo, cooldown, máx. simultâneos, flashes, reduzido, parâmetros, som pareado) — validado no carregamento |
| `glitch_math.gd` | funções puras: envelope, easings, trauma, curva de time scale, zoom amortecido, largura do rasgo, caminho do rasgo, sementes dos cacos, escada de intensidade |
| `glitch_safety.gd` | SafetyGovernor: anel de flashes (≤ 3/s), limites de shake/rotação/flash/área, valores do modo reduzido |
| `glitch_quality.gd` | QualityScaler: tiers 0–3 com histerese pelo tempo médio de quadro |
| `glitch_director.gd` | roteiro: atos ancorados nas fases do final, eventos com gatilho (fase+t, posição x, progresso), janelas aleatórias seedadas, teto de 0,3 durante falas, log de eventos |
| `glitch_post.gd` + `assets/shaders/glitch_master.gdshader` | camada de pós (BackBufferCopy + ColorRect) entre mundo e HUD; um shader com early-out: CRT, onda, tearing, pixelate, shockwave, RGB split, blocos, mistura de realidades por região, inversão local, scanlines, ruído, vinheta. Ligado só com efeito ativo |
| `glitch_rifts.gd` | rasgos: forma por deslocamento de ponto médio, largura `w(s,t)`, ciclo telegraph→tear→breathe→spit→collapse→scar, interior com mundos reais do catálogo REA (paralaxe), borda emissiva, pool de 8 |
| `glitch_mix.gd` | mistura de realidades: regiões (split, faixas, voronoi, círculos, interlace, xadrez, bleed) enviadas ao shader; perfis de realidade; zonas de física seguras; re-skin ao cruzar |
| `glitch_skyfall.gd` | chuva do céu: itens do catálogo REA + props do Dead Cells, sombra/retículo antes, física simples contra o chão, quiques, desintegração em pixels, classes de interação (dano zero), pool de 64 |
| `glitch_punch.gd` | o soco: Ganondorf (SSF2) "Warlock Punch" extraído via REA, beats B1–B18, rachaduras, cacos (Voronoi sobre o quadro congelado), shockwave, hitstop, câmera lenta, cicatrizes |
| `glitch_camera.gd` | CameraJuice: trauma², zoom punch amortecido, dutch, lookAt, hitstop/time scale; o `game.gd` soma o offset/rotação/zoom |
| `glitch_audio.gd` | efeitos no bus Master em tempo de execução (passa-baixa, lo-fi, delay/stutter, limitador), sons sintetizados (estática, chirps, sub) e reaproveitados (SSF2 via REA, vidro do CJ) |
| `glitch_ui.gd` | HUD de integridade, janelas de erro originais, tela azul original, FPS falso, conquistas, texto corrompido, tremor do HUD, debug vazando, aviso de efeitos intensos |
| `glitch_sprites.gd` | fantasmas, quadro errado, textura "MISSING", tiles infectados, T-pose/esticado, paleta, clones, scale pop |
| `glitch_world.gd` | gravidade (telegrafada), câmera travando, luz piscando, mundo inclinado, parallax, objetos atravessando parede (visual) |
| `glitch_particles.gd` | pools de GPUParticles2D (pixels, faíscas, poeira, brasas, confete, código) |
| `glitch_debug.gd` | painel, overlay (FPS, ms, intensidade, ato, efeitos, orçamento, tier, seed, contadores, últimos eventos, flashes/s) e teclas |

Ganchos mínimos em código existente: `game.gd` (criar o manager, somar câmera), `dc_sacrificio.gd`
(legenda corrompida, pisca de energia governada, despedida espera o soco), `player.gd`
(escala de gravidade e posição visual).

## Camadas (CanvasLayer)

mundo 0 → vinheta 2 → rótulos 4 → **rasgos/itens/partículas no mundo (z do mundo)** →
**pós do glitch 5** → HUD 6 (glitch leve próprio) → **UI do glitch 7** (janelas, integridade) →
tela do final 55 (legendas sempre limpas) → **quarta parede 56** (rachaduras, cacos, punho) → 3D 60.

## Tempo

realTime: QualityScaler, contagem de flashes, áudio. gameTime: física, itens, partículas de
gameplay (sofre hitstop e câmera lenta via `Engine.time_scale`). glitchTime: relógio próprio do
manager (tempo real, para no hitstop? não: segue), envelopes, diretor, shaders.

## Marcos

| Marco | Entrega | Gate |
|---|---|---|
| M0 | Fase 0: NOTES, DECISIONS, PLAN, baseline (vídeo + FPS), spikes | tag `glitch-baseline` |
| M1 | manager, defs, math, safety, quality, diretor mínimo, RNG, JSON, flag, debug, rgb_split/h_tear/scanlines | testes unitários verdes; teclas; FPS |
| M2 | shader mestre com os efeitos de tela P0, escada de intensidade | cada efeito isolado no painel; metrics.csv |
| M5 | rasgos v1 (slash e crack) com mundos REA | F7; evidência |
| M8 | o soco completo | F6; critérios 11.7 |
| M9 | roteiro completo A0–A6 | cena de ponta a ponta com seed fixa |
| M3 | sprite/UI/mundo P0 | evidência; sem softlock |
| M4 | áudio | sem estalos |
| M6 | mistura + zonas de física | F8 |
| M7 | chuva do céu | F9 |
| M10 | polimento VFX | checklist 12.5 |
| M11 | segurança e performance (FlashAnalyzer, reduzido, soak, fuzz) | relatórios |
| M12 | docs, capturas, MORNING_REPORT | seção 22 |

Ordem: fatia vertical primeiro (M1, M2, M5, M8, M9), depois M3, M4, M6, M7, depois M10–M12.

## Riscos e mitigação

- GPU integrada: shader mestre só com efeito ativo; efeitos caros em tier; rasgos/itens sem ler a tela.
- Arquivos com mudanças pendentes: ganchos pequenos; commit só do meu trecho.
- Jogador rápido: gatilhos por posição com eventos autocontidos; a despedida espera o soco.
- Clímax existente: o soco acontece antes da porta de aço; a despedida e o 3D não mudam.
- `Engine.time_scale`: só durante o soco; restaurado no `dispose()` e ao trocar de fase.

## Reuso

`shake_offset`/`camera_roll` do final, `ghost_trails` do jogador, `glass_burst` do `dc_fx`, sons do
final (`ruptura`, `queda_energia`, `apagao`), vidro do CJ, catálogo REA (itens, Pokémon, efeitos,
sons, fonte do HUD do SSF2, mundos), Ganondorf do SSF2 (dados de golpe do REA).
