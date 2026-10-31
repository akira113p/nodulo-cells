# Subsolo (Data Center) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refazer o Data Center como um Subsolo de 7 áreas (8–12 min) com puzzles de energia, fuga em chamas, câmera cinematográfica, VFX extraído via REA e uma despedida com o elenco dos jogos extraídos prestando respeito, sem tela do GTA, seta nem janelas falsas.

**Architecture:** Um nó novo `DcSubsolo` (filho do `dc_sacrificio.gd`, que já é dono da fase do final e da câmera de cinema) dirige as áreas 1–6 num "quarto" de geometria própria (plataformas em `game.active_platforms`, `player.ground_y` por área, desenho em camadas próprias, `dc_world` escondido); a área 7 é o corredor atual (antessala 3D, porta, câmara do Núcleo). Lógica pura e testável (mapa, puzzles, fuga, diretor de câmera, elenco) em `RefCounted`; só um gancho no `game.gd` (altura do mundo na câmera de cinema).

**Tech Stack:** Godot 4.7.2 GDScript, testes `extends SceneTree` (`tools/glitch/rodar_testes.sh`), Python 3 (`unittest`) para extração via REA, REA MCP e 7z.

**Spec:** `docs/superpowers/specs/2026-10-31-subsolo-data-center-design.md`

## Global Constraints

- Nada de asset, número, som ou animação feito de cabeça: tudo extraído via REA/`tools/`, com evidência em `docs/rea/subsolo_<fonte>_evidence.json` e `REA_PROVENIENCIA.json` em dia.
- Nenhum elemento de interface de computador, seta, tela de carregamento ou cartão de outro jogo no Subsolo e na distorção.
- Dentro da câmara do Núcleo (x > `DOOR_X` = 2480) só o estagiário; o elenco fica do lado de fora.
- Estagiário: mesma skin social (nada de skin do SSF2 nele); não mexer no MetaHealth, nos outros andares, no Win11, nas lutas.
- Perigo ambiental não mata nem mostra "game over": a falha devolve ao último checkpoint da área com flash curto.
- Máximo de 3 flashes por segundo e respeito ao "Reduzir efeitos" da distorção; média de 60 FPS no Subsolo.
- Arquivos com mudanças de outras sessões não commitadas: `scripts/game.gd`, `data/onboarding_config.json`, `scripts/efetivado*` (e o que `git status` mostrar). Neles: só ganchos em `docs/subsolo/ganchos_*.patch`, nunca commit. `scripts/world/dc_sacrificio.gd`, `scripts/glitch/*`, `assets/rea/*` estão limpos e podem ser editados e commitados.
- Commits: só os arquivos de cada tarefa (`git add <caminhos>`), nunca `-A`. Novos `.gd` entram com o `.uid`.
- Para dados e geometria vale: o teste mede, o plano não inventa o número (alcance de pulo, velocidade de corrida, tempos).
- Os testes novos de GDScript esvaziam caches estáticos e esperam 0,3 s antes de sair (vazamento intermitente já conhecido).

## Review Focus

1. Queda ou falha na fuga: jogador em plataforma que desaba, no fogo, fora do mundo ou preso entre dois colapsos nunca fica sem saída; sempre volta a um checkpoint válido.
2. Esc no meio de uma cena curta (e a cena terminando no mesmo frame): câmera, letterbox, câmera lenta e controle voltam ao normal; a cena não toca duas vezes.
3. Puzzles em qualquer ordem, saindo da ala no meio, e o 3º puzzle disparando a fuga exatamente uma vez; reentrar no hub não repete recompensa.
4. Ninguém do elenco aparece com x > `DOOR_X` em nenhum frame da despedida, da cena 3D ou do epílogo.
5. Pior caso de VFX (fogo + 3 explosões + faíscas dos racks) dentro do orçamento de partículas e sem 4+ flashes em 1 s.

## Mapa de arquivos

| Arquivo | Responsabilidade |
| --- | --- |
| `data/subsolo_mapa.json` | as 7 áreas: tamanho, chão, spawn, plataformas, saída, checkpoints, objetivo |
| `data/subsolo_planos.json` | os planos de câmera e as 5 cenas curtas (chaves de foco/zoom/roll/letterbox/câmera lenta) |
| `scripts/subsolo/subsolo_mapa.gd` | `SubsoloMapa`: leitura e consulta do mapa |
| `scripts/subsolo/subsolo_puzzles.gd` | `SubsoloPuzzles`: `Energia`, `Resfriamento`, `Backups`, `Hub` (estado puro) |
| `scripts/subsolo/subsolo_fuga.gd` | `SubsoloFuga`: frente de fogo, explosões e colapsos como função do tempo |
| `scripts/subsolo/subsolo_diretor.gd` | `SubsoloDiretor`: amostra a câmera de cada plano e cena |
| `scripts/subsolo/subsolo.gd` | `DcSubsolo`: dirige áreas, puzzles, fuga, cenas e checkpoints |
| `scripts/subsolo/subsolo_vfx.gd` | `SubsoloVfx`: faísca, fogo, fumaça, explosão, luz de emergência, Núcleo |
| `scripts/subsolo/subsolo_elenco.gd` | `SubsoloElenco`: lê o elenco extraído |
| `scripts/subsolo/subsolo_homenagem.gd` | `SubsoloHomenagem`: posições e gestos do elenco (corredor, despedida, 3D, epílogo) |
| `tools/subsolo/*.py` | extração via REA (efeitos, ULTRAKILL, elenco 2D, GTA, Dark Souls) |
| `assets/rea/subsolo/` | `vfx/`, `sons/`, `elenco/` extraídos |

---

### Task 1: Limpeza — sem tela do GTA, seta nem janelas falsas

