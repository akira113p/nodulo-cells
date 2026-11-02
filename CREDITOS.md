# Créditos e uso

Este projeto é um **trabalho acadêmico, sem fins lucrativos**, feito para mostrar até onde dá
para chegar desenvolvendo um jogo com ajuda de IA. Ele não deve ser vendido, publicado em
lojas ou distribuído fora da disciplina.

## Dead Cells — © Motion Twin / Evil Empire

Os elementos abaixo foram extraídos do `res.pak` de uma cópia do jogo, com a ferramenta
REA (engenharia reversa) e os scripts `tools/extract_dc_office.py` e
`tools/rebuild_all_with_rea.py`. Todos os direitos pertencem à Motion Twin e à Evil Empire.

- Personagem jogável (o Prisioneiro / Beheaded e suas skins). O estagiário é a skin do
  Guia do *Terraria* que vem no Dead Cells (crossover; *Terraria* © Re-Logic), redesenhada
  por `tools/build_intern_skin.py` com camisa social branca, gravata vermelha e calça grafite.
- Sons: passos, pulo, aterrissagem, rolamento, coleta, portas, interface e o elevador do
  Banco (chamada, partida, subida, parada e sino), em `assets/audio/dc_sfx/`.
- Animações dos NPCs: Estagiário do Colecionador, Alfaiate, Filha do Alfaiate, Mercador,
  Ferreiro, Escriba, Médico da Peste, Guillain e o Colecionador.
- Efeitos visuais: poeira, rastro de rolamento, impacto, coleta, brilhos, raios de luz, chamas.
- Itens: pergaminhos, célula, frasco, livro e moeda.
- Interface: caixas de diálogo e de validação, teclas, frasco de vida.
- Fontes bitmap que acompanham o jogo (ADYS, Berylium e Dosis), convertidas do formato BFNT.
- Artes das telas de carregamento dos biomas, usadas como pôsteres, outdoor e tela do fliperama.

## Gerado pelo autor com IA (ChatGPT)

- Catálogo de móveis e objetos de escritório e os kits de prédios/telhados à noite
  (`pixel-art/catalog/source/`), recortados em sprites por `pixel-art/catalog/build.py`.

## Feito para este projeto

- Escritório em pixel art (mesas, cadeiras, armários, estantes, bebedouro, impressora,
  quadro branco, máquinas, fliperama, portas, elevador, recepção, cidade ao fundo):
  desenhado por código em `pixel-art/office/build.py`, com a skill pixel-art-studio.
- Cenário 2.5D, elevador com viagem pelo poço, iluminação, efeitos, sons, interface e
  vinheta: `scripts/world/`, `scripts/ui/` e `assets/shaders/`.
- Estudo com REA: o `deadcells.exe` é a máquina virtual HashLink (Ghidra); os nomes dos
  efeitos (`fxElevatorStart`, `fxOnionSkin`, `fxNovaCombo`...) estão no bytecode embutido.
- História, personagens do escritório (Nódulo) e textos do onboarding.

## Colisão de mundos — extraído com o REA

Arquivos lidos dos jogos originais com a ferramenta REA (engenharia reversa). A origem de cada
arquivo, com SHA-256 e a evidência do REA, fica no `REA_PROVENIENCIA.json` de cada pasta;
`assets/rea/catalogo.json` (`tools/rea/catalogo.py`) lista o que as cenas usam.

- **Minecraft — © Mojang Studios / Microsoft** (`assets/rea/minecraft/`, `tools/minecraft/`):
  peles do Steve, do aldeão e do Creeper, a geometria dos modelos lida das classes do jogo, o
  panorama do menu e itens (diamante, esmeralda, TNT, bloco de grama).
- **Super Smash Flash 2 — © McLeodGaming** (`assets/rea/ssf2/`, `tools/ssf2/rea_ssf2.py`):
  itens, Pokémon, peças da partida (escudo, contagem 3-2-1-GO), efeitos de impacto, sons, a
  fonte do HUD e os dados de golpe do Meta Knight e do Ganondorf. Na cena dos glitches o
  Ganondorf atravessa um rasgo e soca a tela com o "Warlock Punch" do próprio jogo (quadros,
  sons do golpe, voz, risada e a faísca escura, de `assets/rea/ssf2/soco/`), e itens e Pokémon
  do SSF2 caem do céu. Personagens e marcas da Nintendo e de outras franquias pertencem aos
  seus donos.
