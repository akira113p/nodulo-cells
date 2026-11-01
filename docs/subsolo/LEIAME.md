# Subsolo — Data Center (fase 7)

O Data Center virou um percurso misto de sete áreas, com puzzles de energia, uma fuga de incêndio e desabamento, câmera
guiada, cenas curtas, VFX refeitos com assets extraídos pelo REA e um final em que os personagens principais dos jogos
extraídos prestam respeito ao estagiário. Design: `docs/superpowers/specs/2026-10-31-subsolo-data-center-design.md`;
plano: `docs/superpowers/plans/2026-10-31-subsolo-data-center.md`. Vídeo do percurso: `docs/subsolo/captures/subsolo.webm`.

## Mapa (`data/subsolo_mapa.json`)

| # | Área | Tamanho | O que acontece |
|---|------|---------|----------------|
| 1 | `antecamara` | 1800 × 720 | apagão da chegada; luz de emergência até a porta de serviço |
| 2 | `corredor_racks` | 3200 × 720 | racks em curto, faíscas, o Mestre Forja avisa; plataformas e checkpoints |
| 3 | `poco_a` | 1280 × 2000 | poço vertical; plataformas que desabam por tempo; a queda leva ao hub |
| 4 | `hub` | 3200 × 720 | três alas de energia; religar as três abre a porta e **começa a fuga** (uma só vez) |
| 5 | `fuga` | 3600 × 720 | parede de fogo atrás, explosões avisadas, plataformas que caem; reinicia no checkpoint |
| 6 | `poco_b` | 2400 × 1600 | subida pelas plataformas e pela ponte até o corredor do Núcleo |
| 7 | `final` | 3360 × 720 | o corredor de honra, a antessala, a despedida (`DcSacrificio`, fase `corredor`) |

Cada área tem geometria própria (plataformas em `game.active_platforms`, `ground_y` e altura de mundo próprios); a câmera
vem de `DcSacrificio.camera_para(...)` e o `game.gd` só limita o Y pela altura da área (gancho em `ganchos_game.patch`).

## Puzzles do hub

- **Energia:** apertar os três disjuntores na sequência certa (`[2, 0, 1]`); errar volta ao início.
- **Resfriamento:** abrir exatamente as válvulas `[0, 2, 3]`; uma a mais desfaz.
- **Backups:** levar cada um dos 3 módulos à sua baia.
- Qualquer ordem. Tecla **E** interage; longe de qualquer objeto o **E** segue para o jogo.

## Fuga, câmera e cenas

A fuga é o modelo puro `SubsoloFuga` (fogo, 7 explosões com aviso de 1 s, desabamentos). As cenas curtas (`entrada`,
`queda_poco`, `revelacao_hub`, `explosao`, `porta_nucleo`) são planos de câmera em `data/subsolo_planos.json`, tocados por
`SubsoloDiretor`; **Esc** pula a cena. Faíscas, curtos, fogo, fumaça, explosões e luz de emergência vêm do catálogo
`assets/rea/subsolo` (Dead Cells), no máximo 3 flashes por segundo e "Reduzir efeitos" corta o flash e metade das faíscas.

## A homenagem

`SubsoloHomenagem` (`scripts/subsolo/subsolo_homenagem.gd`) põe em silêncio o elenco extraído: Dead Cells (5), Super
Smash Flash 2 (8), GTA San Andreas (4), Minecraft (Steve) e ULTRAKILL (4), cada um com o gesto do seu jogo (taunt do SSF2,
`IDLE_tired` do `ped.ifp` do GTA, a parada do Animator no ULTRAKILL). Modos:

- `corredor`: dois lados do corredor de honra (x 900–1700), aparecendo à frente dele; cada um faz o gesto uma vez quando
  ele passa a ±120 px; a câmera abre e vai um pouco à frente.
- `despedida`: do lado de fora da porta (x 1880–2240), voltados para ele; respondem ao "Obrigado" do Buddy.
- `epilogo`: atrás dos NPCs do epílogo, olhando a porta, com o estagiário oculto.
- **Regra:** nada passa de `DOOR_X - 60`. Dentro da câmara do Núcleo só existe o estagiário.

Os modelos 3D do ULTRAKILL e do GTA entram na 2D como tiras renderizadas do próprio `.glb` (`tools/subsolo/baker_billboards.gd`
→ `assets/rea/subsolo_elenco3d`, com proveniência e evidências do REA). Na cena 3D (`SubsoloCena3D`) os mesmos personagens
voltam a ser modelos 3D e sprites billboard nos mesmos lugares da despedida; o gancho no `efetivado_cutscene.gd` e o recuo de
câmera do plano `_s03` estão em `docs/subsolo/ganchos_efetivado.patch` (aplicar com `git apply`).

## Referências espalhadas (`data/subsolo_referencias.json`)

`SubsoloReferencias` põe 2 a 4 referências por área, misturando os universos (cada área tem pelo menos 3): props (TNT, diamante e
pedra do Minecraft; caixa, tanque, Bob-omb e espada do Smash), mensagens de chão do Dark Souls ("Tente: salto de fé"),
terminais do Minecraft/TLauncher, aparições curtas (Kirby, V2, CJ, O Decapitado, Gabriel: surgem, fazem o gesto e somem) e sons
(Smash "GO!" na fuga, eletricidade do ULTRAKILL). A morte mostra "VOCÊ MORREU". Só assets do REA; Dark Souls é só texto.
Para acrescentar uma, basta uma linha no JSON (o teste confere asset, área, plataforma e a regra da porta do Núcleo).
Fotos: `tools/subsolo/fotos_referencias.gd`.

## Colisão das realidades (rodada 2)

