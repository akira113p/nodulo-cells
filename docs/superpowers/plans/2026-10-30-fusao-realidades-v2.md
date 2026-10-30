# Fusão de realidades v2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fazer os universos da fusão no corredor do Data Center se misturarem (táxi que atropela com regras do Smash e joga o estagiário nos blocos, "DEMITIDO", estrelas, pulo quadrado, barra de itens, som por mundo…) e prender as rachaduras ao cenário.

**Architecture:** A v1 (`scripts/glitch/glitch_fusao.gd`, ~1500 linhas) continua dona das peças e ganha ganchos pequenos. O que é novo entra em arquivos focados, filhos dela: regras puras (`fusao_regras.gd`), HUD (`fusao_hud.gd`), trânsito/atropelamento (`fusao_transito.gd`) e som de zona (`fusao_ambiente.gd`). Roteiro em `assets/glitch/timeline.json` (ação `fusao`), números em `assets/glitch/fusao.json`. Sprites do GTA saem do mesmo script do Blender da v1.

**Tech Stack:** Godot 4.7.2 (GDScript), Blender 5.2 + INU Tools fixado (`4389b70`), Python 3 + Pillow (sem numpy).

**Spec:** `docs/superpowers/specs/2026-10-30-fusao-realidades-v2-design.md`

## Global Constraints

- Nada de personagem famoso (Steve, Herobrine, Kirby, lutadores de franquias): só os originais do projeto (Minerador de Dados, Vigia, Bólido, Kiko).
- Não copiar a tela de morte do GTA: "DEMITIDO" com a fonte do próprio projeto (`berylium_48` do `dc_overlay`), estrelas desenhadas por nós.
- Sem dano de verdade e sem game over: a vida não cai; o estagiário levanta onde caiu.
- Não mexer na despedida nem no 3D; não voltar a jogar itens do céu no corredor.
- CPU da fusão < ~1 ms por quadro; nenhum passe de pós de tela inteira novo (o cinza do "DEMITIDO" entra no pós do glitch que já existe).
- SafetyGovernor: no máximo 3 flashes/s; nada piscando acima de 2 Hz; "Reduzir efeitos" (F10) vale para câmera lenta, tremor e volume.
- Assets de outros jogos só dos arquivos do autor, com origem no `CREDITOS.md`.
- Cada parada do jogador ≤ ~3 s seguidos.
- Os 4 testes do glitch (`test_glitch_core`, `test_glitch_systems`, `test_glitch_robustez`, `test_glitch_fusao`) passam headless a cada tarefa.
- Commits: só os arquivos da própria tarefa (`git add <arquivos>`; o repositório tem trabalho de outras sessões não commitado — nunca `git add -A`), mensagem em português com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

Comando dos testes (`G` = Godot do projeto):

```bash
G="/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64"
timeout 300 "$G" --headless --path . --script res://tests/test_glitch_fusao.gd 2>&1 | grep -E "SCRIPT ERROR|FALHOU|GLITCH_FUSAO"
```

## Review Focus

1. Jogador no ar (pulo, rolamento, mergulho) quando chega na faixa: o atropelamento espera ele pousar e mesmo assim acontece — teste na Task 6.
2. Atropelamento depois que o chão de blocos já quebrou (estabilizou antes) ou sem bloco no ponto de pouso: cai no chão normal, em pé, sem atravessar `ground_y`, e o controle volta — teste na Task 6.
3. Mergulho numa coluna que ainda está subindo ou que já sumiu: não conta bloco, não quebra nada, não dá erro — teste na Task 4.
4. Estabilização (ou fim da cena) no meio do táxi/"DEMITIDO"/pulo quadrado/estagiário carregando: solta o controle, tira o cinza, devolve o material do sprite e o `jump_shape`, limpa o HUD — teste na Task 6 e na Task 7.
5. Pisca da estrela nova e do semáforo: frequência ≤ 2 Hz — teste na Task 5.

---

### Task 1: Regras puras + rachaduras presas ao cenário

