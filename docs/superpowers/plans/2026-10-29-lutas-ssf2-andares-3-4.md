# Lutas do SSF2 nos andares 3 e 4 — plano de construção

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Transformar o 3º andar (Meta Knight) e o 4º andar (Ganondorf) em duas partidas de *Super Smash Flash 2* no palco Desk, com mecânicas, números, quadros, caixas de acerto, sons e VFX do próprio jogo, e o estagiário lutando com a skin social e golpes reais do Dead Cells.

**Architecture:** Ferramentas Python (`tools/ssf2/luta_*.py`) tiram do `.tar` do SSF2 (e do `res.pak` do Dead Cells, só para o estagiário) tudo o que a luta usa e gravam em `assets/rea/ssf2/luta/` com JSON de dados, proveniência por SHA-256 e evidência do REA. No Godot, `scripts/ssf2/` simula a partida a 30 passos/s como o motor do SSF2 (lógica pura, testável headless: motor → palco → lutador → partida → CPU), portando as funções do motor (`data/run`, classes `Utils`, `Character`, `AttackDamage`) a partir da desmontagem AVM2; uma cena desenha a 60 FPS com interpolação (palco, lutadores, VFX, câmera, som, placar). `scripts/ssf2/ssf2_andar.gd` liga tudo aos andares 3 e 4 com ganchos mínimos no `game.gd`.

**Tech Stack:** Python 3.12 + Pillow + ffmpeg, `unittest`; `tools/ssf2/{swf,render,avm2,extract_ssf2,rea_ssf2}.py`; `tools/build_intern_skin.py`; Godot 4.7.2 GDScript (testes `extends SceneTree` headless); REA 6.8.0 via MCP (`mcp__rea__*`).

**Spec:** `docs/superpowers/specs/2026-10-29-lutas-ssf2-andares-3-4-design.md`

## Global Constraints

- "Só duas lutas, totalmente do SSF2: Meta Knight no 3º andar, Ganondorf no 4º. Mecânicas e VFX do próprio jogo."
- "Quem luta é o estagiário, só com a skin de roupa social … nenhuma outra skin entra (nem a de paletó dos quadros do 6º andar, nem as do SSF2)." Toda animação dele sai do atlas `beheadedTerraria` pelo caminho de `tools/build_intern_skin.py`; quadros com arma/escudo do Dead Cells ficam de fora.
- "Palco: Desk nos dois andares". "Regra: 2 vidas cada".
- "Nada de outro jogo desenhado à mão": todo arquivo em `assets/rea/ssf2/luta/` vem de um arquivo do jogo e aparece com SHA-256 em `assets/rea/ssf2/luta/REA_PROVENIENCIA.json`; cada `DAT`/`data/run` usado tem evidência do REA exportada em `docs/rea/` e o ID (`ev_…`) em `tools/ssf2/evidencias_luta.json`.
- Números: fórmulas de `Utils.as`; dados de `getAttackStats`/`getOwnStats`; o estagiário com os números do Mario (`DAT357`). "Nada de número inventado": constante que não vier do motor nem dos dados vira `Ruling:` no ledger com a fonte (wiki do SSF2) anotada.
- Lógica a 30 passos/s (`Main.FRAMERATE = 30`), tela nativa 640×360, y para baixo, velocidades em px do SSF2 por passo; desenho a 60 FPS em 1280×720 (2× a câmera) com interpolação.
- "Do aperto da tecla ao primeiro quadro do golpe, no máximo 1 passo (33 ms)"; medição de FPS: p99 do tempo de quadro ≤ 16,7 ms na luta.
- "Nada de ler a tela inteira (`hint_screen_texture`) durante a luta."
- Não mexer: 6º andar, Diretoria, alarme/glitches, Subsolo, MetaHealth. Zero `SCRIPT ERROR`/`ERROR` no console.
- Arquivos com alterações de outras sessões (`scripts/game.gd`, `data/onboarding_config.json`, `CREDITOS.md`) não são commitados inteiros: ganchos do `game.gd` vão para `docs/ssf2/ganchos_game.patch`; `CREDITOS.md` só com a seção desta feature (staging por blob, como no Plano A).
- Godot: `$GODOT` = `/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64`. Teste Godot: `"$GODOT" --headless --path . --script res://tests/<arquivo>.gd`. Suíte: `tools/glitch/rodar_testes.sh`. Python: `python3 -m unittest tests.test_ssf2_luta_assets -v`.
- Branch `feat/lutas-ssf2`; um commit por tarefa com testes verdes; mensagem termina com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Scripts sem `class_name`: cada um é carregado com `preload` (ex.: `const SSF2Motor := preload("res://scripts/ssf2/ssf2_motor.gd")`), como em `scripts/glitch/`.
- Desmontagem do motor (referência de porte, fora do git): `.superpowers/sdd/2026-10-29-lutas-ssf2-andares-3-4/motor/motor_all.txt` (`==== Classe.metodo` + instruções). Cada função portada cita `Classe.metodo` num comentário de uma linha.

## Review Focus

1. Teclas simultâneas no mesmo passo (escudo+pulo, escudo+ataque, ataque+especial) → prioridade do SSF2: pulo sai do escudo, escudo+ataque agarra, especial ganha do ataque — teste na Task 8 (`test_prioridade_escudo`) e na Task 12 (`test_entrada_simultanea`).
2. Engasgo/alt-tab (delta de 1 s) → no máximo 4 passos por quadro e nada atravessa o chão em queda rápida — testes na Task 6 (`test_sem_tunel`) e na Task 12 (`test_acumulador_limitado`).
3. Teclas do escritório durante a luta (E, T, B, F1–F12, elevador) → não vazam para o andar; a skin não troca — teste na Task 14 (`test_teclas_nao_vazam`).
4. Os dois perdem a última vida no mesmo passo → vitória do estagiário — teste na Task 10 (`test_empate_vai_para_o_estagiario`).
5. Perder e tentar de novo muitas vezes → nível do CPU para em 1, nenhum nó/áudio sobra, `Engine.time_scale` e o barramento Master voltam ao normal — teste na Task 14 (`test_tentar_de_novo_cinco_vezes`).

## Contratos de dados (usados por várias tarefas)

`assets/rea/ssf2/luta/motor.json`
```
{"framerate": 30, "largura": 640, "altura": 360, "velocity_scale": 3.488, "weight2_base": 0.051,
 "fila_stale": [0.1, 0.09, 0.08, 0.07, 0.06, 0.05, 0.04, 0.03, 0.02], "stale_novo": 1.05,
 "ataque_padrao": {"damage": 0, "kbConstant": 100, "power": 0, "weightKB": 0, "direction": 0, "hitStun": -1,
   "hitLag": -1, "selfHitStun": -1, "shieldDamage": -1, "shieldStunMultiplier": 1, "priority": 0, "camShake": 0,
   "attackRatio": 1, "staleMultiplier": 1.05, "shock": false, "darkness": false, "burn": false, …},
 "personagem": {<constante>: <valor>},            # de Character.<init>/<cinit> e dos métodos portados
 "fontes": {"Classe.metodo": {"bytes": n, "sha256": "…"}}}
```
`assets/rea/ssf2/luta/palco_desk.json`
```
{"camadas": [{"png": "desk/<nome>.png", "pos": [x, y], "z": int, "paralaxe": f}],
 "superficies": [{"tipo": "solido"|"plataforma", "a": [x, y], "b": [x, y]}],
 "solidos": [[x, y, w, h]], "bordas": [{"pos": [x, y], "lado": -1|1}],
 "limite_ko": [x, y, w, h], "limite_camera": [x, y, w, h],
 "entradas": {"p1": [x, y], "p2": [x, y]}, "renascer": {"p1": [x, y], "p2": [x, y]}}
```
`assets/rea/ssf2/luta/<id>/lutador.json` (`id` ∈ `meta_knight`, `ganondorf`, `estagiario`)
```
{"id", "nome", "stats": {getOwnStats}, "ataques": {getAttackStats},
 "animacoes": {"<rótulo>": {"tira": "<id>/<rótulo>.png", "quadros": n, "w": int, "h": int, "fps": 30,
     "origem": [ox, oy], "px_por_unidade": f, "laco": bool,
     "caixas": [{"hurt": [[x, y, w, h], …], "atk": {"attackBox": [x, y, w, h], …}}, …]}},   # 1 item por quadro
 "sons": {"<id_do_som>": "<id>/sons/<id_do_som>.ogg"},
 "golpes": {"<rótulo>": {"ataque": "<chave de ataques>", "caixa": "attackBox"}}}           # só no estagiário
```
Caixas em unidades do SSF2, origem nos pés, olhando para a direita, y para baixo.