- **Chuva de universos** (`SubsoloChuva`, `data/subsolo_chuva.json`): rachaduras no teto de cada área cospem blocos do Minecraft
  (que racham e quebram, TNT explode), itens do Smash (Bob-omb explode, cogumelo, estrela, Pokébola, casco, tomate) e o táxi do GTA
  (explode ao cair); de tempos em tempos a gravidade vira e tudo sobe. Itens extraídos pelo REA em `assets/rea/subsolo_itens`.
- **Portal do End 2D** no hub: 12 blocos de moldura com os olhos de Ender entrando um a um, superfície estrelada e coluna de
  luz; o Steve sai andando, para e acena. **Herobrine**: o Steve com os olhos brancos (`tools/subsolo/extrair_minecraft_portal.py`),
  aparece parado de longe e some quando se chega perto; olhos brancos no escuro dos racks. **Creeper** que incha e explode.
- **Sonic** cruza a fuga correndo; **Smash Ball** flutua no poço B e estoura ao toque.
- **Discussão do sacrifício**: no corredor de honra cada lutador do Smash fala a sua frase (balão + voz real do SSF2, extraída por
  `tools/subsolo/extrair_vozes.py` em `assets/rea/subsolo_vozes`, e `data/subsolo_discussao.json`) e alguns respondem (Mario/Luigi, Fox/Falco).
- Elenco: sem Dead Cells (nem Ryder e V1, que pareciam repetidos); com Sonic, Fox, Falco, Bowser e Luigi. Alturas de palco novas
  (o estagiário tem ~105 px).

## Rodada 3

- **Minecraft:** o Herobrine reaparece sempre mais longe (até 3 vezes) com uma frase de terminal diferente e o som de caverna do
  jogo; blocos somem do cenário depois que o estagiário se afasta; pirâmide de arenito com lava no fundo do poço A; Enderman que
  se teletransporta e some quando olham para ele; mais Creepers, avisados pelo chiado do jogo; o portal do End toca os sons dele
  (olhos de Ender, ativação, passos, sino). Sons do Minecraft instalado em `assets/rea/subsolo_minecraft/sons`.
- **Cinema:** a invasão da antecâmara (um universo por vez rasga o teto, letterbox); fenda que mostra o End por 2 s na fuga;
  letterbox e câmera lenta quando o Steve acena; um stinger do universo dono de cada área (`data/subsolo_stingers.json`).
- **Colisão:** mini-evento de mundo (o piso vira grama ou pedra do End por 10 s), Pokébola que solta um Pokémon, casco que desliza e
  ricocheteia, bumpers do Smash no hub (empurram, sem dano), alavanca do hub que inverte a gravidade por 6 s, e o Núcleo cospe
  blocos e itens para fora da porta enquanto carrega.
- **Vozes:** Gabriel, Minos Prime e a voz robótica do V2 (ULTRAKILL, `tools/subsolo/extrair_vozes_ultrakill.py`) e os grunhidos do
  banco PAIN_A do GTA SA para CJ, Sweet e Big Smoke (`tools/subsolo/extrair_vozes_gta.py`). O GTA não tem as frases das falas no
  pacote, então o balão traz o texto e o áudio é o grunhido real.
- Fotos: `tools/subsolo/fotos_colisao2.gd`.

## Rodada 4

- **Itens interativos:** a chuva virou jogo. TNT, Bob-omb, etiqueta e bomba inteligente explodem e machucam (com sombra vermelha de aviso
  no chão); bigorna, blocos e táxi machucam ao cair em cima; casco desliza e machuca ao encostar; tomate, coração, maçã dourada,
  diamante e afins curam; a estrela dá 6 s de invulnerabilidade (escudo elétrico); caixa e cápsula quebram e soltam outro item; Pokébola
  solta um Pokémon. A barra do HUD é a vida do Subsolo (`docs/subsolo/ganchos_overlay.patch`); a 0 volta ao checkpoint.
- **Efeitos de verdade:** rasgos animados (vórtice, anel e poeira de estrelas), explosões, impactos e escudo vêm de folhas de pixel CC0
  do OpenGameArt (`assets/externos/oga_cc0`, licenças em `assets/externos/LICENCAS.md`).
- **Faixa de mundo:** o mundo que invade (Minecraft ou End) ocupa uma faixa do cenário com fronteira tremendo, sem cobrir o estagiário.
- **Dark Souls:** duas criaturas extraídas do jogo ficam na penumbra, respirando (ver `PENDENCIAS.md`).

## Atalhos de teste

```bash
tools/glitch/rodar_testes.sh subsolo          # os testes do Subsolo
tools/glitch/rodar_testes.sh sacrificio       # o final inteiro
python3 -m unittest discover -s tests -p "test_*.py"   # proveniência do REA e arquivos
```

No jogo (console/teste): `game.sacrificio.start_from_datacenter(x)` começa no corredor final; `sacrificio.subsolo.entrar("hub")`
vai a qualquer área; `sacrificio._start_farewell()` pula para a despedida. Fotos: `tools/subsolo/fotos_areas.gd`,
`fotos_homenagem.gd`, `fotos_cena3d.gd`; vídeo: `tools/subsolo/capturar_subsolo.gd`.

## Tempo

`tests/test_subsolo_fluxo.gd` joga o percurso inteiro por API e soma só o inevitável (andar, quedas, cenas curtas, hub ~90 s
estimados, despedida, cena 3D de 146 s e epílogo): **6,2 min**. Com tentativas e exploração na primeira jogada (estimativa ~1,5×)
fica perto de **9 min**, dentro da meta de 8 a 12 min. A estimativa de jogadores reais ainda não foi medida.

## O que não está aqui

Ver `PENDENCIAS.md` (Dark Souls, V1 sem paleta, ganchos fora do commit).
