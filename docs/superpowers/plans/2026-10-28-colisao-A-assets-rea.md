# Colisão de mundos — Plano A: assets reais via REA

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Extrair dos arquivos reais dos jogos instalados todos os assets de outros jogos que a corrupção, as lutas, os ternos e o epílogo vão usar — com evidência do REA, proveniência por SHA-256 e um catálogo que o Godot carrega — e apagar o que foi desenhado à mão.

**Architecture:** Cada jogo tem uma pasta `assets/rea/<jogo>/` com os arquivos extraídos e um `REA_PROVENIENCIA.json` (fonte, SHA-256 da fonte, IDs de evidência do REA, SHA-256 de cada arquivo). O REA (MCP `rea`, Ghidra 12.1.4) prova a identidade dos arquivos-fonte e o que há neles (`open_binary` + `read_bytes`/`search_strings` + `export_evidence_bundle` em `docs/rea/`); as ferramentas do projeto decodificam os formatos que o REA não decodifica (SWF/AVM2 em `tools/ssf2/`, TXD em `tools/extract_gta_fx.py`). `tools/rea/catalogo.py` junta tudo em `assets/rea/catalogo.json`.

**Tech Stack:** Python 3.12 + Pillow, ffmpeg 6.1, `unittest`; Godot 4.7.2 (teste headless); REA 6.8.0 via MCP.

**Spec:** `docs/superpowers/specs/2026-10-28-colisao-de-mundos-design.md` (índice: `docs/superpowers/plans/2026-10-28-colisao-de-mundos-indice.md`)

## Global Constraints

- Nada de outro jogo desenhado à mão: todo arquivo em `assets/rea/` vem de um arquivo do jogo e aparece com SHA-256 no `REA_PROVENIENCIA.json` da pasta.
- Toda fonte usada tem evidência do REA exportada em `docs/rea/` e citada pelo ID (`ev_…`) na proveniência.
- Fontes: SSF2 `/home/samuel/Downloads/SSF2BetaLinux.v1.4.0.1.tar`; GTA SA `/home/samuel/Documents/Codex/2026-10-25/cha/work/gta_sa_thirore_extracted`; Minecraft já importado em `assets/rea/minecraft/` (evidência `docs/rea/minecraft_26.3_evidence.json.gz`).
- MetaHealth não é lido nem tocado. O estagiário não muda.
- Ferramentas reexecutáveis e determinísticas (mesma entrada → mesmos SHA-256).
- Godot: `/home/samuel/Área de trabalho/aaatestee2/tools/Godot_v4.7.2-stable_linux.x86_64` (abaixo: `$GODOT`).
- Testes Python: `python3 -m unittest tests.<modulo> -v` na raiz do projeto.
- Commits só se o Samuel autorizar; sem autorização, pular os passos de commit.

## Review Focus

- Rodar a extração duas vezes tem que dar os mesmos SHA-256 — passo de verificação na Task 8.
- Fonte ausente (tar ou pasta do GTA fora do lugar) → erro com o caminho, nada escrito pela metade — teste na Task 2.
- Som num formato que `export_sound` não converte → erro explícito, nunca pular calado — teste na Task 4.
- Símbolo que renderiza vazio (só caixas de colisão, que `render.py` esconde) → erro explícito — teste na Task 3.
- Arquivo gerado que o Godot não consegue abrir → teste headless na Task 8.

---

### Task 1: Remover o que não veio do REA e testar a proveniência

**Files:**
- Delete: `assets/sprites/multiverso/` (pasta toda), `tools/multiverso/` (pasta toda), `assets/audio/dc_sfx/multiverso/` (pasta toda), `assets/audio/dc_sfx/voice/mc_aldeao_*.ogg`, `assets/audio/dc_sfx/voice/mc_steve_*.ogg`
- Modify: `tools/rea/importar_rea.py` (campo `evidencias` na proveniência)
- Create: `tests/test_rea_proveniencia.py`

**Interfaces:**
- Produces: formato único de `assets/rea/<jogo>/REA_PROVENIENCIA.json` usado por todas as tasks:
  `{"ferramenta": str, "origem": str, "origem_sha256": str, "evidencias": [str], "fontes": {rel: {...}}, "arquivos": {rel: sha256}}` — `arquivos` com caminhos relativos à pasta do jogo.

