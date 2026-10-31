# Computador Windows 11 no Open Space — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O andar 2 (Open Space) ganha um notebook onde o estagiário joga um Windows 11 pixel art: 5 tarefas encadeadas (ligar, email, arquivos, intranet, terminal) que, junto com os 3 pergaminhos, liberam o elevador.

**Architecture:** Nó `Win11Andar` (filho de `game.gd`, no mesmo molde do `SSF2Andar`) dono de uma `CanvasLayer` com o desktop. O desktop é feito de `Control`s do Godot: `Win11Window` genérica + apps independentes que se registram no desktop e avisam tarefas por signal. A sala `salao` continua (NPC Forja, pergaminhos); ganha o item interativo "notebook" na mesa `desk_dual` (x=560).

**Tech Stack:** Godot 4.7.2, GDScript. Testes `extends SceneTree` (`tests/test_win11_*.gd`) rodados por `tools/glitch/rodar_testes.sh win11`.

**Spec:** `docs/superpowers/specs/2026-10-31-computador-win11-design.md`

## Global Constraints

- Visual: layout Win11 (barra de tarefas centralizada, menu iniciar, cantos arredondados) com traço pixel art. Nenhum asset de Windows além dos sons.
- Sons: só os 14 mp3 já em `assets/audio/win11/` (fonte realmofdarkness.net): `startup logon default notify-email notify error exclamation minimize recycle shutdown ding popup-blocked print-complete tada`.
- Tudo fake: nada de processo externo, web view, rede ou comando real.
- Proibido mexer: MetaHealth, outros andares, a skin do estagiário.
- `scripts/game.gd` e `data/onboarding_config.json` têm mudanças de outras sessões não commitadas: **nunca commitar esses dois**. Ganchos do game.gd vão num patch (`docs/win11/ganchos_game.patch`), o JSON é alterado por script idempotente (`tools/win11/aplicar_config.py`); ambos os arquivos-alvo ficam sem commit.
- Commits: só os arquivos de cada tarefa (`git add <caminhos>`), nunca `-A`.
- 60 FPS: nenhum `_process` por janela fechada; animações com `Tween`.
- Esc fecha o desktop; durante o desktop nenhuma tecla chega ao escritório (mesmo padrão do `SSF2Andar._input`).

## Review Focus

1. Esc no meio de um drag, de uma janela em animação ou do loading: o desktop fecha limpo, sem tween órfão, e a próxima abertura recomeça do estado salvo.
2. Fechar/minimizar a janela que está arrastando ou o app com tarefa pendente não perde o progresso das tarefas já feitas.
3. Trocar de sala (elevador/porta) com o desktop aberto não é possível; trocar com ele fechado não deixa nó nem som tocando.
4. Soltar um arquivo fora de qualquer pasta devolve o arquivo ao lugar de origem.
5. Reabrir o notebook depois de concluído mostra o desktop sem repetir loading, pop-ups nem tarefas.

## Mapa de arquivos (`scripts/win11/`)

| Arquivo | Responsabilidade |
| --- | --- |
| `win11_sons.gd` | `Win11Sons`: toca os mp3 por nome |
| `win11_tema.gd` | `Win11Tema`: cores, raios, tamanhos, fábrica de `StyleBoxFlat` e ícones pixel desenhados por código |
| `win11_janela.gd` | `Win11Janela`: janela arrastável com título, min/max/fechar e tweens |
| `win11_desktop.gd` | `Win11Desktop`: wallpaper, ícones, gerencia janelas, abre apps, estado das tarefas |
| `win11_barra.gd` | `Win11Barra`: taskbar (iniciar, apps abertos, bandeja, relógio) |
| `win11_menu_iniciar.gd` | `Win11MenuIniciar`: lista de apps, busca (sugere "Bing"), desligar |
| `win11_boot.gd` | `Win11Boot`: loading "Instalando atualização N de 347…" + logon |
| `win11_popups.gd` | `Win11Popups`: antivírus, licença do Office, Teams, "Paint: acesso negado" |
| `win11_app_email.gd` `win11_app_explorador.gd` `win11_app_navegador.gd` `win11_app_bloco.gd` `win11_app_terminal.gd` | os 5 apps; todos `extends Control` com signal `tarefa_feita(id: String)` |
| `win11_andar.gd` | `Win11Andar`: ganchos com o jogo (sentar, zoom, Esc, missão) |
| `data/win11_conteudo.json` | emails, arquivos, páginas, comandos (textos do humor e das tarefas) |

