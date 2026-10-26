# THE OFFICE CELLS — Base Editável (GAME ON: Modo História)

Base de jogo 2D completa criada a partir da **engenharia reversa de *Dead Cells* via REA** (`res.pak`, `data.cdb` e `beheaded.atlas`) combinada com o cenário e história de ***The Office* (Dunder Mifflin)** para o desafio **GAME ON — Modo História: Onboarding de Estagiários**.

---

## Como Rodar o Jogo Agora

- **Rodar no Godot 4.7:**
  ```bash
  ./jogar.sh
  ```
- **Abrir no Editor Visual do Godot 4.7:**
  ```bash
  ./editar_godot.sh
  ```
- **Rodar no Navegador (com Painel de Upload Ao Vivo de Sprites):**
  ```bash
  ./jogar_web.sh
  # Abra http://localhost:8095/web/index.html
  ```

---

## Como Editar o Personagem Principal (3 Formas Fáceis)

1. **Soltando seus próprios PNGs na pasta de override (sem tocar em código):**
   - Coloque qualquer `idle_strip.png`, `run_strip.png`, `jump_strip.png`, `roll_strip.png` em:
     `assets/custom_override/player/`
   - Ou substitua diretamente os arquivos em `assets/sprites/player/`.
   - Pressione **`[F5]`** com o jogo aberto e ele recarrega o personagem na hora!
   - Pressione **`[T]`** dentro do jogo para alternar entre a skin **Estagiário The Office**, a skin **Original do Beheaded (Dead Cells)** e a sua skin **Custom**.

2. **Usando o script automático `tools/trocar_personagem.py`:**
   ```bash
   # Recolorir o personagem extraído do Dead Cells com novas cores de camisa/calça/cabeça:
   python3 tools/trocar_personagem.py --camisa "#dbe9f6" --calca "#1d2432" --cabeca "#f4c29f"

   # Ou importar uma imagem/spritesheet PNG sua para todas as animações:
   python3 tools/trocar_personagem.py --imagem /caminho/para/seu_personagem.png
   ```

3. **Ajustando física, velocidade, pulo duplo e gravata Verlet:**
   - Edite o bloco `"player"` em `data/onboarding_config.json` e pressione **`[F5]`**.

---

## Como Mudar o Cenário Visual de *The Office*

Todas as peças do cenário da Dunder Mifflin são PNGs independentes em `assets/sprites/office/` (ou coloque substitutos com o mesmo nome em `assets/custom_override/cenario/`):

| Arquivo em `assets/sprites/office/` | O que ele representa no cenário |
| :--- | :--- |
| `wall_background.png` | Parede repetível do escritório (persianas, luz fluorescente, divisórias) |
| `desk_platform.png` | Mesa de escritório com computador (plataforma atravessável) |
| `filing_cabinet.png` | Armário de arquivos alto (plataforma alta) |
| `watercooler.png` | Bebedouro clássico de fofoca/checkpoint |
| `dunder_mifflin_sign.png` | Placa da Dunder Mifflin Paper Company |
| `office_door.png` | Porta de transição entre Recepção, Bullpen e Sala do Michael |
| `jelly_stapler.png` | Grampeador na Gelatina (pegadinha do Jim no Dwight) |
| `worlds_best_boss_mug.png` | Caneca "World's Best Boss" (ativa o *Speed Combo* do Dead Cells) |

---

## Como Editar a História, Salas, NPCs e Quiz do Onboarding

Abra `data/onboarding_config.json` e edite:
- `"missoes_onboarding"`: os objetivos que aparecem no checklist do canto superior direito.
- `"salas"`: posição das mesas/arquivos, diálogos da **Pam Beesly**, **Jim Halpert**, **Dwight Schrute** e o Quiz Final do **Michael Scott**!