- [ ] **Step 1: Write the failing test** `tests/test_rea_proveniencia.py`

```python
class ReaProvenienciaTest(unittest.TestCase):
    def test_no_hand_drawn_worlds(self):
        self.assertFalse((ROOT / "assets/sprites/multiverso").exists())
        self.assertFalse((ROOT / "tools/multiverso").exists())
        self.assertEqual(list((ROOT / "assets/audio/dc_sfx/voice").glob("mc_*.ogg")), [])

    def test_every_rea_file_matches_its_hash(self):
        provs = list((ROOT / "assets/rea").glob("*/REA_PROVENIENCIA.json"))
        self.assertTrue(provs)
        for prov in provs:
            data = json.loads(prov.read_text())
            for rel, sha in data["arquivos"].items():
                self.assertEqual(sha256_of(prov.parent / rel), sha, rel)

    def test_every_provenance_cites_exported_rea_evidence(self):
        exported = all_evidence_ids(ROOT / "docs/rea")  # lê *.json e *.json.gz, campo records[].evidence_id
        for prov in (ROOT / "assets/rea").glob("*/REA_PROVENIENCIA.json"):
            ids = json.loads(prov.read_text())["evidencias"]
            self.assertTrue(ids, prov)
            for ev in ids:
                self.assertIn(ev, exported, f"{prov}: {ev}")
```

- [ ] **Step 2: Run it to make sure it fails**

Run: `python3 -m unittest tests.test_rea_proveniencia -v`
Expected: FAIL em `test_no_hand_drawn_worlds` (a pasta `multiverso` existe) e `KeyError: 'evidencias'`.

- [ ] **Step 3: Apagar os arquivos listados em Delete; em `importar_rea.py` gravar `"evidencias": [rec["evidence_id"]]` (mantendo os outros campos) e reimportar o Minecraft**

Run: `python3 tools/rea/importar_rea.py docs/rea/minecraft_26.3_evidence.json.gz assets/rea/minecraft --lista tools/minecraft/arquivos_rea.txt`
(Se a pasta temporária do REA tiver sido apagada, rodar antes `open_binary` + `extract_artifact` no jar e exportar a evidência de novo.)

- [ ] **Step 4: Run the tests and make sure they pass**

Run: `python3 -m unittest tests.test_rea_proveniencia -v`
Expected: PASS (3 testes).

- [ ] **Step 5: Commit** — `git add -A assets/sprites/multiverso tools/multiverso assets/audio/dc_sfx tools/rea/importar_rea.py assets/rea/minecraft tests/test_rea_proveniencia.py && git commit -m "chore: remove assets feitos à mão e padroniza a proveniência do REA"`

---

### Task 2: Leitor do SSF2 com proveniência e as evidências do REA dos SWF usados

**Files:**
- Create: `tools/ssf2/rea_ssf2.py`
- Create: `tools/ssf2/evidencias_colisao.json` (recurso → IDs de evidência, preenchido no Step 5)
- Create: `docs/rea/ssf2_<recurso>_evidence.json` (um por recurso, exportado pelo REA)
- Test: `tests/test_rea_ssf2.py`

**Interfaces:**
- Consumes: `extract_ssf2.TAR_DEFAULT`, `extract_ssf2.read_member(tar, name) -> bytes`, `extract_ssf2.engine_manifest(tar) -> dict`, `swf.ssf_to_swf(raw) -> bytes`, `swf.SWF(bytes)`.
- Produces:
  - `RECURSOS: dict[str, str] = {"itens": "DAT231.ssf", "pokemon": "DAT148.ssf", "efeitos": "DAT75.ssf", "audio": "DAT141.ssf", "misc": "DAT67.ssf", "fundos": "DAT366.ssf", "meta_knight": "DAT162.ssf", "ganondorf": "DAT230.ssf"}`
  - `abrir_tar(caminho: Path = TAR_DEFAULT) -> tarfile.TarFile` — `SystemExit` com o caminho se não existir.
  - `carregar(tar, recurso: str) -> tuple[swf.SWF, dict]` — o dict é a entrada de `fontes`: `{"membro", "ssf_sha256", "swf_sha256"}`.
  - `gravar_proveniencia(destino: Path, fontes: dict, arquivos: dict[str, str], evidencias: list[str]) -> None` — escreve `REA_PROVENIENCIA.json` só depois de todos os arquivos.
  - `OUT = ROOT / "assets/rea/ssf2"`

