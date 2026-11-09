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
- Sons (`tools/extract_dc_sfx.py` → `assets/audio/dc_sfx/`): passos, pulo, aterrissagem,
  rolamento, coleta, portas, bater na porta, beber, interface, jingles, o elevador do Banco,
  o ambiente (servidores, bebedouro, pano ao vento), as músicas das salas de crossover nos
  fliperamas e as vozes "blá-blá" dos NPCs nas conversas.
- Gestos do estagiário (mesma skin do Terraria): "o quê?!", sim, não, "uau", "eu?", mostrar,
  se olhar, beber, sentar e cochilar, acenar, olhar para trás.
- Animações dos NPCs: Estagiário do Colecionador, Alfaiate, Filha do Alfaiate, Mercador,
  Ferreiro, Escriba, Médico da Peste, Guillain e o Colecionador.
- Efeitos visuais: poeira, pulo/pouso/arrancada do herói, rastro de rolamento, impacto,
  coleta, brilhos, estrelinhas, notas musicais, raios de luz, chamas.
- Itens: pergaminhos, célula, frasco, livro e moeda.
- Interface: caixas de diálogo e de validação, teclas, frasco de vida.
- Fontes bitmap que acompanham o jogo (ADYS, Berylium e Dosis), convertidas do formato BFNT.
- Artes das telas de carregamento dos biomas, usadas como pôsteres, outdoor e tela do fliperama.
- Final "alguém tem que ficar" (`assets/audio/sacrificio/`): as músicas `prisoncorrupt_loop`
  (corredor do subsolo em pane), `ending_cutscene` (despedida) e `toplighthouse_cutscene`
  (epílogo); a porta do cofre e as vozes "blá-blá" das falas roteirizadas.
- A boss fight usa os sons já extraídos `stomp`, `electric`, `rune_ping`, `new_item` e
  `jingle_win`; não adiciona música, voz ou material de outra franquia.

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

## GTA San Andreas — © Rockstar Games

A participação especial do CJ usa a cópia do jogo do autor (nada foi baixado da internet):

- Modelo do CJ: `player.dff` e roupas do `player.img`, convertidos com o INU Tools
  (`tools/convert_gta_cj_blender.py`).
- Animações originais do `ped.ifp`: `sprint_panic`, `EV_dive`, `getup_front`, `IDLE_tired`,
  `run_player` (e outras guardadas no GLB), com as curvas de avanço de cada uma.
- Fogo e fumaça: texturas do `effectsPC.txd` e parâmetros dos sistemas `fire`, `fire_med`,
  `fire_large` do `effects.fxp` (`tools/extract_gta_fx.py`). A escolha do sistema pela força
  do fogo foi lida no `gta_sa.exe` com o REA — ver `docs/rea/gta_sa_fogo.md`.
- Passos do CJ: banco 0 do pak `FEET` (`tools/extract_gta_audio.py`).
- Grito do CJ pegando fogo: gravação fornecida pelo autor (`cj_on_fire_supplied.mp3`).
- As mãos do CJ: `hands.dff`/`hands.txd` do `player.img` (peça própria do jogo).
- Salto pela janela: `sprint_panic` (a corrida direto até a janela), o começo de `EV_dive`
  (o mergulho) e `FALL_fall` (a queda se debatendo do lado de fora), todos do `ped.ifp`; o
  fogo que reacende é o `fire_large` do `effects.fxp`.
- Sons do salto (`tools/mix_cj_janela_audio.py`, saída em `assets/audio/gta_cameo/`): o vidro
  estourando e os cacos tilintando são os sons de vidro do pak `GENRL` (banco 32); a pancada
  do corpo e a batida no carro lá embaixo também; o grito da queda é a voz do próprio CJ
  (pak `PAIN_A`, banco 0 — o mesmo dos gritos da gravação do fogo), esticado e afastado
  (volume, agudos e tom caindo, eco nos prédios). O alarme do carro é sintetizado.

## Estagiário 3D