**Files:**
- Modify: `scripts/glitch/glitch_defs.gd`, `scripts/glitch/glitch_ui.gd`, `scripts/glitch/glitch_rifts.gd`, `tools/glitch/capturar_efeitos.gd`, e os testes `tests/test_glitch_*.gd` que contem o catálogo (se algum contar defs)
- Test: `tests/test_glitch_limpeza.gd`

**Interfaces:**
- Produces: `GlitchRifts.sem_telas_de_carregamento(lista: Array) -> Array` (remove caminhos que contêm `loadsc`, estático); catálogo `GlitchDefs` sem `fake_error_window`, `fake_bsod`, `achievement_gag`, `cursor_ghost`, `fps_counter_bug`, `debug_leak`.

- [ ] **Step 1: Write failing test** `tests/test_glitch_limpeza.gd`: nenhuma das 6 ids existe no catálogo de defs (usar o dicionário que `glitch_defs.gd` expõe); `GlitchRifts.sem_telas_de_carregamento(["a/loadsc1.png","b/fogo.png","c/loadsc13_x.png"]) == ["b/fogo.png"]`; o código de `glitch_ui.gd` não referencia mais `"cursor_ghost"`; o catálogo continua com todas as ids de kind `screen`, `sprite`, `world` e `audio` (contagem lida do arquivo antes da mudança: 22+10+11+8) mais as `ui` restantes (`text_corrupt`, `hud_shake_offset`, `speaker_swap`).
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_glitch_limpeza.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** a remoção das 6 defs e dos ramos de `glitch_ui.gd` (janelas, BSOD, conquista, cursor, contador de FPS, debug); `sem_telas_de_carregamento` aplicado em `_load_textures` para `mundos.gta` (e demais mundos, por segurança); ajustar `tools/glitch/capturar_efeitos.gd` e qualquer teste de glitch que liste essas ids.
- [ ] **Step 4: Run** o teste novo e `tools/glitch/rodar_testes.sh glitch` — Expected: `falhas: 0`.
- [ ] **Step 5: Commit** `git add scripts/glitch tools/glitch/capturar_efeitos.gd tests/test_glitch_limpeza.gd tests/test_glitch_*.gd && git commit -m "fix(glitch): tira janelas falsas, cursor e telas de carregamento do GTA"` (conferir antes com `git status` que nada alheio entra).

---

### Task 2: Esqueleto do `DcSubsolo`, mapa em dados e câmera vertical

**Files:**
- Create: `scripts/subsolo/subsolo_mapa.gd`, `scripts/subsolo/subsolo.gd`, `data/subsolo_mapa.json`, `docs/subsolo/ganchos_game.patch`
- Modify: `scripts/world/dc_sacrificio.gd` (cria o `DcSubsolo`, fase `subsolo`, `world_h`, `camera_para`), `scripts/game.gd` (só o gancho, sem commit)
- Test: `tests/test_subsolo_mapa.gd`

**Interfaces:**
- Produces:
  - `SubsoloMapa.carregar(caminho := "res://data/subsolo_mapa.json") -> Dictionary` (`{"ordem": Array[String], "areas": {id: Dictionary}}`); `SubsoloMapa.area(id: String) -> Dictionary`. Cada área: `id`, `largura`, `altura`, `ground_y`, `spawn: [x, y]`, `plataformas: [{x, top_y, half_w}]`, `saida: {x, tipo ("porta"|"queda"|"ponte"|"elevador"), para}`, `checkpoints: [x]`, `objetivo: String`. Ordem fixa: `antecamara, corredor_racks, poco_a, hub, fuga, poco_b, final`. A área `final` tem `usa_dc_world: true` e é o corredor atual (largura 3360).
  - `dc_sacrificio.gd`: `var world_h := 720.0`; `func camera_para(foco: Vector2, zoom := 1.0, taxa := 1.6, mistura := 1.0) -> void` (envolve o `_cam` e o `_blend_goal` atuais); `var subsolo: Node`; fase `"subsolo"` (`objective()` devolve o `objetivo` da área; `locks_player()` soma `subsolo.trava_jogador()`).
  - `DcSubsolo` (`scripts/subsolo/subsolo.gd`, `extends Node`): `setup(game: Node, sacrificio: Node)`, `var area_id := ""`, `signal area_entrada(id)`, `func entrar(id: String, spawn_x := -1.0) -> void` (aplica `room_width`, `active_platforms`, `player.ground_y` e a posição do spawn, esconde o `dc_world` quando a área não usa dele, ajusta `sacrificio.world_h`), `func ativo() -> bool`, `func trava_jogador() -> bool`, `func reiniciar_no_checkpoint() -> void`.
  - Gancho do `game.gd` (patch): no ramo `elif sacrificio != null and sacrificio.camera_blend > 0.001`, o limite Y da câmera usa `sacrificio.world_h` no lugar de `vp_size.y`.
  - Entrada: `on_room_loaded("datacenter")` com fase `descer` passa a iniciar a fase `subsolo` e `subsolo.entrar("antecamara")`; ao sair da área `poco_b` a fase vira `corredor` na área `final` (spawn x=170).