IDs das tarefas (strings fixas): `ligar`, `email`, `arquivos`, `intranet`, `setup`.

---

### Task 1: Sons, tema e janela arrastável

**Files:**
- Create: `scripts/win11/win11_sons.gd`, `scripts/win11/win11_tema.gd`, `scripts/win11/win11_janela.gd`
- Test: `tests/test_win11_janela.gd`

**Interfaces:**
- Produces:
  - `Win11Sons.tocar(nome: String) -> void` (instância: `Win11Sons` é `Node` com `AudioStreamPlayer`s em pool de 6; nome sem extensão, desconhecido = `push_warning` e nada toca); `Win11Sons.NOMES: PackedStringArray` com os 14.
  - `Win11Tema` (classe estática): `const COR_*`, `static func caixa(cor: Color, raio := 8) -> StyleBoxFlat`, `static func icone(nome: String) -> ImageTexture` (nomes: `email explorador navegador bloco terminal pasta arquivo lixeira iniciar`, 32×32, desenhados por código com `Image.set_pixel`, sem arquivo externo).
  - `Win11Janela extends Panel`: `titulo: String`, `signal fechada(j)`, `signal minimizada(j)`, `func abrir() -> void` (scale 0.8→1 + fade, 0.15 s), `func fechar() -> void` (scale→0.8 + fade-out 0.1 s, depois `queue_free` e `fechada`), `func minimizar() -> void` (desliza para baixo e encolhe 0.2 s, `visible=false`), `func restaurar() -> void`, `func alternar_maximizar() -> void`, `var conteudo: Control` (área útil).

- [ ] **Step 1: Write failing tests** `tests/test_win11_janela.gd`: `NOMES.size() == 14` e cada `res://assets/audio/win11/<nome>.mp3` carrega; `Win11Tema.icone("pasta")` tem 32×32 e algum pixel com alpha > 0; janela criada em `Control` de 1280×720: arrasta pela barra (simular `InputEventMouseButton` + `InputEventMouseMotion` de (100,100) para (200,160): posição soma (100,60)); arrastar nunca deixa a barra de título fora da tela (solta em (-5000,-5000): `position.y >= 0` e barra visível); `fechar()` emite `fechada` e a janela sai da árvore após 0.2 s; `minimizar()` deixa `visible == false` e `restaurar()` volta `visible == true` com `scale == Vector2.ONE`.
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script tests/test_win11_janela.gd` — Expected: FAIL (classes não existem).
- [ ] **Step 3: Implement** as três classes. Tweens via `create_tween()` com `TRANS_CUBIC`/`EASE_OUT`; `pivot_offset = size/2`; arrastar em `_gui_input` da barra de título (capturando o mouse enquanto o botão está apertado); clamp da posição dentro do pai.
- [ ] **Step 4: Run** o teste — Expected: `WIN11_JANELA ok`, exit 0.
- [ ] **Step 5: Commit** `git add scripts/win11/win11_sons.gd scripts/win11/win11_tema.gd scripts/win11/win11_janela.gd tests/test_win11_janela.gd assets/audio/win11 && git commit -m "feat(win11): sons, tema pixel e janela arrastável"`

---

### Task 2: Desktop, barra de tarefas e menu iniciar

**Files:**
- Create: `scripts/win11/win11_desktop.gd`, `scripts/win11/win11_barra.gd`, `scripts/win11/win11_menu_iniciar.gd`
- Test: `tests/test_win11_desktop.gd`

**Interfaces:**
- Consumes: Task 1 (`Win11Janela`, `Win11Sons`, `Win11Tema`).
- Produces:
  - `Win11Desktop extends Control` (tela cheia): `signal tarefa_feita(id: String)`, `signal fechar_pedido`, `var feitas: Dictionary` (id → true), `func registrar_app(id: String, titulo: String, icone: String, fabrica: Callable) -> void` (`fabrica.call()` devolve o `Control` do app; um app aberto não abre duas vezes: `abrir_app` foca a janela existente), `func abrir_app(id: String) -> Win11Janela`, `func janelas() -> Array`, `func marcar(id: String) -> void` (emite `tarefa_feita` uma vez só).
  - `Win11Barra`: ícones centralizados, `signal app_clicado(id)`, `signal iniciar_clicado`, relógio com hora do sistema atualizada a cada segundo (Timer, não `_process`).
  - `Win11MenuIniciar`: `func abrir()/fechar()` com slide de baixo 0.15 s; campo de busca onde qualquer texto lista primeiro "Pesquisar na web com Bing"; botão desligar emite `fechar_pedido` do desktop.

- [ ] **Step 1: Write failing tests**: desktop de 1280×720 com 2 apps fake registrados; barra mostra 2 ícones; `abrir_app("a")` cria 1 janela e 2 chamadas seguidas ainda 1; `fechar()` na janela remove o botão ativo da barra; minimizar pela barra esconde e clicar de novo restaura; menu iniciar abre/fecha e busca "teste" tem primeiro item contendo "Bing"; `marcar("email")` duas vezes emite `tarefa_feita` uma vez; relógio mostra `HH:MM`.
- [ ] **Step 2: Run** `tests/test_win11_desktop.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** as três classes. Wallpaper: gradiente pixel art (azul-petróleo → violeta) desenhado em `_draw` com blocos 4×4 para manter o traço pixel; sons: `default` em cada clique, `minimize` ao minimizar, `recycle` ao esvaziar lixeira (ícone lixeira só decorativo).
- [ ] **Step 4: Run** — Expected: `WIN11_DESKTOP ok`.
- [ ] **Step 5: Commit** `git add scripts/win11/win11_desktop.gd scripts/win11/win11_barra.gd scripts/win11/win11_menu_iniciar.gd tests/test_win11_desktop.gd && git commit -m "feat(win11): desktop, barra de tarefas e menu iniciar"`