Entrada de um passo (`SSF2Dados.entrada_vazia()` devolve tudo falso/zero):
```
{"x": -1|0|1, "y": -1|0|1, "x_toque": bool, "y_toque": bool, "pulo": bool, "pulo_p": bool, "ataque_p": bool,
 "especial_p": bool, "escudo": bool, "escudo_p": bool, "agarrar_p": bool, "smash": bool}
```
Eventos de um passo (`partida.eventos`, limpos a cada passo):
`{"t": "acerto", "atacante": i, "vitima": j, "golpe": rótulo, "dano": f, "kb": f, "angulo": f, "pos": Vector2}` ·
`{"t": "efeito", "id": s, "pos": Vector2, "face": ±1, "escala": f}` · `{"t": "som", "id": s}` · `{"t": "voz", "lutador": i, "id": s}` ·
`{"t": "tremor", "forca": int}` · `{"t": "ko", "lutador": i, "lado": s}` · `{"t": "renasce", "lutador": i}` · `{"t": "fase", "fase": s}` ·
`{"t": "escudo", "lutador": i, "quebrou": bool}`. Lutador 0 é o estagiário; 1 é o chefe.

---

### Task 1: Motor do SSF2 — constantes e fórmulas

**Files:**
- Create: `tools/ssf2/luta_motor.py`, `assets/rea/ssf2/luta/motor.json`, `docs/ssf2/motor.md`, `tools/ssf2/evidencias_luta.json`, `scripts/ssf2/ssf2_motor.gd`, `tests/test_ssf2_motor.gd`, `tests/test_ssf2_luta_assets.py`

**Interfaces:**
- Produces (Python, `luta_motor.py`): `abcs() -> list` (ABC de cada DoABC de `data/run`), `metodo(nome: str) -> tuple[ABC, bytes]` (acha `"Classe.metodo"`, erro se ausente ou ambíguo), `main()` grava `motor.json`, o `motor_all.txt` do workspace e `docs/ssf2/motor.md` (uma seção por método portado: nome, bytes, SHA-256 do bytecode, fórmula em uma linha).
- Produces (GDScript, `scripts/ssf2/ssf2_motor.gd`, `extends RefCounted`, só `static`): `const FRAMERATE := 30`, `LARGURA := 640`, `ALTURA := 360`, `VELOCITY_SCALE := 3.488`, `WEIGHT2_BASE := 0.051`;
  `knockback(power: float, kb: float, wdsk: float, dano_ataque: float, dano_vitima: float, peso: float, carregado: bool, razao_dano: float, razao_ataque: float) -> float` (Utils.calculateKnockback) ·
  `hitstun(hit_stun: float, kb: float, eletrico: bool, agachado: bool) -> int` (Utils.calculateHitStun) ·
  `hitlag(dano: float, hit_lag: float) -> int` (Utils.calculateHitlag) · `velocidade(kb: float) -> float` (Utils.calculateVelocity) ·
  `tremor(dano: float, power: float, kb_constant: float) -> int` (Utils.calculateCamShake) ·
  `dano_carregado(dano: float, tempo: float, tempo_max: float, mult: float) -> float` (Utils.calculateChargeDamage, `SizeStatus` 0) ·
  `hitstun_proprio(self_hit_stun: float, kb: float) -> int` (Utils.calculateSelfHitStun) ·
  `fila_nova() -> Array` (9 × `null`) · `enfileirar(fila: Array, golpe: String) -> void` (Character.queueMove) ·
  `fator_stale(fila: Array, golpe: String) -> float` (Character.totalMoveDecay) ·
  `ataque_completo(caixa: Dictionary) -> Dictionary` (`ataque_padrao` do `motor.json` sobrescrito pela caixa).

- [ ] **Step 1: REA no motor.** Extrair o SWF de `data/run` (descomprimido) para o workspace; `mcp__rea__open_binary` nele; `mcp__rea__search_strings` com `calculateKnockback|calculateHitStun|calculateHitlag|calculateVelocity|calculateCamShake|calculateChargeDamage|VELOCITY_SCALE|WEIGHT2_BASE|FRAMERATE|totalMoveDecay|queueMove|takeDamage|m_staleMoveVals`; `mcp__rea__export_evidence_bundle` para `docs/rea/ssf2_luta_motor_evidence`; `mcp__rea__close_binary`. Gravar os IDs em `tools/ssf2/evidencias_luta.json` sob `"motor"`.
- [ ] **Step 2: Testes que falham.** `tests/test_ssf2_motor.gd` (padrão dos testes do projeto: `_initialize` → `call_deferred("_run")`, `expect()`, `quit(falhas > 0)`, imprime `SSF2_MOTOR ok`), com:
  ```
  knockback(100, 10, 0, 10, 0, 100, false, 1, 1) == 36.4        # ±1e-6
  knockback(100, 10, 0, 10, 50, 100, false, 1, 1) == 78.4
  knockback(100, 10, 0, 10, 50, 79, false, 1, 1) ≈ 84.3128       # ±1e-3
  knockback(100, 0, 60, 10, 50, 100, false, 1, 1) == 61.4
  knockback(100, -5, 60, 10, 50, 100, false, 1, 1) == 66.4
  knockback(100, 10, 0, 10, 0, 100, true, 1, 1) ≈ 43.68
  knockback(100, 10, 0, 1500, 0, 100, false, 1, 1) == knockback(100, 10, 0, 999, 0, 100, false, 1, 1)
  hitstun(3, 60, false, false) == 3;  hitstun(-1, 60, false, false) == 12
  hitstun(-1, 60, true, false) == 18; hitstun(-1, 60, false, true) == 9; hitstun(-0.5, 60, false, false) == 7
  hitlag(11, -1) == 2; hitlag(11, -1.1) == 3; hitlag(32, -1.1) == 7; hitlag(11, 4) == 4
  velocidade(100) ≈ 10.464
  tremor(20, 100, 50) == 3; tremor(10, 0, 50) == 0
  dano_carregado(15, 40, 40, 1) == 21; dano_carregado(15, 20, 40, 1) == 18; dano_carregado(15, 0, 0, 1) == 15
  hitstun_proprio(-1, 30) == 6; hitstun_proprio(2, 30) == 2
  fila = fila_nova(); fator_stale(fila, "a") == 1.05; fila.size() == 9
  enfileirar(fila, "a"); fila[0] == "a"; fator_stale(fila, "a") ≈ 0.9; fator_stale(fila, "b") == 1.05
  9× enfileirar(fila2, "a") → fator_stale(fila2, "a") ≈ 0.46
  ["b", "a", null…] → fator_stale("a") ≈ 0.91
  ataque_completo({"damage": 11})["kbConstant"] == 100 and ["hitLag"] == -1 and ["damage"] == 11
  ```
  E em `tests/test_ssf2_luta_assets.py`, `class Motor(unittest.TestCase)`: `motor.json` existe com `framerate == 30`, `velocity_scale == 3.488`, `weight2_base == 0.051`, `fila_stale == [0.1, …, 0.02]`, `stale_novo == 1.05`, `ataque_padrao["kbConstant"] == 100`, `["hitStun"] == -1`, `["hitLag"] == -1`; `fontes` tem `Utils.calculateKnockback`, `Utils.calculateHitStun`, `Utils.calculateHitlag`, `Utils.calculateVelocity`, `Character.totalMoveDecay`, `Character.queueMove`, `AttackDamage.<init>` com `sha256` de 64 hex; `evidencias_luta.json["motor"]` não vazio.
