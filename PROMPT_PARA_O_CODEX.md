# Prompt Completo para o Codex — Gerar/Refazer a Arte dos Personagens no Estilo *The Office* com Movimento 100% *Dead Cells*

Copie e cole o bloco abaixo diretamente no **Codex** (já deixei a skill `reverse-engineer-anything`, a skill `dead-cells-office-art` e o servidor MCP `rea` configurados no seu `~/.codex`!):

---

```markdown
Use as skills `$reverse-engineer-anything` e `$dead-cells-office-art` para refazer a arte dos personagens (Player e NPCs) do projeto Godot 4.7 em `/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells`, transformando o visual deles em personagens reconhecíveis da série **The Office (Dunder Mifflin)**, mas mantendo **100% da física, poses, quadros, antecipação e fluidez de movimento originais do Dead Cells**.

### 1. Contexto e Arquivos Base Extraídos via REA
- Jogo fonte: `/home/samuel/Downloads/Dead.Cells.Gamdie.com/Dead Cells/res.pak` e ferramentas em `/home/samuel/Downloads/Dead.Cells.Gamdie.com/Dead Cells/ModTools/` (`AtlasTool.exe`, `CDBTool.exe`).
- Script atual de extração/construção via REA: `/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/tools/rebuild_all_with_rea.py`.
- Controlador de física e animação do Player: `/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/scripts/player.gd`.
- Renderizador de cenário, NPCs e UI: `/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/scripts/game.gd`.

### 2. Regra Absoluta: Movimento 100% Conciso e Fiel ao Dead Cells (Rotoscopia sobre o Atlas Original)
NÃO crie animações procedurais do zero nem altere o tamanho dos quadros ou a posição dos pés. Você deve usar **Rotoscopia Pixel-Art + Mapeamento de Paleta LUT (`256x4` `*_s.png`)** em cima dos quadros reais extraídos do `res.pak`:
1. **Para o Personagem Principal (`assets/sprites/skins/`):**
   - Cada quadro mede exatamente **`150x150` pixels RGBA**, e a **sola dos pés deve ficar exatamente em `y = 76` (centro horizontal `x = 75`)** em todos os quadros:
     - `idle_strip.png`: 16 frames (`2400x150`)
     - `walk_strip.png`: 16 frames (`2400x150`)
     - `run_strip.png`: 16 frames (`2400x150`)
     - `jump_strip.png`: 6 frames (`900x150`)
     - `fall_strip.png`: 5 frames (`750x150`)
     - `land_strip.png`: 2 frames (`300x150`)
     - `roll_strip.png`: 15 frames (`2250x150`)
   - Use os quadros reais de `beheadedRichterROB`, `beheadedBanker`, `beheadedHotlineMiami` e `beheadedAlucardSkin` como esqueleto/silhueta quadro a quadro e transforme as roupas e cabeças em **trajes corporativos de The Office**:
     - `office_intern`: Estagiário / Jim Halpert (camisa social branca com colarinho nítido, mangas dobradas, gravata bordô/vermelha, calça social cinza-chumbo, sapatos sociais pretos, cabelo castanho humano estilo Jim e crachá azul da Dunder Mifflin no peito).
     - `banker_suit`: Michael Scott Executivo (terno azul-marinho escuro, camisa branca, gravata azul-clara, cabelo penteado para trás).
     - `casual_jacket`: Darryl / Ryan Casual Corporativo (jaqueta/blazer moderno sobre camisa e gravata).
     - `alucard_exec`: Dwight Schrute Jogável (camisa amarelo-mostarda `#d8a638`, gravata marrom, calça marrom-oliva, cabelo repartido ao meio e óculos metálicos retangulares acompanhando a cabeça em cada um dos quadros de `idle`, `walk`, `run`, `jump`, `fall`, `land`, `roll`).

2. **Para os 6 NPCs do Escritório (`assets/sprites/npcs/*_idle_strip.png`):**
   - Cada quadro mede exatamente **`140x140` pixels RGBA**, com **a sola dos pés exatamente em `y = 134` (`x = 70`)**:
     - `pam_idle_strip.png` (6 frames = `840x140`, base `knight.atlas` -> `npcKnightFlipIdleTalk_`): Reidrate/repinte a cavaleira do início do Dead Cells como **Pam Beesly** (cardigã rosa-suave sobre blusa branca, saia social cinza, cabelo ruivo-mel sem elmo, mantendo 100% da animação fluida dela conversando).
     - `erin_idle_strip.png` (16 frames = `2240x140`, base `barber.atlas` -> `TailorDaughter_Headphones_`): Estilize como **Erin Hannon** na recepção (roupa social colorida e headset de telefonista da Dunder Mifflin).
     - `jim_idle_strip.png` (16 frames = `2240x140`, base `richter.atlas` -> `npcRichter`): Estilize como **Jim Halpert** (camisa social branca/azul-clara, gravata escura, calça social, sem faixa na testa, cabelo castanho do Jim).
     - `dwight_idle_strip.png` (12 frames = `1680x140`, base `taylor.atlas` -> `taylorIdle`): Estilize como **Dwight Schrute** (camisa amarelo-mostarda, gravata marrom, óculos retangulares nítidos e cabelo repartido).
     - `oscar_idle_strip.png` (5 frames = `700x140`, base `scribe.atlas` -> `npcScribeIdle_`): Estilize como **Oscar Martinez** na mesa de contabilidade cercado de relatórios financeiros da Dunder Mifflin.
     - `michael_idle_strip.png` (16 frames = `2240x140`, base `alucard.atlas` -> `alucardIdle`): Estilize como **Michael Scott** (terno executivo azul-marinho bem cortado, camisa branca, gravata, cabelo curto escuro do Michael e crachá de Gerente Regional).

### 3. Verificação Visual e Teste no Godot
1. Inspecione visualmente as tiras geradas (`.png`) para garantir que não há pixels soltos, cabeças cortadas nem pés flutuando fora de `y = 76` (player) ou `y = 134` (NPCs).
2. Rode o teste headless para validar que não há erros:
   `"/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64" --headless --path /home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells --quit`
```