- [ ] **Step 1: Write the failing tests** em `tests/test_rea_ssf2.py` (classe com `@unittest.skipUnless(TAR.exists(), …)`):

```python
def test_resources_match_engine_manifest(self):
    man = X.engine_manifest(rea_ssf2.abrir_tar())
    self.assertEqual(man["misc"]["items"]["file_pub"], rea_ssf2.RECURSOS["itens"])
    self.assertEqual(man["misc"]["pokemon"]["file_pub"], rea_ssf2.RECURSOS["pokemon"])
    self.assertEqual(man["misc"]["effects"]["file_pub"], rea_ssf2.RECURSOS["efeitos"])
    self.assertEqual(man["audio"]["audio"]["file_pub"], rea_ssf2.RECURSOS["audio"])
    self.assertEqual(man["misc"]["misc"]["file_pub"], rea_ssf2.RECURSOS["misc"])
    self.assertEqual(man["menu"]["menu_backgrounds"]["file_pub"], rea_ssf2.RECURSOS["fundos"])

def test_missing_tar_names_the_path(self):
    with self.assertRaises(SystemExit) as cm:
        rea_ssf2.abrir_tar(Path("/nao/existe.tar"))
    self.assertIn("/nao/existe.tar", str(cm.exception))

def test_boss_swfs_are_the_ones_rea_already_analyzed(self):
    tar = rea_ssf2.abrir_tar()
    self.assertTrue(rea_ssf2.carregar(tar, "meta_knight")[1]["swf_sha256"].startswith("de0ecf9a24ef"))
    self.assertTrue(rea_ssf2.carregar(tar, "ganondorf")[1]["swf_sha256"].startswith("b6b9531f36f1"))
```

(Os prefixos são os digests dos artefatos em `docs/rea/ssf2_meta_knight_evidence` e `docs/rea/ssf2_ganondorf_evidence`.)

- [ ] **Step 2: Run it to make sure it fails**

Run: `python3 -m unittest tests.test_rea_ssf2 -v`
Expected: FAIL com `ModuleNotFoundError: rea_ssf2` (o teste insere `tools/ssf2` no `sys.path`).

- [ ] **Step 3: Implementar `abrir_tar`, `carregar` e `gravar_proveniencia` em `tools/ssf2/rea_ssf2.py`**

- [ ] **Step 4: Run the tests and make sure they pass**

Run: `python3 -m unittest tests.test_rea_ssf2 -v`
Expected: PASS (3 testes). Se o digest de um chefe não bater, parar: o SWF não é o mesmo que o REA analisou.

- [ ] **Step 5: Evidência do REA para cada recurso de `itens, pokemon, efeitos, audio, misc, fundos`**

Para cada um: gravar o SWF descompactado no scratchpad; `open_binary(path, format="raw-binary", architecture="x86", entry_point="0x0")`; para 3 nomes de símbolo que as tasks seguintes usam desse recurso, achar o deslocamento com `swf.find(nome.encode())` e chamar `read_bytes(address=hex(desloc), length=len(nome) + 16)` — o hex devolvido tem que conter o nome; `export_evidence_bundle("docs/rea/ssf2_<recurso>_evidence.json")`; `close_binary()`. Anotar os `evidence_id` dos `read_bytes` em `tools/ssf2/evidencias_colisao.json` como `{"<recurso>": ["ev_…", …]}`; para `meta_knight` e `ganondorf` reaproveitar `ev_72b27c85…` e `ev_623594b3…` (getAttackStats) já exportados.

- [ ] **Step 6: Commit** — `git add tools/ssf2/rea_ssf2.py tools/ssf2/evidencias_colisao.json docs/rea/ssf2_*_evidence.json tests/test_rea_ssf2.py && git commit -m "feat(rea): leitor do SSF2 com proveniência e evidências dos recursos"`

---

