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

Nenhum asset de outro jogo foi desenhado à mão: tudo saiu dos arquivos dos jogos (REA) ou já
estava no projeto. Sons novos são sintetizados no código (originais).

| Arquivo | Fonte | Licença/uso | Onde |
|---|---|---|---|
| `assets/rea/ssf2/soco/ganondorf_b_strip.png` + `.json` | SSF2 Beta 1.4.0.1, DAT230 (Ganondorf), clipe "b" (Warlock Punch) quadros 0–50, figurino base — `tools/ssf2/rea_ssf2.py` (SOCO), evidência REA ev_623594b3…/ev_720b052d… | acadêmico, sem fins lucrativos (CREDITOS.md) | o soco |
| `assets/rea/ssf2/soco/ganondorf_nspec1/2.ogg`, `ganondorf_nspecvc1/2.ogg`, `ganondorf_heh.ogg` | idem, DefineSound do mesmo DAT | idem | carga, impacto, voz, risada |
| `assets/rea/ssf2/soco/effect_darkhit_strip.png` | idem (faísca escura do golpe) | idem | impacto |
| `assets/rea/ssf2/fonte_hud/nimbus_black_cond_48.fnt` | SSF2 (DefineFont3 do misc), Plano A | idem | porcentagem de dano na quarta parede |
| `assets/rea/ssf2/itens/*`, `pokemon/*`, `sons/*` | SSF2 via REA (Plano A) | idem | chuva do céu, sons de impacto |
| `assets/rea/ssf2/fundos/*`, `minecraft/.../panorama_*`, `gta/telas/loadsc*` | REA (Plano A) | idem | mundos dentro dos rasgos |
| `assets/rea/minecraft/.../item/*`, `block/*` | Minecraft 26.3 via REA (Plano A) | idem | chuva do céu, piso infectado, objeto trocado |
| `assets/sprites/dc_office/posters/*`, `props/*` | Dead Cells `res.pak` (já no projeto) | idem | mundo "soturno" nos rasgos, itens do escritório |
| `assets/sprites/gta_fx/*`, `assets/audio/gta_cameo/cj_vidro.wav` | GTA SA (já no projeto) | idem | destroços caindo, som de vidro |
| `assets/audio/sacrificio/ruptura.wav` | já no projeto | — | ruptura do soco |

## SKILLS USADAS

- Fase 0: superpowers (brainstorming dispensado: o dono pediu "não pergunte"; o prompt mestre é a
  spec), watch (vídeo de referência), run (rodar o jogo e medir).
- M1/M2: test-driven-development (tests/test_glitch_core.gd escrito antes do núcleo; 3 correções
  RED→GREEN: escada de intensidade, estágios com continuação, travadas no QualityScaler),
  verification-before-completion (FPS medido, capturas de cada efeito), REA (assets do catálogo).
- M5/M8: REA (pipeline do SSF2 estendido para o golpe do Ganondorf: clipe "b", sons nspec*,
  effect_darkhit; testes em tests/test_rea_ssf2.py primeiro), TDD (ciclo dos rasgos, punho em P,
  1 flash, despedida esperando), systematic-debugging (lambdas copiando variáveis locais no painel;
  "at" do roteiro colidindo com a posição do rasgo; relógio de parede no --write-movie).
- M3/M4/M6/M7: TDD nos gatilhos novos do diretor (por ato, all, t_max, soco pendente),
  verification-before-completion (capturas por grupo, filme da cena inteira, FPS real),
  performance (perfil de CPU por sistema no log).
- M11: TDD no FlashAnalyzer (vídeos sintéticos de 5 Hz, 2 Hz e vermelho), fuzz/soak/dispose em
  tests/test_glitch_robustez.gd.

## BLOQUEIOS

- 60 FPS no corredor na GPU de referência (UHD 620): o corredor original já roda a ~51–57 FPS
  sem glitch (varia com a temperatura do notebook). Feito no lugar: pós só com efeito ativo, CPU
  do glitch medida por sistema e reduzida, QualityScaler com piso de 45 FPS. Para destravar:
  rodar numa GPU dedicada, ou reduzir o custo do fundo 3D da antessala.