- [ ] **Step 3: Rodar e ver falhar.** `"$GODOT" --headless --path . --script res://tests/test_ssf2_motor.gd` → erro de script ausente; `python3 -m unittest tests.test_ssf2_luta_assets -v` → `FileNotFoundError` do `motor.json`.
- [ ] **Step 4: Implementar** `luta_motor.py` (lê `Utils.<cinit>`, `Main.<cinit>`, `AttackDamage.<init>` — campos `m_xxx` viram `xxx` —, `Character.<init>` para `m_staleMoveVals`) e `ssf2_motor.gd` com as fórmulas exatamente como na desmontagem.
- [ ] **Step 5: Rodar e ver passar** os dois comandos do Step 3. Esperado: `SSF2_MOTOR ok`, `OK`.
- [ ] **Step 6: Commit** `feat(ssf2): motor do SSF2 — constantes e fórmulas portadas do data/run`.

### Task 2: Palco Desk — camadas, colisão e limites

**Files:**
- Create: `tools/ssf2/luta_palco.py`, `assets/rea/ssf2/luta/palco_desk.json`, `assets/rea/ssf2/luta/desk/*.png`, `scripts/ssf2/ssf2_palco.gd`, `tests/test_ssf2_palco.gd`
- Modify: `tools/ssf2/avm2.py` (guardar o nome da superclasse em `ABC.instances`), `tests/test_ssf2_luta_assets.py`

**Interfaces:**
- Consumes: `luta_motor` (abrir o `.tar`), `swf.py`, `render.py`.
- Produces: `palco_desk.json` (contrato acima). `scripts/ssf2/ssf2_palco.gd` (`extends RefCounted`): `static func carregar(caminho: String) -> RefCounted`; `func chao_sob(x: float, y_de: float, y_para: float, atravessar: bool) -> Dictionary` (`{"y": f, "tipo": s, "inclinacao": f}` da primeira superfície cruzada de cima para baixo entre `y_de` e `y_para`; `{}` se nenhuma; `atravessar` ignora `plataforma`) · `func parede(x_de: float, x_para: float, y_topo: float, y_pe: float) -> float` (x travado ou `NAN`) · `func borda_perto(pos: Vector2, raio: float) -> Dictionary` · `func fora_do_ko(pos: Vector2) -> String` (`""`, `"esquerda"`, `"direita"`, `"cima"`, `"baixo"`) · propriedades `limite_ko: Rect2`, `limite_camera: Rect2`, `entradas: Dictionary`, `renascer: Dictionary`, `camadas: Array`.

- [ ] **Step 1: REA no DAT66.** Mesmo roteiro da Task 1 Step 1 com o SWF do `DAT66.ssf` e as strings `stage_desk|desk_mainGround|desk_terrain|platform_27|platform_34|staplerPlatform|lampSlopeTerrain|ledge_mc_left|deathBoundary|camBoundary|p1_Start|p2_Start|p1_Spawn|p2_Spawn`; exportar para `docs/rea/ssf2_luta_desk_evidence`; IDs em `evidencias_luta.json["desk"]`.
- [ ] **Step 2: Testes que falham.** Python (`class Palco`): `palco_desk.json` existe; `limite_ko` contém todas as superfícies e o `limite_camera`; `entradas.p1` e `entradas.p2` estão a ≤ 3 px abaixo/acima de alguma superfície (|y − y da superfície no x| ≤ 3); há ≥ 1 superfície `solido` e ≥ 3 `plataforma`; há exatamente 1 borda (`ledge_mc_left`), com `lado == -1`; todo PNG de `camadas` existe. GDScript `tests/test_ssf2_palco.gd` (imprime `SSF2_PALCO ok`): cair de `entradas.p1 − (0, 200)` até `+ (0, 200)` com `chao_sob` dá `y` a ≤ 3 px de `entradas.p1.y`; numa superfície `plataforma`, `chao_sob(..., atravessar=true)` não a devolve (devolve a de baixo ou `{}`); `fora_do_ko(limite_ko.end + Vector2(10, 10)) == "baixo"`, `fora_do_ko(Vector2(limite_ko.position.x − 10, limite_ko.get_center().y)) == "esquerda"`, `fora_do_ko(Vector2(limite_ko.get_center().x, limite_ko.position.y − 10)) == "cima"`, `fora_do_ko(limite_ko.get_center()) == ""`.
- [ ] **Step 3: Rodar e ver falhar** (`unittest` e o teste Godot).
- [ ] **Step 4: Implementar** `luta_palco.py`: percorrer `stage_desk` (filhos `background`, `terrain`, `foreground`); classificar cada filho de `terrain` pela superclasse AS3 do seu símbolo (`avm2.ABC.instances` com superclasse) — plataforma → `plataforma`, terreno → `solido`; geometria das bordas dos shapes (transformadas para o mundo, px do SSF2) → superfícies superiores e `solidos`; `deathBoundary` → `limite_ko`, `camBoundary` → `limite_camera`, `pN_Start`/`pN_Spawn` → `entradas`/`renascer`, `ledge_mc_left` → borda. Camadas renderizadas a 2 px por unidade com os ajudantes escondidos (spawns, limites, `itemGen`, `light_source`, `ledge_mc`, `CollisonBox`, `drawersAttackBoxes`, `lightBox`, `warningbounds`, `shadowMask`); gavetas e interruptor no quadro 0 (perigos desligados). `ssf2_palco.gd` lê o JSON.
- [ ] **Step 5: Rodar e ver passar.** Também salvar `docs/ssf2/evidencia/desk_colisao.png` (camadas + superfícies desenhadas por cima) e olhar.
- [ ] **Step 6: Commit** `feat(ssf2): palco Desk com colisão, limites e camadas do DAT66`.

### Task 3: Chefes — animações, caixas por quadro e sons

**Files:**
- Create: `tools/ssf2/luta_lutadores.py`, `assets/rea/ssf2/luta/meta_knight/` e `assets/rea/ssf2/luta/ganondorf/` (`lutador.json`, tiras, `sons/`)
- Modify: `tests/test_ssf2_luta_assets.py`

**Interfaces:**
- Consumes: `assets/rea/ssf2/chefes/{meta_knight,ganondorf}.json` (stats/ataques já extraídos), `extract_ssf2.stance_of`, `render.display_lists`, `rea_ssf2.exportar_som`.
- Produces: `lutador.json` (contrato acima) para `meta_knight` (`DAT162`, símbolo `meta_knight`) e `ganondorf` (`DAT230`, `ganondorf`), figurino padrão, `px_por_unidade = 2.0`, com os rótulos `ROTULOS = [stand, entrance, revival, win, lose, walk, run, skid, jump, jump_midair, fall, helpless, land, heavyland, crouch, crouch_attack, a, a_forward, a_forward_tilt, a_forwardsmash, a_up_tilt, a_up, a_down, a_air, a_air_up, a_air_forward, a_air_backward, a_air_down, b, b_air, b_up, b_up_air, b_forward, b_forward_air, b_down, b_down_air, grab, throw_up, throw_forward, throw_down, throw_back, defend, dodgeroll, sidestep, airdodge, hurt, flying, falling, crash, roll, getup_attack, dizzy, stunned, hang, climbup, rollup, ledge_attack, tech_ground, tech_roll, taunt, starko, screenko, edgelean]`. Caixas de cada quadro: filhos `hitBox*` → `hurt`, `attackBox*` → `atk`, com a matriz da `stance` aplicada. Sons: todo `*_id`/`effectSound` não nulo dos ataques e de `stats.sounds`, do próprio SWF ou do `DAT141`.

