# Música, sistema, transições e exportação (segunda rodada de 2026-11-01)

Design em `docs/superpowers/specs/2026-11-01-musica-sistema-transicoes-design.md`, plano em `docs/superpowers/plans/2026-11-01-musica-sistema-transicoes.md`.

## Música por andar

Cada andar toca uma faixa do Dead Cells lida do `res://` do `res.pak` (o mesmo arquivo dos efeitos): Recepção `bank_shop`, Open Space `bank_loop` (versão Castlevania), Laboratório `bank_shop` retrô, Segurança `clocktower` retrô, Crise `dc_eliteloops`, Diretoria `throne`, e o duelo do Colecionador `boss_collector1` (intro + loop). As faixas ficam em `assets/rea/dc_musica` com `REA_PROVENIENCIA.json` (SHA-256 do pak e de cada faixa; `tools/extrair_dc_musica.py`). O mapa está em `data/musica_andares.json`.

`scripts/sistema/musica.gd` decide o que toca a partir do estado do jogo (função pura `decidir`): crossfade na troca de andar, o elevador abafa a música com um passa-baixa, diálogos, notebook e desafios abaixam 9 dB, o duelo troca para a faixa do Colecionador, e o Data Center, o final, as lutas do SSF2 e a abertura ficam em silêncio (têm o próprio áudio). `scripts/sistema/barramentos.gd` cria os buses Música e Efeitos sob o Master, com limitador. Os efeitos do Dead Cells (`dc_sfx.gd`) tocam no bus Efeitos.

## Menu, save, pausa e opções

- **Menu:** sem save, Iniciar / Opções / Créditos / Sair; com save, Continuar / Novo jogo / Opções / Créditos / Sair. Continuar pula a abertura e põe o estagiário no elevador do andar salvo.
- **Save** (`user://save.cfg`, `scripts/sistema/salvar.gd`): andar, missões, itens e pergaminhos, nível do computador e bônus nas lutas, desafios feitos e andares visitados. Salva sozinho ao concluir missão, ao chegar num andar e ao coletar item (só quando o jogo é jogado de verdade: testes e gravações com `--script` não mexem no save). Nunca salva no Data Center nem durante o final; se o diretor aprovou mas o Núcleo não foi salvo, a aprovação é desfeita ao carregar (o duelo se refaz e o alarme recomeça). Save corrompido ou de outra versão vira "sem save".
- **Pausa** (`P` ou `Esc`, `scripts/sistema/sistema.gd`): só abre quando não há diálogo, quiz, desafio, luta, notebook, elevador, banner de vitória, cena do CJ, abertura nem final. Continuar / Opções / Reiniciar andar / Menu principal.
- **Opções** (`user://opcoes.cfg`): volume geral, música, efeitos, tela cheia, reduzir efeitos, pular a abertura e controle (gamepad); valem na hora e ficam salvas. O arquivo também guarda dois lembretes que o jogo grava sozinho: `abertura_vista` e `tutorial_visto`.

## Transições e HUD

- **CRT:** a luta do SSF2 começa com a tela se fechando num risco e num ponto (como uma TV de tubo) e o narrador do SSF2 dizendo "Ready?". **Ficha:** o fliperama abre com uma ficha caindo. **Azul:** o notebook abre com o véu azul do Windows e o círculo de carregamento (o `sistema.gd` observa o estado do notebook; nenhum gancho no notebook). **Mosaico:** quando a abertura do quarto acaba (inteira ou pulada), o escritório 2D aparece em blocos grandes que vão ficando nítidos em 1,7 s (`transicao_genero.gd`, shader sobre a tela; `bloco_mosaico` é pura e testada).
- **Relógio do Dia 1:** o rótulo da fase mostra a hora do andar (08:50 na chegada, 23:59 no Núcleo).
- **Célula voando:** ao concluir um andar, a célula dele voa do meio da tela até o HUD.

## Terceira rodada: controle, tutorial, abertura lembrada, certificado e acabamento

Tudo em `scripts/sistema/` e criado pelo `sistema.gd`: **nenhum gancho novo** no `game.gd` nem no menu.