- Golden frames por pixel: o jogo usa `randf()` sem seed fora do glitch; ver DECISIONS.
- `dc_sacrificio.gd` não é versionado (trabalho de outra sessão): os ganchos estão aplicados na
  árvore e guardados em `docs/glitch/ganchos_dc_sacrificio.patch`.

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

## O QUE FOI FEITO (cena dos glitches v2)

- **Núcleo** (`scripts/glitch/`): GlitchManager (intensidade com rampa e teto de 0,3 nas falas,
  orçamento 100, cooldown, grupos exclusivos, classe pesada, tiers, modo reduzido, seed, relógio
  próprio imune a hitstop), catálogo de ~70 efeitos validado no carregamento, SafetyGovernor
  (3 flashes/s, tremor, rotação, flash ≤ 0,5, piscas ≤ 3 Hz — inclusive as quedas de energia
  originais do Data Center), QualityScaler (piso 45 FPS), CameraJuice (trauma², zoom de soco,
  holandês, hitstop, câmera lenta), diretor com roteiro em JSON (`assets/glitch/timeline.json`:
  portões por estágio/ato, `t`/`x`/`all`/`t_max`/`quiet`/`strict`, janelas aleatórias por ato).
- **Tela**: shader mestre com 20 efeitos + estilos de 7 realidades (`assets/shaders/glitch_master.gdshader`).
- **Rasgos**: 8 tipos, ciclo completo, mundos reais (Dead Cells, SSF2, Minecraft, GTA) + void/dev/alien.
- **Mistura**: 9 formas, zonas de física seguras, cor da realidade no jogador, aviso no HUD.
- **Chuva**: 33 itens, sombra-aviso, quique, pixels, empurrão sem dano, chover para cima, bolsão de tempo.
- **Sprites/mundo/interface/áudio**: ver `MORNING_REPORT.md`.
- **O soco**: Warlock Punch real do Ganondorf (SSF2 via REA), beats B1–B18 (`assets/glitch/punch.json`).
- **Roteiro**: A0 (alarme, sinais) → A1 (texto corrompido, FPS falso, integridade 97%) → A2
  (descer: tearing, MISSING, piso infectado, fantasmas, janela F-01, primeiro item, micro-rasgo,
  cursor fantasma) → A3 (elevador e corredor: TV morrendo, GTA entre as scanlines, faixa Dead Cells,
  Gravidade.exe + soluço, chuva, rasgo do Minecraft, datamosh, clones) → A4 (rasgos SSF2/GTA,
  Minecraft+Smash+GTA misturados, avalanche + gravidade invertida, tela de travamento, hitboxes
  vazando, "quarta parede 87%…61%…34%", pico) → A4b/A5 (o soco) → A6 (cicatrizes, "Realidade
  restaurada. Parcialmente.") → A7 (despedida intacta, cicatrizes fracas).

## FALTANDO

- 60 FPS no corredor na UHD 620 (ver BLOQUEIOS e `docs/glitch/metrics.csv`).
- Golden frames por pixel; partículas em GPU; menu de opções (F10 faz o papel).
- Parâmetros `act=`/`t=` na linha de comando (F-teclas de ato existem; `--preview-sacrificio`
  começa no corredor).

## COMO TESTAR

```bash
# testes (todos; reprova SCRIPT ERROR/ERROR no console)
tools/glitch/rodar_testes.sh
python3 -m unittest tests.test_flash_analyzer tests.test_rea_ssf2 tests.test_rea_proveniencia tests.test_rea_gta
# a cena sozinha, medindo FPS (precisa de janela)
"$GODOT" --path . --script res://tools/glitch/rodar_cena.gd -- /tmp/glitch fps --glitch-log
# a cena gravada em vídeo (30 fps, determinístico)
"$GODOT" --path . --write-movie /tmp/cena.avi --fixed-fps 30 --script res://tools/glitch/rodar_cena.gd -- /tmp/glitch filme
# flashes no vídeo
python3 tools/glitch/flash_analyzer.py /tmp/cena.avi
# cada efeito isolado / rasgos / mistura / chuva / soco (JPGs)
"$GODOT" --path . --script res://tools/glitch/capturar_efeitos.gd -- /tmp/ev tela
"$GODOT" --path . --script res://tools/glitch/capturar_efeitos.gd -- /tmp/ev soco corredor
```

Opções na linha de comando (depois de `--`): `--glitch-seed=N`, `--glitch-v1`, `--glitch-reduzido`,
`--glitch-log` (grava `docs/glitch/runlog-<seed>.jsonl`).

---

## LUTAS DO SSF2 NOS ANDARES 3 E 4

- Andar 3 (Meta Knight) e andar 4 (Ganondorf) viraram lutas no modo do próprio SSF2: palco Desk, 2 vidas
  cada, dano em %, KO pelo limite do palco, 3-2-1-GO e GAME!. O estagiário luta com a skin social; chefes,
  palco, efeitos, sons, placar e regras saem do `SSF2BetaLinux.v1.4.0.1.tar` (REA + `tools/ssf2/`).
- Fluxo: falas 1 e 2 → provocação → corte → luta → vitória (fala 3, missão concluída) ou derrota (cartão com
  a lição + Tentar de novo; o computador cai um nível por derrota, até o 1). Esc pausa: Continuar / Sair.
- Como jogar, teclas, arquivos e comandos: `docs/ssf2/LEIAME.md`. Decisões: `docs/ssf2/DECISIONS.md`.
- Os ganchos no `scripts/game.gd` estão só na cópia de trabalho (o arquivo tem mudanças de outras sessões
  fora do git); cópia em `docs/ssf2/ganchos_game.patch` (`git apply` reaplica).
- Vídeos (sem som): `docs/ssf2/captures/luta_meta_knight.webm`, `luta_ganondorf.webm`, `andar3_fluxo.webm`.
- FPS em 2026-10-30 (janela 1280×720, UHD 620, com Firefox, Claude e Cinnamon abertos): luta sozinha média
  60,0 e p99 18,2–19,0 ms (Meta Knight) / 18,4–18,5 ms (Ganondorf); no andar 3, com o escritório por baixo,
  média 58,9, p99 28,5 ms, máx. 49 ms. O alvo p99 ≤ 16,7 ms não fechou. Com o Firefox a ~240% de CPU, as
  repetições deram 32–56 FPS, e esconder o escritório não melhorou: o ruído da máquina dominou.

### FALTANDO (lutas do SSF2)

- Retrato `charHead` no placar; teleporte da Dimensional Cape e física do Wizard's Foot; DI/SDI e KO na tela.
- Voz "Fight me!" não conferida de ouvido; vídeos sem som; nível do computador não persiste entre sessões.
- O cartão de derrota só tem "Tentar de novo" (sair é pela pausa).

## GOLPES NOVOS DO ESTAGIÁRIO (2026-10-31)

- **Animações:** cada golpe de ataque tem uma animação própria do atlas da skin social, sem repetir.
  - Os testes barram animações com arma desenhada no corpo (florete, tesoura, faca, adaga, incensário).
- **Mini combo:**
  - J,J,J sai a → a2 → a3 com o aperto guardado.
  - Continuar apertando J leva à rajada do Meta Knight (laço do `Jab_26`).
  - Soltar J dá o finalizador (`jabFinishStats`: dano 3, ângulo 45).
- **Especiais carregados (segure K):**
  - Parado: Soco Gigante do DK (DAT114).
  - Para o lado: Skull Bash do Pikachu (DAT362).
  - Para baixo: o golpe do Ichigo (DAT144), só no chão. Era o Gaia do Isaac; o usuário escolheu trocar.
  - Um toque no K continua sendo o especial de hoje. O especial vira carregado se o K continuar apertado no passo 2 (o `jumpStartup`) e ainda não tiver acertado nada.
- **Vídeo (sem som):** `docs/ssf2/captures/golpes_estagiario.webm`.
- **FPS (janela 1280×720):**
  - Luta sozinha com os golpes novos: média 60, p99 18,7–21,3 ms, igual a antes.
  - No 3º andar: média 48–50, p99 28–36 ms. Ontem foi 58,9.
  - Como a luta sozinha não mudou, a diferença vem do escritório desenhado por baixo da luta, que está fora desta feature.
- **Decisões e pendências:** `docs/ssf2/RULINGS.md` (seção "Golpes do estagiário").


## NOTEBOOK WINDOWS 11 NO OPEN SPACE

(2026-10-31) `[E]` na mesa do Open Space abre um Windows 11 pixel: boot, email, explorador (drag and drop),
navegador (intranet), terminal e pop-ups de humor, com os sons do Windows 11 (`assets/audio/win11/`).
As 5 tarefas + os 3 pergaminhos concluem `notebook_configurado`, que libera o elevador. Tudo em `scripts/win11/`;
detalhes, ganchos do `game.gd` e como regravar o vídeo em `docs/win11/LEIAME.md`. Design e plano em
`docs/superpowers/specs/2026-10-31-computador-win11-design.md` e `docs/superpowers/plans/2026-10-31-computador-win11.md`.

## SUBSOLO — DATA CENTER REFEITO (fase 7)

(2026-10-31) O Data Center é um percurso de 7 áreas (antecâmara, corredor dos racks, poço A, hub com 3 puzzles de energia,
fuga com incêndio e desabamento, poço B, corredor final) com câmera guiada, cenas curtas e VFX/sons extraídos pelo REA
(`assets/rea/subsolo*`). O final ganhou o corredor de honra, a despedida, a cena 3D e o epílogo com o elenco dos jogos
extraídos (Dead Cells, SSF2, GTA SA, Minecraft, ULTRAKILL); dentro do Núcleo só o estagiário. Saíram a tela de carregamento do
GTA, a seta e as janelas falsas da distorção. Tudo em `scripts/subsolo/`; mapa, puzzles, atalhos e tempo em
`docs/subsolo/LEIAME.md`; pendências (Dark Souls truncado, ganchos em patch) em `docs/subsolo/PENDENCIAS.md`.

## ANDARES DO MEIO, MUNDO VIVO E POLIMENTO

(2026-11-01) Brainstorm do jogo inteiro e rodada de melhorias: triagem de phishing (andar 3), quadro de riscos (andar 4), duelo do
Colecionador (andar 5), cenário vivo, sete células, mundo vivo dos andares 0–2 (impressora, bebedouro, fliperama, segredos, recorde),
elevador com poço, armadilha Pit-fall no Subsolo e atalhos de debug fora do HUD. Tudo em `scripts/andares/`, `data/andares_*.json` e
`docs/andares/LEIAME.md`. Atenção: o `scripts/game.gd` do git não tem os ganchos das lutas, do notebook, do final nem destes desafios;
ver "Ganchos que só existem na cópia de trabalho" no LEIAME e o snapshot `refs/backup/wip-2026-11-01`.

## MÚSICA, SISTEMA, TRANSIÇÕES E EXPORTAÇÃO

(2026-11-01, segunda rodada) Trilha por andar do Dead Cells (`assets/rea/dc_musica`, buses Música/Efeitos), menu com Continuar, save automático por andar, pausa, opções, CRT na luta do SSF2, relógio do Dia 1, célula voando até o HUD e a exportação Linux (`build/`, `LEIAME_ENTREGA.md`). Detalhes e o que ficou de fora em `docs/sistema/LEIAME.md`. O jogo exportado lê assets pelo recurso importado (`scripts/sistema/arquivos.gd`), porque o `.pck` não leva PNG/OGG crus.