**Files:**
- Create: `scripts/glitch/fusao_regras.gd`
- Modify: `scripts/glitch/glitch_fusao.gd` (screen KO: `_tick_ko`, `_draw_tela`, `_reset`)
- Modify: `scripts/glitch/glitch_punch.gd` (`start`, `tick`, `_reset_all`, `_end`, abertura do rasgo em `_b3`/linha ~403)
- Test: `tests/test_glitch_fusao.gd`, `tests/test_glitch_systems.gd` (`_punch`)

**Interfaces:**
- Produces (`const Regras := preload("res://scripts/glitch/fusao_regras.gd")`, `extends RefCounted`, tudo `static`):
  - `ancora(canvas0: Transform2D, agora: Transform2D) -> Transform2D` = `agora * canvas0.affine_inverse()`
  - `pulo_quadrado(t: float, altura: float, tempo_ar: float, passo: float) -> float` (altura acima do chão, ≥ 0)
  - `lancamento(k: float, de: Vector2, para: Vector2, altura: float) -> Vector2` (k 0..1, arco parabólico)
  - `volume_zona(x: float, x0: float, x1: float, borda: float) -> float` (1 dentro, cai linear até 0 a `borda` px fora)
  - `empilha(barra: Array, tipo: String) -> Array` (9 espaços `{"tipo": String, "n": int}` ou `{}`; empilha até 64 no mesmo tipo, senão primeiro vazio; cheio → barra igual)

- [ ] **Step 1: Write the failing tests**

Em `test_glitch_fusao.gd`, nova seção `_regras()` (chamada em `_run` antes das outras) e, em `_smash`, o KO preso ao cenário:

```gdscript
func _regras() -> bool:
	var R = preload("res://scripts/glitch/fusao_regras.gd")
	var c0 := Transform2D(0.0, Vector2(-300, 0))
	expect(R.ancora(c0, Transform2D(0.0, Vector2(-500, 12))).origin.is_equal_approx(Vector2(-200, 12)), "âncora segue a câmera")
	var H := 92.16  # 480² / (2·1250)
	var T := 0.768  # 2·480 / 1250
	expect(R.pulo_quadrado(0.0, H, T, 6.0) == 0.0 and R.pulo_quadrado(T, H, T, 6.0) == 0.0, "pulo quadrado começa e termina no chão")
	expect(absf(R.pulo_quadrado(T * 0.5, H, T, 6.0) - snappedf(H, 6.0)) <= 6.0, "segura no alto na mesma altura do pulo normal")
	expect(fmod(R.pulo_quadrado(T * 0.2, H, T, 6.0), 6.0) == 0.0, "anda em degraus de 6 px")
	expect(R.lancamento(0.0, Vector2(1300, 570), Vector2(640, 570), 260.0).is_equal_approx(Vector2(1300, 570)), "voo começa no ponto de impacto")
	expect(R.lancamento(0.5, Vector2(1300, 570), Vector2(640, 570), 260.0).y < 330.0, "voo sobe ~260 px no meio")
	expect(R.volume_zona(500, 300, 880, 200) == 1.0 and R.volume_zona(1080, 300, 880, 200) == 0.0, "volume por zona")
	var b := []
	for i in 66:
		b = R.empilha(b, "grama")
	expect(b.size() == 9 and int(b[0].n) == 64 and int(b[1].n) == 2, "pilha de 64 por espaço")
	return true
```

Em `_smash`, depois do impacto (estado `"vidro"`), mova a câmera de teste e confira que a camada da tela acompanha:

```gdscript
	root.canvas_transform = Transform2D(0.0, Vector2(-150, 0))
	f.tick(DT)
	expect((f._tela_layer as CanvasLayer).transform.origin.x < -100.0, "rachaduras do screen KO presas ao cenário")
	root.canvas_transform = Transform2D.IDENTITY
```

Em `test_glitch_systems.gd::_punch`, depois do impacto do soco, o mesmo com `p._wall.transform` (rachaduras do soco presas ao cenário) e `expect(p.rift.anchor == "world", ...)`.

- [ ] **Step 2: Run tests to verify they fail**

Run: o comando dos testes (e o mesmo para `test_glitch_systems.gd` com `GLITCH_SYSTEMS`).
Expected: FAIL (`fusao_regras.gd` não existe; transform da camada continua identidade).

- [ ] **Step 3: Implement**

