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
