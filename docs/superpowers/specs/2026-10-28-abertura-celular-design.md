# Abertura: detalhes do original + a mensagem no celular (design)

Pedido: aproximar a cena 3D do começo (`scripts/intro/intro_quarto.gd`) da cena de referência
(`~/Downloads/iniciogame.mp4`) e acrescentar uma cena nova: sentado na cama, chega uma mensagem no
celular — "Vc foi contratado. Esteja lá amanhã às 8." — com continuidade 3D → 2D até o jogo.

## 1. Detalhes do original que faltam (comparação quadro a quadro)

| Momento (original) | Hoje no jogo | Mudança |
| :--- | :--- | :--- |
| 0.5–2 s: a sombra dele escurece o vidro fosco antes da porta abrir | vidro aceso parado | escurecer `VidroFosco` + luz `vidro` com `A.pulse(tt, -0.2, 0.25, 0.7, 0.85)` |
| 3.5–4.5 s: joga um maço de papéis (cartas) na cômoda | só larga as chaves | prop "Cartas" (3 envelopes, um com faixa vermelha "VENCIDA") jogado em (-1.25, 1.044, 0.46) às 4.5 s; som `cartas_comoda` |
| 6.5–8 s: segura o capacete com as duas mãos e olha para ele | segura e já se abaixa | segurar e olhar até 8.9 s |
| 9–9.5 s: **joga** o capacete no chão (fora de quadro, à direita) | agacha e coloca no chão | arremesso 8.9–9.35 s, solta em 9.25, cai em ~(1.3, 0, 1.4) e rola; som `capacete_joga` |
| 11.5–13 s: o colete **fica no corpo** (no close ele ainda usa o colete) | tira o colete e joga na cama | não tirar: `slide` = 0, `ColeteSolto` escondido, sem as deixas `colete`/`colete_cama`; no lugar, ombros e pescoço alongando de cansaço |
| 14.5 s: a mão vai ao bolso de trás antes de sentar | — | tira o celular do bolso (14.0–14.8) e larga no colchão à direita dele, tela para cima (~(1.04, 0.624, 2.14)) |
| 15 s: senta com as **mãos apoiadas no colchão**, ombros erguidos | cotovelos nos joelhos | pose sentada com as mãos na beira do colchão |

## 2. Cena nova (tempo após "Iniciar")

| t (s) | Plano | O que acontece |
| :--- | :--- | :--- |
| 15.8 | close (já existe) | agora com o colete; a música em lá menor |
| 21.2 | close | **bzz-bzz**: luz azul do celular sobe no rosto, ele abre os olhos e olha para baixo à direita; a música some em 1.2 s (player de música próprio) |
| 22.9 | detalhe | celular aceso no cobertor xadrez, vibrando: tela de bloqueio "23:47", "quarta-feira, 28 de outubro", notificação "NÓDULO · RH — Nova mensagem"; a mão entra e pega (24.1) |
| 24.9 | médio, de frente | segura com as duas mãos no peito, rosto azul; desbloqueia (25.8, som) |
| 26.8 | tela (POV) | chat "Nódulo · RH": as mensagens dele sem resposta ("ONTEM 18:02: Boa tarde! Sou o candidato da vaga de estágio. Teve alguma novidade?" / "HOJE 12:30: Oi! Só confirmando se o currículo chegou"), "digitando…", e às **28.6** chega: **"Vc foi contratado. Esteja lá amanhã às 8."** (som de mensagem) |
| 31.6 | close, luz azul | não acredita (sobrancelhas, olhos arregalados, boca entreaberta), relê, o sorriso cresce, riso contido, olha para cima aliviado; entra a música em dó maior (33.9) |
| 36.2 | de cima | cai de costas na cama de braços abertos (hips x → -1.35, coxas compensando), rindo; ergue o celular acima do rosto (38.4) |
| 38.9 | POV de baixo | app de alarme: "07:00 · PRIMEIRO DIA", liga o botão (40.0), "Alarme em 7 h 13 min"; bloqueia a tela (41.4) |
| 42.2 | mergulho | a câmera entra na tela preta; a tela acende de manhã tocando "07:00 — PRIMEIRO DIA — quinta · Nódulo às 8h" ocupando o quadro (pixels grandes = o 2D) |
| 45.4 | passagem para o 2D | `finished` é emitido, o jogo carrega a recepção por baixo e a camada da abertura se desfaz em mosaico (1.5 s); banner "RECEPÇÃO — Dia 1 · 07:59" |

## 3. Peças de código

- `scripts/intro/intro_celular.gd` (`IntroCelular`, Node3D): corpo do celular procedural (retângulo
  arredondado extrudado com chanfro, 0.0715 × 0.150 × 0.0082 m), câmera traseira, tela com a
  textura de um SubViewport 216×468, `SpotLight3D` saindo da tela (luz azul no rosto).
- `scripts/intro/intro_celular_tela.gd` (`IntroCelularTela`, Control): a interface em pixel art
  (fontes do Dead Cells `berylium_48`, `adys_12`, `dosis_12`, todas com acentos; papel de parede com
  `city_far/near/close.png` e `moon.png` do próprio jogo; avatar `assets/icon_nodulo.png`), modos
  `off`, `lock`, `chat`, `alarme`, `toca`.
- `assets/shaders/intro_celular_tela.gdshader`: tela emissiva com cantos arredondados, filtro nearest.
- `assets/shaders/intro_quarto_post.gdshader`: uniforms `mosaic` e `dissolve` (alfa por bloco) para
  a passagem ao 2D.
- `intro_quarto.gd`: novas constantes de tempo, planos em `_update_camera`, poses novas, `_handoff()`
  (dissolve sobre o jogo) mantendo `_leave()` para o Esc.
- `game.gd/_on_title_finished`: subtítulo do banner "Dia 1 · 07:59".
- `tools/intro/synthesize_celular_audio.py` (importa as funções de `synthesize_intro_audio.py`):
  `cartas_comoda`, `capacete_joga`, `bolso_celular`, `celular_cama`, `vibra`, `desbloqueio`,
  `mensagem`, `riso`, `cama_cai`, `alarme_liga`, `tela_apaga`, `alarme_toca`, `musica_esperanca`.
- `tests/test_intro_quarto.gd`: colete continua vestido; celular no colchão; mensagem visível na
  tela em 29 s; termina na recepção.

Geometria útil: cama X 0.05–2.15, Z 1.95–3.3, cobertor em y ≈ 0.612 (eixo longo em X, cabeceira em
+X); cômoda tampo y = 1.04, X -2.08…-0.92, Z 0.01…0.58; teto ≈ 2.75. Ele senta em (0.74, 2.06)
olhando para -Z; a direita dele é +X.
