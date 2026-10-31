# DECISIONS — cena dos glitches v2

## [2026-10-28 22:10] Escopo da noite
Contexto: a mensagem trouxe o prompt mestre da cena dos glitches e, colados, outros pedidos
(luta Dead Cells, luta Smash, intro do menu, funcionários no Banco de Dados).
Opções: A) fazer tudo · B) só a cena dos glitches.
Escolha: B
Motivo: é o pedido escrito na mensagem; o próprio prompt mestre manda não implementar a
transição do Smash nem a cutscene de chefe agora (16.1).
Como reverter: os pedidos colados estão registrados em NOTES.md; é só pedir.

## [2026-10-28 22:12] Qual é a cena
Contexto: não existe código chamado "glitch"; a corrupção do banco de dados começa no alarme do
final "alguém tem que ficar" (`dc_sacrificio.gd`), como na spec da colisão de mundos (Parte 1).
Escolha: a cena vai do `start_alarm()` até a quebra para o 3D; a despedida e o 3D ficam intactos.
Como reverter: flag GLITCH_V2 desligada = cena original.

## [2026-10-28 22:15] Duração e gatilhos
Contexto: o roteiro-base tem 180 s; a cena real leva ~55 s num percurso rápido e é guiada pelo
jogador (corredor de ~7 s correndo).
Opções: A) esticar a cena para 180 s · B) manter a duração e ancorar os atos nos beats, com
gatilhos por fase + tempo e por posição (o que vier primeiro).
Escolha: B
Motivo: a seção 6 manda manter a duração e usar gatilhos de progresso em cena guiada.
A0–A1 no alarme (intensidade ≤ 0,15, embaixo das falas), A2 no caminho até o elevador, A3 na
viagem e no começo do corredor, A4 no meio do corredor, A4b+A5 (o soco) antes da porta de aço,
A6 na antessala. A despedida só começa depois que o soco termina (no máx. ~8 s de espera,
jogador sempre andando).
Como reverter: `assets/glitch/timeline.json`.

## [2026-10-28 22:18] Branch
Contexto: no plano anterior o dono pediu "sem branch"; o prompt mestre pede `feat/glitch-scene-v2`.
Escolha: branch `feat/glitch-scene-v2` a partir de `main` (com a tag `glitch-baseline`).
Motivo: pedido mais novo; é reversível.

## [2026-10-28 22:20] Personagem e animação do soco
Contexto: os 8 personagens do SSF2 no projeto só têm `idle`/`talk`. O pedido: "REA pra buscar o
sprite; só o personagem e os frames necessários; não criar animação nova".
Opções: A) clipe de soco real do próprio SSF2, extraído pelo pipeline REA · B) animação de
ataque do estagiário com visual do Smash · C) a mesma sem troca · D) punho procedural.
Escolha: A — Ganondorf (já é personagem do jogo, Sala de Crise), golpe "Warlock Punch".
Motivo: é o soco mais famoso do Smash, o personagem já está no projeto e o DAT dele já tem
evidência do REA (ev_623594b3…, ev_720b052d…).
Como reverter: `assets/glitch/punch.json` aponta o clipe.

## [2026-10-28 22:25] Pós-processamento na GPU integrada
Contexto: a vinheta de tela inteira custava ~6 FPS; o corredor já roda a 51 FPS.
Escolha: um shader mestre (BackBufferCopy + `hint_screen_texture`) numa camada entre o mundo e o
HUD, ligado só quando há efeito de tela ativo; o resto (rasgos, itens, partículas, janelas) é
desenho 2D comum, sem ler a tela.
Como reverter: QualityScaler/tier 3 ou flag GLITCH_V2.

## [2026-10-28 22:27] RNG
Escolha: `RandomNumberGenerator` do Godot (PCG32) com seed fixa (1337) e sub-geradores por sistema
(seed derivada com hash do nome do sistema) em vez de mulberry32.
Motivo: determinístico, nativo e rápido; o prompt permite adaptar à stack.

