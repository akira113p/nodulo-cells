# Subsolo (Data Center) — mapa, gameplay, cinematografia, VFX e homenagem — design

Data: 2026-10-31. Refaz o Data Center (fase 7, andar -1) do final "alguém tem que ficar"
(`scripts/world/dc_sacrificio.gd`, `docs/superpowers/specs/` do final e das lutas anteriores continuam valendo).

## Intenção

O usuário jogou o Subsolo e achou vago, pequeno e linear: uma sala de 3360 px, sem plataformas, "só seguir
reto", pouco cinematográfico, com VFX feio (faíscas dos racks, apagão e luzes, o Núcleo e a quebra). Também
incomodam três coisas que aparecem de repente: uma tela de carregamento do GTA San Andreas, uma seta, e janelas de
computador na distorção da realidade ("isso não é um bug, é uma funcionalidade").

Ele quer um Subsolo de 8 a 12 minutos, com mapa misto (corredores, poços verticais e um hub), puzzles de energia,
fuga com incêndio, explosões e desabamento, câmera viva e cenas curtas, VFX refeito com assets extraídos via REA,
e uma despedida elevada: todos os personagens principais dos jogos extraídos prestam respeito ao estagiário, cada
um com o gesto do próprio jogo. Ele disse que o final atual "ficou legal, mas ainda não está no máximo".

## Metas

1. **Mapa misto** em 7 áreas (abaixo), de 8 a 12 minutos de jogo, com segredos opcionais.
2. **Puzzles de energia** no hub: 3 alas (Energia, Resfriamento, Backups) religadas em qualquer ordem.
3. **Fuga com perigo**: depois do 3º puzzle, incêndio e explosões avançam e passarelas desabam até a porta do
   Núcleo. É a "sequência combinada": puzzle (religar) + fuga + câmera cinematográfica.
4. **Cinematografia dupla**: câmera guiada durante o jogo (travelling, zoom, inclinação, letterbox, câmera lenta nos
   grandes momentos, sem tirar o controle) e 5 cenas curtas de 5 a 10 s (entrada, queda no poço, revelação do hub,
   a explosão, a porta do Núcleo).
5. **VFX refeito** com assets extraídos via REA (fontes abaixo): faíscas e curtos nos racks, apagão e luzes de
   emergência, fogo, fumaça, explosões, o Núcleo corrompido e a quebra.
6. **Limpeza**: sai a tela de carregamento do GTA SA, a seta e as janelas falsas (`fake_error_window`, `fake_bsod`,
   `achievement_gag`, `cursor_ghost`, `fps_counter_bug`, `debug_leak`) da distorção da realidade. Ficam os efeitos de
   tela e de mundo.
7. **Homenagem**: o elenco de todos os jogos extraídos em corredor de honra, na despedida, na cena 3D e no epílogo,
   cada um com o gesto do próprio jogo.
8. **Câmara do Núcleo**: dentro dela só o estagiário. Os personagens ficam do lado de fora, no corredor de honra e
   atrás da porta (vistos pela porta/fresta), nunca dentro da câmara.

## Não-metas

- Mudar os outros andares, o Win11, o SSF2 ou as lutas.
- Reescrever a história: a despedida, o chamado do Núcleo, a quebra para o 3D e o epílogo mantêm o enredo; mudam o
  visual, o elenco e o ritmo.
- Mexer no MetaHealth.
- Mexer no visual do estagiário (skin social, só animações do mesmo traço).
- Combate com chefes novos (o perigo é ambiental; o Mestre Forja corrompido continua só como voz e presença).

## Anti-metas

- Qualquer asset, número, som ou animação feito de cabeça. Tudo extraído via REA, com evidência
  (`docs/rea/*_evidence.json`) e `REA_PROVENIENCIA.json`. Personagem sem gesto de respeito no jogo de origem usa a
  pose parada mais sóbria do próprio jogo; nada de animar à mão.
- Elementos de interface de computador no Subsolo (setas, janelas, abas, mensagens de debug).
- Telas de carregamento ou cartões de outro jogo que apareçam do nada.
- Mais de 3 flashes por segundo, e perder o 60 FPS (a distorção mantém "Reduzir efeitos").
- Dentro da câmara do Núcleo, qualquer personagem além do estagiário.

## Restrições

- **Engine hoje:** a câmera só rola na horizontal (`game.gd`, `camera.position` com Y fixo) e o chão é a linha
  `ground_y = 520` do jogador. `player.ground_y` é uma variável, então um nó externo pode mudar o chão por área sem
  editar o `player.gd`.
