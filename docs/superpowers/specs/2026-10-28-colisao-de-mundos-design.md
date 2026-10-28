# Colisão de mundos — corrupção da Diretoria, lutas SSF2 e o epílogo do multiverso

## Intenção

Nódulo Cells é "um multiverso em um escritório": a base é o *Dead Cells* e outros jogos já
atravessam o prédio (NPCs do *Super Smash Flash 2*, o CJ do *GTA San Andreas*, a batalha
estilo Pokémon, a abertura do *Homem-Aranha 2*, o final de *Loki*). As falas prometem que
"cada andar é um jogo diferente", mas na tela isso ainda não aparece.

O ponto em que a história diz que o mundo quebra — o alarme na Diretoria, quando o
Colecionador anuncia que o banco de dados central "está se corrompendo" — hoje é só uma
borda vermelha com os personagens parados (vídeo do final, 0:02–0:22). Este design faz a
corrupção aparecer, coloca duas lutas educativas do onboarding na linguagem do SSF2 logo
em seguida e fecha o arco com todos os personagens de todos os jogos reunidos no epílogo.

Regra que vale para tudo: **nada de outro jogo é desenhado à mão**. Tudo vem de arquivos
reais dos jogos instalados no notebook, extraídos ou analisados pelo REA, ou de arquivos
que o projeto já extraiu antes. Formatos que o REA não decodifica (SWF/AVM2, TXD, áudio
Nellymoser) passam pelo REA para identidade, bytes e strings, e pelas ferramentas do
projeto (`tools/ssf2/*.py`, `tools/extract_gta_fx.py`) para decodificar — e isso fica dito
nos documentos de evidência.

## O que o Samuel decidiu (2026-10-28)

1. **Itens de outros jogos na corrupção: em escalada, com ênfase em cair pelas rachaduras.**
   Primeiro objetos do escritório piscam e viram itens de outros jogos por um instante;
   depois itens caem pelas rachaduras e ficam espalhados; no fim algumas trocas ficam de vez.
2. **Rachaduras de mundo** mostrando mundos reais, extraídos pelo REA — nada inventado.
3. **Duas lutas educativas em sequência: Meta Knight e depois Ganondorf.**
4. **Estilo de luta:** usar o REA para entender como os ataques do SSF2 funcionam e criar,
   a partir disso, um estilo de luta para o estagiário.
5. **Arena: a própria Diretoria, normal (sem a corrupção), mas, durante a luta, tudo na
   linguagem do SSF2** — mundo, combate, letras, números, cálculos e sons "têm que ser os dele".
6. **Epílogo: todos os personagens de todos os jogos reunidos** diante da porta do Núcleo
   (só no epílogo; o corredor do Data Center não muda).
7. **Fontes:** jogos do notebook via REA. O MetaHealth (projeto VR do Samuel) fica de fora e
   não é tocado. Undertale só se for instalado pela Steam.

## O que o REA já comprovou

| Fonte | O que foi provado | Evidência (`docs/rea/`) |
|---|---|---|
| SSF2 — motor `data/run` (3,9 MB, SWF v15) | As fórmulas de combate em `com.mcleodgaming.ssf2.util:Utils` e os nomes dos parâmetros (bytes lidos no Ghidra 12.1.4) | `ssf2_motor_evidence.json` — `ev_868571ed…` (read_bytes), `ev_6f5ab6db…` (strings) |
| SSF2 — Meta Knight / Ganondorf | `attackBox*`, `mk_tornado1`, `mk_sspec*`, `getOwnStats`, `getAttackStats`, `ganondorf_sspec_*`, `GanondorfExt` | `ssf2_meta_knight_evidence`, `ssf2_ganondorf_evidence` |
| Minecraft 26.3 (jar) | 32.879 arquivos inventariados e extraídos, hashes conferidos; peles, panorama, itens; geometria via bytecode | `minecraft_26.3_evidence.json.gz`, `assets/rea/minecraft/REA_PROVENIENCIA.json` |
| Dead Cells (zip 2 GB) | 141 arquivos inventariados | `deadcells_zip_evidence.json` |

Fórmulas do SSF2 (desmontadas de `Utils.as`, conferidas com os nomes que o REA leu):

- **Recuo** `calculateKnockback(power, kb, wdsk, attackdamage, victimdamage, weight, charging, damageRatio, attackRatio)`
  com `VictimKBMult = 1` e `attackdamage` limitado a 999:
  - normal: `(((victimdamage + attackdamage)·0,1 + attackdamage·(victimdamage + attackdamage)·0,05) · VictimKBMult · 1,4 · 200/(weight + 100) + 18) · power·0,01 + kb`
  - peso-fixo (`wdsk ≠ 0`): `((wdsk·10·0,05 + 1) · VictimKBMult · 1,4 · 200/(weight + 100) + 18) · power·0,01 + kb`
  - depois `× 1,2` se `charging`, `× damageRatio`, `× attackRatio`.