`fusao_regras.gd` com as cinco funções acima. `pulo_quadrado` é um trapézio quantizado:

```gdscript
static func pulo_quadrado(t: float, altura: float, tempo_ar: float, passo: float) -> float:
	if t <= 0.0 or t >= tempo_ar:
		return 0.0
	var k := t / tempo_ar
	var h := altura * minf(1.0, minf(k / 0.35, (1.0 - k) / 0.35))
	return floorf(h / passo) * passo
```

Screen KO: ao entrar em `"vidro"` guardar `_ko.canvas0 = get_viewport().get_canvas_transform()`; a cada `tick` com `_ko` no vidro/escorrega/cai/fim, `_tela_layer.transform = Regras.ancora(_ko.canvas0, agora)`; identidade no voo e quando `_ko` acaba e em `_reset`. Soco: guardar `_canvas0` no `start()`, aplicar `Regras.ancora` em `_wall.transform` e `_in_layer.transform` em todo `tick` enquanto houver rachadura/caco; abrir o rasgo do soco com `"anchor": "world"` (mantém `"pos": P`); identidade em `_reset_all`/`_end`.

- [ ] **Step 4: Run tests to verify they pass** — os quatro testes do glitch. Expected: `GLITCH_CORE ok`, `GLITCH_SYSTEMS ok`, `GLITCH_ROBUSTEZ ok`, `GLITCH_FUSAO ok`.

- [ ] **Step 5: Commit** — `scripts/glitch/fusao_regras.gd`, `glitch_fusao.gd`, `glitch_punch.gd`, os dois testes. Mensagem: `fix(glitch): rachaduras presas ao cenário e regras da fusão v2`.

---

### Task 2: Táxi, semáforo e sons de zona (assets)

**Files:**
- Modify: `tools/gta/render_fusao_blender.py` (`render_car` vira genérico; semáforo em `PROPS`)
- Modify: `tools/gta/montar_fusao.py` (ponto da janela do motorista por ângulo)
- Modify: `tools/fusao/sintetizar_sons.py` (três ambientes em laço)
- Create (gerados): `assets/sprites/gta_fusao/taxi.png`, `assets/sprites/gta_fusao/<semaforo>.png`, `assets/audio/fusao/amb_cidade.wav`, `amb_blocos.wav`, `amb_plateia.wav`
- Test: `tests/test_glitch_fusao.gd::_arquivos`

**Interfaces:**
- Produces (`assets/sprites/gta_fusao/manifest.json`): chave `"taxi"` com o mesmo formato de `"carro"` (`headings`, `wheel_phases`, `anchor`…, cores carcols `[6, 1]`); em `"carro"` e `"taxi"`, `"janela": [[x, y], …]` (um ponto por heading, px do quadro); `props["semaforo"]` com o formato dos outros props.
- Produces (`assets/glitch/fusao.json`, nova seção `"transito"`): `semaforo_x`, `luzes` (`{"vermelho": [dx, dy], "amarelo": […], "verde": […]}` em px do mundo relativos ao pé, medidos no sprite), `faixa` `[x0, x1]`, `taxi_x`, `amarelo_s` 0.6, `porcentagem` 87, `voo_s` 1.1, `voo_altura` 260, `pouso_x` 640, `demitido_s` 2.2, `fuga_vel` 700.