---

### Task 3: Boot, pop-ups de humor e conteúdo

**Files:**
- Create: `scripts/win11/win11_boot.gd`, `scripts/win11/win11_popups.gd`, `data/win11_conteudo.json`
- Test: `tests/test_win11_boot.gd`

**Interfaces:**
- Consumes: `Win11Sons`, `Win11Tema`, `Win11Desktop` (para `marcar("ligar")`).
- Produces:
  - `Win11Boot extends Control`: `signal pronto`; `func iniciar(rapido := false) -> void` (`startup` + barra "Instalando atualização N de 347…" com N subindo, depois tela de logon "Estagiário" com botão que toca `logon`; `rapido=true` pula tempos para teste); `var concluido: bool`.
  - `Win11Popups`: `func agendar(desktop: Win11Desktop) -> void` (um Timer: antivírus aparece ~25 s após abrir o explorador, "Licença do Office" ~40 s após abrir o email, Teams "Reunião de alinhamento em 5 minutos" ~60 s depois do logon; cada um só uma vez por sessão, fechável, toca `exclamation`/`notify`/`popup-blocked` conforme o tipo); `func disparar(id: String) -> Control` (disparo imediato para testes); `func abrir_paint_negado()` (mensagem "Acesso negado: estagiários não têm permissão para diversão").
  - `data/win11_conteudo.json`: chaves `emails` (3: boas-vindas do RH, checklist do Dia 1 com a URL `intranet.nodulo.local`, convite do Teams; cada um `{id, de, assunto, corpo, respostas:[3 textos], resposta_certa: idx}`), `arquivos` (5 arquivos de `Downloads` com `{nome, destino}` onde destino ∈ `Onboarding`, `Contratos`, `Fotos`), `intranet` (`{usuario, senha, dica_postit}`), `terminal` (`{comando, saida:[linhas]}`), `confidencial` (texto do `confidencial.txt`).

- [ ] **Step 1: Write failing tests**: `Win11Boot.iniciar(true)` emite `pronto` e `concluido` fica `true` após o clique de logon; `disparar("antivirus")` devolve um Control visível dentro do desktop e fechar remove; `disparar` do mesmo id duas vezes cria só uma janela; o JSON tem 3 emails, 5 arquivos cujo destino está no conjunto permitido, `terminal.comando` não vazio, e o `corpo` do email 2 contém `intranet.nodulo.local`.
- [ ] **Step 2: Run** `tests/test_win11_boot.gd` — Expected: FAIL.
- [ ] **Step 3: Implement**; textos em português com o humor do spec (busca com Bing, 347 atualizações). `resposta_certa` do email de RH é a resposta cordial que confirma presença.
- [ ] **Step 4: Run** — Expected: `WIN11_BOOT ok`.
- [ ] **Step 5: Commit** `git add scripts/win11/win11_boot.gd scripts/win11/win11_popups.gd data/win11_conteudo.json tests/test_win11_boot.gd && git commit -m "feat(win11): boot, pop-ups de humor e conteúdo"`