- **Hitstun** `calculateHitStun(hitStun, kb, electric, c_cancelled)`: se `hitStun ≥ 0` vale ele;
  senão `ceil(cc · floor(e · (kb/3 + 3))/2 · (−hitStun) + 0,5)`, com `e = 1,5` se elétrico e
  `cc = 2/3` se agachado-cancelado.
- **Hitlag** `calculateHitlag(damage, …)`: `floor(damage · 0,4 · FRAMERATE/60)`.
- **Velocidade de lançamento** `calculateVelocity(kb) = kb · 0,03 · VELOCITY_SCALE`.
- **Estrutura de um golpe** (`AttackDamage`): Damage, Direction (ângulo), Power (crescimento),
  KBConstant (recuo base), WeightKB, HitStun, HitLag, ShieldDamage, Priority, StaleMultiplier,
  efeitos (Burn, Shock, Freeze, Stun…), CamShake, EffectID/EffectSound.

Recursos do SSF2 mapeados pelo manifesto do motor (a extrair com o mesmo caminho):
sons `audio` → `DAT141`, efeitos de impacto `effects` → `DAT75`, itens `items` → `DAT231`,
Pokémon das pokébolas `pokemon` → `DAT148`, assistentes `assists` → `DAT258`,
fundos de menu `menu_backgrounds` → `DAT366`, `misc` → `DAT67`.

## Objetivos

- A corrupção é **vista**, não só falada, na Diretoria, em três etapas no ritmo das falas do
  Colecionador.
- Duas lutas jogáveis, curtas e legíveis, que ensinam algo concreto do onboarding.
- Durante as lutas, a Diretoria fala a língua do SSF2 de verdade: fórmulas, números, fontes,
  sons e efeitos vindos do jogo.
- Epílogo com o elenco inteiro do multiverso.
- Cada asset de outro jogo tem caminho de evidência em `docs/rea/` e entrada em `CREDITOS.md`.

## Não objetivos

- MetaHealth (não entra, não é lido de novo).
- Undertale enquanto não estiver instalado.
- Mudar a abertura, a coreografia do cameo do CJ, a antessala/3D do final ou o corredor do
  Data Center (o CJ só troca de roupa — Parte 4).
- Mudar o estagiário: ele continua exatamente como está (nem as skins de [T] mudam).
- Combate no resto do prédio: as lutas existem só nesta parte da história.

## Antiobjetivos (falharia mesmo funcionando)

- Qualquer sprite, fundo, item, som ou fonte de outro jogo feito à mão.
- A luta perder a cara do SSF2 (virar Dead Cells com números) ou o SSF2 vazar para fora dela.
- Luta "de enfeite": o jogador termina sem ter visto a lição.
- A corrupção esconder as falas (o texto do Colecionador tem que continuar legível).
- Queda de FPS no notebook (Intel UHD 620): ler a tela (`hint_screen_texture`) só em
  rajadas curtas, como o `dc_post.gdshader` já documenta.

## A sequência

```
Desafio do Colecionador (quiz)  ──►  alarme (dc_sacrificio.start_alarm)
   1. Corrupção — etapa 1: objetos piscam/deslocam 1–3 px e viram itens de outros jogos por instantes
   2. Corrupção — etapa 2: rachaduras abrem na parede e na janela; itens caem por elas e ficam no chão
   3. Corrupção — etapa 3: trocas permanentes; contador de integridade do banco despencando
   "Eu vou." / "Então vá."
   ► Meta Knight entra: a sala "estala" e vira regra do SSF2 (corrupção some, HUD do SSF2 aparece)
   4. LUTA 1 — Meta Knight, auditoria de segurança
   5. LUTA 2 — Ganondorf, o prazo impossível
   ► a sala volta: corrupção da etapa 3 de volta, elevador libera o Subsolo ("descer")
Subsolo → antessala → despedida → 3D → EPÍLOGO com todos os personagens reunidos
```

Os pontos 1–3 se encaixam nos `_beats` existentes de `start_alarm` (1,0 s, 4,4 s, 8,6 s…).

## Parte 1 — A realidade se corrompendo

- **Etapa 1 (sutil):** decorações da Diretoria piscam, deslocam 1–3 px e por um quadro
  aparecem como item de outro jogo; duplicata fantasma rápida. Sem ler a tela.
- **Etapa 2 (crescente):** rachaduras abrem (polígono recortado, borda luminosa, fragmentos
  de pixel saindo); dentro delas, o fundo real de outro jogo com paralaxe. Itens caem pelas
  rachaduras com física simples e ficam no piso. Rajadas curtas de rasgo/scanline na tela.
