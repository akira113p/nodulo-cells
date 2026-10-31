# Fase do Computador Windows 11 — design

Data: 2026-10-31. Substitui o andar 2 (Salão) por um desktop Windows 11 emulado dentro do Godot.

## Intenção

O estagiário chega no segundo andar e senta na sua mesa. A câmera faz zoom na tela do notebook.
O jogo vira um Windows 11 pixel art funcional onde o jogador completa tarefas do onboarding:
configurar email, organizar arquivos, acessar o sistema interno, rodar o setup do ambiente de dev.

O Salão hoje é o andar mais fraco: falar com NPCs, coletar dossie, fim. A fase do computador
dá identidade e mecânica real a esse andar.

## Metas

1. **Desktop Windows 11 jogável** dentro do Godot, com visual mix: layout/organização do Win11 real
   + estética pixel art do jogo. Cantos arredondados, barra de tarefas, menu iniciar, ícones.
2. **Janelas arrastáveis** com minimizar/maximizar/fechar. Animações fluidas de abrir, fechar, minimizar.
3. **Apps funcionais:**
   - **Email (Outlook-like):** ler emails do RH com instruções do onboarding, responder um.
   - **Explorador de Arquivos:** mover arquivos entre pastas (drag and drop).
   - **Terminal/CMD:** digitar comandos, output fake, barra de progresso.
   - **Navegador (Edge-like):** acessar intranet da Nódulo, tela de login.
   - **Bloco de Notas:** abrir arquivos de texto, ler conteúdo.
4. **Missões dentro do PC:** 4-5 tarefas encadeadas que usam os apps. Conclusão libera o elevador.
5. **Sons reais do Windows 11** já baixados em `assets/audio/win11/`: startup, logon, default, notify-email,
   notify, error, exclamation, minimize, recycle, shutdown, ding, popup-blocked, print-complete, tada.
6. **Humor:** pop-ups irritantes, atualizações fake, antivírus, Teams pedindo reunião, busca do menu
   iniciar sugerindo Bing, "estagiários não têm permissão para diversão".
7. **Transição 2D ↔ desktop:** o estagiário senta (animação), câmera zoom, fade pro desktop. Esc = levantar.
8. **Segredos:** arquivo `confidencial.txt`, pasta escondida, easter egg no navegador.

## Não-metas

- Emulação real de Windows (QEMU, v86). Tudo é fake renderizado em Godot.
- Apps que funcionem de verdade (o email não envia nada, o terminal não roda comandos reais).
- Mudar os outros andares.
- Mexer no MetaHealth.

## Anti-metas

- Skins do SSF2 no estagiário.
- Assets inventados. Sons são do Windows 11 real (fonte: realmofdarkness.net). Visual é pixel art original.
- Lag. O desktop inteiro são Controls do Godot; nenhuma web view, nenhum processo externo.

## Restrições

- **Sons:** `assets/audio/win11/*.mp3` — 14 sons já baixados do Windows 11.
- **Visual:** pixel art combinando com o estilo Dead Cells do jogo. Ícones 32x32 ou 48x48.
  Fontes: a do Godot (pixel art) ou uma small caps que lembre Segoe UI em pixel.
- **Integração:** substitui a sala `salao` (fase 2) no `onboarding_config.json`. O NPC Mestre Forja
  continua existindo no andar, fala antes de você sentar, e te dá o comando do terminal.
- **Não mexer:** MetaHealth, scripts/game.gd (só os hooks mínimos), outros andares.
- **Commits:** só arquivos desta feature.

## Missões do computador

1. **"Abrir o notebook"** — Clicar na tela para ligar. Som de startup. Tela de loading com
   "Instalando atualização 1 de 347..." (humor). Logon.
2. **"Configurar seu email"** — Abrir Outlook. 3 emails: boas-vindas do RH, checklist do Dia 1,
   convite do Teams. Responder o email do RH (escolher entre 3 respostas). Som notify-email.