- [ ] **Step 1: Write failing tests** `tests/test_subsolo_mapa.gd` (lógica pura + cena principal): o JSON tem as 7 áreas na ordem fixa; cada `saida.para` existe (menos `final`, sem saída); `plataformas` têm `top_y` entre 0 e `altura` e `half_w > 0`; `poco_a.altura > 720` e `poco_b.altura > 720`; **calibração do pulo:** rodar o pulo do estagiário em `player.update_player` e medir a altura máxima e o alcance horizontal, e afirmar que todo par de plataformas consecutivas de cada área tem desnível ≤ 85% da altura medida e vão ≤ 85% do alcance medido; na cena principal (com `game._cancel_gta_cameo()`), `game.sacrificio.subsolo != null`, `entrar("poco_a")` põe `game.room_width == 1280`, `player.ground_y == area.ground_y` e `sacrificio.world_h == area.altura`, e `entrar("final")` devolve `world_h == 720` e `dc_world.visible == true`.
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_mapa.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** as classes, o JSON (as 7 áreas com geometria jogável: cada vão e desnível dentro do medido) e as mudanças em `dc_sacrificio.gd`; aplicar o gancho no `game.gd` e gerar `docs/subsolo/ganchos_game.patch` (diff contra a cópia anterior do arquivo, como em `docs/ssf2/ganchos_game.patch`). O Subsolo entra com geometria só funcional (plataformas desenhadas com os props do Dead Cells já extraídos em `dc_assets.gd`); a arte e os VFX finais vêm nas Tarefas 7–8.
- [ ] **Step 4: Run** o teste e `tools/glitch/rodar_testes.sh sacrificio` — Expected: `SUBSOLO_MAPA ok` e `falhas: 0`.
- [ ] **Step 5: Commit** `git add scripts/subsolo data/subsolo_mapa.json docs/subsolo scripts/world/dc_sacrificio.gd tests/test_subsolo_mapa.gd && git commit -m "feat(subsolo): esqueleto do DcSubsolo, mapa em dados e câmera vertical"`.

---

### Task 3: Áreas 1–3 jogáveis (antecâmara, corredor dos racks, poço A)

**Files:**
- Modify: `scripts/subsolo/subsolo.gd`, `data/subsolo_mapa.json`
- Test: `tests/test_subsolo_fluxo.gd`

**Interfaces:**
- Consumes: Task 2 (`SubsoloMapa`, `DcSubsolo.entrar`).
- Produces: transições `antecamara → corredor_racks (porta) → poco_a (queda)`; `DcSubsolo.checkpoint: Vector2`; `reiniciar_no_checkpoint()`; sinal `area_entrada`; a 1ª passarela do `poco_a` desaba por tempo (`plataformas[i].colapsa_em` em segundos desde que o jogador entra na área); `corredor_racks` tem dois níveis (chão em `ground_y` e passarelas em `top_y` menores) e o Mestre Forja corrompido avisa por voz (reuso de `VOICE`/`_say` do `dc_sacrificio.gd`).

- [ ] **Step 1: Write failing test** (`tests/test_subsolo_fluxo.gd`, cena principal, seções chamadas em ordem com `await`): a chegada do elevador leva a `area_id == "antecamara"`; andar até `saida.x` troca para `corredor_racks`, depois `poco_a`; no `poco_a` a plataforma com `colapsa_em` some de `active_platforms` no tempo marcado ± 0,1 s; cair fora de uma plataforma até o chão do poço leva à próxima área sem softlock; `reiniciar_no_checkpoint()` devolve o jogador ao último checkpoint da área com velocidade zero; mudar de sala no meio (`game.load_room`) encerra o Subsolo sem sobrar nó.
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_fluxo.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** transições por `saida`, checkpoints, colapso por tempo e a voz do Mestre Forja na `corredor_racks`; desenho das áreas com os props do Dead Cells (racks, luminárias, cabos) em camadas do `DcSubsolo`.
- [ ] **Step 4: Run** o teste — Expected: `SUBSOLO_FLUXO ok`.
- [ ] **Step 5: Commit** `git add scripts/subsolo data/subsolo_mapa.json tests/test_subsolo_fluxo.gd && git commit -m "feat(subsolo): antecâmara, corredor dos racks e poço A"`.

---

### Task 4: Hub e puzzles de energia

**Files:**
- Create: `scripts/subsolo/subsolo_puzzles.gd`
- Modify: `scripts/subsolo/subsolo.gd`, `data/subsolo_mapa.json`
- Test: `tests/test_subsolo_puzzles.gd`

**Interfaces:**
- Produces (`SubsoloPuzzles`, estado puro):
  - `Energia.new(sequencia: Array[int])`: `apertar(i: int) -> String` (`"ok"`, `"errou"` volta ao início, `"completo"`), `progresso() -> int`, `resolvido() -> bool`.
  - `Resfriamento.new(alvo: Array[int])` (ids das válvulas que devem ficar abertas): `alternar(v: int)`, `abertas() -> Array`, `resolvido() -> bool`.
  - `Backups.new(n: int)`: `pegar(i: int) -> bool` (só sem carregar outro), `entregar(baia: int) -> String` (`"ok"` se `baia == modulo carregado`, `"errado"` devolve o módulo), `carregando() -> int` (-1 nenhum), `resolvido() -> bool`.
  - `Hub.new()`: contém os três; `religadas() -> int`, `completo() -> bool`, `signal`-livre: `registrar(ala: String)` idempotente, devolve `true` só na transição para completo.
- `DcSubsolo`: ao entrar em `hub` (`entrar("hub")`), interações com `[E]` nos pontos das 3 alas; ao `Hub.completo()` dispara `fuga_iniciada` uma única vez.

- [ ] **Step 1: Write failing test** (`tests/test_subsolo_puzzles.gd`): `Energia.new([2,0,1])`: `apertar(2)=="ok"`, `apertar(1)=="errou"` e `progresso()==0`, depois 2,0,1 → `"completo"` e `resolvido()`; apertar depois de resolvido não muda nada. `Resfriamento` resolve só com o conjunto exato; alternar duas vezes desfaz. `Backups.new(3)`: pegar com outro na mão retorna `false`; entregar na baia errada devolve o módulo (`carregando()` volta a -1 e o módulo reaparece); 3 corretos resolvem. `Hub`: resolver as alas em todas as 6 ordens possíveis dá `completo()` só na terceira e `registrar` repetido não conta duas vezes; `registrar` devolve `true` exatamente uma vez. Na cena principal: resolver as 3 alas dispara `fuga_iniciada` uma vez, mesmo com `entrar("hub")` repetido (Review Focus 3).
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_puzzles.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** os quatro estados e a interação no `DcSubsolo` (pontos das alas e o hub que acende por ala religada); os valores (sequência, válvulas-alvo, tempos de ventilador e choque) saem do teste de jogo e ficam em `data/subsolo_mapa.json`.
- [ ] **Step 4: Run** o teste — Expected: `SUBSOLO_PUZZLES ok`.
- [ ] **Step 5: Commit** `git add scripts/subsolo data/subsolo_mapa.json tests/test_subsolo_puzzles.gd && git commit -m "feat(subsolo): hub com os três puzzles de energia"`.