## [2026-10-28 22:28] Teclas de debug
Contexto: F5 já recarrega o jogo.
Escolha: F1 painel · F2/F3 intensidade · F4 pausa o diretor · PageUp/PageDown ato · F6 soco ·
F7/Shift+F7 rasgo/fecha · F8 mistura · F9 chuva · F10 reduzir efeitos · F11 V1×V2 · F12 captura ·
1–9/0 efeitos da página (só com o painel aberto) · ←/→ página (só com o painel aberto) ·
[ ] time scale · \ esconde HUD. Só em build de debug (`OS.is_debug_build()`).

## [2026-10-28 22:30] "Reduzir efeitos" sem menu de opções
Contexto: o jogo não tem menu de opções nem persistência.
Escolha: F10 alterna (também fora do modo debug), salvo em `user://glitch.cfg`; aviso de 2,5 s na
primeira vez que a cena começa. Linha de comando: `-- --glitch-reduzido`.
Motivo: criar um menu de opções inteiro é outra feature; isto cumpre "persistido".

## [2026-10-28 22:32] Hitstop e câmera lenta
Escolha: `Engine.time_scale` (restaurado no `dispose()` e ao sair da cena); o GlitchManager mede
o próprio tempo real (glitchTime) para o visual continuar vivo no hitstop.

## [2026-10-28 22:33] Áudio
Escolha: efeitos criados em tempo de execução no bus Master (filtro, lo-fi, delay, limitador) e
removidos no `dispose()`; sons novos sintetizados ou reaproveitados (SSF2 via REA, vidro do CJ,
sons do final).
Motivo: não existe bus separado; não mexer no layout de áudio do projeto.

## [2026-10-28 22:35] Pisca de energia existente
Contexto: `power_dim()` alterna escuro/claro a ~15 Hz e ~7,7 Hz (acima de 3 flashes/s).
Escolha: com GLITCH_V2 ligado as quedas de energia continuam, mas o SafetyGovernor limita a
alternância a ≤ 3/s; no V1 fica como era.

## [2026-10-28 22:36] Commits em arquivos com mudanças pendentes
Contexto: `game.gd`, `player.gd`, `dc_overlay.gd` e outros têm mudanças não commitadas de outra
sessão.
Escolha: ganchos mínimos nesses arquivos; no commit entra só o meu trecho (patch aplicado no
índice). Código novo fica em arquivos novos (`scripts/glitch/`).

## [2026-10-28 22:37] Onde ficam os testes
Escolha: `tests/test_glitch_*.gd` (convenção do projeto; o laço de regressão roda `tests/test_*.gd`).

## [2026-10-28 23:40] O final (dc_sacrificio.gd) não está versionado
Contexto: `scripts/world/dc_sacrificio.gd` (o final inteiro) e boa parte do jogo atual (`game.gd`
modificado, cena 3D, etc.) são trabalho não commitado de sessões anteriores. Os ganchos dos
glitches ficam dentro desse arquivo.
Opções: A) commitar o arquivo inteiro junto · B) commitar só os arquivos novos dos glitches e
guardar os ganchos como patch.
Escolha: B — `docs/glitch/ganchos_dc_sacrificio.patch` (aplicado na árvore de trabalho).
Motivo: não colocar no meu commit trabalho que não é meu; a árvore de trabalho (o jogo que roda)
tem tudo ligado.
Como reverter: `git apply -R docs/glitch/ganchos_dc_sacrificio.patch` desfaz os ganchos.

## [2026-10-28 23:42] Piso de qualidade
Contexto: na UHD 620 o corredor original já roda a 51 FPS (19,6 ms) sem nenhum glitch; com o
limite de 18 ms o QualityScaler cortaria os efeitos o tempo todo exatamente no caos.
Escolha: sobe um tier com 2 s seguidos acima de 22 ms (45 FPS, o p1 mínimo do pedido); desce
abaixo de 17,5 ms por 5 s; travadas isoladas contam no máximo 50 ms.

## [2026-10-28 23:44] Câmera com rotação
Contexto: a Camera2D usa `ignore_rotation = true` (padrão), então o `camera_roll` do final nunca
girou a tela. O ângulo holandês do glitch precisa da rotação.
Escolha: durante a cena v2 `ignore_rotation = false` (restaurado no fim); o roll do final passa a
aparecer (≤ 0,25°).