- [ ] **Step 1: Write the failing test** — em `_arquivos`: `ResourceLoader.exists` para `taxi.png`, o png do semáforo e os três `amb_*.wav`; `f.gta_meta.taxi.janela.size() == f.gta_meta.taxi.headings.size()`; `f.cfg.transito.porcentagem == 87`.
- [ ] **Step 2: Run** — Expected: FAIL (arquivos não existem).
- [ ] **Step 3: Implement**
  - Extrair para `assets/models/gta_fusao/source_local/` com `tools/extract_gta_img.py`: `taxi.dff taxi.txd` e o semáforo escolhido com o TXD dele (`cj_traffic_light3.dff`/`cj_traffic.txd` ou `mtraffic1.dff`/`mitraffic.txd`; escolher o que tem < ~6 m e lê bem de lado; verificar no preview).
  - `render_car(import_one_dff, import_txd, manifest, nome: str, cores: tuple, chave: str)`; táxi com carcols 6/1 = `(215, 142, 16)` e `(245, 245, 245)`; cores sempre por `srgb_to_linear`.
  - `montar_fusao.py`: para cada heading (fase de roda 0), `janela` = centróide dos pixels opacos com luminância < 24 na metade de cima do quadro, já no recorte comum.
  - Ambientes (6 s, laço sem emenda por crossfade de 0,3 s nas pontas, mono 44,1 kHz): cidade = ronco grave filtrado + sirene distante varrendo 600↔900 Hz uma vez; blocos = vento (ruído em banda com AM lento) + 3–4 pios curtos; plateia = murmúrio (várias bandas de ruído 300–1500 Hz com AM 4–7 Hz).
  - Medir `luzes` no sprite do semáforo e preencher `"transito"` no `fusao.json`.
  - Rodar Blender (`blender --background --factory-startup --python tools/gta/render_fusao_blender.py`), o sintetizador e `"$G" --headless --path . --import`.
- [ ] **Step 4: Run** — Expected: PASS; preview do táxi (amarelo) e do semáforo conferido a olho.
- [ ] **Step 5: Commit** — scripts das ferramentas, sprites/sons gerados (+ `.import`), `fusao.json`, teste. **Não** commitar `source_local/`. Mensagem: `feat(glitch): táxi, semáforo e sons de zona da fusão`.

---

### Task 3: Pulo quadrado

**Files:**
- Modify: `scripts/player.gd` (bloco do pulo, ~linha 459, e gravidade, ~linha 477)
- Modify: `scripts/glitch/glitch_fusao.gd` (`blocos_em`, ajuste de `jump_shape` no `tick`, limpeza em `_reset`)
- Test: `tests/test_glitch_fusao.gd`

**Interfaces:**
- Consumes: `Regras.pulo_quadrado`.
- Produces: `player.jump_shape: String` ("" ou "quadrado"); `fusao.blocos_em(x: float) -> bool` (coluna pousada, não quebrada, de qualquer pedaço de chão de blocos).

- [ ] **Step 1: Write the failing test** — `_pulo_quadrado()`: com blocos ativos e o jogador falso em `x` sobre eles, `f.tick(DT)` → `game.player.jump_shape == "quadrado"`; fora dos blocos → `""`; depois de `f.start("estabiliza")` + 3 s → `""`. No player real (instanciar `scripts/player.gd` como em `tests/test_*` existentes que usam o player), com `jump_shape = "quadrado"`, simular um pulo: a altura máxima fica a ±6 px de `jump_force²/(2·gravity)` e o tempo até pousar a ±2 quadros de `2·|jump_force|/gravity`.
- [ ] **Step 2: Run** — Expected: FAIL (`blocos_em`/`jump_shape` não existem).
- [ ] **Step 3: Implement** — `player.gd`: `var jump_shape := ""`, `var _jq_t := -1.0`, `var _jq_base := 0.0`; no pulo do chão com `jump_shape == "quadrado"` marca `_jq_t = 0` e `_jq_base = position.y`; enquanto `_jq_t >= 0` e não mergulhando e sem pulo duplo, `position.y = _jq_base - Regras.pulo_quadrado(_jq_t, H, T, 6.0)` (H, T pela fórmula acima) e `velocity.y = 0`; termina em T (pousa) ou se mergulhar/pular de novo. `glitch_fusao`: `blocos_em`; no `tick`, `game.player.jump_shape = "quadrado" if blocos_em(px) else ""` só quando `player.on_ground` (não muda no ar); `""` no `_reset`. Poeira de bloco + `bloco_por_*` na decolagem e no pouso.
- [ ] **Step 4: Run** — Expected: PASS (os 4 testes).
- [ ] **Step 5: Commit** — `player.gd`, `glitch_fusao.gd`, teste. `feat(glitch): pulo quadrado em cima dos blocos`.

---

### Task 4: Quebrar bloco com o mergulho + barra de itens

**Files:**
- Create: `scripts/glitch/fusao_hud.gd` (CanvasLayer `layer = 7`; nesta tarefa só a barra)
- Modify: `scripts/glitch/glitch_fusao.gd` (`quebra_bloco`, ligação ao sinal `slammed_ground`, cria o HUD em `_ready`)
- Test: `tests/test_glitch_fusao.gd`

