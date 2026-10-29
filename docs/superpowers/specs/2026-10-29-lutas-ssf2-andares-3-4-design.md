# Lutas do Super Smash Flash 2 nos andares 3 e 4

## Intenção

O 3º andar (Auditoria de Segurança, Meta Knight) e o 4º andar (Sala de Crise, Ganondorf)
prometem uma luta do *Super Smash Flash 2*, mas hoje só têm três falas educativas e uma caixa
de texto: a luta nunca foi construída (era a "Parte 2" de
`2026-10-28-colisao-de-mundos-design.md`). Este design transforma os dois andares em duas
partidas de SSF2 de verdade — as mesmas mecânicas e os mesmos VFX do jogo, tirados do
`SSF2BetaLinux.v1.4.0.1.tar` — com o estagiário lutando do jeito que ele é.

## O que o Samuel decidiu (2026-10-29)

1. **Só duas lutas, totalmente do SSF2:** Meta Knight no 3º andar, Ganondorf no 4º.
   Mecânicas e VFX do próprio jogo.
2. **Quem luta é o estagiário, só com a skin de roupa social** (camisa branca, gravata
   vermelha, calça grafite — a `estagiario`, a mesma do jogo todo). O visual dele não muda;
   nenhuma outra skin entra (nem a de paletó dos quadros do 6º andar, nem as do SSF2).
   **E tem que ser fluido.**
3. **Palco: Desk nos dois andares** (o palco do SSF2 que é uma mesa de escritório gigante).
4. **Regra: 2 vidas cada** (partida por vidas; dano em %, KO saindo da tela).
5. **Abordagem: um modo de luta próprio do SSF2**, separado do resto do jogo.
6. **Entrada: o andar vira o Desk.** O chefe diz as falas educativas, desafia, o escritório
   se desfaz no palco, "Ready… GO!". No fim: "GAME!", resultado, volta ao escritório, última
   fala e o elevador libera.

Continuam valendo de 2026-10-28: nada de outro jogo desenhado à mão; os golpes do estagiário
são **ataques reais do Dead Cells**, com **nomes comuns**; **ao perder, um cartão mostra a
lição e a luta recomeça**.

Substitui, de `2026-10-28-colisao-de-mundos-design.md`, só a Parte 2 (lutas na Diretoria
"na linguagem do SSF2"): as lutas agora são os andares 3 e 4, no palco Desk, como
`2026-10-28-andar-boss-operacoes-design.md` já tinha previsto (uma luta por andar).

## O que os arquivos já provaram

Lidos pelas ferramentas do projeto (`tools/ssf2/*.py`) a partir do `.tar`; o REA registra a
identidade, os hashes e as strings de cada `DAT` usado (evidência em `docs/rea/`).

| Fato | Onde |
|---|---|
| O SSF2 roda a **30 quadros/s** (cabeçalho do motor `data/run` e dos SWF) | `data/run`, `DAT162`, `DAT66` |
| Meta Knight e Ganondorf têm as 88 animações do jogo: `stand`, `walk`, `run`, `jump`, `jump_midair`, `fall`, `land`, golpes `a…`, aéreos `a_air…`, especiais `b…` (chão e ar), `grab`, `throw_*`, `defend`, `dodgeroll`, `sidestep`, `airdodge`, `hurt`, `flying`, `crash`, `dizzy`, `hang`, `entrance`, `revival`, `win`, `lose`, `starko`, `screenko`… | `DAT162`, `DAT230` |
| As **caixas de acerto e de dano estão nos quadros**: `attackBox*` e `hitBox*` por quadro (ex.: o Warlock Punch acerta só nos quadros 32–33 de 61; o smash lateral do Meta Knight no 48 de 68) | idem |
| Dados reais de cada golpe e de cada lutador (`getAttackStats`, `getOwnStats`): dano, ângulo, recuo, hitstun, hitlag, efeito, som, tremor de câmera, peso, gravidade, pulos, velocidades | `assets/rea/ssf2/chefes/*.json` (já extraídos) |
| Fórmulas de recuo, hitstun, hitlag e velocidade (`Utils.as`) | spec de 2026-10-28 |
| Palco **Desk**: fundo, papel de parede, mesa, gavetas, grampeadores e luminária como plataformas, terreno, limites de KO (`boundary_clip`), limites de câmera (`warningbounds`), pontos de entrada (`p1/p2_Spawn/Start`), interruptor e escuridão | `DAT66` |
| Música do próprio palco `Main_bgm_desk` | `DAT45` |
| VFX: `effect_hit1–6`, `effect_heavyHit`, `effect_lightHit`, `effect_swordSlash`, `effect_slice1`, `effect_elechit_*`, `effect_darkhit`, `effect_doublejump`, `effect_jump`, `effect_land`, `effect_run`, `effect_fastFall`, poeiras `global_dust_*`, `global_smash_spark`, `star_mc` | `DAT75` |
| Placar `DamageCounter`; ícones de vida `metaknight_stock`, `ganondorf_stock`; KO `starkoholder`, `screenkoholder`; `countdownTimer` | `DAT55`, `DAT202`, `DAT67` |
| Narrador (`narrator_ready`, `_go`, `_game`, `_winner`) e música de resultado `Main_battle_results` | `DAT141` |
| Mario (`mario`), o lutador "de socos e chutes" do SSF2 | `DAT357` |
| Na skin `estagiario` (atlas `beheadedTerraria` + a recoloração de `tools/build_intern_skin.py`) há socos `atkPunchA/B/C`, chutes `comboKick*`, `kick02*`, `kickChest`, `dragonPunch*`, investida `richterMode_tackle_*`, `richterMode_upercut_*`, `richterMode_backflip`, `lethalSlam`, `Choke`, `throw`, `stun`, `mockery`, `rolling`, `idleEdge`, `endClimb`… — e a roupa social fica idêntica | `res.pak` do Dead Cells |