- [ ] **Step 1: REA.** Reusar as evidências de `DAT162`/`DAT230` do Plano A e acrescentar `mcp__rea__search_strings` com os rótulos usados (`stand|entrance|revival|dodgeroll|airdodge|sidestep|attackBox|hitBox`) em cada SWF; exportar `docs/rea/ssf2_luta_{meta_knight,ganondorf}_evidence`; IDs em `evidencias_luta.json`.
- [ ] **Step 2: Testes que falham** (`class Chefes`): para os dois, todo rótulo de `ROTULOS` existe; largura do PNG == `quadros × w` e altura == `h`; todo quadro de `stand` tem ≥ 1 caixa `hurt`; quadros com `atk` em `meta_knight.b` == `[6, 8, 10, 12, 14, 16, 41, 64, 66, 68, 70, 72, 74, 91]`, `meta_knight.a_forwardsmash` == `[48]`, `ganondorf.b` == `[32, 33]`, `ganondorf.a` == `[2, 3, 4, 5]`; `stats.max_jump` == 5 (MK) e 1 (Ganondorf); todo som citado existe em `sons` e o arquivo existe.
- [ ] **Step 3: Rodar e ver falhar.**
- [ ] **Step 4: Implementar** `luta_lutadores.py`.
- [ ] **Step 5: Rodar e ver passar**; salvar `docs/ssf2/evidencia/chefes_contato.png` (1 quadro de cada rótulo com as caixas desenhadas) e olhar.
- [ ] **Step 6: Commit** `feat(ssf2): Meta Knight e Ganondorf com quadros, caixas e sons reais`.

### Task 4: Estagiário — golpes do Dead Cells na skin social, números do Mario

**Files:**
- Create: `tools/ssf2/luta_estagiario.py`, `assets/rea/ssf2/luta/estagiario/` (`lutador.json`, tiras, `indices.json`)
- Modify: `tests/test_ssf2_luta_assets.py`

**Interfaces:**
- Consumes: `tools/build_intern_skin.py` (`Pak`, a mesma recoloração, `shrink_head`, `fix_body`, `draw_knot`, quadros 150×150), `rea_ssf2.dados_de_golpe` no `DAT357` (`mario`).
- Produces: `estagiario/lutador.json` com `stats` = stats do Mario, `ataques` = ataques do Mario, `golpes` (rótulo → chave do Mario), animações com `tie` (ponto da gravata por quadro, como em `skins/estagiario/anim.json`), `px_por_unidade` = altura do corpo do estagiário em px ÷ `stats.height` do Mario. Mapa (verificar no contato; trocar por outra animação sem arma do mesmo atlas registrando `Ruling:` se mostrar objeto):

  | rótulo | atlas `beheadedTerraria` | números do Mario |
  |---|---|---|
  | stand / walk / run / skid | `idleFight` (senão `idle`) / `walk` / `run` / `endDashRun` | — |
  | jump / jump_midair / fall / land / heavyland | `jumpUp` / `jumpUp` / `jumpDown` / `land` / `endDashCrouch` | — |
  | crouch / defend | `crouchIdle` / `idleFight` (com a bolha do SSF2) | — |
  | a (3 socos) | `atkPunchA` → `atkPunchB` → `atkPunchC` | `a` (`attackBox`, `attackBox2`, `attackBox3`) |
  | a_forward_tilt / a_up_tilt / crouch_attack | `kick02A` / `comboKickC` / `kick02B` | mesmo rótulo |
  | a_forward (corrida) | `richterMode_tackle_start+loop+end` | `a_forward` |
  | a_forwardsmash / a_up / a_down | `kickChest` / `richterMode_upercut_start+loop+end` / `comboKickB` | mesmo rótulo |
  | a_air / a_air_forward / a_air_backward / a_air_up / a_air_down | `kick` / `comboKickA` / `richterMode_backflip` / `kick02C` / `lethalSlam` | mesmo rótulo |
  | b / b_forward / b_up / b_down | `throw` (+ caneca de `drink` como projétil) / `knee` / `dragonPunchLoad+Loop` / `Sacrifice` (senão `lethalSlam`) | mesmo rótulo (e `_air`) |
  | grab, pummel, throw_forward/back/up/down | `Choke`, `atkPunchB`, `kickChest`, `richterMode_backflip`, `richterMode_upercut_start+loop+end`, `lethalSlam` | mesmo rótulo |
  | dodgeroll / sidestep / airdodge | `rollStart+rolling+rollEnd` / `volte` (senão `crouch`) / `jumpThrough` (senão `rolling`) | — |
  | hurt / flying / falling / crash / getup / dizzy | `stun` (início) / `fear` / `jumpDown` / `lethalHit` / `rise` / `stunIdle` | — |
  | hang / climbup / rollup / ledge_attack | `wallIdle` / `endClimb` / `rolling` / `kick02A` | `ledge_attack` |
  | taunt / win / lose / entrance / revival / starko / screenko | `mockery` / `ohYes` / `no` / `land` / `idleFight` / `fear` / `fear` | — |

  Caixas medidas pela ferramenta: `hurt` = caixa do corpo do quadro dividida em cabeça+tronco e pernas; `atk` nos quadros ativos = pixels além do núcleo do corpo (caixa do `idleFight`) na direção do golpe, ativos onde a extensão ≥ 60% da máxima, convertidos para unidades do SSF2.
- [ ] **Step 1: REA no `DAT357`** (strings `mario|getOwnStats|getAttackStats`), evidência `docs/rea/ssf2_luta_mario_evidence`, IDs em `evidencias_luta.json["mario"]`. O `res.pak` do Dead Cells já tem evidência (`docs/rea/deadcells_zip_evidence.json`); citar o ID.
- [ ] **Step 2: Testes que falham** (`class Estagiario`): todo rótulo do mapa existe; quadros 150×150; `stats` igual às do Mario (`weight1`, `gravity`, `max_jump`, `jumpSpeed`, `height`); todo rótulo de ataque/especial tem ≥ 1 quadro com `atk`; todo quadro tem ≥ 1 `hurt`; `indices.json` mostra 0 pixel de índice de material fora do conjunto usado pelas tiras `idle`/`walk`/`run` da skin `estagiario` (prova de que não há arma, escudo nem outra roupa); altura do `stand` em unidades do SSF2 a ±10% de `stats.height`.
- [ ] **Step 3: Rodar e ver falhar.**
- [ ] **Step 4: Implementar** `luta_estagiario.py`; salvar `docs/ssf2/evidencia/estagiario_golpes.png` (contato de todos os rótulos com as caixas) e olhar quadro a quadro: mesma roupa social, nenhum objeto de arma.
- [ ] **Step 5: Rodar e ver passar.**
- [ ] **Step 6: Commit** `feat(ssf2): estagiário com golpes reais do Dead Cells e números do Mario`.

### Task 5: VFX, placar, sons e músicas — proveniência e créditos

**Files:**
- Create: `tools/ssf2/luta_extras.py`, `assets/rea/ssf2/luta/comum/` (`comum.json`, `efeitos/`, `hud/`, `misc/`, `sons/`, `musica/`), `assets/rea/ssf2/luta/REA_PROVENIENCIA.json`
- Modify: `tests/test_ssf2_luta_assets.py`, `CREDITOS.md` (só a seção nova), `tools/rea/catalogo.py` + `assets/rea/catalogo.json` (seção `luta`), `tests/test_rea_catalogo.gd` (contagem)