---

### Task 4: Email e Bloco de Notas

**Files:**
- Create: `scripts/win11/win11_app_email.gd`, `scripts/win11/win11_app_bloco.gd`
- Test: `tests/test_win11_apps_texto.gd`

**Interfaces:**
- Consumes: `data/win11_conteudo.json` (`emails`, `confidencial`), `Win11Sons`.
- Produces:
  - `Win11AppEmail extends Control`: `signal tarefa_feita(id)`; lista de emails à esquerda (não lidos em negrito), leitura à direita; ler os 3 e escolher a `resposta_certa` do email de RH emite `tarefa_feita("email")` + toca `ding`; resposta errada toca `error` e deixa tentar de novo; `func abrir_email(i: int)`, `func responder(i: int, escolha: int) -> bool`; `notify-email` toca ao abrir o app (chegada do primeiro email).
  - `Win11AppBloco extends Control`: `func abrir_texto(nome: String, texto: String)`; abre o `confidencial.txt` do desktop (ícone decorativo no wallpaper que chama o Bloco).

- [ ] **Step 1: Write failing tests**: responder certo antes de ler os 3 não emite; ler os 3 e responder errado não emite e toca erro; ler os 3 e responder certo emite `email` exatamente uma vez; Bloco mostra o texto recebido.
- [ ] **Step 2: Run** `tests/test_win11_apps_texto.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** os dois apps; registrar-se não é responsabilidade deles (Task 9 liga tudo).
- [ ] **Step 4: Run** — Expected: `WIN11_APPS_TEXTO ok`.
- [ ] **Step 5: Commit** `git add scripts/win11/win11_app_email.gd scripts/win11/win11_app_bloco.gd tests/test_win11_apps_texto.gd && git commit -m "feat(win11): email e bloco de notas"`

---

### Task 5: Explorador com drag and drop

**Files:**
- Create: `scripts/win11/win11_app_explorador.gd`
- Test: `tests/test_win11_explorador.gd`

**Interfaces:**
- Consumes: `data/win11_conteudo.json` (`arquivos`), `Win11Tema.icone`.
- Produces: `Win11AppExplorador extends Control`: painel esquerdo com árvore (`Downloads`, `Documentos/Onboarding`, `Documentos/Contratos`, `Imagens/Fotos`), painel direito com os arquivos da pasta aberta; `func mover(nome: String, pasta: String) -> bool` (certo se `pasta == destino` do arquivo; errado devolve o arquivo à origem, toca `error`; certo toca `ding`); `func arquivos_em(pasta: String) -> Array`; arrastar o ícone (cursor leva o ícone, solta sobre item da árvore chama `mover`); `signal tarefa_feita(id)` emite `arquivos` quando `Downloads` fica vazio.

- [ ] **Step 1: Write failing tests**: `mover` certo para os 5 arquivos esvazia `Downloads` e emite `arquivos` uma vez; mover para pasta errada retorna `false` e o arquivo continua em `Downloads`; arrastar via eventos de mouse de um ícone para o item da árvore certo move; soltar fora da árvore devolve o arquivo (Review Focus 4).
- [ ] **Step 2: Run** `tests/test_win11_explorador.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** (arrastar manual com `_gui_input` e um `TextureRect` fantasma; sem o sistema `_get_drag_data`, para ser testável por eventos sintéticos).
- [ ] **Step 4: Run** — Expected: `WIN11_EXPLORADOR ok`.
- [ ] **Step 5: Commit** `git add scripts/win11/win11_app_explorador.gd tests/test_win11_explorador.gd && git commit -m "feat(win11): explorador com drag and drop"`

---

### Task 6: Navegador e intranet

**Files:**
- Create: `scripts/win11/win11_app_navegador.gd`
- Test: `tests/test_win11_navegador.gd`

