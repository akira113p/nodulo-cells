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

## Outras referências

- A participação especial do CJ (*GTA San Andreas*) usa material de © Rockstar Games.
- Nomes e referências a outras franquias pertencem aos seus donos.