- **Arquivos de outras sessões:** `scripts/game.gd` e `data/onboarding_config.json` têm mudanças não commitadas de
  outras sessões. Nunca commitar esses dois: ganchos em `docs/subsolo/ganchos_game.patch` (como o SSF2 e o Win11) e
  mudanças de config por script idempotente. Antes de editar qualquer outro arquivo, checar `git status` dele e, se
  tiver mudança alheia, usar patch em vez de commit.
- **Fontes dos assets (REA, nunca de cabeça):**
  - Dead Cells (`res.pak`, o mesmo de sempre): luzes, partículas e cenário industrial; NPCs do escritório.
  - SSF2 (`SSF2BetaLinux...tar`): efeitos de impacto, elétrico, explosão e fumaça; sprites dos lutadores.
  - GTA SA (leitores de `tools/extract_gta_*`): fogo, fumaça e faíscas reais (`gta_sa_fx.gd`), sons, CJ em 3D.
  - Minecraft (`assets/rea/minecraft`): já extraído; entra com Steve no elenco.
  - ULTRAKILL (`/home/samuel/Downloads/ULTRAKILL-SteamRIP.com/ULTRAKILL`, Unity, completo): VFX de explosão e fagulha,
    sons e os modelos (V1, Gabriel, V2, Minos Prime) via REA.
  - **Dark Souls (`DARK.SOULS.Prepare.To.Die.Edition.v1.1.zip`): arquivo truncado (spike feito).** Tem 413 MiB de 1,7 GB.
    O 7z recupera `DARKSOULS.exe`, `DATA.exe` e 429 MB do `dvdbnd0.bdt` (4.855 blocos DCX decodificados: 1.933 texturas TPF
    e 45 pacotes BND3 com modelos de mapa `sNNNNN.flver`). Não há nenhum personagem (`cXXXX`: Solaire, Artorias, Siegmeyer
    ficam em outros `.bdt`/`.bhd5` que não estão no arquivo). Sem o download completo, o Dark Souls não entra no elenco;
    nada é inventado no lugar. O usuário pediu para extrair: a tentativa foi feita e fica registrada em
    `docs/subsolo/PENDENCIAS.md`; se ele refizer o download, a Tarefa 11 do plano roda de novo.
- **A tela de carregamento do GTA SA** vem de `assets/rea/gta/telas/loadsc*.png` (já extraída). O executor acha quem a
  chama e remove o uso; os arquivos podem ficar no catálogo.
- **Commits:** só os arquivos desta feature; nunca `-A`.

## Abordagens

1. **Salas encadeadas.** 6 a 7 salas ligadas por quedas e cortes; não mexe na câmera. Risco baixo, mas o vertical vira
   corte, não rolagem.
2. **Mapa contínuo com rolagem vertical.** Edita câmera e chão no `game.gd` e no `player.gd`. A melhor sensação, o maior
   risco para todos os andares e para arquivos com mudanças alheias.
3. **Híbrido (escolhida pelo usuário, recomendada).** Salas encadeadas com um nó novo `DcSubsolo` (filho do `game.gd`, como
   `SSF2Andar` e `Win11Andar`) que dirige áreas, perigos, puzzles e o diretor de câmera; muda `player.ground_y` por nível; um
   gancho pequeno na câmera do `game.gd` (deslocamento vertical e zoom só nos poços e nas cenas). Dá rolagem vertical
   nos poços sem editar o resto.

## O mapa (7 áreas, ~8–12 min)

| # | Área | O que acontece |
| - | --- | --- |
| 1 | Antecâmara de carga | chegada do elevador de serviço; apagão, luz de emergência; câmera guiada; primeiro disjuntor (tutorial) |
| 2 | Corredor dos racks | dois níveis (passarela e chão), racks em curto, faíscas reais; o Mestre Forja corrompido avisa por voz |
| 3 | Poço A | descida vertical por plataformas e cabos; primeira passarela que desaba; cena curta da queda |
| 4 | Hub de energia | sala grande e aberta, 3 alas que se religam em qualquer ordem; o hub acende conforme cada puzzle; cena curta de revelação |
| 5 | Fuga em chamas | pós-3º puzzle: sobrecarga, incêndio e explosões avançam; passarelas desabam; câmera dinâmica; cena curta da explosão |
| 6 | Poço B e ponte | subida/descida final e a ponte quebrada até a porta do Núcleo |
| 7 | Corredor de honra e câmara do Núcleo | o elenco em silêncio dos dois lados; porta; câmara só com o estagiário; despedida e quebra (existentes, elevadas) |

Segredos opcionais (3 a 5): salinhas de manutenção com um item, um áudio do Núcleo ou um personagem do elenco já presente.

## Puzzles de energia (hub)