### Task 3: Itens, Pokémon, peças da partida e fundos do SSF2 em PNG

**Files:**
- Modify: `tools/ssf2/rea_ssf2.py`
- Test: `tests/test_rea_ssf2.py`

**Interfaces:**
- Consumes: Task 2; `render.Renderer(swf, size, view).render_sprite_frame(cid, frame, matrix)`, `extract_ssf2.union_bbox`, `swf.SWF.symbols`, `.sprite(cid)`, `.bitmap(cid)`.
- Produces:
  - `ITENS = ["beamsword", "bobomb", "capsule", "crate", "bumper", "energytank"]`
  - `POKEMON = ["charizard", "blastoise", "venusaur", "snorlax", "meowth", "chansey", "magikarp", "mew"]`
  - `PARTIDA = ["shield1", "shield1_hit", "countdownTimer"]`
  - `resolver_simbolo(w, nome: str) -> str` — o nome exato se existir; senão o primeiro símbolo (ordem alfabética) que começa com `nome` e cujo quadro 0 não é vazio.
  - `renderizar_simbolo(w, nome: str) -> list[Image.Image]` — todos os quadros do MovieClip, 1 px da imagem = 1 px do SWF (`view = (1/20, 0, 0, 1/20, cx, cy)`), recortados pela união das caixas; `ValueError` se todos os quadros forem vazios.
  - `exportar_fundos(w, largura_min: int = 480) -> list[str]` — todo bitmap do recurso `fundos` com largura ≥ 480, como PNG.
  - Saídas: `assets/rea/ssf2/itens/<nome>.png` (quadro 0), `assets/rea/ssf2/pokemon/<nome>.png` (quadro 0), `assets/rea/ssf2/partida/<nome>_strip.png` + `<nome>.json` `{"frames", "w", "h", "fps": 30}`, `assets/rea/ssf2/fundos/<id>.png`.

- [ ] **Step 1: Write the failing tests**

```python
def test_items_and_pokemon_are_real_and_not_empty(self):
    for pasta, nomes in (("itens", rea_ssf2.ITENS), ("pokemon", rea_ssf2.POKEMON)):
        for nome in nomes:
            img = Image.open(rea_ssf2.OUT / pasta / f"{nome}.png")
            self.assertIsNotNone(img.getbbox(), nome)
            self.assertLessEqual(max(img.size), 256, nome)
    self.assertEqual(len(list((rea_ssf2.OUT / "pokemon").glob("*.png"))), 8)

def test_match_pieces_are_strips(self):
    for nome in rea_ssf2.PARTIDA:
        meta = json.loads((rea_ssf2.OUT / "partida" / f"{nome}.json").read_text())
        img = Image.open(rea_ssf2.OUT / "partida" / f"{nome}_strip.png")
        self.assertEqual(img.size, (meta["w"] * meta["frames"], meta["h"]))

def test_collision_only_symbol_is_an_error(self):
    w, _ = rea_ssf2.carregar(rea_ssf2.abrir_tar(), "misc")
    with self.assertRaises(ValueError):
        rea_ssf2.renderizar_simbolo(w, "blankmc")  # o MovieClip vazio do próprio misc

def test_ssf2_backgrounds_exist(self):
    fundos = list((rea_ssf2.OUT / "fundos").glob("*.png"))
    self.assertTrue(fundos)
    self.assertTrue(all(Image.open(f).width >= 480 for f in fundos))
```

- [ ] **Step 2: Run them to make sure they fail**

Run: `python3 -m unittest tests.test_rea_ssf2 -v`
Expected: FAIL (`FileNotFoundError` nos PNG; `AttributeError` em `renderizar_simbolo`).

- [ ] **Step 3: Implementar `resolver_simbolo`, `renderizar_simbolo`, `exportar_fundos` e `main()` (que gera as saídas e chama `gravar_proveniencia` com as evidências da Task 2)**

- [ ] **Step 4: Gerar e rodar os testes**

Run: `python3 tools/ssf2/rea_ssf2.py && python3 -m unittest tests.test_rea_ssf2 tests.test_rea_proveniencia -v`
Expected: PASS. Olhar `assets/rea/ssf2/itens/*.png` e `pokemon/*.png` (Read) e confirmar que são os itens/Pokémon esperados.

