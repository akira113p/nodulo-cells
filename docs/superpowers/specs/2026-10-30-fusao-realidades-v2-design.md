# Fusão de realidades v2 — design

Data: 2026-10-30. Continua a v1 (`scripts/glitch/glitch_fusao.gd`, `assets/glitch/fusao.json`,
evidência em `docs/glitch/evidence/fusao/`), que o autor aprovou ("ficou bom").

## Intenção

Na v1 os universos entram no corredor do Data Center como cenário, cada um no seu canto. Na v2
eles passam a **se misturar de verdade**: um jogo afeta o outro (o carro do GTA atropela com as
regras do Smash e joga o estagiário em cima dos blocos do Minecraft), o estagiário sente cada
mundo (pulo quadrado nos blocos, estrela de procurado no GTA, ele mesmo "carregando" como textura)
e o som muda conforme ele anda. Também corrige um defeito visto pelo autor: rachaduras que se
mexem junto com a câmera.

O autor escolheu os 12 itens abaixo numa conversa de brainstorm e o caminho B para o atropelamento.

## Objetivos (os 12 itens)

1. **Rachaduras fixas.** Toda rachadura fica presa ao lugar onde nasceu; nenhuma anda junto com a
   câmera.
2. **Pulo "quadrado" em cima dos blocos.**
3. **O smash do Bólido trinca o chão de blocos** embaixo da plataforma.
4. **Estrela de procurado no HUD** perto dos carros.
5. **Semáforo do GTA no corredor** (o modelo do próprio jogo), com vermelho/amarelo/verde.
6. **Segundo carro que atropela o estagiário** numa faixa de pedestre, com regras do Smash:
   porcentagem (≈87%), faíscas de impacto, voo e queda em cima dos blocos do Minecraft.
7. **Tela "DEMITIDO"** depois do atropelamento: tela cinza, câmera lenta, "DEMITIDO" grande, e
   ele levanta "no RH" e segue.
8. **O Vigia dirige o Greenwood**: pelo para-brisa vê-se a silhueta e a lanterna acesa.
9. **O Mestre Forja reage** quando o Greenwood vai embora ("Quem estacionou isso no meu Data
   Center?!").
10. **Som de cada mundo**: cidade e sirene na zona do GTA, vento e passarinho nos blocos, plateia
    murmurando perto da plataforma; troca conforme o estagiário anda.
11. **Barra de itens de 9 espaços** (desenho nosso): blocos quebrados pelo estagiário vão para ela.
12. **O estagiário carregando**: na zona do GTA o sprite dele fica em baixa resolução por um
    instante, como textura que ainda não carregou.

## Não-objetivos e anti-objetivos

- **Nada de personagem famoso** (Steve, Herobrine, Kirby, lutadores de franquias): continuam os
  originais do projeto (Minerador de Dados, Vigia, Bólido, Kiko). Linha mantida desde a v1.
- **Não copiar a tela de morte do GTA**: o "DEMITIDO" é desenho nosso (fonte do próprio projeto,
  não a fonte do GTA); as estrelas do HUD são desenhadas por nós.
- **Sem dano de verdade e sem game over**: o atropelamento é piada roteirizada; a vida não cai e o
  estagiário nunca volta para trás do ponto de onde caiu.
- **Não mexer na despedida nem no 3D** (Buddy, o Núcleo, a quebra para o 3D).
- **Não voltar a jogar itens do céu** no corredor (o autor rejeitou na v1).
- Fracasso mesmo funcionando: o jogador correndo perder as piadas; flashes acima de 3/s; o
  corredor ficar travado mais que ~3 s seguidos de cada vez.

## Restrições

- Godot 4.7, notebook com Intel UHD 620: a fusão hoje gasta ~0,4 ms de CPU por quadro; a v2 deve
  ficar abaixo de ~1 ms, sem passe de pós de tela inteira novo (o cinza do "DEMITIDO" reaproveita
  o pós do glitch ou um retângulo de dessaturação simples).
- SafetyGovernor: no máximo 3 flashes por segundo; modo "Reduzir efeitos" (F10) baixa tremor,
  câmera lenta e volume como nos outros efeitos.
- Assets de outros jogos só dos arquivos do autor, com origem registrada (`CREDITOS.md`); modelos
  do GTA renderizados por `tools/gta/render_fusao_blender.py` (INU Tools fixado).
- Roteiro em `assets/glitch/timeline.json` (ação `fusao`), posições e tempos em
  `assets/glitch/fusao.json`; o roteiro tem que continuar passando na validação do diretor.
- Testes headless (`tests/test_glitch_fusao.gd` e os outros três do glitch) continuam passando.

## Abordagens consideradas

- **A) Um carro só.** O Greenwood sai do rasgo, para no vermelho ao lado do estagiário e o atropela
  no verde. Uma cena só, mas o jogador ficaria ~5 s parado de uma vez.
