# Música, sistema, transições e exportação (segunda rodada de 2026-11-01)

Design em `docs/superpowers/specs/2026-11-01-musica-sistema-transicoes-design.md`, plano em `docs/superpowers/plans/2026-11-01-musica-sistema-transicoes.md`.

## Música por andar

Cada andar toca uma faixa do Dead Cells lida do `res://` do `res.pak` (o mesmo arquivo dos efeitos): Recepção `bank_shop`, Open Space `bank_loop` (versão Castlevania), Laboratório `bank_shop` retrô, Segurança `clocktower` retrô, Crise `dc_eliteloops`, Diretoria `throne`, e o duelo do Colecionador `boss_collector1` (intro + loop). As faixas ficam em `assets/rea/dc_musica` com `REA_PROVENIENCIA.json` (SHA-256 do pak e de cada faixa; `tools/extrair_dc_musica.py`). O mapa está em `data/musica_andares.json`.

`scripts/sistema/musica.gd` decide o que toca a partir do estado do jogo (função pura `decidir`): crossfade na troca de andar, o elevador abafa a música com um passa-baixa, diálogos, notebook e desafios abaixam 9 dB, o duelo troca para a faixa do Colecionador, e o Data Center, o final, as lutas do SSF2 e a abertura ficam em silêncio (têm o próprio áudio). `scripts/sistema/barramentos.gd` cria os buses Música e Efeitos sob o Master, com limitador. Os efeitos do Dead Cells (`dc_sfx.gd`) tocam no bus Efeitos.

## Menu, save, pausa e opções

- **Menu:** sem save, Iniciar / Opções / Créditos / Sair; com save, Continuar / Novo jogo / Opções / Créditos / Sair. Continuar pula a abertura e põe o estagiário no elevador do andar salvo.
- **Save** (`user://save.cfg`, `scripts/sistema/salvar.gd`): andar, missões, itens e pergaminhos, nível do computador e bônus nas lutas, desafios feitos e andares visitados. Salva sozinho ao concluir missão, ao chegar num andar e ao coletar item (só quando o jogo é jogado de verdade: testes e gravações com `--script` não mexem no save). Nunca salva no Data Center nem durante o final; se o diretor aprovou mas o Núcleo não foi salvo, a aprovação é desfeita ao carregar (o duelo se refaz e o alarme recomeça). Save corrompido ou de outra versão vira "sem save".
- **Pausa** (`P` ou `Esc`, `scripts/sistema/sistema.gd`): só abre quando não há diálogo, quiz, desafio, luta, notebook, elevador, banner de vitória, cena do CJ, abertura nem final. Continuar / Opções / Reiniciar andar / Menu principal.
- **Opções** (`user://opcoes.cfg`): volume geral, música, efeitos, tela cheia e reduzir efeitos; valem na hora e ficam salvas.

## Transições e HUD

- **CRT:** a luta do SSF2 começa com a tela se fechando num risco e num ponto (como uma TV de tubo) e o narrador do SSF2 dizendo "Ready?". **Ficha:** o fliperama abre com uma ficha caindo. (Estilo "azul" do notebook existe em `transicao_genero.gd`, sem gancho no notebook, que tem mudanças de outra sessão.)
- **Relógio do Dia 1:** o rótulo da fase mostra a hora do andar (08:50 na chegada, 23:59 no Núcleo).
- **Célula voando:** ao concluir um andar, a célula dele voa do meio da tela até o HUD.

## Exportação

`export_presets.cfg` (preset "Linux") e `tools/baixar_template_linux.py`, que baixa **só** o template Linux de release (74 MB) do pacote oficial de 1,28 GB, por requisições HTTP com Range. Para gerar:

```bash
python3 tools/baixar_template_linux.py            # uma vez
godot --headless --path . --export-release "Linux" build/nodulo_cells.x86_64
```

Saída: `build/nodulo_cells.x86_64` (74 MB) e `build/nodulo_cells.pck` (233 MB); `build/nodulo_cells_linux.zip` (252 MB) com o guia `LEIAME_ENTREGA.md` e os créditos. O exportado roda sem erros no log e abre na Recepção; a primeira tela leva de 10 a 25 s.

Para o jogo exportado funcionar foi preciso mudar a leitura de assets: o `.pck` guarda só os recursos importados, não os PNG, OGG e WAV crus que os scripts liam do disco com `globalize_path`. Agora tudo passa por `scripts/sistema/arquivos.gd` (`textura`, `audio`, `imagem`, `existe`), que usa o recurso importado e cai no arquivo cru quando não há import. O `include_filter` do preset inclui os JSON, e o `exclude_filter` tira `docs`, `tools`, `tests`, `artifacts`, `web` e afins; o addon `terralux_fx` precisa ficar (o jogo depende dele).

## Ganchos que só existem na cópia de trabalho

`scripts/game.gd` (36 linhas, `docs/andares/ganchos_game.gd.patch`) e `scripts/intro/intro_quarto.gd` (a pasta `scripts/intro/` inteira ainda não está no git; `docs/sistema/ganchos_intro_quarto.gd.patch`). O commit coordenado deles fica para quando a outra sessão terminar.

## Não feito

Tutorial jogável e "pular abertura" lembrado (ideias 6 e 7), certificado em PNG (8), gamepad e remapear teclas (5), reverb por sala (13), vozes do SSF2 nos balões (14), abertura 3D→2D em mosaico (16), variação tensa da música nos desafios (11, só o abaixamento e a faixa do duelo) e o gancho do estilo "azul" no notebook.
