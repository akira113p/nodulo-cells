# Andares do meio, mundo vivo e polimento (rodada de 2026-11-01)

Resultado do brainstorm que analisou o jogo inteiro. Design em `docs/superpowers/specs/2026-11-01-andares-fases-design.md`, plano em `docs/superpowers/plans/2026-11-01-andares-fases.md`.

## O que mudou

**Interface.** Os atalhos de desenvolvedor ([B] chefe, [L] final) somem do HUD, do banner de vitória e do objetivo; as teclas continuam valendo, e `--debug` mostra os avisos de volta. O cartão de título do andar não repete mais a fase. Os rótulos dos NPCs se empilham em vez de se cobrirem. Os NPCs ganharam sombra de contato e um filete de luz (quente do lado da luminária, frio do lado da cidade). A fala do Seu Moeda, o README, o título do jogo e os créditos refletem o multiverso.

**Andar 3 (Segurança): triagem de phishing.** Falar com o Meta Knight abre a caixa de entrada: seis e-mails, três golpes (um deles com o domínio certo, o "favor do CEO"). O jogador marca cada um (teclas 1/2 ou mouse, W/S escolhem), vê as pistas e, ao errar, uma etiqueta explosiva cai na barra de integridade. Acertar 6 baixa o computador do Meta Knight em 2 níveis; 4 ou 5, em 1. Esc pula sem bônus.

**Andar 4 (Crise): quadro de riscos.** Antes do Ganondorf, seis post-its de risco vão para Comunicar, Plano ou Escalar (1/2/3 ou mouse) contra um relógio de 40 s; cada erro custa 5 s. Mesma tabela de bônus.

**Andar 5 (Diretoria): duelo do Colecionador.** O quiz de uma pergunta virou um duelo de cinco: acertar tira 1 ponto da paciência dele; errar risca a opção e ele lança células pelo chão e na altura da cabeça, que o estagiário desvia de verdade no cenário (pulo e rolamento; as altas passam por cima de quem está no chão). Três acertos delas zeram as vidas e a rodada recomeça sem perder o progresso. Vencer conclui a missão pelo mesmo caminho do quiz antigo (alarme e Subsolo seguem iguais). Esc desiste.

**Cenário vivo dos andares 3 a 5.** Câmeras de CFTV que seguem o estagiário (3º), TVs de alerta com faixa de notícias e sirene (4º) e células douradas à deriva do lado de fora da janela (5º); mais móveis nos andares 3 e 4.

**Células.** Sete células, uma por andar, acendem no HUD (abaixo do pergaminho e do café) quando a missão do andar termina; na despedida do final, as conquistadas giram em volta do estagiário.

**Mundo vivo dos andares 0–2.** [E] no bebedouro da recepção e na impressora do Open Space; o fliperama do meio do Laboratório abre "Colisão Arcade" (25 s, itens do SSF2 caindo, o estagiário de verdade corre embaixo); três segredos com páginas de lore (recepção, Open Space e Laboratório; uma fagulha aparece quando o estagiário está perto); os colegas reclamam em balões quando ele rola perto; o tempo até a Célula Dourada do Laboratório vira recorde. O progresso fica em `user://progresso.cfg`.

**Elevador.** O poço ganhou fios de aço que andam, portas de andar que passam, luz da cabine e tremor; a subida passou de 1,55 s para 2,1 s; o Open Space abre com o "ding" do Windows e os andares do Smash com o narrador do SSF2.

**Subsolo.** Armadilha Pit-fall do SSF2 escondida no chão (três no percurso): quem pisa fica enterrado por 1,2 s e perde 8 de vida, uma vez por passagem.

## Onde fica cada coisa

| Caminho | O que é |
| :--- | :--- |
| `data/andares_desafios.json` | e-mails, cartas de risco, perguntas do duelo, falas do Colecionador e as sete células |
| `data/andares_props.json` | adereços interativos, dicas da impressora, páginas de lore e balões |
| `scripts/andares/` | controlador (`andares.gd`), telas (`andares_triagem/riscos/duelo/arcade.gd`), lógica pura (`*_logica.gd`), cenário vivo e adereços |
| `scripts/ui/dc_ui_regras.gd` | atalhos de debug, empilhamento de rótulos, sombra e luz de contorno dos NPCs |
| `scripts/world/dc_elevador_poco.gd` | contas do poço do elevador e os jingles de chegada |
| `tools/andares/fotos_andares.gd`, `fotos_elevador.gd` | fotos de cada desafio, do cenário, dos adereços e da viagem do elevador (precisam de janela) |

## Como testar

```bash
tools/glitch/rodar_testes.sh andares      # triagem, riscos, duelo, cenário, props e lógica
tools/glitch/rodar_testes.sh elevador     # poço e viagem
tools/glitch/rodar_testes.sh celulas
python3 -m unittest tests.test_textos_atuais
```

Vídeo de 70 s (sem som) com o elevador, a impressora, a triagem, o quadro de riscos, o duelo e o fliperama: `docs/andares/captures/andares.webm`. Regrava com
`godot --path . --write-movie /tmp/andares.avi --fixed-fps 30 --script res://tools/andares/gravar_andares.gd` (precisa de janela). Fotos: `tools/andares/fotos_andares.gd -- <pasta> <triagem|riscos|duelo|cenario|props>`.

No jogo: **F1** abre o menu de admin e leva a qualquer andar; fale com o Meta Knight, o Ganondorf e o Colecionador. Com `-- --debug` os atalhos [B] e [L] voltam ao HUD.

## Ganchos que só existem na cópia de trabalho

O `scripts/game.gd` do git não conhece as lutas, o notebook, o final nem estes desafios (a cópia de trabalho tem tudo; o snapshot `refs/backup/wip-2026-11-01` guarda o estado de antes desta rodada). Os trechos do `game.gd` desta rodada (16 linhas) estão em `ganchos_game.gd.patch` e reaplicam com `patch -p1 < docs/andares/ganchos_game.gd.patch` num `game.gd` sem eles. Os trechos que não aplicavam no HEAD nos outros arquivos compartilhados ficaram em `ganchos_dc_overlay.gd.patch`, `ganchos_dc_world.gd.patch`, `ganchos_dc_layouts.gd.patch`, `ganchos_onboarding_config.json.patch` e `ganchos_README.md.patch`; quando o commit coordenado do `game.gd` e dos arquivos do final entrar, estes patches deixam de ser necessários.

## Não feito nesta rodada

- Item de outro universo caindo nas lutas do SSF2 (ideia 11): exigiria um golpe externo no lutador de 3,2 mil linhas.
- Parkour cronometrado por passarelas (ideia 24) e NPCs com rotina (ideia 23): ficaram só o recorde da Célula e os balões.
- Vozes do Dark Souls (FSB4): ainda sem decodificador; anéis do Sonic: sem sprite extraído.
- Os arquivos `scripts/world/dc_elevator.gd`, `dc_world.gd`, `dc_sfx.gd`, `ui/dc_overlay.gd` e `data/onboarding_config.json` têm mudanças de outra sessão no mesmo repositório; só os meus trechos foram commitados.