**Interfaces:**
- Produces: `comum.json` = `{"efeitos": {id: {"tira", "quadros", "w", "h", "origem", "fps"}}, "misc": {…}, "hud": {"contador": png, "estoque": {"meta_knight": png, "ganondorf": png, "estagiario": png}, "pronto": png|null, "vai": png|null, "game": png|null}, "sons": {id: ogg}, "musica": {"luta": ogg, "resultado": ogg}, "fonte": "res://assets/rea/ssf2/fonte_hud/nimbus_black_cond_48.fnt"}`.
  Efeitos (`DAT75`): todos os `effect_*` citados nos ataques dos três lutadores + `effect_hit1–6`, `effect_heavyHit`, `effect_lightHit`, `effect_doublejump`, `effect_jump`, `effect_land`, `effect_run`, `effect_fastFall`, `global_dust_light`, `global_dust_heavy`, `global_dust_launch`, `global_smash_spark`, `star_mc`. Misc (`DAT67`): `shield1`, `shield1_hit`, `shieldcpu`, `shieldcpu_hit`, `deathMC_p1`, `deathMC_p2`, `glassbreak`, `charge_glow`, `tech_effect`, `starkoholder`, `screenkoholder`. HUD: `DamageCounter` (`DAT55`), `metaknight_stock`/`ganondorf_stock` (`DAT202`), estoque do estagiário = cabeça do quadro 0 do `stand` dele; "Ready/GO/GAME": procurar no `menu_hud` (`DAT55`) e no `data/run`; se não houver, `null` (a Task 13 usa a fonte do jogo). Sons (`DAT141`): `narrator_ready`, `narrator_go`, `narrator_game`, `narrator_winner`, `crowd_cheer`, `crowd_gasp_m`, `starkosound`, `shieldhit` e os de golpe/escudo/KO citados pelo motor. Músicas: `Main_bgm_desk` (`DAT45`) e `Main_battle_results` (`DAT141`).
- [ ] **Step 1: REA** em `DAT45`, `DAT55`, `DAT67`, `DAT202` (e citar os IDs já existentes de `DAT75`/`DAT141`); evidências `docs/rea/ssf2_luta_<recurso>_evidence`; IDs em `evidencias_luta.json`.
- [ ] **Step 2: Testes que falham** (`class Extras` e `class Proveniencia`): todo arquivo citado em `comum.json` existe; toda tira tem largura `quadros × w`; `musica.luta` e `musica.resultado` duram ≥ 30 s (`ffprobe`); `REA_PROVENIENCIA.json` lista **todo** arquivo de `assets/rea/ssf2/luta/` (menos ele mesmo e `.import`) com SHA-256 que confere e `origem_sha256` do `.tar` igual ao do Plano A; `evidencias_luta.json` tem IDs para `motor`, `desk`, `meta_knight`, `ganondorf`, `mario`, `musica`, `hud`, `misc`, `estoques`, `efeitos`, `audio`; rodar as ferramentas duas vezes dá os mesmos SHA-256.
- [ ] **Step 3: Rodar e ver falhar.**
- [ ] **Step 4: Implementar** `luta_extras.py` (com a proveniência de toda a pasta via `rea_ssf2.gravar_proveniencia`), a seção de créditos ("Lutas do SSF2 — extraído com o REA") e o catálogo.
- [ ] **Step 5: Rodar e ver passar** (inclui `tests/test_rea_catalogo.gd`).
- [ ] **Step 6: Commit** (com `CREDITOS.md` só a seção nova) `feat(ssf2): VFX, placar, sons e músicas da luta com proveniência`.

### Task 6: Lutador — movimento do SSF2

**Files:**
- Create: `scripts/ssf2/ssf2_dados.gd`, `scripts/ssf2/ssf2_lutador.gd`, `tests/test_ssf2_lutador.gd`

**Interfaces:**
- Consumes: `SSF2Motor`, `SSF2Palco`, `lutador.json`, `motor.json`.
- Produces: `ssf2_dados.gd` (static): `lutador(id: String) -> Dictionary` (com cache), `palco() -> RefCounted`, `motor() -> Dictionary`, `entrada_vazia() -> Dictionary`.
  `ssf2_lutador.gd` (`extends RefCounted`): `func _init(dados: Dictionary, palco: RefCounted, indice: int, face: int)`; campos `id: String`, `pos: Vector2`, `pos_antes: Vector2`, `vel: Vector2`, `vel_kb: Vector2`, `face: int`, `dano: float`, `vidas: int`, `estado: String`, `anim: String`, `quadro: int`, `pulos_ar: int`, `hitlag: int`, `hitstun: int`, `intangivel: int`, `invencivel: int`, `no_chao: bool`, `fila_stale: Array`, `eventos: Array`; `func passo(entrada: Dictionary) -> void`; `func caixas_dano() -> Array` (Rect2 no mundo); `func posicionar(p: Vector2) -> void`.
  Estados desta tarefa: `parado`, `andando`, `correndo`, `freando`, `agachado`, `pulo_prep`, `ar`, `pousando`, `pendurado`, `subindo`, `indefeso`. Porte de `Character.m_charRun`, `m_charJump`, `initGroundJump`, `jumpChamber`, `initMidairJump`, `testJumpCount`, `m_charFall`, `m_charCrouch`, `initFallThrough`, `m_attemptToMove`, `m_forces`, `m_groundCollisionTest`, `testPlatformWithCoord`, `initLedgeGrab`, `attachToLedge`, `m_charHang`, `checkDoubleTap`, `netXSpeed`/`netYSpeed`; constantes encontradas vão para `motor.json["personagem"]` (atualizar `luta_motor.py`).
- [ ] **Step 1: Testes que falham** (`tests/test_ssf2_lutador.gd`, imprime `SSF2_LUTADOR ok`):
  - `test_pulos_no_ar`: no ar, apertando pulo a cada 8 passos, o Meta Knight faz exatamente 5 pulos no ar, o Ganondorf 1, o estagiário `stats.max_jump` do Mario (conta eventos de pulo com `vel.y < 0` vindo de `pulos_ar` decrescente).
  - `test_queda`: Ganondorf caindo sem entrada nunca passa `stats.max_ySpeed`; com `y = 1` + `y_toque` depois do ápice, `vel.y == stats.fastFallSpeed`.
  - `test_corrida`: toque duplo em `x = 1` → `estado == "correndo"` e `|vel.x|` chega a `stats.max_xSpeed` em ≤ 30 passos; sem toque duplo, `|vel.x| ≤ stats.norm_xSpeed`.
  - `test_pulo_curto`: soltar o pulo antes de terminar `stats.jumpStartup` dá ápice mais baixo que o pulo cheio.
  - `test_plataforma`: parado numa `plataforma`, `y = 1` com `y_toque` → abaixo dela em ≤ 10 passos; parado no `solido`, a mesma entrada → `estado == "agachado"` e `pos.y` igual.
  - `test_sem_tunel` (Review Focus 2): de 300 px acima de `entradas.p1` em queda rápida, nunca termina abaixo da superfície; e com 40 passos rodados de uma vez também não.
  - `test_borda`: caindo junto da borda do palco → `estado == "pendurado"` em ≤ 20 passos; pulo a partir dela → `estado == "ar"`.
  - `test_determinismo`: as mesmas 300 entradas duas vezes → mesmas `pos` e `vel`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar** `ssf2_dados.gd` e o movimento de `ssf2_lutador.gd` portando os métodos listados (unidades e ordem de aplicação como na desmontagem).
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** `feat(ssf2): movimento dos lutadores portado do Character do SSF2`.

### Task 7: Golpes e acertos

**Files:**
- Create: `scripts/ssf2/ssf2_partida.gd`, `tests/test_ssf2_partida.gd`
- Modify: `scripts/ssf2/ssf2_lutador.gd`