**Interfaces:**
- Consumes: `Regras.empilha`, sinal `player.slammed_ground(impact_pos: Vector2)`.
- Produces: `fusao.quebra_bloco(x: float) -> String` ("grama", "terra", "pedra" ou ""); `fusao._on_slam(pos: Vector2) -> void` (ligado ao `slammed_ground`); `fusao.hud` (`fusao_hud.gd`): `var barra: Array`, `func barra_adiciona(tipo: String) -> void`, `func limpa() -> void`, `func visivel_barra() -> bool`.

- [ ] **Step 1: Write the failing test** — `_barra()`: chão de blocos pousado; `f.quebra_bloco(x_de_uma_coluna) == "grama"` e a mesma coluna depois devolve `"terra"`; `f._on_slam(Vector2(x, 570))` põe 1 item na `f.hud.barra`; coluna ainda subindo (`_mc_t` < `t_in`) e coluna `gone` → `""` e a barra não muda (Review Focus 3); `x` fora de qualquer coluna → `""`; estabiliza → `f.hud.barra` vazia e `not f.hud.visivel_barra()`.
- [ ] **Step 2: Run** — Expected: FAIL.
- [ ] **Step 3: Implement** — cada coluna ganha `"linhas": Array` (cópia de `cfg.minecraft.linhas`); quebrar tira a primeira linha e repete a última no fim (o chão não abre buraco), devolve o tipo pelo nome da textura (`grass_block_side`→grama, `dirt`→terra, `stone`→pedra); partículas de quebra (já existem) + um bloquinho que pula e voa para o espaço da barra. HUD: 9 espaços de 40 px centrados em `y = vp.y - 160` (acima das legendas), aparece no primeiro item, cada espaço com a textura do bloco e o contador. `_on_slam` ligado em `on_start` (desligado em `on_stop`).
- [ ] **Step 4: Run** — Expected: PASS.
- [ ] **Step 5: Commit** — `fusao_hud.gd`, `glitch_fusao.gd`, teste. `feat(glitch): quebrar bloco com o mergulho e barra de itens`.

---

### Task 5: Estrelas de procurado, Vigia no volante e o Forja reagindo

**Files:**
- Modify: `scripts/glitch/fusao_hud.gd` (estrelas)
- Modify: `scripts/glitch/glitch_fusao.gd` (silhueta do Vigia no carro; fala do Forja; 1ª estrela quando o Greenwood some)
- Modify: `assets/glitch/timeline.json` (remove o evento `f_procurado`)
- Test: `tests/test_glitch_fusao.gd`

**Interfaces:**
- Consumes: `gta_meta.carro.janela` (Task 2), `manager.scene._say(who: String, text: String, dur: float)`, `manager.scene.line`.
- Produces: `hud.estrelas: int`, `func acende_estrela() -> void` (máx. 6), `func estrela_brilho(t: float) -> float` (pisca da estrela nova, ≤ 2 Hz, 1,5 s).

- [ ] **Step 1: Write the failing test** — `_estrelas()`: depois do ciclo do Greenwood (`_carro`), `f.hud.estrelas == 1`; com uma cena falsa (`manager.scene` = objeto com `line` e `_say` gravando a chamada) a fala `"Quem estacionou isso no meu Data Center?!"` foi pedida uma vez, e se `scene.line != ""` ela espera; `estrela_brilho` amostrado a 60 Hz por 1,5 s troca de aceso/apagado no máximo 3 vezes por segundo (Review Focus 5); estabiliza → `estrelas == 0`. Roteiro sem `f_procurado`.
- [ ] **Step 2: Run** — Expected: FAIL.
- [ ] **Step 3: Implement** — estrelas: 6 espaços de 28 px logo abaixo da caixa do HUD do glitch (`Rect2(vp.x - 236, 96, 220, 28)`), estrela de 5 pontas desenhada com `draw_colored_polygon` (apagada: contorno escuro; acesa: dourado). Vigia: nó `_volante` (Node2D) filho da camada `carro` depois do sprite, desenha silhueta de capacete escura no ponto `janela` do heading atual (escala do carro aplicada) e põe a lanterninha (halo pequeno) na camada `luz`; some quando o carro some. Forja: ao apagar o carro, `_forja_pendente = 4.0`; a cada `tick`, se `scene.line == ""`, `scene._say("Mestre Forja", …, 2.6)` e zera; desiste quando o tempo acaba.
- [ ] **Step 4: Run** — Expected: PASS.
- [ ] **Step 5: Commit** — `fusao_hud.gd`, `glitch_fusao.gd`, `timeline.json`, teste. `feat(glitch): estrelas de procurado, Vigia no volante e o Forja reagindo`.