---

### Task 5: Fuga em chamas, poço B e ponte

**Files:**
- Create: `scripts/subsolo/subsolo_fuga.gd`
- Modify: `scripts/subsolo/subsolo.gd`, `data/subsolo_mapa.json`
- Test: `tests/test_subsolo_fuga.gd`

**Interfaces:**
- Produces (`SubsoloFuga extends RefCounted`): `SubsoloFuga.new(area: Dictionary, velocidade_corrida: float, semente := 7)`; `fogo_x(t: float) -> float` (frente do fogo, monótona crescente); `explosoes() -> Array` (`[{t, x, raio}]`, determinístico pela semente); `colapsos() -> Array` (`[{t, plataforma: int}]`); `atingido(pos: Vector2, t: float) -> bool`; `fogo_max_fracao := 0.7` (a frente nunca passa de 70% da velocidade de corrida).
- `DcSubsolo`: ao `fuga_iniciada` entra em `fuga` (checkpoint inicial), roda a `SubsoloFuga`; atingido → flash curto e `reiniciar_no_checkpoint()`; sair de `fuga` leva a `poco_b` (subida) e à ponte quebrada até a área `final`.

- [ ] **Step 1: Write failing test** (`tests/test_subsolo_fuga.gd`): mesma semente, mesmos eventos; sementes diferentes, eventos diferentes; `fogo_x` monótona e `(fogo_x(t2)-fogo_x(t1))/(t2-t1) <= 0.7 * velocidade_corrida` para todo trecho; um jogador simulado correndo à velocidade medida nunca é `atingido` até o fim da área; um jogador parado é `atingido` antes do fim; nenhum colapso remove uma plataforma que é a única ligação entre dois pontos (para cada colapso, o grafo de plataformas restante ainda liga o spawn à saída com o alcance de pulo medido — Review Focus 1); na cena principal, `reiniciar_no_checkpoint()` depois de `atingido` põe o jogador num lugar válido (sobre plataforma ou chão, fora do fogo).
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_fuga.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** a `SubsoloFuga` e a integração (explosões e colapsos do JSON; fogo e fumaça desenhados com os efeitos existentes de `gta_sa_fx.gd` até a Tarefa 8).
- [ ] **Step 4: Run** o teste — Expected: `SUBSOLO_FUGA ok`.
- [ ] **Step 5: Commit** `git add scripts/subsolo data/subsolo_mapa.json tests/test_subsolo_fuga.gd && git commit -m "feat(subsolo): fuga em chamas, poço B e ponte"`.

---

### Task 6: Diretor de câmera e as 5 cenas curtas

**Files:**
- Create: `scripts/subsolo/subsolo_diretor.gd`, `data/subsolo_planos.json`
- Modify: `scripts/subsolo/subsolo.gd`
- Test: `tests/test_subsolo_diretor.gd`

**Interfaces:**
- Produces (`SubsoloDiretor extends RefCounted`): `SubsoloDiretor.carregar(caminho := "res://data/subsolo_planos.json")`; `duracao(id: String) -> float`; `amostra(id: String, t: float) -> Dictionary` (`{foco: Vector2, zoom: float, roll: float, letterbox: float, lenta: float}`, interpolação suave entre chaves; `t` fora do intervalo fixa nas pontas); cenas `entrada, queda_poco, revelacao_hub, explosao, porta_nucleo` com 5–10 s cada; plano `guiado_<area>` opcional por área.
- `DcSubsolo`: `tocar_cena(id: String) -> void`, `pular_cena() -> void` (Esc), `cena_atual() -> String`, `signal cena_fim(id)`; durante a cena `trava_jogador()` é verdadeiro; ao fim ou ao pular, `camera_para`, letterbox e `Engine.time_scale` voltam ao normal.

- [ ] **Step 1: Write failing test** (`tests/test_subsolo_diretor.gd`): as 5 cenas existem e duram 5–10 s; `amostra` é contínua (diferença de foco entre amostras a 1/30 s ≤ 40 px, zoom ≤ 0,03); `amostra(id, duracao)` termina com `letterbox == 0`, `lenta == 1` e `roll == 0`; na cena principal: `tocar_cena("entrada")` trava o jogador, Esc (`pular_cena`) em qualquer instante deixa `Engine.time_scale == 1.0`, `sacrificio.letterbox` perto de 0 e o jogador destravado (Review Focus 2); pular no mesmo frame em que a cena acaba não emite `cena_fim` duas vezes; tocar a mesma cena de novo funciona.
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_diretor.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** o diretor, os planos (chaves escritas para cada cena: entrada da antecâmara pelo elevador, queda no poço A, revelação do hub, a explosão da fuga, a porta do Núcleo) e a ligação nos pontos das áreas; câmera guiada durante o jogo nos poços (acompanha em Y) via `camera_para`.
- [ ] **Step 4: Run** o teste — Expected: `SUBSOLO_DIRETOR ok`.
- [ ] **Step 5: Commit** `git add scripts/subsolo data/subsolo_planos.json tests/test_subsolo_diretor.gd && git commit -m "feat(subsolo): diretor de câmera e cenas curtas"`.

---

### Task 7: Extração dos VFX e sons (SSF2, GTA SA, Dead Cells)