- [ ] **Step 5: Commit** — `git add tools/ssf2/rea_ssf2.py assets/rea/ssf2 tests/test_rea_ssf2.py && git commit -m "feat(rea): itens, Pokémon, peças da partida e fundos reais do SSF2"`

---

### Task 4: Efeitos de impacto e sons da partida

**Files:**
- Modify: `tools/ssf2/rea_ssf2.py`
- Test: `tests/test_rea_ssf2.py`

**Interfaces:**
- Consumes: Task 3 (`renderizar_simbolo`), `extract_ssf2.export_sound(w, name, dst) -> float | None`.
- Produces:
  - `EFEITOS = ["effect_hit1", "effect_hit2", "effect_hit3", "effect_heavyHit", "effect_lightHit", "effect_slice1", "effect_swordSlash"]` → `assets/rea/ssf2/efeitos/<nome>_strip.png` + `<nome>.json` (mesmo formato de `partida`)
  - `SONS = ["narrator_ready", "narrator_go", "narrator_game", "narrator_winner", "crowd_cheer", "crowd_gasp_m", "ssb_hit1", "ssb_hit2", "ssb_hit3", "sw_brawl_hit_S", "sw_brawl_hit_M", "sw_brawl_hit_H", "brawl_punch_s", "brawl_punch_m", "brawl_punch_l", "brawl_kick_m", "brawl_swing_m", "brawl_dodge", "shieldhit", "starkosound"]` → `assets/rea/ssf2/sons/<nome>.ogg`
  - `exportar_som(w, nome: str, destino: Path) -> float` — duração em segundos; `ValueError` se `export_sound` devolver `None`.

- [ ] **Step 1: Write the failing tests**

```python
def test_hit_effects_are_animated(self):
    for nome in rea_ssf2.EFEITOS:
        meta = json.loads((rea_ssf2.OUT / "efeitos" / f"{nome}.json").read_text())
        self.assertGreaterEqual(meta["frames"], 2, nome)

def test_match_sounds_have_audio(self):
    for nome in rea_ssf2.SONS:
        dur = ffprobe_duration(rea_ssf2.OUT / "sons" / f"{nome}.ogg")
        self.assertGreater(dur, 0.05, nome)

def test_unknown_sound_is_an_error(self):
    w, _ = rea_ssf2.carregar(rea_ssf2.abrir_tar(), "audio")
    with self.assertRaises(ValueError):
        rea_ssf2.exportar_som(w, "nao_existe", Path(tempfile.mkdtemp()) / "x.ogg")
```

- [ ] **Step 2: Run them to make sure they fail**

Run: `python3 -m unittest tests.test_rea_ssf2 -v`
Expected: FAIL (arquivos inexistentes; `AttributeError: exportar_som`).

- [ ] **Step 3: Implementar `exportar_som` e estender `main()` com `EFEITOS` e `SONS`**

- [ ] **Step 4: Gerar e rodar os testes**

Run: `python3 tools/ssf2/rea_ssf2.py && python3 -m unittest tests.test_rea_ssf2 tests.test_rea_proveniencia -v`
Expected: PASS. Ouvir `narrator_go.ogg` e `ssb_hit1.ogg` (`ffplay -autoexit`) para conferir.

- [ ] **Step 5: Commit** — `git add tools/ssf2/rea_ssf2.py assets/rea/ssf2 tests/test_rea_ssf2.py && git commit -m "feat(rea): efeitos de impacto e sons da partida do SSF2"`

---

### Task 5: A fonte do HUD do SSF2 como fonte bitmap

**Files:**
- Create: `tools/ssf2/fonte_swf.py`
- Modify: `tools/ssf2/rea_ssf2.py` (`main()` gera a fonte)
- Test: `tests/test_rea_ssf2.py`