- **Controle (gamepad)** (`controles.gd`): o jogo lê teclas, então o controle vira teclas com `Input.parse_input_event`. Analógico esquerdo e direcional = A/D/W/S; A = Espaço; X = E; B = Shift (rolar); LB, Y e RB = 1, 2 e 3 (respostas dos desafios); Start = Esc (pausa e sair). Histerese no analógico (liga em 0,5, solta em 0,3), duas fontes na mesma tecla não se soltam uma à outra, desligar ou desconectar solta tudo; nenhum botão aperta atalho de depuração (B, L, J, F1, F5). Opção "Controle (gamepad)". Não há tela para remapear teclas.
- **Tutorial do primeiro dia** (`tutorial.gd`): quatro pedidos no alto da tela, um de cada vez (correr 0,8 s, pulo duplo, rolar, conversar), com "Muito bem!" entre eles; Tab pula. Só começa depois de 1,5 s de recepção livre, some enquanto há diálogo, desafio, luta ou cena e para com a pausa. Quem continua um save já o tem como feito. O progresso (`somar`, `completo`) é lógica pura.
- **Abertura lembrada:** depois da primeira vez que a cena do quarto acaba (ou é pulada), o jogo liga "Pular a abertura" sozinho; da vez seguinte, "Iniciar" e "Novo jogo" escurecem direto para o jogo (o `sistema.gd` chama `skip()` do menu uma vez). Dá para desligar nas Opções para rever a cena.
- **Certificado de efetivação** (`certificado.gd`): quando o final chega ao "FIM — obrigado por jogar" (`game_won`), gera `user://certificado_efetivacao.png` (1600 × 1132) e, se existir, `Imagens/Nodulo_Cells_certificado.png`, e avisa na tela 3 s depois. Mostra andares visitados, células reunidas, acertos nos três desafios e a data. Desenha em 800 × 566 com as fontes no tamanho original e amplia 2× sem suavizar (as fontes bitmap só ficam nítidas assim). Só com janela. Foto: `tools/sistema/fotos_sistema.gd -- <pasta> <certificado|mosaico|tutorial|opcoes>` (não grava em Imagens nem nas opções).
- **Música tensa e reverb:** na triagem e no quadro de riscos (os que têm relógio) a faixa acelera 4% (`tensao_pitch`, sobe e desce em ~1,7 s); o duelo tem faixa própria. Os efeitos ganham reverb do tamanho da sala de cada andar (`data/musica_andares.json`, `reverb`: de 0,3 no Laboratório a 0,9 no Data Center).
- **Fontes** (`glifos.gd`): as fontes bitmap do Dead Cells não têm "•" nem travessão, e o Godot desenhava um quadrado com o código (rótulo da fase, banner de cada andar, rodapés). O `sistema.gd` copia o glifo do ponto médio e o do hífen para o lugar deles em todas as fontes do jogo (que `dc_assets.gd` guarda uma vez só).
- **Vozes do SSF2 nos balões:** já estão no `dc_sfx.gd` do working tree (outra sessão, `VOICES` com `ssf2_*`), ainda sem commit; não mexi.

## Quarta rodada: elevador, planta e glitch do personagem

- **Elevador** (`elevador_vfx.gd`, criado pelo `sistema.gd`): a viagem dura de 1,5x a 2,8x o tempo antigo conforme os andares cruzados (`Poco.escala_da_viagem`, uns 3 a 6 s). Por cima do poço: linhas de velocidade na cor do universo de destino, faíscas nos trilhos, clarão a cada andar que passa (no máximo 2 por segundo), vinheta, visor neon e onda de luz na chegada. "Reduzir efeitos" corta os clarões e metade da força.
- **Planta dos andares:** o painel do elevador mostra um corte do prédio com os andares empilhados, a célula de cada universo, a cabine que desliza até o andar escolhido e o que falta para liberar. As teclas são as mesmas (W/S/E/Esc).
- **Glitch estilo Aranhaverso** (`glitch_aranhaverso.gd`, efeito `spider_verse`): o estagiário se parte em duas cópias, magenta e ciano, que saltam de lugar em poucos quadros por segundo, e às vezes o corpo é fatiado em faixas que escorregam. O `glitch_sprites.gd` passa a pedir esse efeito e um efeito de mundo/tela (rasgo, blocos, piso, ondas, RGB) sozinho, mais vezes e por mais tempo quanto maior a intensidade, em vez de depender só das janelas do roteiro. Sem flashes; no modo Reduzir efeitos a separação cai para 3 px.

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

Tela para remapear teclas (o controle está feito, a troca de teclas não) e a variação da música por vida ou tempo restante nos desafios (hoje é liga/desliga: acelera 4% enquanto o desafio dura).