**Files:**
- Create: `tools/subsolo/extrair_vfx.py`, `assets/rea/subsolo/vfx/*`, `assets/rea/subsolo/sons/*`, `docs/rea/subsolo_vfx_evidence.json`
- Modify: `assets/rea/catalogo.json` (chave nova `subsolo`), `REA_PROVENIENCIA.json` (via o mecanismo de `tools/ssf2/rea_ssf2.py`)
- Test: `tests/test_subsolo_assets.py`

**Interfaces:**
- Produces: `assets/rea/subsolo/vfx/<nome>_strip.png` + entrada no `catalogo.json["subsolo"]["vfx"][nome] = {fps, frames, w, h, strip, fonte}`; nomes mínimos: `faisca_a`, `faisca_b`, `curto_eletrico`, `fogo`, `fumaca`, `explosao_a`, `explosao_b`, `luz_emergencia`; sons `assets/rea/subsolo/sons/<nome>.ogg` com `catalogo.json["subsolo"]["sons"]`: `explosao`, `faisca`, `fogo_loop`, `desabamento`, `curto`. Cada item cita a `fonte` (jogo + arquivo de origem) e `evidencia`.
- O executor escolhe por efeito a melhor origem entre SSF2 (`tools/ssf2`), GTA SA (`tools/extract_gta_fx.py`, `tools/extract_gta_audio.py`) e Dead Cells (`res.pak`), por contact sheet; não restringe a jogo.

- [ ] **Step 1: Write failing test** (`tests/test_subsolo_assets.py`, `unittest`): o catálogo tem todos os nomes mínimos de vfx e sons; cada arquivo existe e o PNG tem largura divisível por `frames`; cada item tem `fonte` e `evidencia` apontando para um arquivo que existe; `REA_PROVENIENCIA.json` lista cada arquivo novo com hash; nenhum nome contém `loadsc`.
- [ ] **Step 2: Run** `python3 -m unittest tests.test_subsolo_assets -v` — Expected: FAIL.
- [ ] **Step 3: Implement** `extrair_vfx.py` (reusa os leitores existentes; roda uma vez e grava tudo), escolher as origens por folha de contato (`ffmpeg tile`/`PIL`) e registrar evidência e proveniência.
- [ ] **Step 4: Run** `python3 -m unittest tests.test_subsolo_assets tests.test_rea_proveniencia -v` — Expected: OK.
- [ ] **Step 5: Commit** `git add tools/subsolo assets/rea/subsolo assets/rea/catalogo.json REA_PROVENIENCIA.json docs/rea/subsolo_vfx_evidence.json tests/test_subsolo_assets.py && git commit -m "feat(subsolo): VFX e sons extraídos via REA"`.

---

### Task 8: VFX no Subsolo (faíscas, apagão, fogo, explosões, Núcleo)

**Files:**
- Create: `scripts/subsolo/subsolo_vfx.gd`
- Modify: `scripts/subsolo/subsolo.gd`, `scripts/world/dc_sacrificio.gd` (troca as faíscas e o apagão antigos), `tests/test_subsolo_fuga.gd` (orçamento)
- Test: `tests/test_subsolo_vfx.gd`

**Interfaces:**
- Consumes: Task 7 (`catalogo.json["subsolo"]`).
- Produces (`SubsoloVfx extends Node2D`): `faisca(pos: Vector2, forca: float)`, `curto(pos: Vector2)`, `fogo(pos: Vector2, escala: float)`, `fumaca(pos: Vector2)`, `explosao(pos: Vector2, escala: float)`, `luz_emergencia(ligada: bool)`, `nucleo(carga: float)`; `var limite_particulas := 600`; `func contagem() -> int`; `func flashes_no_ultimo_segundo() -> int`; respeita `glitch.reduzir_efeitos`.

- [ ] **Step 1: Write failing test** (`tests/test_subsolo_vfx.gd`): `explosao` ×3 em sequência rápida + `fogo` + 12 `faisca` nunca passa `limite_particulas`; `flashes_no_ultimo_segundo() <= 3` com 6 explosões em 1 s; com `reduzir_efeitos` ligado os flashes caem a 0 e as partículas à metade; todos os nomes do catálogo carregam como textura; nenhuma chamada de VFX do corredor antigo (`_sparks` desenhados à mão) sobra no `dc_sacrificio.gd` (teste de texto); `contagem()` volta a 0 depois de 6 s sem novos efeitos.
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_vfx.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** o `SubsoloVfx` com os strips do catálogo (fogo/fumaça combinados com `gta_sa_fx.gd` onde o executor julgar melhor); ligar nas áreas: faíscas dos racks no `corredor_racks` e na `final`, luz de emergência na `antecamara`, fogo/explosões na `fuga`, o Núcleo e a quebra no `dc_sacrificio`; conferir por vídeo e folha de contato (60 FPS e legibilidade).
- [ ] **Step 4: Run** `tools/glitch/rodar_testes.sh subsolo` e `tools/glitch/rodar_testes.sh sacrificio` — Expected: `falhas: 0`.
- [ ] **Step 5: Commit** `git add scripts/subsolo scripts/world/dc_sacrificio.gd tests/test_subsolo_vfx.gd tests/test_subsolo_fuga.gd && git commit -m "feat(subsolo): VFX refeitos com os assets do REA"`.

---

### Task 9: ULTRAKILL via REA (VFX, sons e modelos do elenco)

**Files:**
- Create: `tools/subsolo/extrair_ultrakill.py`, `assets/rea/subsolo/ultrakill/*`, `docs/rea/subsolo_ultrakill_evidence.json`
- Modify: `assets/rea/catalogo.json`, `REA_PROVENIENCIA.json`
- Test: `tests/test_subsolo_assets.py` (acrescenta `Ultrakill`)