**Interfaces:**
- Consumes: Task 6 (`SSF2Lutador`), `SSF2Motor`.
- Produces: `ssf2_lutador.gd` ganha estados `ataque`, `atingido`, `tombo`, `no_chao` e: `func caixas_ataque() -> Array` (`{"rect": Rect2, "caixa": String, "dados": Dictionary}` no mundo, já com `ataque_completo`), `func receber_golpe(golpe: Dictionary, atacante: RefCounted) -> Dictionary` (`{"dano", "kb", "angulo", "hitlag", "hitstun"}`), `var golpe_atual: String`, `var ja_acertou: Dictionary`, `var carga: int`. Escolha do golpe pela entrada e estado (jab, fortes, smash com `smash` e carga até `chargetime_max`, corrida, aéreos, aterrissagem) porte de `Character.m_charAttack`/`Attack`/`attackIsCharged`/`incrementCharge`.
  `ssf2_partida.gd` (`extends RefCounted`): `func _init(palco: RefCounted, ids: Array, vidas: int = 2)`; `lutadores: Array`, `tick: int`, `fase: String`, `eventos: Array`, `acertos: Array` (por vítima: `{rótulo: contagem}`); `func passo(entradas: Array) -> void` (um passo: lutadores → acertos → hitlag); acerto = caixa de ataque × caixa de dano, uma vez por instância de golpe por vítima salvo `refreshRate`; dano = `dano_carregado × staleMultiplier` (`Character.Attack`/`handleHit`/`takeDamage`); fila stale via `enfileirar` no acerto; KB, hitstun, hitlag, velocidade, tombo e desaceleração (`Character.decel_knockback`) como `Character.takeDamage`.
- [ ] **Step 1: Testes que falham** (`tests/test_ssf2_partida.gd`, imprime `SSF2_PARTIDA ok`; partida em `fase = "luta"` direto):
  - `test_jab_do_ganondorf`: estagiário (0) a 0%, Ganondorf (1) de frente, a uma distância em que `attackBox` do quadro 2 de `a` cobre a caixa de dano; Ganondorf aperta ataque. Depois do acerto: `dano` do estagiário == 11 × 1,05 = 11,55; hitlag dos dois == `hitlag(11.55, -1.1)`; kb e velocidade == `knockback`/`velocidade` com os 9 argumentos que a chamada principal de `calculateKnockback` em `Character.takeDamage` usa (ler a desmontagem e reproduzir no teste), ângulo 40° para a frente do Ganondorf; hitstun == `hitstun(-1, kb, true, false)` (o jab tem `shock`).
  - `test_stale`: o mesmo jab de novo (outra instância) soma 11 × 0,9 = 9,9.
  - `test_uma_vez_por_golpe`: o jab acerta só uma vez nos quadros 2–5; o `b` do Meta Knight (com `refreshRate`) acerta mais de uma vez.
  - `test_smash_carregado`: smash lateral do estagiário com carga máxima dá `dano_carregado(d, max, max, mult) × 1,05`.
  - `test_atraso_de_comando`: entrada com `ataque_p` no passo t → `estado == "ataque"` no passo t (≤ 1 passo).
  - `test_eventos`: o acerto do jab emite `acerto`, `efeito` (`effect_elechit_light`), `som` (`brawl_zap_m`) e `tremor` com a força de `tremor()`.
  - `test_cancelamento`: correndo, `pulo_p` → `pulo_prep` no mesmo passo; no `pulo_prep`, `ataque_p` → aéreo assim que sai do chão (como `Character.isBufferableState`/`processControlsBuffer`).
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar e ver passar** (e `tests/test_ssf2_lutador.gd`).
- [ ] **Step 5: Commit** `feat(ssf2): golpes, acertos, recuo e stale moves como no motor do SSF2`.

### Task 8: Escudo, esquivas, agarrões, borda e levantar

**Files:**
- Modify: `scripts/ssf2/ssf2_lutador.gd`, `scripts/ssf2/ssf2_partida.gd`, `tests/test_ssf2_partida.gd`

**Interfaces:**
- Produces: estados `escudo`, `atordoado`, `esquiva`, `rolando`, `esquiva_ar`, `agarrando`, `agarrado`, `arremessando`, `levantando`, `tecnica`, e na borda `subindo` (`climbup`), `rolando_borda` (`rollup`), `ataque_borda` (`ledge_attack`); `var escudo_hp: float`; `func agarrar(vitima) -> void`. Porte de `initShield`, `m_charShield`, `m_resizeShield`, `takeShieldDamage`, `m_breakShield`, `initSideStepDodge`, `initDodgeRoll`, `m_charRoll`, `initAirDodge`, `initGrab`, `m_charGrab`, `reactionGrab`, `grabRelease`, `Struggle`, `m_checkTeching`, `performGroundTech`, `initiateCrash`. Intangibilidade: os quadros sem `hitBox*` na animação contam como intangíveis, mais o que o código marcar.
- [ ] **Step 1: Testes que falham** (em `test_ssf2_partida.gd`):
  - `test_escudo`: o jab do Ganondorf no escudo não muda o `dano`, reduz `escudo_hp` pelo valor de `takeShieldDamage` e emite `{"t": "escudo"}`; soltando o escudo, `escudo_hp` volta a crescer.
  - `test_escudo_quebra`: golpes até zerar o escudo → `estado == "atordoado"` (animação `dizzy`), evento `escudo` com `quebrou == true`.
  - `test_prioridade_escudo` (Review Focus 1): com o escudo erguido, `pulo_p` → pulo; `ataque_p` (= agarrar no escudo) → `agarrando`.
  - `test_esquivas`: rolamento anda para o lado e, nos quadros intangíveis, um golpe não acerta; esquiva aérea idem.
  - `test_agarrao`: agarrar o Meta Knight e arremessar para a frente aplica o dano de `throw_forward` e lança.
  - `test_levantar`: lançado a 80% e batendo no chão em tombo → `no_chao` → `levantando` com o pulo/ataque/rolar do SSF2.
  - `test_borda_acoes`: pendurado, `x` para o palco → `subindo` e termina em pé no palco; `escudo_p` → `rolando_borda`; `ataque_p` → `ataque_borda` com a caixa do `ledge_attack`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** `feat(ssf2): escudo, esquivas, agarrões, borda e levantar`.

### Task 9: Especiais

**Files:**
- Create: `scripts/ssf2/ssf2_golpes.gd`, `tests/test_ssf2_golpes.gd`, `docs/ssf2/especiais.md`
- Modify: `scripts/ssf2/ssf2_lutador.gd`, `scripts/ssf2/ssf2_partida.gd` (projéteis)

**Interfaces:**
- Produces: `ssf2_golpes.gd` (static): `iniciar(l: RefCounted, rotulo: String) -> void`, `passo(l: RefCounted, entrada: Dictionary, partida: RefCounted) -> void`, `terminou(l: RefCounted) -> bool`, por `"<id>:<rótulo>"`. Partida ganha `projeteis: Array` (`{"dono", "pos", "vel", "dados", "vida"}`) com colisão igual às caixas.
  Meta Knight: Mach Tornado (sobe com toques, vários acertos), Drill Rush (direção escolhida, vários acertos, empurra de volta), Shuttle Loop (sobe em laço, depois `indefeso`), Dimensional Cape (some, anda com a direção, reaparece, ataque opcional). Ganondorf: Warlock Punch (super armadura até o quadro ativo; invertido é mais forte), Flame Choke (avança e agarra; no chão bate, no ar despenca), Gerudo Hawk (sobe agarrando, até 5 choques, arremessa; sem agarrar fica `indefeso`), Wizard's Dropkick (chão: pula e chuta; ar: mergulho). Estagiário: `b` arremessa a caneca (números do `b` do Mario, trajetória do projétil do Mario), `b_forward` investida, `b_up` soco subindo (`indefeso` depois), `b_down` descida forte. Fonte de cada comportamento: scripts de quadro do SWF quando legíveis (procurar na ABC do `DAT162`/`DAT230` as classes dos clipes com `xSpeed`/`ySpeed`); senão, a wiki do SSF2 — anotado em `docs/ssf2/especiais.md`.