3. **"Organizar a pasta do onboarding"** — Abrir Explorador. Pasta "Downloads" tem 5 arquivos
   bagunçados. Arrastar cada um pra pasta certa ("Documentos/Onboarding/"). Pop-up de antivírus
   aparece no meio e precisa ser fechado.
4. **"Acessar o sistema interno"** — Abrir navegador. Digitar URL (dica veio num email).
   Tela de login: usuário e senha (a senha está num post-it que apareceu no cenário 2D se explorou;
   senão, o Forja te diz por chat). Som de logon.
5. **"Rodar o setup"** — Abrir terminal. Digitar o comando que o Forja disse. Output fake scrollando,
   barra de progresso. No fim: "Ambiente pronto! ✓". Som tada + print-complete.

Ao completar todas: pop-up "Onboarding do sistema concluído!", shutdown, volta pro 2D, missão completa.

## Componentes (arquivos novos)

- `scripts/win11/win11_desktop.gd` — Control principal: wallpaper, ícones, relógio, gerencia janelas abertas
- `scripts/win11/win11_taskbar.gd` — Barra inferior: botão Iniciar, apps abertos, bandeja, relógio
- `scripts/win11/win11_start_menu.gd` — Menu iniciar: lista de apps, busca fake, botão desligar
- `scripts/win11/win11_window.gd` — Janela genérica: título, arrastar, min/max/fechar, resize, animações
- `scripts/win11/win11_app_email.gd` — App de email: inbox, ler email, responder
- `scripts/win11/win11_app_explorer.gd` — Explorador: árvore de pastas, drag and drop de arquivos
- `scripts/win11/win11_app_terminal.gd` — Terminal: input de texto, output scrollável, barra de progresso
- `scripts/win11/win11_app_browser.gd` — Navegador: barra de URL, página fake, tela de login
- `scripts/win11/win11_app_notepad.gd` — Bloco de notas: exibe texto
- `scripts/win11/win11_popup.gd` — Pop-ups de humor: antivírus, updates, Teams
- `scripts/win11/win11_sounds.gd` — Gerenciador de sons do Win11
- `scripts/win11/win11_missions.gd` — Estado das missões dentro do PC, integra com game.gd

## Transições e animações

- **Sentar:** estagiário anda até a mesa, animação de sentar (Dead Cells tem sit), câmera zoom suave (0.5s)
- **Desktop aparece:** fade-in do wallpaper com som startup, loading fake, tela de logon
- **Janelas:** abrir = scale 0.8→1.0 + fade (0.15s), fechar = scale→0.8 + fade-out (0.1s),
  minimizar = slide down + scale pra ícone na taskbar (0.2s), restaurar = inverso
- **Clique:** todo clique toca default.mp3 ou ding.mp3 conforme contexto
- **Sair:** Esc = animação de shutdown, fade-out, câmera zoom-out, estagiário levanta

## Abordagens consideradas

1. **Emulação real (QEMU/v86)** — descartada: pesado, licenciamento, impossível integrar com missões.
2. **Web view** — descartada: Godot 4.7 não tem web view confiável.
3. **Interface fake em Godot com Controls** (escolhida) — leve, controlado, integrável, pixel art.

## Para o executor

- O drag and drop do explorador usa `_gui_input` nos itens + `get_global_mouse_position`.
- As janelas são `Panel` com `_gui_input` em barra de título para arrastar.
- O menu iniciar é um popup que aparece acima da taskbar.
- A tela de loading/logon é um Control separado que cobre o desktop até completar.
- As missões se comunicam com game.gd via signal ou chamada direta a `game.complete_mission("dossies_cultura")`.

## Pronto quando

- O estagiário senta, desktop aparece, 5 missões completáveis, volta pro 2D, elevador libera.
- Sons do Win11 tocam nos momentos certos.
- Janelas arrastáveis com animações fluidas.
- Pelo menos 2 momentos de humor (pop-up antivírus + loading de atualizações).
- 60 FPS.
- Suíte de testes verde.