## [2026-10-28 23:45] Parâmetros pela escada de intensidade
Contexto: com o sorteio simples, o pixelate chegava a 38 px no ato A3 (tela ilegível).
Escolha: rgb_split, tearing, blocos, ruído, pixelate, onda e brilho seguem a escada do Apêndice A
(±40%); os outros sorteiam com viés i^1,3.

## [2026-10-28 23:46] Cópia da tela
Contexto: frame_hold, datamosh e rastros precisam do quadro anterior; o Godot não guarda histórico.
Escolha: cópia da tela (`get_image`) sob demanda, no máximo uma a cada 0,12 s, só enquanto esses
efeitos (pesados, tier 1–2) estão ativos. Nunca por quadro.

## [2026-10-29 00:40] O soco: Warlock Punch e não "screenko"
Contexto: o DAT do Ganondorf tem o clipe "b" (Warlock Punch, 51 quadros de frente) e também
"screenko" (o personagem batendo na tela ao ser nocauteado).
Escolha: "b" — o pedido é "SOCA a tela"; os dados do golpe (dano 32, camShake 20) vêm do próprio
jogo e viram a porcentagem de dano estilo Smash na quarta parede. Sons do golpe: `ganondorf_nspec1/2`,
`ganondorf_nspecvc1/2`, `ganondorf_heh` (os IDs "fPunchCharge"/"falcon_" do código apontam para
esses exports). "screenko" fica como ideia para depois.

## [2026-10-29 00:55] Gatilhos por tempo de ato
Contexto: correndo, o jogador atravessa o corredor em ~7 s; A3 e A4 viravam um borrão.
Escolha: portões "act" (tempo desde o começo do ato), condições com "all"/"t_max" e o soco
pendente segurando a despedida (no máx. ~8 s de espera, jogador sempre com controle).

## [2026-10-29 01:10] Relógio do glitch
Contexto: o relógio de parede corria 2× mais rápido que o jogo no `--write-movie`.
Escolha: glitchTime = delta ÷ time_scale (imune a hitstop e câmera lenta, determinístico com fps fixo).

## [2026-10-29 01:20] Nada de piada por cima da despedida
Escolha: eventos do A6 (toast F-26, último item, HUD 7%) só disparam no corredor ("strict");
um jogador rápido pula o A6 e a despedida fica limpa.

## [2026-10-29 01:30] "Soturno" num jogo que já é Dead Cells
Contexto: o escritório já é feito com a arte do Dead Cells; a grade "soturno" sumia.
Escolha: soturno virou split-toning petróleo/brasa forte; a mistura do pico usa Minecraft, Smash
Flash e GTA (estilos novos no shader: blocos de 6 px; tarde quente com grão).

## [2026-10-29 01:40] Golden frames
Contexto: o resto do jogo usa `randf()` sem seed (faíscas, quedas de energia), então quadros do
jogo não saem idênticos entre execuções.
Escolha: sem golden frames por pixel; o determinismo é verificado pelo log de eventos do glitch
(mesma seed → mesmo hash) e pelas capturas por ato.

## [2026-10-29 01:45] Vazamentos em testes antigos
Contexto: alguns testes antigos (efetivado, gta_fire_cameo, intro_quarto, ssf2_characters) às vezes
avisam "ObjectDB leaked" ao sair — áudio do jogo ainda tocando; acontece também com os glitches
desligados.
Escolha: o runner `tools/glitch/rodar_testes.sh` reprova vazamento só nos testes dos glitches e do
final; nos outros mostra "aviso".

## [2026-10-30] Fusão de realidades como cenário, não como chuva
Contexto: o pedido foi pôr coisas dos outros jogos "de modo cinemático", sem só jogar itens.
Escolha: `glitch_fusao.gd` com peças ancoradas em pontos do corredor (vigia no escuro → chão de
blocos → minerador → rua do GTA carregando → carro → luta do Smash → estabiliza). A chuva grande
(`shower`, `avalanche`), a mistura em Voronoi e os rasgos que cuspiam itens saíram do corredor; o
Caos (A4) espera a luta terminar. O estagiário para duas vezes (vigia ~1,6 s, carro ~2,6 s) para
quem corre não perder as cenas.
Personagens: famosos (Steve, Herobrine, Kirby e lutadores de franquias) não são reproduzidos;
no lugar deles entram personagens originais com o mesmo papel. Peças de cenário, o carro e
pedestres anônimos vêm dos arquivos dos jogos do autor.