- [ ] **Step 1: Testes que falham** (`tests/test_ssf2_golpes.gd`, imprime `SSF2_GOLPES ok`):
  - `test_shuttle_loop`: MK no chão, `b_up` → sobe ≥ 60 px e termina `indefeso` até tocar o chão.
  - `test_warlock_armadura`: Ganondorf no `b`; um jab do estagiário nos quadros 10–30 não interrompe (`golpe_atual == "b"` continua) e o soco só acerta nos quadros 32–33.
  - `test_flame_choke`: Ganondorf no chão, estagiário à frente, `b_forward` → agarra; o estagiário recebe o dano do `b_forward` dos dados (12 na wiki) e termina no chão.
  - `test_drill_rush_varios_acertos`: Drill Rush encostado no estagiário acerta ≥ 2 vezes.
  - `test_caneca`: `b` do estagiário cria 1 projétil que causa o dano do `b` do Mario ao acertar e some.
  - `test_soco_subindo`: `b_up` do estagiário sobe ≥ 50 px e termina `indefeso`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar e ver passar** (e as Tasks 6–8).
- [ ] **Step 5: Commit** `feat(ssf2): especiais do Meta Knight, do Ganondorf e do estagiário`.

### Task 10: Partida completa — KO, renascer, vidas e fases

**Files:**
- Modify: `scripts/ssf2/ssf2_partida.gd`, `tests/test_ssf2_partida.gd`

**Interfaces:**
- Produces: `fase` ∈ `pronto` → `vai` → `luta` → `game` → `fim`; no `pronto`, o chefe toca a `entrance` real e o estagiário cai do alto até `entradas.p1` (animação `entrance` dele); `vencedor: int` (−1 até o fim); `func forcar_ko(i: int) -> void` (testes); KO quando `fora_do_ko(pos) != ""` (porte de `Character.m_checkDeath`, `killCharacterDeathBounds`, `killCharacterStarKO`, `loseLife`, `m_checkRevival`): lados/baixo → evento `ko` com `lado`; topo → KO estrela ou na tela como o motor escolhe; renascer em `renascer.pN` sobre a plataforma com `invencivel` do motor; tempos de `pronto`, `vai`, `game` e do renascer saem do motor quando houver (`HudMenu`, `Game`, `GameController`), senão `Ruling:`.
- [ ] **Step 1: Testes que falham:**
  - `test_fases`: partida nova → `fase == "pronto"` e entradas ignoradas; depois `vai` e `luta` com eventos `fase`; narrador nos eventos `som`.
  - `test_ko_e_renascer`: estagiário levado para fora do `limite_ko` → `vidas == 1`, evento `ko`, depois `renasce` com `pos == renascer.p1` e `invencivel > 0`.
  - `test_fim_da_partida`: segundo KO do chefe → `fase == "game"` e depois `fim`, `vencedor == 0`.
  - `test_empate_vai_para_o_estagiario` (Review Focus 4): os dois na última vida saem no mesmo passo → `vencedor == 0`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** `feat(ssf2): partida com KO, renascimento, 2 vidas e Ready/GO/GAME`.

### Task 11: CPU

**Files:**
- Create: `scripts/ssf2/ssf2_cpu.gd`, `tests/test_ssf2_cpu.gd`

**Interfaces:**
- Produces: `ssf2_cpu.gd` (`extends RefCounted`): `func _init(nivel: int, semente: int)`, `func decidir(partida: RefCounted, eu: int) -> Dictionary` (entrada de um passo). Nível 1–9: atraso de reação, frequência de ataque, chance de escudo/esquiva, vontade de usar especiais; escolhe golpes pelo alcance real (caixas `atk` dos dados); volta ao palco com pulos e o especial de recuperação; MK usa Mach Tornado/Drill Rush, Ganondorf o Warlock Punch quando o alvo está atordoado ou longe.
- [ ] **Step 1: Testes que falham** (`tests/test_ssf2_cpu.gd`, imprime `SSF2_CPU ok`):
  - `test_cpu_contra_cpu`: MK nível 5 × estagiário em CPU nível 5, semente 1 → `fase == "fim"` em ≤ 9000 passos (5 min), sem erro; idem Ganondorf nível 6.
  - `test_volta_ao_palco`: lançado para fora pela lateral a 60%, o CPU volta ao palco em ≥ 8 de 10 sementes.
  - `test_nivel_importa`: em 1800 passos, o nível 1 começa menos golpes que o nível 9.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** `feat(ssf2): computador para o Meta Knight e o Ganondorf`.

### Task 12: Cena — desenho, câmera, VFX, som e teclado

**Files:**
- Create: `scripts/ssf2/ssf2_entrada.gd`, `scripts/ssf2/ssf2_cena.gd`, `tests/test_ssf2_cena.gd`, `tools/ssf2/capturar_luta.gd`

**Interfaces:**
- Produces: `ssf2_entrada.gd` (`extends RefCounted`): `func ler(teclas: Dictionary) -> Dictionary` (`teclas` = estado das teclas do passo; a cena preenche com `Input`, o teste injeta), buffer de 3 passos para `*_p`, toque duplo para correr, `smash` = direção apertada a partir do neutro ≤ 3 passos antes do ataque; teclas: A/D/←/→, W/↑/Espaço, S/↓, J, K, L, Esc.
  `ssf2_cena.gd` (`extends CanvasLayer`, `layer = 30`): `func iniciar(id_chefe: String, nivel_cpu: int) -> void`; sinais `terminou(venceu: bool, acertos: Dictionary)`, `pediu_sair()`; acumulador de 30 Hz com no máximo 4 passos por quadro; posições interpoladas (`lerp(pos_antes, pos, alfa)`); câmera como `SSF2Camera` (enquadra os dois dentro do `limite_camera`, zoom, tremor); VFX por eventos (`comum.json`), som por eventos (pool de `AudioStreamPlayer`), música `luta` em laço; `func liberar() -> void` (para tudo e devolve `Engine.time_scale` e o barramento Master).
  `tools/ssf2/capturar_luta.gd`: `-- --chefe=meta_knight|ganondorf --cpu-vs-cpu --segundos=N --gravar=<arquivo>`, imprime `FPS media/p1/p99` por trecho.
- [ ] **Step 1: Testes que falham** (`tests/test_ssf2_cena.gd`, imprime `SSF2_CENA ok`):
  - `test_acumulador_limitado` (Review Focus 2): `_process(1.0)` avança ≤ 4 passos.
  - `test_interpolacao`: posição desenhada do lutador == `lerp(pos_antes, pos, alfa)`.
  - `test_entrada_simultanea` (Review Focus 1): J+K no mesmo passo → só `especial_p`; L+J → `agarrar_p`; L+Espaço → `pulo_p`.
  - `test_smash_e_corrida`: D apertado e J no passo seguinte → `smash`; D, solta, D em ≤ 8 passos → corrida.
  - `test_camera`: com os dois dentro do `limite_camera`, os dois ficam dentro da tela.
  - `test_liberar`: depois de `liberar()`, nenhum filho sobra e `Engine.time_scale == 1`.
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar e ver passar**; gravar 60 s de MK × estagiário (CPU × CPU) com `capturar_luta.gd` e olhar 10 quadros.
- [ ] **Step 5: Commit** `feat(ssf2): cena da luta com câmera, VFX, som e teclado`.

### Task 13: Placar e telas da luta

**Files:**
- Create: `scripts/ssf2/ssf2_hud.gd`, `data/ssf2_lutas.json` (só `chefe` e as lições: `{"seguranca": {"chefe": "meta_knight", "licoes": {...}}, "crise": {"chefe": "ganondorf", "licoes": {...}}}`)
- Modify: `scripts/ssf2/ssf2_cena.gd`, `tests/test_ssf2_cena.gd`

