# NÓDULO CELLS — Onboarding de Estagiários (Godot 4.7)

Jogo 2D de plataforma sobre o primeiro dia de um estagiário na **Nódulo**, um prédio de
escritórios onde **cada andar é uma fase**: Térreo (Recepção), Open Space, Laboratório de Jogos,
Segurança, Crise, Diretoria, o 6º andar (Centro de Operações) e o Subsolo (Data Center). O elevador liga os andares e
só libera o próximo quando a fase atual termina. No fim, o banco de dados central da empresa entra em
colapso e alguém precisa entrar no Núcleo para segurá-lo por dentro: o estagiário se oferece, desce ao
subsolo e se despede do buddy na antessala do Núcleo — que já é o cenário 3D, renderizado ao vivo em
pixel-art atrás dos sprites. O Núcleo chama, o quadro 2D se parte como vidro e a câmera voa para dentro
da mesma sala em 3D, com o estagiário como um humano 3D de verdade, até o epílogo de volta ao 2D. O prédio é um multiverso: o escritório é original (pixel art gerada por código) e os colegas, efeitos, interface e fontes vêm do *Dead Cells*; no 3º e no 4º andar o chefe te desafia numa luta do *Super Smash Flash 2*; o notebook do Open Space é um *Windows 11*; e o Subsolo reúne *Minecraft*, *GTA San Andreas*, *ULTRAKILL*, *Dark Souls* e o elenco do Smash, tudo lido dos arquivos originais com o REA. Trabalho acadêmico, sem fins lucrativos — veja [CREDITOS.md](CREDITOS.md).

---

## Como rodar

```bash
./jogar.sh            # roda o jogo no Godot 4.7
./editar_godot.sh     # abre no editor
```

**Controles:** `A/D` correr · `Espaço` pulo duplo · `Shift` rolar · `C` (ou `S` + `Espaço` no ar) = descida ·
`E` conversar / entrar nas portas / chamar o elevador (`W`/`S` escolhem o andar) · `B` chefe final · `L` final completo
(alarme, subsolo, despedida, cena 3D e epílogo; `Esc` pula cada trecho) · `P` ou `Esc` pausa · `F5` recarrega o JSON e os sprites ·
`F1` menu de admin (fase de testes): pula para qualquer andar, marca missões, dispara cenas e controla o chefe.
---

## Onde fica cada coisa