## Objetivos

- Duas partidas jogáveis que se sintam SSF2: % de dano, recuo que cresce com o dano, KO pela
  borda, escudo, esquiva, pulos no ar, queda rápida, hitlag, tremor de câmera, VFX e sons do
  jogo, placar e narrador do jogo.
- O estagiário igual ao do resto do jogo e com controle fluido.
- Os chefes com os golpes, quadros, caixas de acerto, números, vozes e efeitos reais deles.
- A lição de cada andar chega ao jogador sem travar a luta.
- 60 FPS no notebook (Intel UHD 620).

## Não objetivos

- Itens, Smash Ball/Final Smash, perigos do palco (as luzes e as gavetas do Desk ficam só
  como enfeite, como o SSF2 com "perigos desligados").
- Seleção de personagem, modo multijogador, tela de regras.
- Lutas em outros andares; mudar o 6º andar, a Diretoria, o alarme/glitches ou o Subsolo.

## Antiobjetivos (falharia mesmo funcionando)

- Mudar o visual do estagiário, ou qualquer outra skin aparecer na luta.
- Qualquer sprite, fundo, fonte, som ou efeito de outro jogo feito à mão.
- Luta "dura": atraso no comando, animação engasgando, golpe que sai fora do quadro de acerto.
- A luta virar Dead Cells com números (perder o placar, o recuo e o KO do SSF2).
- Cartões educativos interrompendo a luta a cada golpe.
- Quebrar a progressão: o elevador do 4º andar precisa abrir só depois da vitória do 3º etc.

## A partida

**Fluxo (andar 3; o 4 é igual com o Ganondorf):**
1. Elevador abre no escritório normal. O estagiário fala com o Meta Knight [E].
2. Falas 1 e 2 (as que já existem). O Meta Knight faz a provocação real dele (animação
   `taunt` e a voz "Fight me!").
3. O escritório se desfaz (corte para preto) e o Desk aparece; os dois entram (o chefe com a
   `entrance` real dele; o estagiário cai no ponto de entrada). Narrador "Ready…", "GO!".
4. Luta, 2 vidas cada.
5. Último KO: "GAME!" com o narrador; tela de resultado com o vencedor (pose `win`/`lose`
   real do chefe; o estagiário com uma animação de comemoração dele) e `Main_battle_results`.
6. **Vitória:** volta ao escritório, fala 3 do chefe, missão concluída, elevador liberado.
   **Derrota:** cartão da lição (o especial que mais acertou o estagiário; se nenhum
   especial acertou, a lição geral do andar, a fala 1) e "Tentar de novo", que recomeça a
   partida.

**Regras e números (iguais aos do SSF2):**
- Dano em % (0–999); recuo, hitstun, hitlag e velocidade de lançamento pelas fórmulas de
  `Utils.as`; peso e gravidade de cada um.
- Lógica a 30 passos por segundo, como o SSF2; o desenho roda a 60 FPS com interpolação.
- Pulos: os do chão + os do ar de cada lutador (Meta Knight tem 5 no ar), pulo curto, queda
  rápida; estado de queda indefesa depois de especiais de recuperação.