- **B) Dois carros (escolhida).** A cena do Greenwood (aprovada na v1) fica, agora com o Vigia no
  volante e o Forja reagindo. Mais adiante, uma faixa de pedestre com semáforo do GTA e um segundo
  carro (o táxi do `gta3.img`, cores 6/1 do `carcols.dat`) parado no vermelho; o sinal abre com o
  estagiário no meio da faixa e o táxi o atropela. Cada carro vira uma piada; custa renderizar o
  táxi e uma segunda parada curta (~3 s).
- **C) Atropelamento evitável.** Igual ao B, sem travar o jogador. Mais "jogo", mas quem passa
  correndo perde a piada.

O autor escolheu **B**: bate com "um dos carros que atropele ele" e cada carro tem a sua graça.

## Roteiro novo do corredor (ordem)

1. Apagão do Vigia (como na v1).
2. Chão de blocos + Minerador (v1). **Pulo quadrado** vale sobre os blocos daqui em diante; o
   **som de vento e passarinho** entra nesta zona.
3. Rua do GTA carregando (v1) + **semáforo** e **faixa de pedestre** carregando junto; o **táxi**
   carrega parado no vermelho, do lado direito da faixa. **Som de cidade** nesta zona. Na primeira
   entrada, o **estagiário carrega em baixa resolução**.
4. Greenwood (v1), agora **com o Vigia dirigindo**; quando ele some, **o Forja fala** e aparece a
   **1ª estrela de procurado** (substitui o toast "PROCURADO" da v1).
5. **Faixa de pedestre**: o estagiário chega na faixa → trava ~3 s → amarelo → verde → o táxi
   arranca → **atropelamento com regras do Smash** (≈87%, faíscas, voo para a esquerda) → cai em
   cima dos blocos do Minecraft → **"DEMITIDO"** → levanta "readmitido pelo RH" ali mesmo → controle
   volta. **2ª estrela** no HUD. O táxi some pela esquerda.
6. O estagiário volta a andar para a direita; a **plataforma do Smash** aparece adiante (v1) e um
   **segundo pedaço de chão de blocos** se espalha embaixo dela; **plateia murmurando** nesta zona.
   O **smash do Bólido trinca esses blocos** (estágios de quebra avançando, 2–3 blocos estourando)
   e o Kiko vai na tela (screen KO da v1, com as **rachaduras presas ao lugar**).
7. Caos (A4) e o soco do Ganondorf como hoje; **estabiliza** desfaz tudo (blocos, rua, semáforo,
   faixa, estrelas somem, barra de itens some, sons de zona saem em fade).

## Detalhes por item

1. **Rachaduras fixas.** As rachaduras "no vidro" do screen KO do Kiko e as do soco do Ganondorf
   guardam o ponto do mundo onde nasceram e são desenhadas com o deslocamento da câmera desde
   então (seguem o cenário quando a câmera anda; continuam no lugar no tremor). Os rasgos e suas
   cicatrizes já são presos ao mundo; conferir que nenhum outro desenho de rachadura use posição de
   tela fixa.
2. **Pulo quadrado.** Só com os pés sobre uma coluna de blocos ativa. A altura e o tempo no ar ficam
   iguais aos do pulo normal (não atrapalha o controle); muda a **forma**: sobe em velocidade
   constante, segura um instante no alto, desce em velocidade constante (arco "em degraus"), e o
   sprite anda em passos de ~6 px na vertical. Poeirinha de bloco e som de passo de bloco na
   decolagem e no pouso.
3. **Smash trinca os blocos.** O segundo pedaço de chão (≈ x da plataforma ± 200 px) nasce em onda
   quando a plataforma aparece. No smash: onda de choque descendo da plataforma até o chão; as
   colunas embaixo avançam vários estágios de trinca de uma vez e 2–3 blocos estouram em
   pedaços. Volta na estabilização como o resto.
4. **Estrelas de procurado.** No canto de cima à direita, abaixo da caixa "BANCO DE DADOS": 6
   espaços de estrela (desenho nosso), 1 acesa depois do Greenwood, 2 depois do táxi; a estrela
   nova pisca devagar (≤ 2 Hz) ao acender. Somem na estabilização.
5. **Semáforo.** Um modelo de poste com semáforo do `gta3.img` (candidatos `CJ_TRAFFIC_LIGHT3/4/5`,
   `MTraffic1–4`; escolher o que cabe em pé no corredor, < ~6 m) renderizado pelo mesmo script do
   Blender; as luzes vermelho/amarelo/verde são brilhos desenhados por cima no jogo. Carrega com o
   efeito de "streaming" da v1. A **faixa de pedestre** é desenhada no chão (listras brancas, nosso
   desenho).
