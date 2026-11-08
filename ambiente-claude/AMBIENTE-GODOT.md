# Ambiente Godot + MCP — o que temos aqui

Registro do que foi montado e decidido na sessão de 2026-11-06 (Claude Code, Hyprland no Arch Linux). Serve de memória do projeto: o que existe, onde fica, o que foi testado e o que ainda está pendente.

## Objetivo
Montar um ambiente para trabalhar em jogos na Godot 4 com o Claude Code: um servidor MCP para a Godot, skills da comunidade para GDScript, e o jogo `the-office-cells` rodando como referência.

## Mapa de pastas

```
/home/kita/Projects/jogo/
├── nudulo cells/                  ← esta pasta (pasta de trabalho do Claude Code)
│   ├── .mcp.json                  ← servidor MCP da Godot (escopo do projeto)
│   ├── .claude/settings.json      ← permissão do npx do MCP (comando exato)
│   ├── AMBIENTE-GODOT.md          ← este arquivo
│   └── the-office-cells/          ← clone do jogo (repo próprio, privado, de Samu0990)
└── tools/
    ├── godot/                     ← Godot 4.7.2 (binário oficial, sem sudo)
    └── skills/                    ← coleções de skills baixadas (nada instalado)
```

## O que cada peça é

### Godot 4.7.2
- Binário: `/home/kita/Projects/jogo/tools/godot/Godot_v4.7.2-stable_linux.x86_64`. Checksum SHA512 conferido contra o `SHA512-SUMS.txt` oficial.
- Não há `godot` no PATH nem pacote pacman. Para instalar no sistema: `sudo pacman -S godot` (o repo `extra` tem a 4.7.2).
- Rodar um projeto: `<binário> --path "<pasta do projeto>"`. Importar sem abrir janela: `<binário> --headless --path "<pasta>" --import`.

### Servidor MCP da Godot
- `.mcp.json`: `npx -y @coding-solo/godot-mcp@0.1.1`, com `GODOT_PATH` apontando para o binário acima.
- A versão 0.1.1 é a que corrige a falha de injeção de comando CVE-2026-25546. Não use versão anterior.
- 14 ferramentas: `launch_editor`, `run_project`, `get_debug_output`, `stop_project`, `get_godot_version`, `list_projects`, `get_project_info`, `create_scene`, `add_node`, `load_sprite`, `save_scene`, `get_uid`, `update_project_uids`, `export_mesh_library`.
- Limite: não tem screenshot nem controle do jogo em execução (clique, tecla). Alternativa que tem: `tugcantopaloglu/godot-mcp` (exige compilar e colocar um autoload no projeto). Decisão pendente.
- **Testado:** handshake, `tools/list`, `get_godot_version` (4.7.2) e `get_project_info` no `the-office-cells` (no commit `51fd5dd`, antes das mudanças de 06/11: 7 cenas, 293 scripts, 3.119 assets; os números atuais são maiores). O teste usou um cliente MCP simulado; falta confirmar pelo Claude Code depois de reiniciar e aprovar o servidor.
- O servidor se identifica como `0.1.0` mesmo pedindo `@0.1.1`. Provavelmente só o texto do pacote; não confirmado.
- Pré-requisito: Node.js (`sudo pacman -S nodejs npm`). Já instalado: Node v26.8.2.

### Permissão do npx
`.claude/settings.json` libera só `Bash(npx -y @coding-solo/godot-mcp@0.1.1)`. Comando exato: outra versão ou outro pacote continua pedindo permissão.

### Regra do Hyprland (Godot em outra tela)
A Godot abre sempre no workspace 9, sem roubar o foco (`SUPER+9` para ver). Só há um monitor (`eDP-1`), então "outra tela" virou workspace. Fica fora desta pasta, em `~/.config/hypr/windowrules.lua`:

```lua
hl.window_rule({ match = { class = "^[Gg]odot.*$" }, workspace = "9 silent" })
hl.window_rule({ match = { class = "^Nódulo Cells.*$" }, workspace = "9 silent" })
```