- Base humana do MakeHuman/MPFB2 (Joel Palmius e comunidade MakeHuman) e asset packs CC0
  ("MakeHuman system assets", "Suits 01" de Margaret Toigo, "Skins 02"); gravata e ajustes
  feitos para este projeto.
- Duas versões do mesmo corpo e esqueleto: camisa branca (`estagiario.glb`) e paletó preto
  (`estagiario_efetivado.glb`, o `toigo_male_suit_3` repintado por
  `tools/estagiario3d/recolor_terno.py`).
- Expressões faciais: pacote "Faceunits 01" (unidades no padrão ARKit, de Mika Suominen,
  CC0), viram blend shapes no Godot (piscar, olhar, sobrancelhas, sorriso, choro, grito).
- Cadeira executiva dourada, cordas com física, lágrima, olhos acesos e a antessala do Núcleo
  (um cenário 3D só, que o subsolo 2D mostra ao vivo em pixel-art atrás dos sprites e a cena
  3D usa nos primeiros planos): feitos para este projeto.

## Feito para o final

- Alarme de falha crítica (`tools/synthesize_alarme.py`, sintetizado).
- Queda de energia, apagão na chegada ao subsolo, o chamado do Núcleo e a ruptura do mundo
  2D (`tools/synthesize_nucleo_audio.py`): sintetizados, com os sons de vidro do GTA SA
  (pak `GENRL`, banco 32) mais graves na ruptura.
- A quebra do mundo 2D em cacos 3D (`scripts/efetivado/efetivado_shards.gd` e
  `assets/shaders/efetivado_shard.gdshader`) e a chegada no `efetivado_post.gdshader`
  (os pixels do 2D sumindo e o borrão de velocidade da câmera).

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

## Fusão de realidades (corredor do Data Center)

Os universos entram no corredor como cenário (`scripts/glitch/glitch_fusao.gd`,
`assets/glitch/fusao.json`); evidência em `docs/glitch/evidence/fusao/` e `fusao_v2/`.

- **GTA San Andreas — © Rockstar Games** (`assets/sprites/gta_fusao/`,
  `tools/gta/render_fusao_blender.py`): o Greenwood (com as cores 52/69 do `carcols.dat`), postes,
  hidrante, orelhão e balizador do `gta3.img`, dois pedestres comuns (`wmybu`, `bfyst`) com as
  animações do `ped.ifp`, renderizados no Blender com o INU Tools a partir dos arquivos do jogo do
  autor. Na v2 entram também o táxi e o semáforo (`cj_traffic_light3`) do GTA SA, no mesmo fluxo.
  Os originais ficam em `assets/models/gta_fusao/source_local/` (fora do Godot, não vão para o
  repositório público).
- **Minecraft — © Mojang Studios / Microsoft** (`assets/rea/minecraft_blocos/`,
  `tools/minecraft/arquivos_fusao.txt`): blocos de grama, terra e pedra, grama e flores, os 10
  estágios de quebra e a fumacinha, extraídos do jar 26.3 com o REA pela linha de comando
  (`docs/rea/minecraft_26.3_fusao_evidence.json.gz`, SHA-256 conferido).
- **Super Smash Flash 2 — © McLeodGaming**: só os sons (narrador, golpes, plateia), os efeitos de
  impacto e a fonte do HUD que já estavam extraídos.
- **Feito para este projeto** (`tools/fusao/`): o Minerador de Dados, o Vigia, os lutadores Bólido
  e Kiko e a plataforma são personagens e arte ORIGINAIS (não são Steve, Herobrine, Kirby nem
  lutadores de outras franquias); o pôr do sol dentro do rasgo do carro é desenhado no código; a
  buzina, o pneu, o motor e os sons dos blocos são sintetizados (`tools/fusao/sintetizar_sons.py`), assim como os sons de zona (ambiente de cada
  mundo). As estrelas de procurado, a barra de itens e a tela "DEMITIDO" são desenho nosso.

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

## Kit industrial e parede de fogo do Subsolo