- **Etapa 3 (colapso):** algumas trocas ficam (a caneca é um diamante, a planta é um bloco
  de grama), o contador de integridade cai, rajadas mais fortes — sempre sem cobrir a caixa
  de diálogo.

**Itens (todos reais):** Minecraft — diamante, esmeralda, TNT, bloco de grama (já
importados do jar pelo REA); SSF2 — itens de `DAT231`; GTA — destroços e fogo já extraídos
(`assets/sprites/gta_fx/`); Pokémon — sprites de `DAT148` do SSF2.

**Mundos nas rachaduras (todos reais):** Minecraft — panorama da tela de título (REA);
SSF2 — fundos de `DAT366` ou palco; GTA — telas de carregamento `models/txd/LOADSCS.txd`
(prova no `gta_sa.exe` via REA + decodificação pelo leitor TXD do projeto).

Os cinco fundos desenhados à mão em `assets/sprites/multiverso/mundo_*.png` e os fragmentos
desenhados (`frag_estrela/bola/alma/esfera`) são **apagados**.

## Parte 2 — As lutas na linguagem do SSF2

**Regras de combate:** as fórmulas acima, em código GDScript fiel (recuo, hitstun, hitlag,
velocidade), com os golpes descritos como registros `AttackDamage`. Os dados de Meta Knight e
Ganondorf vêm do `getAttackStats`/`getOwnStats` de cada SWF, executados com `avm2.py`
como já é feito para `Misc.getCostumeData`. Contador de dano em %, que pulsa ao apanhar
(`throbDamageCounter`).

**Apresentação do SSF2 durante a luta:** HUD de porcentagem e retratos, fontes e números do
SSF2, sons de golpe e do anunciador (`DAT141`), faíscas de impacto (`DAT75`), tremor de
câmera (`calculateCamShake`), animações dos dois chefes a partir dos SWF já extraídos. A
Diretoria fica limpa (sem corrupção) e continua sendo a Diretoria.

**O estilo do estagiário (decidido):** um kit de golpes comuns montado na mesma estrutura
`AttackDamage` e calculado pelas fórmulas do SSF2. As animações são **ataques reais do Dead
Cells**: quadros de ataque do Beheaded tirados do `res.pak` (o zip do jogo já foi inventariado
pelo REA; o PAK do Heaps é decodificado por `tools/extract_dc_office.py`) e redesenhados com a
roupa do estagiário, do mesmo jeito que `tools/build_intern_skin.py` fez a skin dele —
movimento 100% Dead Cells, números 100% SSF2. Os golpes **não** recebem nomes de boas
práticas: a lição fica nos cartões dos chefes.

**Derrota (decidido):** um cartão resume a lição do golpe que mais acertou o estagiário e a
luta recomeça daquele chefe.

**Lição:**
- *Meta Knight — auditoria de segurança.* Cada especial real dele é uma ameaça: Mach Tornado
  = spam, Drill Rush = link falso, Shuttle Loop = pedido "urgente do CEO", Dimensional Cape =
  acesso indevido. Ao levar um golpe, um cartão curto (na fonte do SSF2) diz a ameaça e a
  resposta certa.
- *Ganondorf — o prazo impossível.* O Warlock Punch é a demanda da sexta às 18h: ensina a
  negociar escopo, avisar cedo e pedir ajuda.

## Parte 3 — Epílogo do multiverso

Em `dc_sacrificio._start_epilogue`, diante da porta do Núcleo: os NPCs do Dead Cells que já
estão no prédio, os 8 do SSF2, o CJ (quadro da tira `cj_fire_panic_strip.png` já extraída),
Steve, aldeão e creeper (REA), Pokémon de `DAT148`, Claudetruel e Chatspirit (assets do
projeto). Sem diálogo novo obrigatório; organizados para não cobrir o terminal.

## Parte 4 — O terno da Nódulo em todos (menos o estagiário)

Decidido pelo Samuel: **o mesmo uniforme da firma, desenhado no traço de cada jogo, em todos
os personagens, no jogo todo** (andares, lutas e epílogo). O estagiário não muda.

**O uniforme:** paletó e calça azul-marinho, camisa branca (colarinho), gravata azul da
Nódulo e o crachá no cordão — as mesmas cores de crachá/cordão que `tools/ssf2/office_outfits.py`
já usa (`BADGE_BAND (40,110,210)`, `LANYARD (30,80,170)`).

**No traço de cada um:**