---

### Task 6: Faixa de pedestre, táxi e o atropelamento com regras do Smash + "DEMITIDO"

**Files:**
- Create: `scripts/glitch/fusao_transito.gd` (Node2D filho da fusão)
- Modify: `scripts/glitch/glitch_fusao.gd` (cria o trânsito; peça `"faixa"` em `PECAS`; `locks_player`/`blocks_farewell`/`_estabiliza`/`_reset` repassam; semáforo, faixa e táxi entram no `_start_gta`)
- Modify: `scripts/glitch/fusao_hud.gd` (`demitido(dur)`, `demitido_ativo()`, aviso "readmitido")
- Modify: `scripts/glitch/glitch_post.gd` + `assets/shaders/glitch_master.gdshader` (`var cinza := 0.0`, entra em `_needs_pass`, uniforme `cinza`: `col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), cinza)` antes do `COLOR`)
- Modify: `assets/glitch/timeline.json` (`f_faixa`; `f_smash` passa a depender dele), `assets/glitch/texts.ptbr.json` (`"F-rh-1": "O RH te readmitiu. Volte ao trabalho."`)
- Test: `tests/test_glitch_fusao.gd`

**Interfaces:**
- Consumes: `Regras.lancamento`, `fusao._sprite(meta, parent)`, `fusao._stream(it, t, tint)`, `fusao._spawn(p)`, `fusao._snd(k, db, gap, pitch)`, `fusao.blocos_em(x)`, `hud.acende_estrela()`, `manager.cam` (`hitstop`, `slowmo`, `add_trauma`), `cfg.transito` (Task 2).
- Produces (`fusao_transito.gd`): `var fusao: Node2D`, `var estado: String` ("" · "espera" · "faixa" · "amarelo" · "verde" · "batida" · "voo" · "chao" · "demitido" · "fim"), `var luz: String` ("vermelho"/"amarelo"/"verde"), `func carrega() -> void` (com a rua), `func arma() -> void` (peça `"faixa"`), `func tick(gdt: float, dt: float) -> void`, `func locks_player() -> bool`, `func blocks_farewell() -> bool`, `func estabiliza() -> void`, `func reset() -> void`, `var porcentagem: int`.

- [ ] **Step 1: Write the failing test** — `_atropelamento()`:
  - rua + trânsito carregados, `luz == "vermelho"`; `f.start("faixa")`; jogador entra na faixa → `locks_player()` verdadeiro; luz vai `amarelo` (0,6 s) → `verde`; o táxi bate quando a frente dele cruza o x do jogador; durante o voo o jogador segue `Regras.lancamento` (y sobe ≥ 200 px) e `porcentagem == 87`;
  - pousa em `pouso_x` com `position.y == ground_y` e `on_ground`; `hud.demitido_ativo()` e `manager.post.cinza > 0.9`; depois de `demitido_s` + 0,5 s: `not locks_player()`, `post.cinza == 0`, `hud.estrelas == 2`, aviso "F-rh-1" pedido, táxi some pela esquerda;
  - **Review Focus 1:** jogador no ar (`on_ground = false`, `position.y = ground_y - 80`) ao entrar na faixa → o sinal só abre depois que ele pousa e o atropelamento acontece;
  - **Review Focus 2:** com o chão de blocos já quebrado, o pouso é no chão normal, em pé, `position.y == ground_y`;
  - **Review Focus 4:** `f.start("estabiliza")` no meio do voo e no meio do "DEMITIDO" → em ≤ 0,5 s: `not locks_player()`, `post.cinza == 0`, `player.rotation == 0`, `hud.estrelas == 0`;
  - pisca do semáforo/estrela ≤ 2 Hz (reaproveita o ajudante da Task 5).