**Interfaces:**
- Consumes: Task 2 (`carregar(tar, "misc")`), `swf.iter_tags`, `swf.Bits`, `render.rasterize(segs, w, h)`.
- Produces:
  - `glifos_definefont3(w: swf.SWF, nome_fonte: str) -> dict[str, list]` — caractere → segmentos de contorno (em unidades do EM 1024·20) do `DefineFont3` (tag 75) cujo nome começa com `nome_fonte`; `KeyError` se a fonte não existir.
  - `gerar_bmfont(glifos: dict[str, list], tamanho_px: int, destino: Path) -> None` — escreve `destino.with_suffix(".fnt")` (BMFont texto) e `.png` (atlas), só com glifos reais da fonte.
  - Fonte: `"Nimbus Sans T Black Condensed"` do recurso `misc` (usada pelos campos de texto da partida, ex. o "P1" vermelho, `DefineEditText` 606).
  - Caracteres: `"0123456789%PABCDEFGHIJKLMNOQRSTUVWXYZ!.-: "`.
  - Saída: `assets/rea/ssf2/fonte_hud/nimbus_black_cond_48.fnt` + `.png`.

- [ ] **Step 1: Write the failing tests**

```python
def test_hud_font_has_every_digit_from_the_game(self):
    fnt = (rea_ssf2.OUT / "fonte_hud/nimbus_black_cond_48.fnt").read_text()
    for ch in "0123456789%P":
        self.assertIn(f"char id={ord(ch)} ", fnt, ch)

def test_glyphs_come_from_the_swf_font(self):
    w, _ = rea_ssf2.carregar(rea_ssf2.abrir_tar(), "misc")
    glifos = fonte_swf.glifos_definefont3(w, "Nimbus Sans T Black Condensed")
    self.assertTrue(all(glifos[c] for c in "0123456789%"))
    with self.assertRaises(KeyError):
        fonte_swf.glifos_definefont3(w, "Arial")
```

- [ ] **Step 2: Run them to make sure they fail**

Run: `python3 -m unittest tests.test_rea_ssf2 -v`
Expected: FAIL (`ModuleNotFoundError: fonte_swf`).

- [ ] **Step 3: Implementar `fonte_swf.py`** — ler o `DefineFont3` (cabeçalho, tabela de offsets, `SHAPE` de cada glifo com estilo de preenchimento 1, `CodeTable`, avanços) e converter os `SHAPERECORD` em segmentos como `swf.parse_shape` faz; rasterizar cada glifo com `render.rasterize` na escala `tamanho_px / 1024` (EM do DefineFont3 = 1024 unidades de 1/20 px); montar o atlas e o `.fnt` com `lineHeight`, `base`, `xadvance` vindos do layout da fonte.

- [ ] **Step 4: Gerar e rodar os testes**

Run: `python3 tools/ssf2/rea_ssf2.py && python3 -m unittest tests.test_rea_ssf2 -v`
Expected: PASS. Olhar o atlas `.png` (Read): os números têm que ser os do SSF2.

- [ ] **Step 5: Commit** — `git add tools/ssf2/fonte_swf.py tools/ssf2/rea_ssf2.py assets/rea/ssf2/fonte_hud tests/test_rea_ssf2.py && git commit -m "feat(rea): fonte do HUD do SSF2 a partir do DefineFont3 do jogo"`

---

### Task 6: Dados de golpe e atributos do Meta Knight e do Ganondorf

**Files:**
- Modify: `tools/ssf2/rea_ssf2.py`
- Test: `tests/test_rea_ssf2.py`

**Interfaces:**
- Consumes: Task 2 (`carregar(tar, "meta_knight" | "ganondorf")`), `avm2.ABC`, `avm2.doabc_payloads`, `ABC.method_names()`, `avm2.run_literal_builder(abc, code)`, `avm2.to_plain(v)`.
- Produces:
  - `dados_de_golpe(w: swf.SWF) -> dict` — `{"stats": <getOwnStats>, "ataques": <getAttackStats>}`, executando os dois métodos do ABC do personagem (o nome qualificado termina em `.getOwnStats` / `.getAttackStats`).
  - Saídas: `assets/rea/ssf2/chefes/meta_knight.json`, `assets/rea/ssf2/chefes/ganondorf.json` (chaves exatamente como o jogo as define).

- [ ] **Step 1: Write the failing tests**

