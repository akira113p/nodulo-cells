# NOTES — Cena dos glitches (v2)

Pedido (2026-10-28, noite): evoluir a cena onde os glitches começam, sem reescrever. Arco de
intensidade, catálogo de glitches, rasgos de realidade, mistura de realidades, coisas caindo
do céu, personagem do Super Smash Flash 2 socando a tela (animação real, via REA), GlitchManager
central, segurança (≤ 3 flashes/s, "Reduzir efeitos"), 60 FPS, seed fixa, teclas de debug.
Detalhes do pedido: prompt mestre (seções 0–23). Decisões: `DECISIONS.md`. Plano:
`docs/glitch/PLAN.md`. Relatório da manhã: `MORNING_REPORT.md`.

## MAPA DO PROJETO (Fase 0)

**Q1 Stack.** Godot 4.7.2 (GDScript), renderer padrão (Forward+/Vulkan), janela 1280×720,
stretch `canvas_items`. Rodar: `./jogar.sh` ou
`"$GODOT" --path .` (GODOT = `/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64`).
Testes: `tests/test_*.gd` (`extends SceneTree`, `--headless --script`) e `python3 -m unittest` para
as ferramentas. Sem lint configurado.

**Q2 Ciclo da cena.** A cena dos glitches é o final "alguém tem que ficar":
`scripts/world/dc_sacrificio.gd` (Node2D filho de `game.gd`). Fases (`phase`):
`alarme` (Diretoria/`gabinete`, cinemática travada, 21,6 s) → `descer` (jogador anda até o
elevador, x=170) → elevador (`dc_elevator.gd`, ~2,5 s de viagem) → `corredor` (Data Center,
x 170→2155, apagão na chegada, racks em faísca, quedas de energia, Mestre Forja em x>730) →
`despedida` (cinemática; o Núcleo chama em 17,6 s, falhas de dimensão, quebra em 19,9 s) →
`corte` (cena 3D `efetivado_cutscene.gd`, cacos do último quadro) → `epilogo` → `fim`.
Começa em `start_alarm()` (vitória no Centro de Operações, ou tecla L). Cada fase tem `t`
(segundos) e uma lista `_beats` de [tempo, Callable]. Duração real medida num percurso rápido:
54,8 s até o corte (alarme 21,5 · descer 3,1 · elevador 2,3 · corredor 6,9 · despedida 20,0).

**Q3 Efeitos que já existem.**
- `dc_sacrificio.gd`: `shake`/`shake_offset`/`camera_roll` (seno 47/39 Hz), `flash` (tela inteira,
  cor), `fade`, `letterbox`, `blackout` + `power_dim()` (apagão e piscadas), `_dip` (queda de
  energia), faíscas dos racks (`_sparks`), `FLICKERS` (falhas de dimensão), vinheta vermelha do
  alarme, legendas, `_cut_to_3d()` (lê o quadro da tela uma vez e vira vidro 3D). → reaproveitar e
  estender; os valores passam pelo GlitchManager.
- `dc_fx.gd`: `shake()`, `burst()`, `glass_burst()` (cacos de vidro 2D da vitrine do CJ),
  `_glass_time_scale()`, `emote()`, partículas do Dead Cells (`spawn`). → reaproveitar.
- `dc_overlay.gd`: vinheta só nas bordas (camada 2) — comentário: uma passada de tela inteira
  custava ~6 FPS na GPU integrada. HUD na camada 6.
- `player.gd`: `ghost_trails` + `_spawn_ghost()` (cópias fantasma do sprite). → base do sprite_ghost.
- `gta_glass_shards_3d.gd`, `efetivado_shards.gd`, shaders `efetivado_post`, `gta_glass_shard`
  (3D; não usados na cena 2D).
- Não existe nada chamado glitch, nem pós-processamento de tela, nem time scale global.

**Q4 Render.** Canvas 2D com camadas: mundo (camada 0, Camera2D de `game.gd`), vinheta (2),
rótulos (4), HUD (6), batalha Pokémon (50), tela do final (55: vinheta do alarme, apagão,
letterbox, legendas, fade, flash), cena 3D (60). No Data Center um SubViewport 3D (a antessala)
é desenhado ao vivo atrás dos sprites. Pós de tela: dá para usar `hint_screen_texture`
(BackBufferCopy + ColorRect com shader), mas custa uma cópia da tela por quadro.