| Quem | Como o terno é feito | Base real |
|---|---|---|
| NPCs do Dead Cells (Guilhermina, Seu Moeda, Mestre Forja, Alfaiate, Escriba, Mercador, Doutora, Veterano, Lia, Gui Jr., Colecionador) | sobre os quadros originais: roupa trocada pela rampa azul-marinho no limite de cores do Dead Cells, colarinho, gravata e crachá seguidos quadro a quadro; mapa de normais acompanha | quadros do `res.pak` já extraídos |
| SSF2 — os 8 NPCs e os chefes da luta | estende `office_outfits.py`: além do colarinho/gravata/crachá que já existem, o paletó (lapelas e torso) no contorno e no sombreado do SSF2 | SWF dos personagens (REA) |
| Steve, aldeão, creeper | o terno é pintado na própria textura 64×64 nas regiões do corpo/braços/pernas e na camada externa, e os sprites são renderizados de novo | jar do Minecraft (REA) |
| CJ | troca para um terno real do guarda-roupa do GTA SA (`player.img`), mantendo animação, fogo e câmera | `player.img` do GTA SA |
| Pokémon do SSF2, Claudetruel e Chatspirit (epílogo/batalha) | gravata, colarinho e crachá ajustados à forma de cada um, no traço do sprite | `DAT148` (REA) e assets do projeto |

**Regras:** nenhum quadro, pose, tamanho, ponto do pé ou contagem de animação muda; tudo é
gerado por ferramenta (reexecutável) a partir dos arquivos reais; um teste confere dimensões e
contagens de cada animação antes e depois.

## Abordagens consideradas

| Decisão | Opções | Escolhida | Por quê |
|---|---|---|---|
| Como os itens entram | trocar no lugar · cair pelas rachaduras · em escalada | escalada + cair pelas rachaduras | escolha do Samuel ("1 e 3") |
| Lutas | só Meta Knight · só Ganondorf · os dois | os dois em sequência | escolha do Samuel |
| Estilo da luta | esquiva + decisão · por turnos · ação pura | sistema do SSF2 lido pelo REA + estilo próprio do estagiário | escolha do Samuel |
| Arena | puxado para um palco do SSF2 · Diretoria corrompida | Diretoria normal na linguagem do SSF2 | escolha do Samuel |
| Reunião | corredor · epílogo · os dois | só epílogo | escolha do Samuel |
| Terno | uniforme da Nódulo no traço de cada um · terno com a cara de cada um | uniforme no traço de cada um | escolha do Samuel |
| Quem veste | por grupo | todos, menos o estagiário | escolha do Samuel |
| Onde | jogo todo · fora das lutas · só epílogo | jogo todo | escolha do Samuel |

## Restrições técnicas

- Godot 4.7.2 (`/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64`),
  GPU Intel UHD 620: medir com `tools/measure_fps.gd`.
- Encaixar nos sistemas que existem: `dc_sacrificio.gd` (beats do alarme, epílogo),
  `dc_world.gd` (camadas de desenho e `_draw_decor`), `dc_overlay.gd` (HUD), `dc_sfx.gd`
  (sons), `player.gd` (física Dead Cells), `data/onboarding_config.json`.
- Testes headless como os existentes (`tests/test_*.gd`) e capturas com
  `tools/capture_*.gd` + revisão por vídeo (skill *watch*).

## Decisões que foram minhas (para o Samuel conferir)

1. Ordem: a corrupção acontece primeiro; quando o Meta Knight entra, a sala "estala" para as
   regras do SSF2 e fica limpa durante as duas lutas; depois a corrupção da etapa 3 volta e o
   elevador libera o Subsolo.
2. Pokémon vêm do próprio SSF2 (`DAT148`) nesta etapa; a ROM do Emerald BR Deluxe fica para
   depois.
3. A rachadura do GTA mostra as telas de carregamento reais (`LOADSCS.txd`).
4. Os fundos e fragmentos que eu desenhei à mão são apagados.
5. O epílogo usa um quadro parado de cada personagem, arrumados para não cobrir o terminal.
6. O CJ veste um terno real do guarda-roupa do GTA SA em vez de um terno desenhado.
7. Pokémon, Claudetruel e Chatspirit recebem gravata, colarinho e crachá (não um paletó
   inteiro), porque o corpo deles não tem tronco de paletó.

## O que fica para quem construir

- Mapeamento exato de quais decorações viram quais itens.
- Quais fundos reais vão em cada rachadura, desde que venham das fontes listadas.
- Regra de vitória das lutas (lançar o chefe para fora da tela, "estrela" do SSF2 ou % alvo).
- Números do kit do estagiário (dentro da estrutura `AttackDamage` e das fórmulas do SSF2).
- Se a fonte do HUD do SSF2 não estiver num `DefineFont` dos SWF, usar os glifos/quadros de
  número que estiverem nos arquivos — nunca uma fonte parecida.