```python
def _damages(self, chefe):
    data = json.loads((rea_ssf2.OUT / "chefes" / f"{chefe}.json").read_text())
    return set(all_numbers_under_key(data["ataques"], "damage"))  # percorre dicts/listas, chave sem diferenciar maiúsculas

def test_ganondorf_has_warlock_punch_damage(self):
    self.assertIn(32, self._damages("ganondorf"))

def test_meta_knight_has_shuttle_loop_and_cape_damage(self):
    self.assertTrue({9, 11} <= self._damages("meta_knight"))

def test_stats_have_weight(self):
    for chefe in ("meta_knight", "ganondorf"):
        stats = json.loads((rea_ssf2.OUT / "chefes" / f"{chefe}.json").read_text())["stats"]
        self.assertTrue(any(k.lower().startswith("weight") for k in stats), chefe)
```

(Os valores 32, 9 e 11 são os danos da extração AS3 anterior: Warlock Punch, Shuttle Loop, Dimensional Cape.)

- [ ] **Step 2: Run them to make sure they fail**

Run: `python3 -m unittest tests.test_rea_ssf2 -v`
Expected: FAIL (`FileNotFoundError` em `chefes/*.json`).

- [ ] **Step 3: Implementar `dados_de_golpe` e gravar os dois JSON em `main()`.** Se `run_literal_builder` parar num opcode que não conhece, a exceção diz qual — acrescentar só esse opcode ao avaliador de `avm2.py`.

- [ ] **Step 4: Gerar e rodar os testes**

Run: `python3 tools/ssf2/rea_ssf2.py && python3 -m unittest tests.test_rea_ssf2 tests.test_rea_proveniencia -v`
Expected: PASS.

- [ ] **Step 5: Commit** — `git add tools/ssf2/rea_ssf2.py tools/ssf2/avm2.py assets/rea/ssf2/chefes tests/test_rea_ssf2.py && git commit -m "feat(rea): dados de golpe reais do Meta Knight e do Ganondorf"`

---

### Task 7: Telas de carregamento do GTA SA (o mundo da rachadura do GTA)

**Files:**
- Create: `tools/gta/extract_loadscreens.py`
- Create: `docs/rea/gta_loadscreens_evidence.json`
- Test: `tests/test_rea_gta.py`

**Interfaces:**
- Consumes: `tools/extract_gta_fx.read_txd(path) -> dict[str, Image.Image]`; `rea_ssf2.gravar_proveniencia` (mesmo formato; importar o módulo).
- Produces: `assets/rea/gta/telas/<textura>.png` de `models/txd/LOADSCS.txd` e `models/txd/loadsc0.txd`…`loadsc14.txd`, mais `assets/rea/gta/REA_PROVENIENCIA.json` (fontes = cada `.txd` com SHA-256; evidência = a do `gta_sa.exe`).

- [ ] **Step 1: Write the failing test** `tests/test_rea_gta.py`

```python
class ReaGtaTest(unittest.TestCase):
    def test_loading_screens_are_real_and_large(self):
        telas = sorted((ROOT / "assets/rea/gta/telas").glob("*.png"))
        self.assertGreaterEqual(len(telas), 15)
        self.assertTrue(all(Image.open(t).width >= 256 for t in telas))

    def test_provenance_names_every_txd(self):
        prov = json.loads((ROOT / "assets/rea/gta/REA_PROVENIENCIA.json").read_text())
        self.assertIn("models/txd/LOADSCS.txd", prov["fontes"])
```

- [ ] **Step 2: Run it to make sure it fails**

Run: `python3 -m unittest tests.test_rea_gta -v`
Expected: FAIL (`FileNotFoundError`).

- [ ] **Step 3: Evidência do REA** — `open_binary(".../gta_sa_thirore_extracted/gta_sa.exe")` (a primeira análise do Ghidra leva alguns minutos: esperar, não cancelar); `search_strings(pattern="loadsc", case_sensitive=False)` — o resultado tem que trazer os nomes das telas de carregamento que o exe carrega; `export_evidence_bundle("docs/rea/gta_loadscreens_evidence.json")`; `close_binary()`. Se a busca vier vazia, parar e relatar (não seguir sem evidência).

- [ ] **Step 4: Implementar `tools/gta/extract_loadscreens.py`** (lê os `.txd`, grava os PNG e a proveniência com o ID do Step 3).

- [ ] **Step 5: Gerar e rodar os testes**