**Q5 Tempo.** Passo variável (`_process`), física manual no `player.gd` (gravidade 1250 px/s²).
Sem time scale global, sem hitstop, sem pausa (não há menu de pausa).

**Q6 Animações de soco/ataque.** Do jogo "real": skins do Dead Cells do estagiário (golpes do
combate novo em `scripts/combat/*`, pendentes de outra sessão). Personagens do SSF2 no projeto
(`assets/sprites/ssf2/*`): Link, Zelda, Ganondorf, Meta Knight, Pit, Game & Watch, Pac-Man,
Rayman — só `npc_idle` e `npc_talk` (nenhum soco). Os clipes de ataque existem dentro do próprio
SSF2 (DAT de cada personagem, lidos pelo pipeline REA de `tools/ssf2/`).

**Q7 Universos já no projeto.** Dead Cells (todo o andar: `assets/sprites/dc_office`, sons,
fundos dos biomas); SSF2 (8 personagens + itens, Pokémon, efeitos, sons, fonte do HUD e fundos
via REA em `assets/rea/ssf2`); Minecraft (Steve, aldeão, Creeper, panorama, itens via REA);
GTA SA (CJ 3D, efeitos `assets/sprites/gta_fx`, telas de carregamento via REA). Lista do que
pode ser usado: `assets/rea/catalogo.json`.

**Q8 Áudio.** Só o bus Master (sem `default_bus_layout.tres`). `dc_sfx.gd` (pool de
AudioStreamPlayer, `play(nome)`, vozes), `dc_sacrificio.gd` (música, alarme, sfx próprios em
`assets/audio/sacrificio/`). Efeitos de bus do Godot disponíveis (LowPass, Distortion lo-fi,
Delay, PitchShift, HardLimiter).

**Q9 HUD e teclas.** HUD em `dc_overlay.gd` (camada 6); legendas do final na camada 55.
Teclas em uso: A/D/←/→/S/↓, Espaço/Enter (pulo), Shift/K (rolar), C (mergulho), E (interagir),
X/Z/Q/R e mouse (combate), B (batalha Pokémon), L (final), F5 (recarregar), J (CJ), T (skin),
1/2/3 (desafio), Esc (pular cena), W/↑/↓ (elevador).

**Q10 Opções.** Não existe menu de opções nem persistência (`user://` não é usado).

**Q11 Física.** `player.gd`: `velocity.y += gravity * delta`; gravidade configurável
(`gravity`); chão em `ground_y` (570). Sem camadas de colisão (física manual).

**Q12 Perf atual (UHD 620, 1280×720, vsync).** alarme 59,9 FPS (p1 51) · descer 59,8 (p1 55) ·
elevador 43,7 (pico de 139 ms ao montar o 3D) · corredor 51,4 (p1 31) · despedida 55,1 (p1 36) ·
total 55,9 (p1 32). `docs/glitch/metrics.csv`.

**Q13 Testes.** 17 testes Godot (`tests/test_*.gd`) + Python (`tests/test_rea_*.py`). Todos
verdes no início (2026-10-28).

**Q14 Assets.** `.git` 148 MB, `assets` 180 MB. A cena carrega sons de `assets/audio/sacrificio`,
sprites do Dead Cells, a antessala 3D.

**Q15 Riscos.**
1. GPU integrada: pós de tela inteira custa caro (corredor já está em 51 FPS).
2. Arquivos com mudanças pendentes de outra sessão (`game.gd`, `player.gd`, `dc_overlay.gd`,
   `dc_fx.gd`, `dc_world.gd`…): commits têm que levar só os meus trechos.
3. Cena guiada pelo jogador: um jogador rápido atravessa o corredor em ~7 s.
4. A despedida e a quebra para o 3D são o clímax existente: o soco não pode atropelar.
5. `Engine.time_scale` afeta tudo (inclusive a linha do tempo do final).
6. Leitura do quadro (snapshot) trava a GPU por alguns ms.
7. Pisca de energia existente (`power_dim`) alterna a ~15 Hz: acima do limite de 3 flashes/s.
8. Sem menu de opções para "Reduzir efeitos".
9. Sem bus de áudio separado.
10. Captura automática depende de janela (X11 :0 disponível).