Cada ala é uma mini-área com um desafio próprio e curto (1 a 2 min), na ordem que o jogador quiser:
- **Energia:** ligar 3 disjuntores na ordem indicada por luzes (sequência) com pulos e fagulhas no caminho.
- **Resfriamento:** redirecionar o fluxo abrindo válvulas enquanto ventiladores giram (tempo e plataformas).
- **Backups:** carregar 3 módulos de backup até as baias, evitando choques (carregar e levar).
Os valores finais (tempos, ordens) saem do teste de jogo, não de um número mágico (decisão do executor).

## Cinematografia

`DcSubsolo` tem um diretor de câmera com planos nomeados e curvas (deslocamento X/Y, zoom, inclinação, letterbox,
câmera lenta) e uma lista de cenas curtas: `entrada`, `queda_poco`, `revelacao_hub`, `explosao`, `porta_nucleo`. O
jogador sempre pode pular uma cena curta com Esc (mesmo comportamento das cenas do final).

## VFX e áudio

O executor monta um **catálogo de efeitos** a partir do REA (SSF2, GTA SA, Dead Cells, ULTRAKILL; Dark Souls se
possível) e escolhe por efeito o que ficar melhor visualmente, sem restringir a jogo: faísca/curto, fumaça, fogo,
explosão, sobrecarga elétrica, luz de emergência, o Núcleo corrompido e a quebra. Sons vêm do mesmo critério. Cada efeito
usado entra na evidência do REA.

## A homenagem (elenco proposto — o usuário aprova a lista)

Cada personagem aparece com o gesto do próprio jogo (emote, taunt ou pose parada), em corredor de honra, na despedida,
na cena 3D e no epílogo. 2D onde o original é 2D, 3D onde é 3D, o que ficar melhor.

| Jogo | Personagens propostos |
| --- | --- |
| Dead Cells | O Colecionador, Guilhermina (a bibliotecária), Mestre Forja, Lia, o Decapitado |
| Super Smash Flash 2 | Mario, Link, Samus, Kirby, Pikachu, Donkey Kong, Meta Knight, Ganondorf |
| GTA San Andreas | CJ, Sweet, Ryder, Big Smoke |
| Minecraft | Steve |
| ULTRAKILL | V1, Gabriel, V2, Minos Prime |
| Dark Souls | Solaire, Artorias, Siegmeyer (pendente: arquivo truncado, sem personagens) |

Personagem cujo modelo ou sprite o REA não conseguir extrair com fidelidade sai da lista e entra no registro de
pendências; ninguém é desenhado de cabeça.

## Decidido pelo usuário

Híbrido; mapa misto; puzzles de energia + fuga com incêndio, explosões e desabamento + a sequência combinada; Grande
(8 a 12 min); câmera guiada + cenas curtas; VFX refeito via REA de todos os jogos (Dead Cells, SSF2, GTA SA, Dark Souls,
ULTRAKILL, "o que servir melhor"); distorção só com efeitos de tela e de mundo; tela de carregamento do GTA SA sai de vez;
homenagem em corredor de honra + despedida + cena 3D + epílogo, cada um com o gesto do seu jogo, 2D/3D pelo que ficar melhor;
dentro do Núcleo só o estagiário.

## Para o executor

- Onde a tela de carregamento e a seta são desenhadas (e se a seta é a golden arrow de `points_to_elevator` ou algo
  na distorção).
- Como o `DcSubsolo` troca de área (queda, porta, elevador de carga) e como o `dc_sacrificio.gd` cede o corredor.
- Onde ficam os níveis (`ground_y`) e o deslocamento vertical da câmera em cada área.
- Os valores dos puzzles e o ritmo do incêndio (pelo teste de jogo e pelo vídeo).
- Recuperar o que der do Dark Souls e extrair V1/Gabriel/V2/Minos do ULTRAKILL (Unity) via REA.
- Atualizar os testes dos glitches (contagem do catálogo, interface) quando as 6 defs saírem.

## Pronto quando

- Subsolo jogável de ponta a ponta nas 7 áreas, 8 a 12 minutos num percurso normal, com os 3 puzzles e a fuga.
- Nada de tela de carregamento do GTA SA, seta ou janela falsa em nenhum ponto do final.
- Corredor de honra, despedida, cena 3D e epílogo com o elenco aprovado (cada um com gesto real extraído); nenhum
  personagem dentro da câmara do Núcleo.
- Evidência REA e `REA_PROVENIENCIA.json` em dia para tudo que foi extraído.
- Suíte do Godot e do Python verdes; 60 FPS (média) no Subsolo; um vídeo do percurso inteiro conferido em folha de contato.