6. **Táxi e atropelamento.** O táxi (`taxi.dff`, cores carcols 6/1) é renderizado como o Greenwood
   (vários ângulos + rodas). Parado no vermelho à direita da faixa, virado para a esquerda, motor
   ligado (fumacinha do escapamento). O estagiário chega na faixa → controle travado → 0,6 s
   amarelo → verde → ronco + pneu → o táxi bate. Impacto com as regras do Smash: pausa no impacto,
   faísca pesada do SSF2, porcentagem do estagiário aparecendo acima dele (≈87%, fonte do HUD do
   SSF2), voo em arco para a esquerda girando, quique e parada em cima dos blocos do Minecraft (ou
   no chão normal, se já não houver bloco). O táxi segue e some pela esquerda.
7. **"DEMITIDO".** Ao parar no chão: câmera lenta curta, tela vai para cinza, "DEMITIDO" grande no
   centro (fonte de título do próprio projeto), ~2 s; depois a cor volta, ele levanta onde caiu com
   o aviso "O RH te readmitiu. Volte ao trabalho." e o controle volta. A porcentagem some.
8. **Vigia dirigindo.** Durante a cena do Greenwood, uma silhueta escura de capacete atrás do
   para-brisa com a lanterninha acesa; posição por ângulo do carro (tabela de pontos do para-brisa
   tirada dos quadros renderizados); visível de frente e de lado.
9. **Forja reage.** Quando o Greenwood sai da tela: fala do Mestre Forja "Quem estacionou isso no
   meu Data Center?!" pelo sistema de falas do final (espera fala em andamento terminar).
10. **Som de cada mundo.** Três ambientes em laço, sintetizados (cidade com sirene distante e
    trânsito; vento com passarinhos; murmúrio de plateia), cada um com volume pelo quão perto o
    estagiário está da zona (troca suave em ~0,5 s); abaixo das falas; somem na estabilização.
11. **Barra de itens.** 9 espaços no pé da tela, acima da linha das legendas, desenho nosso. Aparece
    no primeiro bloco quebrado. O estagiário quebra o bloco de cima de uma coluna com o
    **ataque de mergulho** (o "Dive Attack" que ele já tem: no ar, C ou ↓+pulo) caindo sobre ela;
    o bloco vira um bloquinho que pula e voa para a barra (grama, terra e pedra empilham com
    contador). O chão perde o bloco de cima (aparece a terra). Some na estabilização.
12. **Estagiário carregando.** Na primeira vez que ele entra na zona do GTA (e quando levanta
    depois do "DEMITIDO"): o sprite dele vai a 1/4 da resolução, depois 1/2, depois inteiro, em
    ~0,8 s, com o "pop" de carregar.

## Decisões minhas (para o autor conferir)

- Atropelamento **sem perda de vida** e sem voltar no tempo: ele levanta onde caiu.
- Estrelas e "DEMITIDO" com **desenho e fonte nossos**, não os do GTA.
- O "ataque" que quebra bloco é o **mergulho** (o estagiário não tem ataque fora das lutas).
- O pulo quadrado mantém **altura e tempo no ar** do pulo normal; só muda o formato do arco.
- O toast "PROCURADO" da v1 sai (as estrelas do HUD substituem).
- O táxi como segundo carro (amarelo, lê bem no corredor escuro e é bem "rua").

## O que fica para quem constrói

- Qual semáforo do `gta3.img` usar e onde exatamente ficam faixa, semáforo e táxi em x (há folga
  entre x 1200 e 1450; pode mover o orelhão e o poste da v1).
- Como prender as rachaduras do soco do Ganondorf (hoje passam por parâmetro de shader no pós).
- Tempos finos (duração do amarelo, do voo, do "DEMITIDO") e curva do pulo quadrado.
- Como o pulo quadrado entra no `player.gd` (gancho mínimo, desligado fora dos blocos).
- Desenho dos sons sintetizados e das estrelas/barra de itens.

## Verificação

- `tests/test_glitch_fusao.gd` ganha: rachaduras acompanham o deslocamento da câmera; pulo quadrado
  com a mesma altura/tempo no ar; táxi trava e destrava o controle e sempre deixa o estagiário no
  chão em pé; estrelas 0→1→2→0; barra de itens conta os blocos; ambientes somem na estabilização.
- `tools/glitch/capturar_fusao.gd` ganha as peças novas (faixa/táxi/DEMITIDO, Vigia no volante,
  trinca do smash, pulo quadrado, estrelas, barra, estagiário carregando).
- Cena inteira com `tools/glitch/rodar_cena.gd` (quadros + FPS) e os 4 testes do glitch.