## BEATS EXISTENTES (sagrados)

| Fase | t / posição | Beat |
|---|---|---|
| alarme | 0 | alarme, flash vermelho, tremor, letterbox, câmera |
| alarme | 1,0 / 4,4 / 8,6 / 12,6 | falas do Colecionador (Núcleo, corrupção, alguém precisa entrar, quem entra não sai) |
| alarme | 15,8 / 18,2 | "Eu vou." / "Então vá…" |
| alarme | 21,6 | fim: objetivo "pegue o elevador" |
| descer | — | jogador anda até o elevador (x=170); quedas de energia a cada 3,5–7 s |
| elevador | — | viagem pelo poço (~2,5 s) |
| corredor | chegada | apagão; o 3D da antessala é montado no escuro |
| corredor | x>730 | Mestre Forja: "Os backups caíram junto!…" (+3,9 s segunda fala) |
| corredor | x>2155 | começa a despedida |
| despedida | 1,4–15,2 | conversa com o Buddy |
| despedida | 17,6 | o Núcleo chama (carga, câmera, tremor) |
| despedida | 18,25–19,72 | falhas de dimensão |
| despedida | 19,9 | quebra → 3D |

## SPIKES

- SP1 pós de tela (RGB split): OK com ressalva — no alarme 59,7 FPS (igual ao baseline); no
  corredor o passe de tela inteira custa ~2–3 ms (45,5 vs 51,4). Mitigação: pós só com efeito
  ativo, ambiente curto, QualityScaler com piso de 45 FPS.
- SP2 realidade alternativa numa máscara: rasgos desenham polígonos texturizados com os mundos
  REA (sem renderizar outra cena) — ver M5.
- SP3 copiar o quadro: OK — `get_viewport().get_texture().get_image()`; custa uma travada de
  alguns ms; limitado a 1 cópia a cada 0,12 s.
- SP4 hitstop + câmera lenta: `Engine.time_scale` controlado pelo CameraJuice, tempo do glitch em
  tempo real — ver M8.
- SP5 áudio: efeitos de bus do Godot no Master em tempo de execução — ver M4.
- SP6 partículas: GPUParticles2D em pool — ver M10.

## ASSETS (origem)

| Arquivo | Fonte | Licença/uso | Onde |
|---|---|---|---|
| `assets/rea/**` | Minecraft 26.3, SSF2 Beta 1.4.0.1, GTA SA — extraídos com o REA (proveniência em cada `REA_PROVENIENCIA.json`) | uso acadêmico, sem fins lucrativos (CREDITOS.md) | rasgos, chuva, sons |

## SKILLS USADAS

- Fase 0: superpowers (brainstorming dispensado: o dono pediu "não pergunte"; o prompt mestre é a
  spec), watch (vídeo de referência), run (rodar o jogo e medir).
- M1/M2: test-driven-development (tests/test_glitch_core.gd escrito antes do núcleo; 3 correções
  RED→GREEN: escada de intensidade, estágios com continuação, travadas no QualityScaler),
  verification-before-completion (FPS medido, capturas de cada efeito), REA (assets do catálogo).

## BLOQUEIOS

(nenhum ainda)

## PEDIDOS COLADOS NA MESMA MENSAGEM (não executados nesta noite)

A mensagem trouxe, colados, outros três pedidos: consertar a luta estilo Dead Cells, a cena de
luta estilo Super Smash Flash e a intro 3D do menu (o vídeo `iniciogame.mp4` é a referência: a
cena do quarto do Peter Parker no Homem-Aranha 2), e reunir os funcionários no Banco de Dados.
O prompt mestre da cena dos glitches diz para não implementar a transição do Smash nem a
cutscene de chefe agora (seção 16.1); ficaram para depois.

## PLANO A (assets REA) — encerrado

Tasks 1–8 completas (commits 53526cd..0bdc25e). Decisões principais: Glow do SWF corrigido
(15 bytes); contagem 3-2-1-GO só com a largada; effect_slice1 trocado por effect_hit4 (era
texto); evidência do gta_sa.exe por leitura de bytes (o Ghidra estourou o prazo); itens do GTA
no catálogo vêm da extração anterior (`assets/sprites/gta_fx`); CREDITOS.md commitado só com a
seção nova (as 58 linhas pendentes de outra sessão ficaram fora do commit).