- A primeira cobre o editor e o Project Manager; a segunda, o jogo (a classe da janela é o `config/name` do projeto).
- Um projeto com outro nome precisa de uma regra própria.
- Regra por título (` (DEBUG)`) não funciona: o sufixo entra depois de a janela abrir.
- Testado nos três casos depois de `hyprctl reload`.

### the-office-cells (jogo de referência)
- "Nódulo Cells – Onboarding de Estagiários": plataforma 2D em pixel art, cada andar com a estética de outro jogo, termina em cena 3D. Trabalho acadêmico (GAME ON).
- Repo **privado** de `Samu0990`. Foi clonado com o `gh` logado na conta `akira113p` (que tem permissão de escrita).
- O README pede Godot 4.7.2, mas o `project.godot` declara `4.3`.
- O `jogar.sh` tem o caminho do autor (`/home/samuel/...`). Para rodar aqui:
  `/home/kita/Projects/jogo/tools/godot/Godot_v4.7.2-stable_linux.x86_64 --path "/home/kita/Projects/jogo/nudulo cells/the-office-cells"`
- Import e execução (feitos no commit `51fd5dd`) rodaram sem erro de script. A pasta `.godot/` tem cerca de 289 MB e é ignorada pelo git do repo. Abrir o projeto no Godot regenera `.import` e `.uid`, então eles aparecem como alterados no git sem mudança real.
- A suíte de testes **não foi executada** em nenhuma versão: `GODOT=<binário> bash tools/glitch/rodar_testes.sh`. A afirmação dos commits de que "a suíte passa" não foi conferida.
- Os scripts do repo foram lidos antes de rodar; sem `curl|sh`, exfiltração ou comandos destrutivos.

## Skills

**Instaladas neste repo (`.claude/skills/`):** 14 skills do grupo Godot de `awesome-gamedev-agent-skills` (Apache-2.0; `LICENSE` e `NOTICE` ficam junto): `godot-gdscript`, `godot-nodes-scenes`, `godot-signals-groups`, `godot-2d-movement`, `godot-physics`, `godot-tilemap`, `godot-ui-control`, `godot-animation`, `godot-audio`, `godot-shaders`, `godot-resources`, `godot-3d-essentials`, `godot-export` e `godot-gdscript-headless-testing`. Ficaram de fora `godot-csharp` e `godot-multiplayer` (o jogo é só GDScript e single-player) e o script `check_godot_project.py`. Custo: cerca de 5,5 KB de descrições no contexto a cada conversa. Para remover, apague a pasta `.claude/skills/`.

**As outras coleções** seguem só baixadas em `/home/kita/Projects/jogo/tools/skills/` (fora do repo). Cada skill carrega a descrição no contexto em toda conversa, então instale uma coleção por vez.

| Coleção | Licença | Skills | Contexto fixo | Veredito |
|---|---|---|---|---|
| awesome-gamedev-agent-skills (grupo Godot) | Apache-2.0 | 16 | 6,3 KB | **Instalar** só o grupo Godot |
| MindsMaster/godot-claude-code-skills | MIT | 17 | 6,5 KB | **Instalar** (texto em chinês) |
| GodotPrompter | MIT | 59 + 9 agents | 8,8 KB | Parcial; revisar o hook de `.claude/settings.json` |
| vl4dt/godot-skills | MIT | 22 | 5,9 KB | Parcial; exemplos com erro de GDScript |
| Hooveralex/godot-skill | MIT | 1 | 0,5 KB | Parcial; só para 2D top-down |
| fenixnix/Godot-Skills | MIT | 11 | 1,1 KB | Parcial; 3 de 4 lidas têm erro |
| htdt/godogen | MIT | 1 | 0,4 KB | Parcial; gera assets, exige GPU e chaves pagas |
| alexmeckes/godot-claude-skills | MIT | 1 válida de 5 | 0,3 KB | Parcial; executa GDScript no editor |
| Kothulhu94/Claude-GDSkill | **sem licença** | 1 | 0,2 KB | **Não** |