**Interfaces:**
- Consumes: `data/win11_conteudo.json` (`intranet`).
- Produces: `Win11AppNavegador extends Control`: barra de URL; `func ir(url: String) -> String` devolve o id da página (`inicio`, `login`, `intranet`, `erro404`, `bing`, `secreto`); `intranet.nodulo.local` → `login`; `func entrar(usuario: String, senha: String) -> bool` (certo → página `intranet`, toca `logon`, emite `tarefa_feita("intranet")`; errado → `error`); URL desconhecida → `erro404` com texto de humor; `bing` → página com busca falsa; URL `nodulo.local/forja` → página `secreto` (easter egg). `signal tarefa_feita(id)`.

- [ ] **Step 1: Write failing tests**: URLs acima mapeiam para os ids; `entrar` com senha errada retorna `false` e não emite; correta retorna `true` e emite `intranet` uma vez; `ir` com espaços/maiúsculas (`" INTRANET.nodulo.local "`) normaliza.
- [ ] **Step 2: Run** `tests/test_win11_navegador.gd` — Expected: FAIL.
- [ ] **Step 3: Implement**.
- [ ] **Step 4: Run** — Expected: `WIN11_NAVEGADOR ok`.
- [ ] **Step 5: Commit** `git add scripts/win11/win11_app_navegador.gd tests/test_win11_navegador.gd && git commit -m "feat(win11): navegador e intranet fake"`

---

### Task 7: Terminal

**Files:**
- Create: `scripts/win11/win11_app_terminal.gd`
- Test: `tests/test_win11_terminal.gd`

**Interfaces:**
- Consumes: `data/win11_conteudo.json` (`terminal`).
- Produces: `Win11AppTerminal extends Control`: `func executar(linha: String) -> void`; comandos: `help`, `dir`, `cls`, `whoami` (devolve "nodulo\\estagiario"), `ping nodulo` e o `terminal.comando` do JSON; este último imprime as linhas de `saida` em ritmo de ~0.05 s com barra de progresso `[#####-----] 50%` e, ao fim, "Ambiente pronto!" + toca `tada` e `print-complete` + emite `tarefa_feita("setup")`; comando desconhecido imprime `'x' não é reconhecido como um comando interno` (como o cmd real); histórico com seta cima/baixo; `var ocupado: bool` (enquanto roda o setup, entrada ignorada); `func pular_animacao()` para testes.

- [ ] **Step 1: Write failing tests**: `help` lista o comando do setup; comando desconhecido imprime a mensagem exata; `executar(comando)` + `pular_animacao()` emite `setup` uma vez e imprime "Ambiente pronto!"; durante `ocupado` um segundo `executar` não duplica a saída; `cls` limpa o buffer; histórico devolve o comando anterior.
- [ ] **Step 2: Run** `tests/test_win11_terminal.gd` — Expected: FAIL.
- [ ] **Step 3: Implement**.
- [ ] **Step 4: Run** — Expected: `WIN11_TERMINAL ok`.
- [ ] **Step 5: Commit** `git add scripts/win11/win11_app_terminal.gd tests/test_win11_terminal.gd && git commit -m "feat(win11): terminal"`

---

### Task 8: Montagem do desktop (`Win11Desktop.montar`)

**Files:**
- Modify: `scripts/win11/win11_desktop.gd`
- Test: `tests/test_win11_fluxo.gd`

**Interfaces:**
- Consumes: Tasks 1–7.
- Produces: `Win11Desktop.montar(rapido := false) -> void`: carrega o JSON, registra os 5 apps (`email explorador navegador bloco terminal`) com ícones na área de trabalho e no menu iniciar, ícone `confidencial.txt` e lixeira, cria `Win11Boot` (`ligar` é marcada quando o logon conclui), liga cada `tarefa_feita` ao `marcar`, agenda `Win11Popups`; ícone "Paint" chama `abrir_paint_negado`; `func tudo_feito() -> bool` (as 5 tarefas); `func estado() -> Dictionary` / `func carregar(estado: Dictionary)` (só as tarefas feitas e `boot_visto`; Review Focus 5: com `boot_visto` o loading e os pop-ups não repetem).