**Interfaces:**
- Consumes: `/home/samuel/Downloads/ULTRAKILL-SteamRIP.com/ULTRAKILL/ULTRAKILL_Data` (Unity; REA `inspect_il2cpp_metadata`/`extract_artifact`, ou `UnityPy` num venv local `tools/.venv` ignorado pelo git).
- Produces: `assets/rea/subsolo/ultrakill/<id>/` para `v1`, `gabriel`, `v2`, `minos_prime`: modelo (`.glb`), texturas, e a animação de idle/gesto mais sóbria do próprio jogo (`gesto.json` com `{origem, clipe, duracao}`); VFX de explosão e fagulha e sons (explosão, fagulha, elétrico) acrescentados ao catálogo `subsolo`; relatório do que NÃO foi possível em `docs/subsolo/PENDENCIAS.md`.

- [ ] **Step 1: Write failing test**: para cada `id` extraído existe `.glb` carregável (`GLTFDocument` no teste GDScript ou verificação de cabeçalho `glTF` no Python) e `gesto.json` com `origem` apontando para um clipe real (nome presente na lista de clipes lida do jogo); cada item tem evidência e proveniência; pelo menos 3 VFX/sons novos de ULTRAKILL no catálogo ou a razão registrada em `PENDENCIAS.md`.
- [ ] **Step 2: Run** `python3 -m unittest tests.test_subsolo_assets -v` — Expected: FAIL.
- [ ] **Step 3: Implement** a extração (começar por inventariar os bundles/prefabs dos 4 personagens com o REA, depois exportar); se um personagem não puder ser extraído com fidelidade, sai do elenco e entra em `PENDENCIAS.md` com o motivo (nada é aproximado à mão).
- [ ] **Step 4: Run** os testes Python e `tests.test_rea_proveniencia` — Expected: OK.
- [ ] **Step 5: Commit** `git add tools/subsolo assets/rea/subsolo/ultrakill assets/rea/catalogo.json REA_PROVENIENCIA.json docs/rea docs/subsolo/PENDENCIAS.md tests/test_subsolo_assets.py && git commit -m "feat(subsolo): ULTRAKILL extraído via REA"`.

---

### Task 10: Elenco 2D (Dead Cells, SSF2, Minecraft) e gestos

**Files:**
- Create: `tools/subsolo/extrair_elenco.py`, `scripts/subsolo/subsolo_elenco.gd`, `assets/rea/subsolo/elenco/*`, `docs/rea/subsolo_elenco_evidence.json`
- Modify: `assets/rea/catalogo.json`, `REA_PROVENIENCIA.json`
- Test: `tests/test_subsolo_elenco.gd`, `tests/test_subsolo_assets.py`

**Interfaces:**
- Produces: `assets/rea/subsolo/elenco/elenco.json` = lista de `{id, nome, jogo, formato ("2d"|"3d"), arquivos: {...}, gesto: {origem, quadros|clipe, duracao}, evidencia}`; `SubsoloElenco.carregar() -> Array[Dictionary]`; `SubsoloElenco.por_jogo(jogo: String) -> Array`. Itens desta tarefa: Dead Cells (Colecionador, Guilhermina, Mestre Forja, Lia, o Decapitado — sprites e animações já em `assets/` e no `res.pak`), SSF2 (Mario, Link, Samus, Kirby, Pikachu, Donkey Kong, Meta Knight, Ganondorf — via `tools/ssf2`, gesto = animação `taunt` ou, se o jogo não tiver, a pose parada sóbria do próprio SSF2), Minecraft (Steve — skin e modelo do `assets/rea/minecraft`).