Run: `python3 tools/gta/extract_loadscreens.py && python3 -m unittest tests.test_rea_gta tests.test_rea_proveniencia -v`
Expected: PASS. Olhar duas telas (Read): são as artes de carregamento do GTA SA.

- [ ] **Step 6: Commit** — `git add tools/gta assets/rea/gta docs/rea/gta_loadscreens_evidence.json tests/test_rea_gta.py && git commit -m "feat(rea): telas de carregamento reais do GTA SA"`

---

### Task 8: Catálogo para o jogo, teste no Godot e créditos

**Files:**
- Create: `tools/rea/catalogo.py`
- Create: `assets/rea/catalogo.json` (gerado)
- Create: `tests/test_rea_catalogo.gd`
- Modify: `CREDITOS.md`

**Interfaces:**
- Consumes: saídas das Tasks 1–7.
- Produces: `assets/rea/catalogo.json` com caminhos `res://`:
  `{"itens": {"minecraft": [...], "ssf2": [...], "gta": [...]}, "pokemon": [...], "partida": {nome: {"strip", "frames", "w", "h", "fps"}}, "efeitos": {mesmo formato}, "sons": {nome: path}, "fonte_hud": path_fnt, "mundos": {"minecraft": [panorama_0..3], "gta": [...], "ssf2": [...]}}` — itens do Minecraft: `item/diamond.png`, `item/emerald.png`, `block/tnt_side.png`, `block/grass_block_side.png` (com `grass_block_side_overlay.png` tingido só se a ferramenta do jogo fizer o mesmo); itens do GTA: `assets/sprites/gta_fx/cardebris_01.png`, `fireball6.png` (já extraídos de `effectsPC.txd`). Os planos B–E leem só este arquivo.

- [ ] **Step 1: Write the failing Godot test** `tests/test_rea_catalogo.gd` (`extends SceneTree`): ler `res://assets/rea/catalogo.json`; abrir cada PNG com `Image.load_from_file`, cada OGG com `AudioStreamOggVorbis.load_from_file`, a fonte com `FontFile.new().load_bitmap_font`; em qualquer falha `push_error(path)` e `quit(1)`; no fim `print("REA_CATALOGO ok %d" % total)` e `quit(0)`.

- [ ] **Step 2: Run it to make sure it fails**

Run: `"$GODOT" --headless --path . --script res://tests/test_rea_catalogo.gd`
Expected: erro "catalogo.json não encontrado", saída 1.

- [ ] **Step 3: Implementar `tools/rea/catalogo.py`** (monta o JSON a partir das proveniências, só com arquivos listados nelas) **e acrescentar ao `CREDITOS.md`**: Minecraft (Mojang/Microsoft — peles, panorama, itens), SSF2 (McLeodGaming — itens, Pokémon, efeitos, sons, fonte do HUD, dados de golpe), GTA SA (Rockstar — telas de carregamento); uso acadêmico, sem fins lucrativos, como as entradas existentes.

- [ ] **Step 4: Gerar e rodar todos os testes**

Run: `python3 tools/rea/catalogo.py && "$GODOT" --headless --path . --script res://tests/test_rea_catalogo.gd && python3 -m unittest tests.test_rea_proveniencia tests.test_rea_ssf2 tests.test_rea_gta -v`
Expected: `REA_CATALOGO ok N` e todos os testes Python PASS.

- [ ] **Step 5: Determinismo** — rodar de novo `python3 tools/ssf2/rea_ssf2.py && python3 tools/gta/extract_loadscreens.py && python3 tools/rea/catalogo.py` e `git diff --stat assets/rea` (ou comparar os `REA_PROVENIENCIA.json` com uma cópia).
Expected: nenhum SHA-256 mudou.

- [ ] **Step 6: Não regredir o jogo** — rodar os testes existentes:
`for t in tests/test_*.gd; do "$GODOT" --headless --path . --script res://$t || echo FALHOU $t; done`
Expected: nenhum `FALHOU`.

- [ ] **Step 7: Commit** — `git add tools/rea/catalogo.py assets/rea/catalogo.json tests/test_rea_catalogo.gd CREDITOS.md && git commit -m "feat(rea): catálogo dos assets reais para a colisão de mundos"`