Instalação recomendada (precisa rodar pelo Claude Code, o `claude` não existe no shell):
```
claude plugin marketplace add gamedev-skills/awesome-gamedev-agent-skills
claude plugin install godot@awesome-gamedev-agent-skills
```
Nenhuma coleção tinha instrução para burlar regras ou pedir credenciais. Os erros de GDScript foram conferidos pelo texto contra a documentação de classes, sem rodar a Godot.

## Pesquisa de referência

**MCPs:** Coding-Solo/godot-mcp (~6,5k estrelas, sem addon, usado aqui), tugcantopaloglu/godot-mcp (~510, com screenshot e runtime), hi-godot/godot-ai (~3,4k, exige Godot 4.7+ e addon), GDAI MCP (pago, não confirmado).

**Boas práticas para jogo de células (muitas entidades):**
- Não use um nó por célula quando passar de alguns milhares: guarde o estado em arrays tipados (`PackedInt32Array` e similares) e desenhe com `MultiMeshInstance2D`.
- Tipagem estática sempre; Resources customizados para tipos de célula; autoloads só para singletons reais.
- Salve dados puros, não nós. Meça com o profiler antes de otimizar.
- Lacunas não confirmadas em página oficial: estrutura de pastas, object pooling, UI e GDExtension.

**Tooling:**
- Testes: GUT é o mais simples de automatizar; gdUnit4 também serve (flags da CLI não confirmadas); WAT não funciona na Godot 4.
- Lint e formatação: `pipx install "gdtoolkit==4.*"` (`gdlint`, `gdformat`).
- Git: `.gitignore` oficial com `.godot/` e `*.translation`; `git-lfs` não está instalado.
- Editor: VS Code com `godotengine.godot-tools` (precisa do editor Godot aberto para o LSP).

## Decisões e pendências
- **`Ziv/godot-mcp` não existe** (404). O nome saiu de um erro meu no começo da sessão; o usuário nunca o citou. O mais próximo é o Ziva (`ziva-sh`), que é um produto de agente dentro do editor, não um MCP de repositório.
- Pendente: trocar o MCP pelo `tugcantopaloglu` (se quiser screenshot e controle em runtime).
- Feito em 2026-11-08: 14 skills do `awesome-gamedev` instaladas em `.claude/skills/` deste repo.
- Pendente: reiniciar o Claude Code na pasta de trabalho e aprovar o servidor `godot`.
- Pendente: rodar a suíte de testes (numa cópia separada, `git worktree`) para conferir os riscos abaixo.

## Mudanças da `main` em 06/11 (7 commits, 159 arquivos, +11.109/−840)
Análise por leitura do código (nada foi executado):
- **Novo:** jornada de 90 dias com cinco treinamentos regulatórios (tecla H), abertura sem mocap, oito mini-tarefas de Data Center no subsolo no lugar dos puzzles, Central de Chamados, Mesa do RH (G), celular de mão dupla (M) e pacotes de empresa BR/PT.
- **A conferir:** `scripts/subsolo/tarefa_painel.gd:23` declara `var tarefa: RefCounted` e acessa membros que esse tipo não tem (provável só aviso, mas só rodar confirma); a Mesa do RH se diz "DEMONSTRAÇÃO", mas troca de pacote altera o estado real (`jornada.cfg`); estação sem script de tarefa conta como feita.
- **Comportamento mudou:** a LGPD foi do dia 1 para o 5 e a cibersegurança do 5 para o 1; `Regulatoria.carregar()` agora passa pelo pacote da empresa.
- **Testes enfraquecidos:** `test_intro_quarto.gd` caiu de 34 para 18 checagens com a saída do mocap, e o SHA256 de `test_subsolo_visual_assets.gd` foi recalculado.
- Os comentários citam `memory/abertura-sem-mocap-2026-11-06.md`, que não existe no repo.

## Como foi feito (fluxo com agentes)
Pesquisa e downloads foram delegados a agentes Haiku em paralelo, com a instrução de só ler e baixar (nada instalado, nenhum script executado, conteúdo baixado tratado como dado não confiável). Sonnet só para revisão. Memória local do Claude: `~/.claude/projects/-home-kita-Projects-jogo-nudulo-cells/memory/`.