- [ ] **Step 1: Write failing test**: `SubsoloElenco.carregar()` devolve os 5+8+1 itens com `formato == "2d"` (Steve em 3D é aceitável como `"3d"` se o modelo vier do jogo); cada `gesto.origem` aponta para um clipe/animação que existe nos dados de origem; nenhum item usa skin do estagiário; todos têm `evidencia` válida e proveniência; imagens carregam como `Texture2D`.
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_elenco.gd` e `python3 -m unittest tests.test_subsolo_assets -v` — Expected: FAIL.
- [ ] **Step 3: Implement** a extração e o `SubsoloElenco`; gestos escolhidos por folha de contato (cada personagem com o gesto mais próximo de respeito que o próprio jogo tem; sem gesto adequado, pose parada sóbria).
- [ ] **Step 4: Run** ambos os testes — Expected: `SUBSOLO_ELENCO ok` e OK.
- [ ] **Step 5: Commit** `git add tools/subsolo scripts/subsolo/subsolo_elenco.gd assets/rea/subsolo/elenco assets/rea/catalogo.json REA_PROVENIENCIA.json docs/rea/subsolo_elenco_evidence.json tests/test_subsolo_elenco.gd tests/test_subsolo_assets.py && git commit -m "feat(subsolo): elenco 2D extraído via REA"`.

---

### Task 11: Elenco 3D (GTA SA) e Dark Souls

**Files:**
- Create: `tools/subsolo/extrair_gta_elenco.py`, `tools/subsolo/recuperar_darksouls.py`, `assets/rea/subsolo/elenco/gta/*`
- Modify: `assets/rea/subsolo/elenco/elenco.json`, `docs/subsolo/PENDENCIAS.md`, `REA_PROVENIENCIA.json`
- Test: `tests/test_subsolo_assets.py` (acrescenta `Gta` e `DarkSouls`)

**Interfaces:**
- Produces: itens `{id, formato: "3d", ...}` para CJ (modelo já extraído em `assets/models/gta_cameo`), Sweet, Ryder e Big Smoke (modelos e texturas dos `.img/.txd` do jogo com os leitores de `tools/extract_gta_*`; gesto = animação real de `ped.ifp`/grupo de anims do jogo); `tools/subsolo/recuperar_darksouls.py` (7z + decodificação DCX/BND3, inventário em `docs/subsolo/darksouls_inventario.json` com contagens por tipo e a busca por `c4100`, `c5260`, `c5280`). Dark Souls entra no `elenco.json` só se o inventário achar `.chrbnd`/`.flver` dos três personagens; caso contrário o item é registrado em `PENDENCIAS.md` com a causa (arquivo truncado: 413 MiB de 1,7 GB, sem os `.bhd5`) e o que o usuário precisa fazer (refazer o download).

- [ ] **Step 1: Write failing test**: os 4 itens GTA existem com modelo carregável e `gesto.origem` real; o `darksouls_inventario.json` existe e é coerente (soma dos tipos = blocos lidos); `PENDENCIAS.md` cita o Dark Souls se nenhum personagem foi recuperado; nenhum item `darksouls` sem `.flver` real.
- [ ] **Step 2: Run** `python3 -m unittest tests.test_subsolo_assets -v` — Expected: FAIL.
- [ ] **Step 3: Implement** a extração de Sweet/Ryder/Big Smoke e a recuperação do Dark Souls (rodar sobre o arquivo atual; se um arquivo completo aparecer em `~/Downloads`, rodar de novo).
- [ ] **Step 4: Run** `python3 -m unittest tests.test_subsolo_assets tests.test_rea_proveniencia -v` — Expected: OK.
- [ ] **Step 5: Commit** `git add tools/subsolo assets/rea/subsolo/elenco docs/subsolo docs/rea REA_PROVENIENCIA.json tests/test_subsolo_assets.py && git commit -m "feat(subsolo): elenco GTA SA e inventário do Dark Souls"`.

---

### Task 12: Corredor de honra e despedida elevada (2D)

**Files:**
- Create: `scripts/subsolo/subsolo_homenagem.gd`
- Modify: `scripts/world/dc_sacrificio.gd`, `scripts/subsolo/subsolo.gd`
- Test: `tests/test_subsolo_homenagem.gd`

**Interfaces:**
- Consumes: `SubsoloElenco` (Tasks 10–11), `DOOR_X`, `BUDDY_X` do `dc_sacrificio.gd`.
- Produces (`SubsoloHomenagem extends Node2D`): `montar(elenco: Array)`, `posicoes() -> Array` (`[{id, x, lado, y}]`), `modo(nome: String)` com `"corredor"`, `"despedida"`, `"epilogo"`; `aparecer(id)`/`gesto(id)`; o corredor de honra ocupa `HONRA_X0..HONRA_X1` (entre a antessala e a porta, nunca além de `DOOR_X - 60`), dois lados, personagens parados em silêncio, o gesto de cada um ao passar o estagiário; na despedida todos ficam do lado de fora da porta, voltados para ele; `Homenagem` aplica a escala certa de cada personagem (altura em px proporcional à relativa no jogo de origem ou uma altura de palco uniforme documentada).

- [ ] **Step 1: Write failing test** (`tests/test_subsolo_homenagem.gd`): com o elenco completo disponível, `posicoes()` em cada modo tem `x < DOOR_X - 60` para todos (Review Focus 4); nenhuma sobreposição de personagens (distância mínima entre vizinhos > largura do menor); o gesto de cada um começa quando o estagiário passa a ±120 px e acontece uma só vez por passagem; `modo("despedida")` olha todos para o estagiário; a despedida atual continua passando pelos mesmos `beats` (a hora do `CALL_T` e do `BREAK_T` não muda).
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_homenagem.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** o nó, o corredor de honra na área `final` (câmera guiada percorrendo-o lentamente, sem tirar o controle) e a despedida com o elenco; elevar luz (fria, poeira) e som (reuso de `despedida.ogg`).
- [ ] **Step 4: Run** o teste e `tools/glitch/rodar_testes.sh sacrificio` — Expected: `SUBSOLO_HOMENAGEM ok` e `falhas: 0`.
- [ ] **Step 5: Commit** `git add scripts/subsolo scripts/world/dc_sacrificio.gd tests/test_subsolo_homenagem.gd && git commit -m "feat(subsolo): corredor de honra e despedida com o elenco"`.

---

### Task 13: Cena 3D e epílogo com o elenco

**Files:**
- Create: `scripts/subsolo/subsolo_cena3d.gd`, `docs/subsolo/ganchos_efetivado.patch`
- Modify (sem commit): `scripts/efetivado_cutscene.gd` e o que for preciso em `scripts/efetivado/*`
- Modify: `scripts/world/dc_sacrificio.gd` (epílogo)
- Test: `tests/test_subsolo_cena3d.gd`

**Interfaces:**
- Produces: `SubsoloCena3D.montar(palco: Node3D, elenco: Array) -> Array[Node3D]` (posiciona os personagens 3D e os billboards 2D do lado de fora da porta, nunca na câmara do Núcleo) e `SubsoloCena3D.posicoes_mundo() -> Array`; ganchos mínimos no `efetivado_cutscene.gd` via patch (chamar `montar` depois de montar o palco); epílogo 2D: `SubsoloHomenagem.modo("epilogo")` com o estagiário oculto (`hides_player()`), o elenco do lado de fora e cartela FIM intacta.

- [ ] **Step 1: Write failing test** (`tests/test_subsolo_cena3d.gd`): `montar` devolve um nó por item do elenco; cada `global_position.z` fica do lado de fora da câmara (menos que a coordenada da porta no eixo do palco; constante lida do `efetivado_set_antessala.gd`); nenhum item dentro do volume da câmara do Núcleo (Review Focus 4); `epilogo` do `dc_sacrificio` posiciona o elenco com `x < DOOR_X - 60` e o estagiário segue oculto.
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_cena3d.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** a montagem 3D (modelos extraídos nas Tarefas 9–11 e sprites 2D como billboards; o que ficar melhor), os ganchos por patch e o epílogo; conferir por vídeo e folha de contato.
- [ ] **Step 4: Run** o teste, `tools/glitch/rodar_testes.sh efetivado` e `sacrificio` — Expected: `falhas: 0`.
- [ ] **Step 5: Commit** só os arquivos novos e do `dc_sacrificio.gd`: `git add scripts/subsolo docs/subsolo scripts/world/dc_sacrificio.gd tests/test_subsolo_cena3d.gd && git commit -m "feat(subsolo): elenco na cena 3D e no epílogo"`.

---

### Task 14: O Núcleo e a quebra elevados

**Files:**
- Modify: `scripts/world/dc_sacrificio.gd`, `scripts/subsolo/subsolo_vfx.gd`
- Test: `tests/test_subsolo_vfx.gd` (acrescenta seção `nucleo`)

**Interfaces:**
- Consumes: `SubsoloVfx.nucleo(carga: float)`, VFX de ULTRAKILL/SSF2/GTA do catálogo.
- Produces: o Núcleo corrompido (carga 0→1.3 já existente em `_charge_goal`) com VFX do catálogo, pulso de luz, rachaduras e a quebra para o 3D mais forte, sem passar de 3 flashes/s; a `FLICKERS` atual mantida.

- [ ] **Step 1: Write failing test**: a 8 valores de `carga` entre 0 e 1.3, `nucleo()` produz contagem de partículas monótona até o limite; os 5 `FLICKERS` continuam e o total de flashes por segundo ≤ 3 durante `despedida` simulada (Review Focus 5); a fase `corte` ainda emite `request_3d` uma vez.
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_vfx.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** o visual do Núcleo e da quebra com os efeitos do catálogo; conferir por vídeo.
- [ ] **Step 4: Run** `tools/glitch/rodar_testes.sh subsolo` e `sacrificio` — Expected: `falhas: 0`.
- [ ] **Step 5: Commit** `git add scripts/world/dc_sacrificio.gd scripts/subsolo tests/test_subsolo_vfx.gd && git commit -m "feat(subsolo): Núcleo e quebra elevados"`.

---

### Task 15: Integração, vídeo, FPS e documentação

**Files:**
- Create: `tools/subsolo/capturar_subsolo.gd`, `docs/subsolo/LEIAME.md`, `docs/subsolo/captures/subsolo.webm`
- Modify: `NOTES.md` (só se `git diff --stat NOTES.md` estiver vazio), `docs/subsolo/PENDENCIAS.md`
- Test: `tests/test_subsolo_fluxo.gd` (acrescenta `_percurso_completo` e `_fps`)

**Interfaces:**
- Produces: o percurso completo por API (`start_alarm` → elevador → áreas 1–6 → `final` → despedida → corte → epílogo) em `tests/test_subsolo_fluxo.gd`; `tools/subsolo/capturar_subsolo.gd` (`--write-movie`, joga o percurso inteiro); `docs/subsolo/LEIAME.md` com o mapa, os puzzles, os atalhos de teste e a nota do Dark Souls.

- [ ] **Step 1: Write failing test**: `_percurso_completo` chega ao `epilogo` pelo `start_from_datacenter` em tempo simulado de 8–12 min de jogo normal (conta passos; limites medidos) e termina com `completed_missions["nucleo_salvo"]`; `_fps`: média de 60 FPS (ms por frame ≤ 18 em headless com os VFX no pior caso) e nenhum nó órfão novo depois do percurso; nenhum `loadsc`, `fake_*` ou `cursor_ghost` carregado durante o percurso (texto das texturas e dos nomes de glitch tocados).
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script res://tests/test_subsolo_fluxo.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** os ajustes que o teste mostrar; gravar `docs/subsolo/captures/subsolo.webm` (webm vp9, a partir do `.avi`) e conferir por folha de contato (um quadro a cada 2,4 s) a legibilidade, a câmera e o VFX; escrever o LEIAME e atualizar as pendências.
- [ ] **Step 4: Run** `tools/glitch/rodar_testes.sh` (suíte inteira) e `python3 -m unittest discover -s tests -p "test_*.py"` — Expected: `falhas: 0` e OK.
- [ ] **Step 5: Commit** `git add tools/subsolo docs/subsolo tests/test_subsolo_fluxo.gd && git commit -m "docs(subsolo): vídeo, leia-me e percurso completo"`.

---

## Self-review

- **Cobertura do spec:** mapa misto em 7 áreas (T2–T5), puzzles (T4), fuga com incêndio/explosões/desabamento (T5), câmera guiada + cenas curtas (T6), VFX refeito via REA (T7–T8, T14), limpeza do GTA/seta/janelas (T1), homenagem em corredor, despedida, 3D e epílogo (T12–T13) com elenco de todos os jogos (T9–T11), câmara só com o estagiário (T12–T13, Review Focus 4), ULTRAKILL e Dark Souls (T9, T11), vídeo, FPS e documentação (T15).
- **Desvio registrado:** o spec diz "nó `DcSubsolo` filho do `game.gd`"; o plano o cria dentro do `dc_sacrificio.gd`, que já é dono da fase e da câmera de cinema e está limpo no git, deixando só um gancho no `game.gd`. Custo se errado: mover a criação para o `game.gd` com mais um hunk no patch.
- **Risco declarado:** a Tarefa 11 do Dark Souls depende de um arquivo completo que hoje não existe; o plano entrega o inventário e a pendência, não personagens.
- **Consistência de nomes:** `SubsoloMapa`, `SubsoloPuzzles`, `SubsoloFuga`, `SubsoloDiretor`, `DcSubsolo`, `SubsoloVfx`, `SubsoloElenco`, `SubsoloHomenagem`, `SubsoloCena3D`, `fuga_iniciada`, `reiniciar_no_checkpoint`, `camera_para`, `world_h` iguais em todas as tarefas.