- [ ] **Step 2: Run** — Expected: FAIL.
- [ ] **Step 3: Implement**
  - `carrega()`: semáforo (sprite com o shader de streaming, mesmo efeito dos props), faixa no chão (listras brancas 10 px, desenho no `_draw`), táxi parado em `taxi_x` virado para a esquerda (heading −180), fumaça de escapamento; luz `vermelho` com brilho no ponto `luzes.vermelho` (camada aditiva `luz` da fusão).
  - `arma()` → `"espera"`; quando o x do jogador entra em `faixa` e ele está no chão → `"faixa"` (trava), 0,5 s depois `"amarelo"` (`amarelo_s`), depois `"verde"` (ronco `motor`, `pneu`); o táxi acelera para a esquerda (`fuga_vel`); impacto quando `taxi_x_frente <= player.x` → `cam.hitstop(120)`, faísca `effect_heavyHit`, `sw_brawl_hit_H`, `porcentagem` sobe de 0 a 87 em 0,3 s (desenhada acima do jogador com a fonte do HUD do SSF2, mesmo `_pct` da fusão).
  - Voo (`voo_s`): `player.position = Regras.lancamento(k, impacto, Vector2(pouso_x, ground_y), voo_altura)`, `player.velocity = Vector2.ZERO`, `player.rotation` girando; pouso: rotação 0, poeira de bloco se `blocos_em(pouso_x)`, senão poeira comum; quique de 0,15 s.
  - "DEMITIDO": `cam.slowmo(400, 400)`, `manager.post.cinza` sobe a 1 em 0,25 s, `hud.demitido(demitido_s)` (texto "DEMITIDO" grande no centro, fonte `berylium_48` do `dc_overlay`); no fim: `cinza` volta a 0 em 0,3 s, aviso `F-rh-1` (`manager._on_action({"do": "gag", "text": "F-rh-1", "kind": "toast", "dur": 2.4})`), `hud.acende_estrela()`, `fusao.carregando_estagiario()` (Task 7; antes dela, chamada protegida por `has_method`), solta o controle.
  - `estabiliza()`/`reset()`: solta tudo, `post.cinza = 0`, `player.rotation = 0`, remove sprites.
  - Roteiro: `f_faixa` `{"after": "f_carro", "dt": 3.2}` → `{"do": "fusao", "peca": "faixa"}`; `f_smash` passa a `{"after": "f_faixa", "dt": 6.0, "x": 1150.0}`. Ajustar x de props da v1 se a faixa/semáforo/táxi não couberem (folga entre x 1200 e 1450).
- [ ] **Step 4: Run** — Expected: PASS (os 4 testes).
- [ ] **Step 5: Commit** — `fusao_transito.gd`, `glitch_fusao.gd`, `fusao_hud.gd`, `glitch_post.gd`, `glitch_master.gdshader`, `timeline.json`, `texts.ptbr.json`, `fusao.json`, teste. `feat(glitch): faixa de pedestre, táxi que atropela com regras do Smash e DEMITIDO`.

---

### Task 7: Estagiário carregando + segundo chão de blocos com a trinca do smash + som de zona

**Files:**
- Create: `assets/shaders/fusao_lowres.gdshader` (uniforme `bloco: float` em texels; amostra no centro do bloco)
- Create: `scripts/glitch/fusao_ambiente.gd` (Node com 3 `AudioStreamPlayer` em laço)
- Modify: `scripts/glitch/glitch_fusao.gd` (`carregando_estagiario()`, 1ª entrada na zona do GTA; segundo pedaço de chão em `_start_smash`; trinca no smash; liga o ambiente)
- Modify: `assets/glitch/fusao.json` (`"zonas"`: `gta` `[920, 1450]`, `borda` 200; `"smash.chao_meia_largura"`: 200)
- Test: `tests/test_glitch_fusao.gd`

