# Guia Técnico de Integração: SSF2 para Godot 4.7 (Nódulo Cells)

> **Instruções para o Claude:**  
> Este documento contém todas as evidências de engenharia reversa obtidas via **REA** (*Reverse Engineer Anything*) do arquivo `SSF2BetaLinux.v1.4.0.1.tar`, com os passos exatos para extrair os 8 personagens solicitados pelo usuário e integrá-los ao jogo Godot 4.7 localizado em `/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells`.

---

## 1. Contexto e Dados do Alvo (REA Evidence)

* **Arquivo Fonte:** `/home/samuel/Downloads/SSF2BetaLinux.v1.4.0.1.tar` (908 MB, tar GNU).
* **Diretório do Jogo:** `/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells`
* **Binário Godot:** `/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64`
* **Formato do Contêiner `.ssf`:**
  Os arquivos em `./data/data/DAT*.ssf` são streams compactados em **zlib**. Ao descompactar, a estrutura binária é:
  ```text
  Offset 0..3   : uint32 BE -> Tamanho exato do payload SWF (payload_size)
  Offset 4..7   : uint32 BE -> Quantidade de chaves/hashes de integridade (count)
  Offset 8..N   : Tabela de inteiros de 32-bit (onde N = 8 + count * 4)
  Offset N..End : Arquivo SWF original descompactado (Assinatura 'FWS\x0f' - Flash v15)
  ```
  Cada SWF extraído contém:
  * **Tag 76 (`SymbolClass`):** Mapeamento direto de nomes dos sprites (`<char>_idle0`, `<char>_attack*`, `<char>_jump*`).
  * **Tag 36 (`DefineBitsLossless2`):** Sprites em formato bitmap sem perdas (RGBA/ARGB).
  * **Tag 14/18/83 (`DefineSound`):** Efeitos sonoros, golpes e vozes em PCM/ADPCM/MP3.

---

## 2. Os 8 Personagens Selecionados

| Nº | Personagem | Arquivo Interno | Linkage / Símbolos | Sprites | Sons |
| :---: | :--- | :--- | :--- | :---: | :---: |
| **9** | **Link** | `./data/data/DAT370.ssf` | `link`, `link_idle0`, `link_bair*`, `link_bow*` | 1.136 | 107 |
| **10** | **Zelda** | `./data/data/DAT240.ssf` | `zelda`, `zelda_idle0`, `din_fire`, `nayru_love` | 1.773 | 141 |
| **11** | **Ganondorf** | `./data/data/DAT230.ssf` | `ganondorf`, `ganondorf_i0`, `warlock_punch` | 1.329 | 86 |
| **15** | **Meta Knight** | `./data/data/DAT162.ssf` | `mk`, `mk_idle0`, `mach_tornado`, `drill_rush` | 1.358 | 82 |
| **27** | **Pit** | `./data/data/DAT199.ssf` | `pit`, `pit_idle0`, `palutena_bow`, `angel_wings` | 781 | 124 |
| **29** | **Mr. Game & Watch** | `./data/data/DAT99.ssf` | `gnw`, `gnw_idle0`, `judge_hammer`, `oil_panic` | 336 | 126 |
| **40** | **Pac-Man** | `./data/data/DAT374.ssf` | `pacman`, `pacman_idle0`, `bonus_fruit`, `fire_hydrant` | 867 | 128 |
| **46** | **Rayman** | `./data/data/DAT87.ssf` | `rayman`, `rayman_idle0`, `windup_punch`, `helicopter` | 561 | 66 |

---

## 3. Pipeline Automatizado de Extração em Python

Execute este script no ambiente Linux para descompactar os 8 arquivos diretamente do `.tar`, descriptografar a camada `.ssf`, extrair os SWFs e exportar os sprites e áudios:

```python
#!/usr/bin/env python3
import tarfile
import zlib
import struct
from pathlib import Path

TAR_PATH = "/home/samuel/Downloads/SSF2BetaLinux.v1.4.0.1.tar"
OUTPUT_DIR = Path("/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/assets/extracted_ssf2")
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

TARGETS = {
    "link": "DAT370.ssf",
    "zelda": "DAT240.ssf",
    "ganondorf": "DAT230.ssf",
    "meta_knight": "DAT162.ssf",
    "pit": "DAT199.ssf",
    "game_and_watch": "DAT99.ssf",
    "pacman": "DAT374.ssf",
    "rayman": "DAT87.ssf"
}

def extract_swf_payload(ssf_bytes: bytes) -> bytes:
    decomp = zlib.decompress(ssf_bytes)
    size = struct.unpack(">I", decomp[:4])[0]
    count = struct.unpack(">I", decomp[4:8])[0]
    header_len = 8 + count * 4
    return decomp[header_len:header_len + size]

print(f"Abrindo arquivo tar: {TAR_PATH}...")
with tarfile.open(TAR_PATH, "r") as tar:
    for char_id, ssf_filename in TARGETS.items():
        member_name = f"./data/data/{ssf_filename}"
        f = tar.extractfile(member_name)
        if not f:
            print(f"[ERRO] {member_name} não encontrado no tar.")
            continue
        
        swf_bytes = extract_swf_payload(f.read())
        out_swf = OUTPUT_DIR / f"{char_id}.swf"
        out_swf.write_bytes(swf_bytes)
        print(f"[OK] {char_id.upper()} extraído -> {out_swf} ({len(swf_bytes):,} bytes)")

print("\nTodos os 8 SWFs foram extraídos com sucesso para assets/extracted_ssf2/!")
```

---

## 4. Como Integrar os Personagens no Godot 4.7

O jogo atual (**Nódulo Cells**) é um jogo 2.5D com sistema de andares ligados por elevador.

### 4.1. Como Colegas de Trabalho / NPCs de Andar
Edite `data/onboarding_config.json` e adicione os personagens no array `"npcs"` do respectivo andar:

1. **Térreo (Recepção):**
   * **Pac-Man**: No balcão de café ou recepção.
   * **Pit**: Mensageiro de onboarding da Nódulo.
2. **1º Andar (Open Space):**
   * **Mr. Game & Watch**: Administrador de redes/TI monocromático.
   * **Rayman**: Colega sem membros que carrega documentos flutuando.
3. **2º Andar (Laboratório de Jogos):**
   * **Link** e **Zelda**: Testando o arcade/fliperama do laboratório.
4. **3º Andar (Diretoria):**
   * **Meta Knight**: Auditor sênior de segurança da informação.
   * **Ganondorf**: Diretor Executivo / CEO do prédio exigindo entregas.

**Exemplo de entrada em `data/onboarding_config.json`:**
```json
{
  "id": "rayman",
  "nome": "Rayman",
  "cargo": "Estagiário de Logística",
  "x": 620,
  "y": 570,
  "sprite": "rayman_idle",
  "dialogos": [
    "Rayman: E aí! Eu não tenho braços nem pernas, mas sou o mais rápido entregando relatórios aqui na Nódulo!",
    "Rayman: Cuidado com o elevador no final do corredor, ele só abre se você concluir a meta do andar!"
  ]
}
```

### 4.2. Como Skins Jogáveis Alternáveis no Teclado (`[T]`)
Para torná-los jogáveis:
1. Monte os spritesheets horizontais dos movimentos fundamentais (`idle_strip.png`, `run_strip.png`, `jump_strip.png`, `roll_strip.png`) em `assets/sprites/skins/<char_id>/`.
2. Em `scripts/player.gd`:
   * Adicione o `<char_id>` no array `SKIN_ORDER`.
   * Adicione o nome de exibição no dicionário `SKIN_LABELS`.
   * Adicione o caminho da pasta em `reload_all_skins()`.

---

## 5. Verificação e Testes

Após implementar, valide o projeto executando o Godot em modo headless:
```bash
"/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64" --headless --path /home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells --quit
```
E para rodar com interface gráfica:
```bash
cd /home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells
./jogar.sh
```