- **GTA San Andreas — © Rockstar Games** (`assets/rea/gta/`, `tools/gta/extract_loadscreens.py`):
  as telas de carregamento do jogo.

## Lutas do SSF2 — extraído com o REA

Os andares 3 e 4 são lutas do *Super Smash Flash 2* no palco Desk. Tudo foi lido do
`SSF2BetaLinux.v1.4.0.1.tar` com o REA; a origem de cada arquivo (SHA-256 e evidência) fica em
`assets/rea/ssf2/luta/REA_PROVENIENCIA.json`, e as evidências em `docs/rea/ssf2_luta_*_evidence.json`.

- **Super Smash Flash 2 — © McLeodGaming** (`assets/rea/ssf2/luta/`, `tools/ssf2/luta_*.py`):
  as fórmulas de recuo, atordoamento, pausa no impacto e golpe repetido (lidas do `data/run`), o
  palco Desk com colisão, limites e música (`DAT66`, `DAT45`), o Meta Knight (`DAT162`) e o
  Ganondorf (`DAT230`) com quadros, caixas, números e sons, os números do Mario (`DAT357`) que os
  golpes do estagiário usam, os efeitos de impacto (`DAT75`), o escudo, a explosão do KO e a
  contagem 3-2-1-GO (`DAT67`), o contador de dano (`DAT55`), os ícones de vida (`DAT202`) e os
  sons, o narrador e a música de resultado (`DAT141`). Personagens e marcas da Nintendo pertencem
  aos seus donos.
- **Dead Cells — © Motion Twin / Evil Empire**: na luta, o estagiário se mexe e golpeia com
  quadros da própria skin social dele (atlas `beheadedTerraria` do `res.pak`), sem roupa nova.

## Subsolo: elenco, vozes e colisão de realidades

Tudo lido dos arquivos originais com o REA; a origem de cada arquivo, com SHA-256, fica no
`REA_PROVENIENCIA.json` de cada pasta `assets/rea/subsolo*`.

- **Dead Cells — © Motion Twin / Evil Empire**: as trilhas de cada andar (Banco, Torre do Relógio, elite, trono e o chefe Colecionador), lidas
  do `res.pak` (`assets/rea/dc_musica`, `tools/extrair_dc_musica.py`).
- **Super Smash Flash 2 — © McLeodGaming**: o elenco (Mario, Luigi, Sonic, Fox, Falco, Bowser, Donkey Kong, Kirby e outros),
  as vozes de cada um, os itens e as peças de partida (`assets/rea/subsolo_elenco`, `subsolo_vozes`, `subsolo_itens`).
- **GTA San Andreas — © Rockstar Games**: CJ, Sweet e Smoke com os grunhidos de dor do jogo (`assets/rea/subsolo_vozes_gta`).
- **Minecraft — © Mojang Studios / Microsoft**: as texturas do portal do End, o Enderman, o Herobrine (derivado da pele
  do Steve extraída) e os sons (`assets/rea/subsolo_minecraft`).
- **ULTRAKILL — © Hakita / New Blood Interactive**: V1, V2, Gabriel e Minos Prime, com modelos, texturas e clipes de voz
  (`assets/rea/subsolo_ultrakill`).
- **Dark Souls: Prepare to Die Edition — © FromSoftware / Bandai Namco**: modelos de 9 criaturas lidos do índice BHD5
  (`assets/rea/subsolo_darksouls`; evidência em `docs/rea/subsolo_darksouls_evidence.json`).
- **OpenGameArt, CC0** (`assets/externos/`, licenças em `assets/externos/LICENCAS.md`): Animated Explosions (Luis Zuno),
  Free Pixel Effects Pack e Free VFX Asset Pack (CodeManu / DavitMasia), usados nas explosões e nos rasgos entre universos.
- **Sons de glitch** (`assets/audio/glitch_sfx/`): seis sons cortados de um único áudio (`videoplayback`, 17 s) que o autor do projeto forneceu em 2026-11-02. A origem e a licença do áudio original não foram confirmadas (é um download no formato de streaming do YouTube, sem página de origem registrada); trocar por sons de licença conhecida, como CC0, antes de qualquer publicação.

## Outras referências

- A participação especial do CJ (*GTA San Andreas*) usa material de © Rockstar Games.
- Nomes e referências a outras franquias pertencem aos seus donos.