- Escudo-bolha do SSF2 (`shield1`/`shield1_hit`) que encolhe com o dano e quebra (atordoado
  `dizzy`); esquiva no lugar, rolamento e esquiva no ar com invencibilidade.
- Agarrar e arremessar (os chefes têm `grab`/`throw_*`; Flame Choke e Gerudo Hawk são
  agarrões especiais).
- Borda do palco: pendurar (`hang`), subir (`climbup`), rolar (`rollup`), ataque da borda.
- Tombar ao ser lançado (`flying`), bater no chão (`crash`), levantar e rolagem técnica.
- KO pelos limites do palco (lados e baixo: explosão; topo: KO estrela `starko` ou na tela
  `screenko`), volta na plataforma de renascimento (`revival`) com invencibilidade curta. A
  plataforma é a do SSF2; se ela só existir dentro do clipe `revival` de cada personagem, a do
  estagiário é recortada do clipe do chefe.
- Golpes repetidos enfraquecem (fila de "stale moves" do SSF2).

## O estagiário na luta

- **Visual:** só a skin `estagiario`. Todas as animações novas saem do atlas
  `beheadedTerraria` pelo mesmo caminho de `tools/build_intern_skin.py` (mesma recoloração,
  mesma cabeça, mesma gravata com física). Quadros que mostram arma ou escudo do Dead Cells
  (`atkSpin`, `block*`) ficam de fora; o escudo é a bolha do SSF2.
- **Kit (golpes comuns):** jab de três socos, golpes fortes lateral/cima/baixo, ataque na
  corrida, três smash carregáveis, cinco aéreos, quatro especiais (soco subindo como
  recuperação, investida lateral, um arremesso e uma descida forte), agarrão e arremessos.
  Escolhidos entre os socos, chutes e investidas do atlas.
- **Números:** cada golpe copia o registro `AttackDamage` do golpe equivalente do **Mario**
  no SSF2 (`DAT357`, lido por `avm2.py`), e os atributos de movimento (peso, gravidade,
  velocidades, pulos) também vêm do Mario. Nada de número inventado.
- **Quadros ativos e caixas:** medidos dos próprios quadros (onde o punho/pé está estendido),
  por ferramenta, e registrados num JSON ao lado das tiras.
- **Escala:** a altura dele na luta é a do Mario no SSF2 (`height` de `getOwnStats`), para
  ficar do tamanho certo ao lado do Meta Knight e do Ganondorf.
- **Fluidez:** comando com buffer de alguns quadros, cancelamentos do SSF2 (pulo cancela a
  corrida, aéreo cancela o pulo etc.), transições curtas entre animações e a gravata com a
  física que ele já tem. Critério: do aperto da tecla ao primeiro quadro do golpe, no máximo
  1 passo (33 ms), e nenhum quadro da luta acima de 16,7 ms no notebook.