**Interfaces:**
- Consumes: `Regras.volume_zona`, `cfg.minecraft` (mesma onda da v1 para o segundo pedaço).
- Produces: `fusao.carregando_estagiario() -> void` (material do `player.sprite_node` trocado e devolvido: bloco 4 → 2 → 1 em 0,8 s); `fusao_ambiente.gd`: `func tick(dt: float, x: float, falando: bool) -> void`, `func zona(nome: String, x0: float, x1: float, ligada: bool) -> void`, `func estabiliza() -> void`, `func volumes() -> Dictionary` (nome → linear 0..1, para teste).

- [ ] **Step 1: Write the failing test** — `_carregando()`: `carregando_estagiario()` troca o material e, depois de 0,9 s, o material original volta (mesmo objeto, inclusive `null`); estabiliza no meio também devolve (Review Focus 4). `_chao_smash()`: ao começar o smash aparece um segundo grupo de colunas sob `_sm.x ± 200`; no golpe do smash ≥ 4 colunas desse grupo têm estágio de trinca ≥ 5 e 2–3 estouram; estabiliza limpa os dois grupos. `_ambiente()`: com o jogador em x 500 e blocos ativos, `volumes().blocos > 0.9`, `cidade < 0.1`; em x 1200 com a rua ativa, `cidade > 0.9`; falando (`falando = true`) os volumes caem pelo menos a metade; estabiliza → todos 0 em ≤ 1 s.
- [ ] **Step 2: Run** — Expected: FAIL.
- [ ] **Step 3: Implement** — o segundo pedaço reaproveita a criação de colunas da v1 (extrair a criação de `_start_minecraft` para `_cria_chao(x0, x1, origem, grupo: int)`); no smash, onda de choque descendo da plataforma até o chão (linha clara que desce em 0,15 s) e trinca. Ambiente: volume em dB = `linear_to_db(v * 0.35)` com troca suave de 0,5 s; `-8 dB` a mais quando falando; zonas ligadas quando cada peça começa e desligadas na estabilização. Estagiário carregando na primeira vez que o x dele entra na zona `gta` com a rua ativa.
- [ ] **Step 4: Run** — Expected: PASS.
- [ ] **Step 5: Commit** — shader, `fusao_ambiente.gd`, `glitch_fusao.gd`, `fusao.json`, teste. `feat(glitch): estagiário carregando, trinca do smash e som de cada mundo`.

---

### Task 8: Captura, cena inteira e documentação

**Files:**
- Modify: `tools/glitch/capturar_fusao.gd` (peças novas: `transito` com faixa/táxi/voo/DEMITIDO/readmitido, Vigia no volante, `smash` com a trinca, pulo quadrado, estrelas, barra, estagiário carregando)
- Modify: `CREDITOS.md` (táxi e semáforo do GTA SA; sons de zona sintetizados; estrelas, barra e "DEMITIDO" desenho nosso), `DECISIONS.md` (entrada da v2)
- Create: `docs/glitch/evidence/fusao_v2/*.jpg`, `docs/glitch/evidence/fusao_v2_contato.jpg`

- [ ] **Step 1: Capturar** — `"$G" --path . --script res://tools/glitch/capturar_fusao.gd -- docs/glitch/evidence/fusao_v2 tudo`; conferir a olho: rachaduras ficam no cenário quando a câmera anda; táxi amarelo e semáforo legíveis; "DEMITIDO" cinza sem flash; estrelas e barra no lugar.
- [ ] **Step 2: Cena inteira** — `"$G" --path . --script res://tools/glitch/rodar_cena.gd -- <pasta> quadros 1337 v2 --glitch-log`; Expected: sem `SCRIPT ERROR`/`ERROR`, a ordem do roteiro no `docs/glitch/runlog-1337.jsonl` (`fusão vigia` → `minecraft` → `minerador` → `gta` → `carro` → `faixa` → `smash` → `ato A4` → `soco` → `estabiliza`), linha `perf corredor` com `Fusao` < 1,0 ms.
- [ ] **Step 3: Testes** — os 4 do glitch passam.
- [ ] **Step 4: Documentação** — `CREDITOS.md` e `DECISIONS.md`; folha de contato.
- [ ] **Step 5: Commit** — ferramenta de captura, evidências, docs. `docs(glitch): evidência e créditos da fusão v2`.