Os arquivos originais, licenças, URLs e hashes SHA-256 ficam em `assets/vendor/subsolo/`;
`tools/subsolo/build_vendor_assets.py` recorta e normaliza somente os sprites usados pelo jogo.

- **Industrial Punk**, GiMiCkO (Gonçalo M. C. Oliveira), CC0 1.0: painéis, ventilação,
  tubulação, racks e detalhes industriais.
- **16x16 Industrial Tileset**, 0x72 (Robert), CC0 1.0: vigas e bordas de plataforma.
- **Animated Fires**, Stealthix, CC0 1.0: brasas animadas da frente de incêndio.
- **Animated Fire**, Ben Hickling, CC0 1.0: chamas secundárias animadas.
- **Pixel Art Fire Asset Pack 3**, Devkidd, licença permissiva incluída no pacote: chamas
  principais da parede de fogo. O autor declara que o pacote não usa IA generativa.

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

## Criação própria (Central de Chamados / Sala de Problemas)

- **Arte** (`assets/conflito/`): os cinco problemas (A Cadeira Vazia, Digitando..., Oferta Brilhante, Pilha de Pedidos e Prazo Rachado), a Célula dourada e as balas foram desenhados por código em `tools/conflito/gerar_sprites.py` (Pillow, paleta de 16 cores). Criação própria do projeto, CC0.
- **Música e sons** (`assets/audio/conflito/`): sintetizados do zero em `tools/audio/gerar_conflito_audio.py` (numpy; nenhuma amostra nem trecho de outra obra). Trilha em Fá lídio, 6/8, 96 BPM, com um motivo de seis notas criado para o projeto, em três camadas, e dez efeitos curtos. Criação própria do projeto, CC0.
- **Padrões de esquiva, textos e personagens** (`data/conflito.json`, `scripts/conflito/`): criação própria. O gênero (encontro por turnos em que se resolve o conflito conversando e se desvia de projéteis) não é protegido; nenhum nome, personagem, fala, música, sprite, fonte, ícone ou layout de jogo existente foi usado ou imitado.

## Outras referências

- Nomes e referências a outras franquias pertencem aos seus donos.

## Combate do Subsolo (rodada do combate)

- **Dead Cells — © Motion Twin / Evil Empire**: os sprites e animações dos monstros (Zumbi, Arqueiro Morto-Vivo, Granadeiro, Lacerador, Verme
  Nojento, Escorpião e o Corredor), as animações de golpe, arco, dano e morte do estagiário (skin do Guia do *Terraria*, recolorida), os números
  de dano e a cadeia de golpes da arma inicial (`data.cdb`) e os efeitos sonoros de golpe, acerto, flecha, granada, poção e dos monstros
  (`sfx/`), lidos do `res.pak` da cópia do usuário na Steam por `tools/combate/extrair_inimigos.py` e `build_estagiario_combate.py`
  (proveniência em `assets/rea/combate/` e `assets/audio/combate/`). O comportamento dos monstros e o sistema de combate são originais.
  Uso acadêmico, sem fins lucrativos.


## Moldura e método (Jogador Nº 1 e mentorias)

- **Jogador Nº 1 (Ready Player One) — © Ernest Cline / Warner Bros.**: inspiração da moldura do Nódulo-Verso (metaverso em que cada andar é um mundo de jogo, três
  chaves, um ovo escondido e uma empresa rival). Nomes, textos, símbolos e arte são originais; nenhuma fala, personagem ou cena do filme é reproduzida.
- **Hacker Rangers, Among Us e Duolingo**: inspirações de mecânica (simulação de phishing com medalhas, tarefas em estações, ofensiva diária). Arte, textos e
  código são originais.
- **Mentorias do Game On**: líder de L&D do Quinto Andar e Marina Dante Monaco (dor do turnover antes de 90 dias, indicadores sem métrica de vitrine, pontos
  de contato nos dias 1, 5, 15, 45 e 90) e o especialista Antonio Guaranys (o jogo como meio, objetivos claros, regras instrutivas, feedback rápido).