- [ ] **Step 1: Write failing test** `tests/test_win11_fluxo.gd` percorrendo o caminho completo por API: `montar(true)`, logon → `ligar`; ler emails e responder → `email`; mover 5 arquivos → `arquivos`; navegador `ir`+`entrar` → `intranet`; terminal `executar`+`pular_animacao` → `setup`; `tudo_feito()` vira `true` só na quinta; `estado()` → `carregar` num desktop novo mostra as 5 feitas, sem boot e sem pop-up agendado; abrir o Paint cria o aviso de acesso negado.
- [ ] **Step 2: Run** `tests/test_win11_fluxo.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** `montar`/`estado`/`carregar`.
- [ ] **Step 4: Run** — Expected: `WIN11_FLUXO ok`, e a suíte `win11` inteira verde (`tools/glitch/rodar_testes.sh win11`).
- [ ] **Step 5: Commit** `git add scripts/win11/win11_desktop.gd tests/test_win11_fluxo.gd && git commit -m "feat(win11): fluxo completo das 5 tarefas"`

---

### Task 9: Integração com o andar (sentar, zoom, Esc, missão, elevador)

**Files:**
- Create: `scripts/win11/win11_andar.gd`, `tools/win11/aplicar_config.py`, `docs/win11/ganchos_game.patch`, `docs/win11/LEIAME.md`
- Modify (sem commit): `scripts/game.gd`, `data/onboarding_config.json`, `tools/glitch/capturar_fusao.gd`, `tools/glitch/rodar_cena.gd`, `tools/glitch/capturar_efeitos.gd` (nessas três, acrescentar `"notebook_configurado"` à lista de missões depois de `"dossies_cultura"`; são arquivos de outra sessão, não commitar)
- Test: `tests/test_win11_andar.gd`

**Interfaces:**
- Consumes: `Win11Desktop` (Task 8), API do jogo: `game.active_items`, `game.player` (`play_context("sit", "", true)` segura a pose), `game.completed_missions`, `game.dc_world.room_id`, `game.camera`, `game.load_room`, `game._show_toast`.
- Produces:
  - `Win11Andar extends Node`: `func setup(g: Node2D, p: Node2D) -> void`; `func on_room_loaded(room_id: String) -> void` (fecha o desktop se aberto e zera estado visual); `func try_interact() -> bool` (true se `room_id == "salao"` e `abs(player.x - 560) < 80`: anda até a mesa, senta, zoom 0.5 s, fade, abre o desktop); `func handle_input(event) -> bool` e `func locks_player() -> bool` (true com desktop aberto); `_input` engole teclas de `InputEventKey` enquanto aberto, exceto Esc que fecha (shutdown, fade-out, zoom-out, levanta); `func concluir_se_possivel() -> void` chamada em `_process`: se `desktop.tudo_feito()` e `game.completed_missions.get("dossies_cultura")` ou `game.dossies_coletados >= game.total_dossies`, define `completed_missions["notebook_configurado"] = true`, toca `tada`, mostra o toast "Notebook configurado. O 2º andar está liberado." — enquanto os pergaminhos faltam, o desktop mostra o pop-up "Faltam pergaminhos no Open Space" ao concluir.
  - `tools/win11/aplicar_config.py` (idempotente): na sala `salao` troca `libera` e `missoes` para `notebook_configurado`; insere a missão `notebook_configurado` (titulo "3. Configurar o Notebook", descrição curta) após `dossies_cultura` e renumera os títulos seguintes (`4.`..`8.`); mantém `dossies_cultura` como missão própria.
  - `docs/win11/ganchos_game.patch`: `preload` + `var win11_andar` + criação depois do `ssf2_andar` + `win11_andar.on_room_loaded(...)` em `load_room` + `win11_andar.handle_input(event)` no `_unhandled_input` + `win11_andar.try_interact()` no início de `_try_interact` (antes do loop de NPCs) + `or (win11_andar != null and win11_andar.locks_player())` em `is_player_control_frozen`. Aplicar com `patch -p1`; regenerar contra o `game.gd` atual como feito em `docs/ssf2/ganchos_game.patch`.

- [ ] **Step 1: Write failing test** `tests/test_win11_andar.gd` (instancia `scenes/main.tscn`, `_cancel_gta_cameo()`): sem o desktop, `elevador.blocking_mission(<idx do laboratorio>) == "notebook_configurado"` depois de aplicar a config; tudo feito mas pergaminhos pendentes → missão não conclui; pergaminhos coletados + `tudo_feito` → `completed_missions["notebook_configurado"]` e o elevador libera o 3º andar; E perto da mesa abre o desktop (`locks_player()` true) e longe não abre; Esc fecha e `locks_player()` volta `false`; Esc durante o loading fecha limpo (Review Focus 1); `load_room` com o desktop aberto fecha o desktop (Review Focus 3); reabrir depois de concluído não repete o boot (Review Focus 5); teclas A/D/E não chegam ao jogo com o desktop aberto.
- [ ] **Step 2: Run** `"$GODOT" --headless --path . --script tests/test_win11_andar.gd` — Expected: FAIL.
- [ ] **Step 3: Implement** `Win11Andar` e `aplicar_config.py`; rodar `python3 tools/win11/aplicar_config.py`; aplicar o patch no `game.gd` e gerar `docs/win11/ganchos_game.patch`; acrescentar o item visual: marcador "[E] Notebook" no balão de interação ao lado da `desk_dual` (usar o mesmo texto/ícone que o jogo já usa para "[E] Conversar", sem criar sprite novo).
- [ ] **Step 4: Run** o teste, depois `tools/glitch/rodar_testes.sh` inteiro — Expected: `WIN11_ANDAR ok` e `falhas: 0` na suíte (os testes `test_sacrificio_final`, `test_admin_menu`, `test_ssf2_andar` continuam verdes com a nova missão).
- [ ] **Step 5: Commit** só dos arquivos novos: `git add scripts/win11/win11_andar.gd tools/win11/aplicar_config.py docs/win11 tests/test_win11_andar.gd && git commit -m "feat(win11): integração com o Open Space (sentar, zoom, Esc, missão)"`

---

### Task 10: Polimento, vídeo e documentação

**Files:**
- Create: `tools/win11/capturar_win11.gd`, `docs/win11/captures/win11.webm`
- Modify: `docs/win11/LEIAME.md`, `NOTES.md`

**Interfaces:**
- Consumes: tudo acima.
- Produces: `tools/win11/capturar_win11.gd` (`--movie-path`, roteiro scriptado: andar até a mesa, sentar, loading, logon, email, arquivos com o pop-up de antivírus, navegador, terminal, shutdown, voltar); LEIAME com teclas (E na mesa, Esc), as 5 tarefas, os segredos (`confidencial.txt`, `nodulo.local/forja`, Paint negado) e o crédito dos sons (realmofdarkness.net, sons do Windows 11).

- [ ] **Step 1: Write failing check**: `tests/test_win11_fluxo.gd` ganha `_fps_do_desktop`: com 3 janelas abertas, 120 frames de `_process` medem média ≥ 55 FPS; e `_sem_vazamento`: abrir/fechar o desktop 5 vezes não deixa filho novo em `game` nem `AudioStreamPlayer` tocando (`get_tree().get_nodes_in_group("win11")` vazio).
- [ ] **Step 2: Run** — Expected: FAIL até o polimento (colocar tudo do desktop no grupo `win11` e liberar no fechamento).
- [ ] **Step 3: Implement** ajustes; gravar `docs/win11/captures/win11.webm` com `capturar_win11.gd` e conferir por folha de contato (um frame a cada 2 s numa imagem) que as transições estão fluidas.
- [ ] **Step 4: Run** `tools/glitch/rodar_testes.sh` — Expected: `falhas: 0`.
- [ ] **Step 5: Commit** `git add tools/win11 docs/win11 NOTES.md tests/test_win11_fluxo.gd scripts/win11 && git commit -m "docs(win11): vídeo, leia-me e polimento"` — `NOTES.md` só se estiver sem mudança de outras sessões (`git diff --stat NOTES.md` vazio antes); caso contrário, registrar em `docs/win11/LEIAME.md` e não commitar o `NOTES.md`.

---

## Self-review

- **Spec coverage:** desktop e janelas (T1–2), apps email/explorador/terminal/navegador/bloco (T4–7), boot/loading/humor/pop-ups (T3), sons Win11 (T1,T3–7), 5 missões (T4–8), sentar/zoom/Esc (T9), substituição do F2 e elevador (T9), segredos (T3,T4,T6,T8), 60 FPS e suíte verde (T10), vídeo (T10).
- **Desvio do spec registrado:** o spec diz "conclusão libera o elevador"; o plano exige também os 3 pergaminhos (`dossies_cultura`), para o F2 não perder a coleta atual. Custo se errado: remover a segunda condição em `concluir_se_possivel`.
- **Consistência de nomes:** `tarefa_feita(id)` / ids `ligar email arquivos intranet setup` / `Win11Desktop.marcar` / `montar` / `estado` / `carregar` / `tudo_feito` iguais em todas as tarefas.