| Caminho | O que é |
| :--- | :--- |
| `data/onboarding_config.json` | História: andares (`andar`, `fase`, `elevador_x`, `missoes`, `libera`), missões, NPCs, falas, itens, portas e o desafio final |
| `scripts/world/dc_elevator.gd` | Elevador: portas automáticas, painel de andares, bloqueio por fase e a viagem |
| `scripts/world/dc_layouts.gd` | Planta de cada andar: móveis, janelas, paredes de concreto, pilares, luminárias, pôsteres, elevador |
| `scripts/world/dc_world.gd` | Cenário 2.5D: cidade pelas janelas, fileiras de mesas ao fundo, parede, móveis, portas, telas animadas e luz 2D |
| `scripts/world/dc_fx.gd` | Efeitos do Dead Cells: poeira, rolamento, impacto, coleta, câmera com antecipação e tremor |
| `scripts/ui/dc_overlay.gd` | HUD, objetivo, nome da sala, diálogo com retrato animado e texto digitado, desafio, transições |
| `assets/shaders/dc_post.gdshader` | Pós-processamento: cor, contraste, vinheta, aberração leve e grão |
| `pixel-art/catalog/build.py` | Recorta o catálogo de escritório e os kits de prédios neon (gerados no ChatGPT) em sprites com mapas de normais |
| `tools/build_intern_skin.py` | Skin do estagiário (camisa social, cinto, calça, cabeça proporcional, nó da gravata e 27 animações: correr, pular, "o quê?!", sim, não, beber café, sentar, cochilar...) a partir da skin do Guia do Terraria do Dead Cells |
| `scripts/combate/`, `data/combate.json` | Combate do Subsolo: golpe, estilingue e café do estagiário, os monstros do Dead Cells (Zumbi, Arqueiro, Granadeiro, Corredor, Lacerador, Escorpião, Verme), a cena dos NPCs que entregam o equipamento; ver `docs/combate/LEIAME.md` |
| `scripts/player.gd` | Estagiário: física do Dead Cells, gravata com física (como o cachecol do Dead Cells), gestos e animações de espera |
| `scripts/world/dc_sfx.gd` | Sons do Dead Cells: passos, pulo, rolamento, coleta, portas, gestos, café, vozes dos NPCs, jingle de fase, elevador e ambiente (servidores, fliperamas, bebedouro) |
| `scripts/gta_fire_cameo*.gd`, `scripts/gta_fire_actor_3d.gd` | Participação do CJ: modelo e animações reais do GTA SA, câmera cinematográfica com câmera lenta, passos reais |
| `scripts/gta_sa_fx.gd` | Fogo e fumaça originais do GTA SA (`effects.fxp` + `effectsPC.txd`), escolhidos pela força como no `gta_sa.exe` |
| `tools/extract_gta_fx.py`, `tools/extract_gta_audio.py`, `tools/convert_gta_cj_blender.py` | Leitores dos formatos do GTA (TXD, FXP, IFP, bancos de som) |
| `docs/rea/gta_sa_fogo.md` | Estudo com o REA (Ghidra) do `gta_sa.exe`: como o jogo escolhe o fogo |
| `tools/estagiario3d/` | Estagiário em 3D: MakeHuman/MPFB2 (CC0), camisa branca e paletó preto, expressões faciais (faceunits) → `assets/models/estagiario_3d/*.glb` |
| `scripts/sistema/`, `data/musica_andares.json`, `assets/rea/dc_musica/` | Música por andar (faixas do Dead Cells), buses de áudio, save automático, menu com Continuar, pausa (`P`/`Esc`), opções, transições entre universos e o relógio do Dia 1; ver `docs/sistema/LEIAME.md` |
| `export_presets.cfg`, `LEIAME_ENTREGA.md`, `tools/baixar_template_linux.py` | Exportação Linux (executável + `.pck`) e o guia do pacote de entrega |
| `scripts/andares/`, `data/andares_desafios.json`, `data/andares_props.json` | Desafios dos andares 3 a 5 (triagem de phishing, quadro de riscos, duelo do Colecionador), cenário vivo, sete células e o mundo vivo dos andares 0–2 (fliperama, segredos, recordes); ver `docs/andares/LEIAME.md` |
| `scripts/world/dc_sacrificio.gd` | Final 2D "alguém tem que ficar": alarme, apagão e quedas de energia no Subsolo, a antessala 3D ao vivo, despedida, o chamado do Núcleo, a quebra para o 3D, epílogo e cartela FIM |
| `scripts/efetivado_cutscene.gd`, `scripts/efetivado/` | Cena final 3D (31 planos): humano MPFB (`efetivado_human.gd`), cordas com física (`efetivado_fx.gd`), cadeira executiva dourada |
| `scripts/efetivado/efetivado_set_antessala.gd` | A antessala do Núcleo: o mesmo cenário 3D é o fundo vivo do 2D (640x360, câmera seguindo a do jogo) e o cenário dos planos 0-3 |
| `scripts/efetivado/efetivado_shards.gd` | O último quadro 2D vira uma placa de vidro na frente da câmera 3D, trinca e explode em cacos |
| `tools/mix_cj_janela_audio.py`, `tools/synthesize_nucleo_audio.py` | Sons do pulo do CJ (vidro e grito do GTA SA) e do subsolo/ruptura |
| `tools/capture_antessala.gd`, `tools/record_transicao.gd` | Capturam o fundo vivo da antessala e gravam a passagem 2D→3D e o epílogo |
| `tools/record_final_demo.gd` | Joga o final sozinho para gravar vídeo (Movie Maker do Godot) |
| `pixel-art/office/build.py` | Gera os 49 sprites do prédio (móveis, concreto, elevador, luminárias, cidade, lua, nuvens, rua) em `assets/sprites/dc_office/office/` |
| `tools/extract_dc_office.py` | Extrai do `res.pak` do Dead Cells os NPCs, efeitos, interface, pôsteres e fontes usados |
| `tools/capture_rooms.gd` | Salva capturas das salas para conferir o visual |
| `tools/measure_fps.gd` | Mede o FPS de cada sala |

---

## Como mudar o escritório

- **Mover ou trocar móveis:** edite a lista `"decor"` da sala em `scripts/world/dc_layouts.gd`
  (`"o"` = nome do sprite, `"x"`/`"y"` = posição, `"z"` = `back`/`mid`/`front`, `"f"` = espelhar).
- **Redesenhar um móvel:** edite a função dele em `pixel-art/office/build.py` e rode
  `python3 pixel-art/office/build.py`. A prévia sai em `pixel-art/office/preview.png`.
- **Regerar os assets do Dead Cells:** `python3 tools/extract_dc_office.py` (precisa do
  `res.pak` do jogo no caminho configurado em `tools/extract_and_reskin.py`).
- **Novo andar (nova fase):** acrescente uma sala em `data/onboarding_config.json` com `andar`,
  `andar_nome`, `fase`, `elevador_x`, `missoes` (objetivos da fase) e `libera` (missão que
  destrava o andar de cima), e a planta dela em `scripts/world/dc_layouts.gd` com o mesmo `id`.
- **História, NPCs e falas:** `data/onboarding_config.json` (`F5` recarrega com o jogo aberto).
  Cada NPC usa uma animação do Dead Cells em `"sprite"` (ex.: `npc_tailor`, `npc_gamer`).

## Como editar o personagem principal

A única skin jogável é `estagiario` (assets/sprites/skins/estagiario, com `anim.json` dizendo fps,
quadros e o ponto da gravata em cada quadro). Para mudar cores, o tamanho da cabeça
(`HEAD_SCALE`) ou as animações (`ANIMS`), edite `tools/build_intern_skin.py` e rode
`python3 tools/build_intern_skin.py`. A gravata com física fica em `scripts/player.gd`
(`TIE_SEGS`, `TIE_GRAVITY`, `TIE_DRAG`).

1. `python3 tools/trocar_personagem.py --camisa "#dbe9f6" --calca "#1d2432" --cabeca "#f4c29f"`
   recolore o personagem; `--imagem seu_personagem.png` importa uma folha própria.
2. Física, velocidade e pulo ficam no bloco `"player"` de `data/onboarding_config.json`.

Os sprites antigos da versão anterior foram guardados em `_arquivo_the_office/` (o Godot
ignora essa pasta).