**Interfaces:**
- Produces: `ssf2_hud.gd` (`extends CanvasLayer`, `layer = 31`): `func ligar(cena: CanvasLayer) -> void`; placar (`DamageCounter` + % na fonte do SSF2, cor e pulso do `HudMenu` portado), ícones de vida, "Ready…"/"GO!"/"GAME!" (gráfico do jogo ou a fonte do jogo), `func legenda(texto: String, segundos: float) -> void`, pausa (`Continuar` / `Sair da luta`), resultado (pose `win`/`lose` real do chefe ou `ohYes`/`no` do estagiário + música `resultado`), `func cartao(licao: String) -> void` com "Tentar de novo"; sinais `tentar_de_novo()`, `sair()`.
- [ ] **Step 1: Testes que falham** (em `test_ssf2_cena.gd`): `test_placar` (12 de dano → texto `12%`; cor muda com o dano), `test_vidas_no_placar` (KO → ícones 2 → 1), `test_legenda` (especial do MK acerta o estagiário → legenda com o texto de `data/ssf2_lutas.json`, some depois do tempo, a partida não pausa), `test_pausa` (Esc → `partida.tick` não anda; `Sair da luta` → `pediu_sair`), `test_resultado` (fim → tela de resultado com o vencedor).
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar e ver passar.**
- [ ] **Step 5: Commit** `feat(ssf2): placar, Ready/GO/GAME, legendas, pausa, resultado e cartão`.

### Task 14: Andares 3 e 4

**Files:**
- Create: `scripts/ssf2/ssf2_andar.gd`, `tests/test_ssf2_andar.gd`, `docs/ssf2/ganchos_game.patch`
- Modify: `data/ssf2_lutas.json` (acrescenta os campos do andar)
- Modify (fora do commit): `scripts/game.gd` (ganchos)

**Interfaces:**
- Produces: `data/ssf2_lutas.json` = `{"seguranca": {"chefe": "meta_knight", "missao": "seguranca_aprovada", "nivel_cpu": 5, "falas_antes": [0, 1], "fala_depois": 2, "licoes": {"b": "…", "b_forward": "…", "b_up": "…", "b_down": "…"}, "licao_geral": 0}, "crise": {"chefe": "ganondorf", "missao": "crise_resolvida", "nivel_cpu": 6, …}}` (lições do spec; `licao_geral` = índice da fala 1).
  `ssf2_andar.gd` (`extends Node`): `setup(game: Node2D, player: Node2D)`, `on_room_loaded(room_id: String)`, `falas(npc: Dictionary) -> Array` (antes da luta: falas 1–2; já vencido: só a 3), `fim_do_dialogo(npc: Dictionary) -> bool` (`true` = começou a luta e o jogo não conclui a missão), `handle_input(event: InputEvent) -> bool` (engole tudo durante a luta), `locks_player() -> bool`, `estado: String` (`fora`, `provocacao`, `transicao`, `luta`, `cartao`, `volta`), `nivel_atual: Dictionary` (por andar); provocação real (`taunt` + voz) antes do corte; vitória → `game.completed_missions[missao] = true`, fala 3, toast; derrota → cartão com a lição do especial que mais acertou (`partida.acertos[0]`, `b*_air` contam como `b*`), senão `licao_geral`; "Tentar de novo" → nível − 1 (mínimo 1) e partida nova; "Sair da luta" → volta sem concluir.
  Ganchos no `game.gd` (salvos em `docs/ssf2/ganchos_game.patch`): criar o nó em `_ready`; `on_room_loaded` em `load_room`; `_start_dialogue` usa `ssf2_andar.falas(npc)` quando houver; `_advance_dialogue` pergunta `ssf2_andar.fim_do_dialogo(npc)` antes de concluir a missão; `_unhandled_input` dá prioridade a `ssf2_andar.handle_input`; o jogador fica travado com `ssf2_andar.locks_player()`; [T] não troca skin durante a luta.
- [ ] **Step 1: Testes que falham** (`tests/test_ssf2_andar.gd`, imprime `SSF2_ANDAR ok`; instancia `scenes/main.tscn` como `tests/test_sacrificio*.gd` fazem):
  - `test_andar3_fluxo`: carregar o andar 3, falar com o Meta Knight → falas 0 e 1; fim do diálogo → `estado` chega a `luta`, `seguranca_aprovada` não concluída; vitória forçada (`partida.forcar_ko(1)` duas vezes) → missão concluída, fala 2 exibida, cena liberada.
  - `test_andar4_fluxo`: o mesmo com o Ganondorf e `crise_resolvida`.
  - `test_derrota_cartao`: derrota forçada depois de um Drill Rush acertar → cartão com a lição de `b_forward` do MK.
  - `test_tentar_de_novo_cinco_vezes` (Review Focus 5): 5 derrotas seguidas → nível 5→4→3→2→1→1; nenhum `AudioStreamPlayer`/nó da luta sobrando; `Engine.time_scale == 1`; volume do Master igual ao de antes.
  - `test_sair_da_luta`: pausa → sair → de volta ao andar, missão não concluída.
  - `test_ja_vencido`: andar já vencido → só a fala 2, sem luta.
  - `test_teclas_nao_vazam` (Review Focus 3): durante a luta, E, T, B, F1–F12 não mudam nada no andar (skin igual, nenhum diálogo, nenhuma batalha Pokémon, nenhum glitch).
- [ ] **Step 2: Rodar e ver falhar.**
- [ ] **Step 3: Implementar** `ssf2_andar.gd`, o JSON e os ganchos; gerar `docs/ssf2/ganchos_game.patch` com `git diff -U3 -- scripts/game.gd` só dos trechos desta feature (comparar com o `game.gd` antes dos ganchos).
- [ ] **Step 4: Rodar e ver passar**; rodar a suíte inteira `tools/glitch/rodar_testes.sh` (6º andar, sacrifício, glitches, CJ, Pokémon continuam verdes).
- [ ] **Step 5: Commit** (sem `scripts/game.gd`) `feat(ssf2): lutas nos andares 3 e 4 ligadas ao onboarding`.

### Task 15: Verificação e entrega

**Files:**
- Create: `docs/ssf2/LEIAME.md`, `docs/ssf2/captures/` (vídeos e quadros)
- Modify: `NOTES.md`, `DECISIONS.md`

- [ ] **Step 1:** Suíte completa: `tools/glitch/rodar_testes.sh` e `python3 -m unittest tests.test_ssf2_luta_assets tests.test_rea_ssf2 tests.test_rea_proveniencia -v`. Esperado: `falhas: 0`, `OK`. E `grep -rn hint_screen_texture scripts/ssf2 assets/shaders` não acha nada usado pela luta.
- [ ] **Step 2:** Gravar as duas lutas (estagiário em CPU nível 5 × chefe) com `capturar_luta.gd` para `docs/ssf2/captures/luta_meta_knight.webm` e `luta_ganondorf.webm`, e o fluxo do andar 3 (diálogo → luta → resultado → volta). Medir FPS (p99 ≤ 16,7 ms; se não fechar no UHD 620, registrar os números e a causa).
- [ ] **Step 3:** Revisar os vídeos com a skill *watch* (quadros a cada 2 s): estagiário sempre na roupa social, golpes saindo dentro dos quadros de acerto, VFX/sons do SSF2, placar legível, legenda sem cobrir a luta.
- [ ] **Step 4:** `docs/ssf2/LEIAME.md` (como jogar e testar, teclas, onde está cada coisa), NOTES.md e DECISIONS.md com as decisões da execução.
- [ ] **Step 5:** Commit `docs(ssf2): verificação das lutas, vídeos e leia-me`.