- **Controles (teclado):** A/D ou ←/→ andar (toque duplo corre); W/↑/Espaço pular; S/↓
  agachar e queda rápida; **J** ataque; **K** especial; **L** escudo (segurar; com direção
  = rolar/esquivar; no ar = esquiva aérea); **L+J** agarrar; Esc pausa (na pausa, "Sair da
  luta" volta ao escritório sem concluir a missão). Controle/gamepad fica para depois.

## Os chefes

- **Quadros:** todas as animações que a luta usa, renderizadas dos SWF reais (`DAT162`,
  `DAT230`) com o figurino padrão, em tiras, com as caixas `attackBox*`/`hitBox*` e a
  posição de cada quadro exportadas em JSON.
- **Golpes:** dados reais (`getAttackStats`); efeito (`effect_id`) e som (`effectSound`) de
  cada caixa; vozes e sons de ataque dos próprios SWF e do `DAT141`.
- **Especiais:** o que o quadro e os dados não dizem (ex.: deslocamento do Shuttle Loop, o
  teletransporte da Dimensional Cape, a armadura do Warlock Punch) vem do código do SWF
  quando legível e, quando não, da descrição da wiki do SSF2 — anotado em cada caso.
- **Computador (CPU):** aproxima, ataca no alcance real de cada golpe, defende, esquiva,
  volta para o palco e usa os especiais. Nível médio no 3º andar e médio-alto no 4º; **a cada
  derrota o nível cai um ponto** (para ninguém ficar preso no onboarding).
- **Lição sem travar a luta:** quando um especial acerta, uma legenda curta aparece no alto
  na fonte do SSF2 por 2–3 s; o cartão completo só aparece na derrota.
  - Meta Knight: Mach Tornado = spam; Drill Rush = link falso; Shuttle Loop = pedido
    "urgente do CEO"; Dimensional Cape = acesso indevido.
  - Ganondorf: Warlock Punch = a demanda da sexta às 18h; Flame Choke, Gerudo Hawk e
    Wizard's Dropkick ganham lições de prazo e comunicação no mesmo tom das falas do andar.

## Palco, placar e som

- **Desk** (`DAT66`) renderizado em camadas; terreno e plataformas viram colisão; limites de
  KO e de câmera e pontos de entrada vêm dos clipes do próprio palco. Câmera do SSF2: segue os
  dois lutadores dentro dos limites, com o tremor de cada golpe.
- **Placar:** `DamageCounter` (`DAT55`) com a % na fonte do SSF2 (já extraída), que pulsa e
  muda de cor com o dano; ícones de vida `metaknight_stock`/`ganondorf_stock`; o do estagiário
  é a cabeça dele tirada da própria skin.
- "Ready… GO!" / "GAME!": os gráficos do jogo se existirem nos arquivos; se não, a fonte do
  próprio jogo (nunca uma parecida).
- **Áudio:** `Main_bgm_desk` na luta, `Main_battle_results` no resultado, narrador, sons de
  golpe, escudo, KO e torcida do `DAT141`.

## Abordagens consideradas

| Decisão | Opções | Escolhida | Por quê |
|---|---|---|---|
| Como construir | modo de luta próprio do SSF2 · estender o combate do 6º andar | modo próprio | escolha do Samuel; o combate do 6º usa barra de vida e não tem %, KO pela borda, escudo nem esquiva do SSF2, e mexer nele arrisca o 6º andar |
| Quem luta | um lutador do SSF2 · o estagiário | o estagiário, só a skin social | escolha do Samuel |
| Palco | palco de cada chefe · Desk · FD/Battlefield | Desk nos dois | escolha do Samuel |
| Regra | 2 vidas · 3 vidas · chefe 1 vida | 2 vidas cada | escolha do Samuel |
| Entrada | o andar vira o Desk · elevador abre no Desk | o andar vira o Desk | escolha do Samuel |

## Restrições técnicas

- Godot 4.7.2; UHD 620; nada de ler a tela inteira (`hint_screen_texture`) durante a luta.
- Encaixe mínimo no jogo: `game.gd` (abrir/fechar a partida, travar o jogador do andar),
  `data/onboarding_config.json` (falas), `dc_sfx.gd` se precisar. O módulo da luta vive em
  `scripts/ssf2/`, os assets em `assets/rea/ssf2/luta/`, as ferramentas em `tools/ssf2/`.
- Os arquivos com alterações pendentes de outras sessões (`game.gd`, `onboarding_config.json`
  …) não são commitados inteiros: só os trechos desta feature, como foi feito com o
  `CREDITOS.md`; se não der, os ganchos ficam num `.patch` em `docs/`.
- Testes headless (`tests/test_*.gd`) e captura em vídeo revisada com a skill *watch*.

## Decisões que foram minhas (para o Samuel conferir)

1. Os números do estagiário são os do **Mario** do SSF2, golpe a golpe (é o lutador de
   socos e chutes do jogo, como o kit do estagiário).
2. Lógica a 30 passos/s como o SSF2, desenho a 60 FPS com interpolação (é o que dá a mesma
   mecânica e a fluidez juntas).
3. Desk com "perigos desligados": luzes, gavetas e relógio só como enfeite.
4. Sem itens e sem Final Smash.
5. Lição como legenda que não pausa; cartão completo só na derrota.
6. CPU médio (3º) e médio-alto (4º), caindo um nível a cada derrota.
7. Ao voltar a um andar já vencido, o chefe só diz a última fala (sem revanche).
8. Branch `feat/lutas-ssf2`, um commit por etapa funcionando.

## O que fica para quem construir

- Qual animação do atlas vai em cada golpe do estagiário (dentro das regras acima).
- O comportamento fino do CPU e os níveis exatos.
- A ordem das camadas do Desk e a paralaxe.
- O texto final das legendas e dos cartões de lição (curto, no tom das falas dos andares).
- De onde sai a explosão de KO lateral se ela não estiver nos `DAT` listados (procurar no
  motor `data/run` e no `misc`).