## [2026-10-30] Lutas do SSF2 nos andares 3 e 4: o motor do jogo, não uma imitação
Contexto: os andares 3 e 4 tinham só o diálogo educativo; o pedido foi a luta do Super Smash Flash 2 de
verdade, com a REA, sem nada feito de cabeça.
Escolha: o `Character.PERFORMALL` do `data/run` portado (ordem, estados, fórmulas do `Utils`), os números
e scripts de quadro dos SWFs do Meta Knight (DAT162) e do Ganondorf (DAT230), o palco Desk (DAT66), o
placar do DAT55 e a contagem do DAT67; o estagiário com a skin social e os números e a linha do tempo do
Mario. Tudo extraído por `tools/ssf2/luta_*.py` com proveniência (`REA_PROVENIENCIA.json`). Leia-me em
`docs/ssf2/LEIAME.md`; as decisões menores estão no ledger da execução, nas mensagens dos commits.

## [2026-10-30] Gavetas abertas no Desk
Contexto: a colisão das gavetas tinha degraus, mas a arte exportada mostrava as gavetas fechadas.
Escolha: o `StageData.startGame2` inicializa o inimigo das gavetas antes do `desk.initialize`
destruí-lo com os perigos desligados, e o `DeskDrawer.initialize` já pôs as gavetas em "open" — esse é
o estado desenhado.

## [2026-10-30] Câmera, brilho e placar lidos do motor
- Câmera como a `Vcam.getPositions`: a visibilidade não conta (a Capa Dimensional segue enquadrada) e
  o ponto do KO fica na câmera pelo `m_respawnDelay`.
- Invencibilidade e intangibilidade brilham como o `m_checkInvincible`, sem transparência.
- Placar: cor e número do `InteractiveSprite.setDamage`, pulso `throb` do DAT55, posições do
  `HudMenu.spaceHealthBoxes` (com dois jogadores os dois placares ficam à esquerda, como no jogo).

## [2026-10-30] Desempenho do passo da luta
Contexto: o port fiel do `moveSprite`/`attachToGround`/`willFallOffRange` testa o chão centenas de
vezes por passo; em GDScript o passo custava 2,6 ms com picos de 10–15 ms.
Escolha: máscara sólida em bytes e superfícies num índice por faixa de x guardado no lutador, com a
mesma assinatura de 6000 passos antes e depois; texturas e sons pré-carregados no `iniciar()`.

## [2026-10-30] Teclas presas durante a luta; game.gd fora dos commits
Contexto: J, L e B fazem coisas no escritório (CJ, alarme, Pokémon), o F1 abre o menu admin e o
`game.gd` tinha mudanças de outras sessões ainda não salvas.
Escolha: o nó `SSF2Andar` segura as teclas no `_input` (é o último filho do jogo; a cena e o placar,
filhos dele, leem antes) e no `_unhandled_input`; os ganchos ficam na cópia de trabalho do `game.gd` e em
`docs/ssf2/ganchos_game.patch`.

## [2026-10-31] Fusão de realidades v2: trânsito, trinca no cenário e regras por zona
Contexto: a v1 só mostrava os universos; faltava o estagiário sofrer as regras de cada um.
Escolha: faixa de pedestre, semáforo e táxi que atropela com as regras do Smash (porcentagem, arco,
câmera lenta, "DEMITIDO" em cinza sem flash); pulo quadrado sobre os blocos; estrelas e barra de
itens; estagiário em baixa resolução enquanto carrega. A trinca nasce ancorada no cenário (não na
tela). O Vigia aparece no volante do Greenwood (janela + 19 px rumo à frente, conferido na captura).
A luta do Smash espera o trânsito acabar; `estabiliza` solta tudo. Custo medido no corredor:
Fusao = 0,58 ms/quadro. Evidência em `docs/glitch/evidence/fusao_v2/`.
