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

## Quinta rodada: elevador no Subsolo, viagem com poço, glitch com cacos e glitch no Subsolo inteiro

- **Elevador que sumia no Subsolo:** as áreas 1 a 6 do Subsolo escondem o `dc_world` e desenham a própria cena, então a cabine por onde o estagiário desceu não era desenhada (sobrava só o aviso "E Elevador"), e só voltava no fim do Data Center. O `elevador_subsolo.gd` desenha o batente, o visor e as portas na antecâmara, no mesmo lugar e com o mesmo desenho do `dc_world` (duas instâncias: atrás e na frente do estagiário). Só aparece quando o Subsolo está ativo, na antecâmara e com o mundo normal escondido.
- **Viagem em três fases** (`elevador_vfx.gd`, `elevador_som.gd`): arrancada (até 14% do caminho), cruzeiro e freada (depois de 82%). Entre 16% e 84% o poço cobre a tela e a troca de sala fica escondida: painéis e vigas em paralaxe, cabos, trilhos com brilho que corre, uma porta com plaquinha para cada andar que o estagiário cruza (na velocidade real, a mesma curva do visor) e a cabine tremendo com o estagiário dentro (o último quadro do sprite dele). A luz da cabine cai um instante na arrancada. A câmera do jogo treme pelo `dc_fx.shake` na arrancada, a cada andar, na freada e na chegada. Sons sintetizados por cima dos efeitos do Dead Cells que o `dc_sfx` já toca: zumbido que sobe de tom com a velocidade, tranco, batida de metal por andar (no máximo 4 por segundo), rangido de freio e um sino mais cheio. "Reduzir efeitos": tremor em 30%, sem faíscas, sem clarões e sem a queda de luz.
- **Glitch do estagiário, segunda versão** (`glitch_aranhaverso.gd`, desenho em `glitch_sprites.gd`): o estagiário fica preso a 12 quadros por segundo durante o efeito e, a cada quadro, sorteia camadas: de 2 a 4 cópias coloridas (ciano, magenta, amarelo, verde), cacos de polígono do próprio sprite deslocados e às vezes pintados de uma cor, polígonos de cor chapada em volta do corpo com linhas finas ligando os vértices, troca de cor chapada do corpo, da cabeça ou das pernas (às vezes preto) e as fatias que escorregam. Parte dos quadros sai limpa, menos quanto mais forte o efeito. Tudo se mede pela caixa opaca do sprite, não pelo quadro inteiro. Nos picos (parâmetro `burst`) a tela ganha por três quadros um pontilhado rosa de meio-tom e uma estrela de contorno (`quadrinho.gd`). O efeito agora conta como 1 flash no catálogo (a rajada); no modo Reduzir efeitos a separação cai para 3 px e a rajada some.
- **Glitch no Subsolo inteiro:** o gerenciador só ligava em alarme, descer e corredor e o roteiro não tinha atos para o Subsolo. O `assets/glitch/timeline.json` ganhou os atos S1 a S6 (uma por área, na ordem do mapa) e S7 (o corredor), com a intensidade subindo de 0,50 até 0,90 na fuga em chamas, janelas de efeitos sorteados em cada um e um pico de `spider_verse` no apagão da chegada e na entrada de cada área. O diretor ganhou o portão `area` (só vale com o jogador naquela área), e o `sistema.gd` liga o gerenciador se o Subsolo começar por outro caminho (save, atalho).
- **Sons de glitch** (`sfx_glitch.gd`, `data/glitch_sfx.json`, `assets/audio/glitch_sfx/`): seis sons cortados de um arquivo único que o autor forneceu (origem e licença não confirmadas; ver o `LEIAME.md` da pasta e `CREDITOS.md`). Foram ligados aos efeitos pelo som medido, sem ouvir:

| Som | Duração | Medida | Efeitos |
|---|---|---|---|
| 1 | 1,0 s | chiado agudo e picotado (centro de energia em 4 kHz, 16 rajadas) | `rgb_split`, `block_corrupt`, `h_tear` |
| 2 | 1,2 s | médio e gaguejante (3 kHz, 14 rajadas) | `tile_corrupt`, `pixelate`, `datamosh`, `block_corrupt` |
| 3 | 1,7 s | começa agudo e desce a 500 Hz | `wave_warp`, `sprite_dissolve`, `datamosh`, `h_tear` |
| 4 | 1,6 s | sobe até o golpe (pico em 86%) | subida do `spider_verse` longo |
| 5 | 0,9 s | pancada forte (pico em 14%) | `spider_verse`, `flash_hit`, `shockwave` |
| 6 | 1,6 s | estática muito aguda (8 kHz) | `scanlines_crt`, `vhs_tracking`, `static_noise` |

Os efeitos que já tinham som próprio sintetizado (`static_burst`, `data_chirps` e companhia) ficaram de fora. Se um som não combinar, basta trocar o número em `data/glitch_sfx.json`.

Limites: só o estagiário ganha os cacos e as cópias (os NPCs e chefes seguem só com os efeitos de mundo e de tela que já existiam); nenhum dos sons novos foi ouvido por quem escreveu, e a tabela acima é palpite medido.

## Sexta rodada: elevador v3, slots de save, painel de debug e quadrados

- **Painel de debug do glitch:** quem joga pelo `jogar.sh` usa o Godot de depuração, e o gerenciador de glitch liga o painel de texto (FPS, lista de efeitos, eventos) por cima do jogo inteiro. O `sistema.gd` o esconde no instante em que o glitch liga; F1 ainda mostra e `--glitch-debug` deixa ligado.
- **Quadrados:** uma varredura de todos os textos contra as 8 fontes achou `★ ⚠ ♪ ● □ ◄ ✓` e os blocos `█ ▓ ▒ ░ ▀ ▄ ▌ ▐` (usados na corrupção de falas) sem glifo, nem na reserva do Godot. O `glifos.gd` copia para o lugar deles um parecido da própria fonte (`* ! o O < v # % : ^ _ |`).
- **Elevador v3** (`elevador_vfx.gd`, `elevador_som.gd`): a cabine agora é a arte do elevador do jogo (a mesma do `dc_world`, ampliada 2,1x, com o visor mostrando seta e andar). O poço ganhou treliças em X nas duas paredes, tiras de luz que correm, um contrapeso que desce ao contrário (anda o dobro), halo na cor do universo nas portas dos andares e brasas subindo. Sons: zumbido de motor com harmônicos até 700 Hz (para ter presença em alto-falante de notebook) cujo tom sobe com a velocidade, `whoosh` e batida a cada andar, `clunk` e acorde de três sinos na chegada. "Reduzir efeitos" corta brasas, faíscas, clarões e a queda de luz.
- **Slots de save** (`salvar.gd`, `painel_slots.gd`): três slots (`user://save_1.cfg` a `save_3.cfg`; o `save.cfg` antigo vira o slot 1 na primeira vez, só no jogo de verdade). O menu agora é sempre Jogar / Opções / Créditos / Sair; "Jogar" abre três cartões com andar, missões feitas, data e barra de progresso, ou "VAZIO". Slot vazio: Enter começa jogo novo com a abertura. Slot cheio: Enter abre Continuar / Apagar (apagar pede confirmação). A pausa ganhou "Salvar agora". O autosave grava no slot em uso. O jogo não liga mais "Pular a abertura" sozinho depois da primeira vez (era isso que fazia o jogo pular a cena sem o jogador pedir); pular é escolha nas Opções.
- **Gancho novo no menu** (`scripts/intro/intro_quarto.gd`, fora do git como o resto da pasta): `signal jogar_pedido` e o caso `"Jogar"` em `_choose`, que emite o sinal; o `sistema.gd` abre os slots.
- **Gravador de vídeo** (`tools/sistema/gravar_rodada.gd`): joga como um jogador e grava com áudio (`--write-movie`): `elevador`, `subsolo`, `personagem` e `slots` (esta usa saves de demonstração, nunca os de quem joga).

## Sétima rodada: instabilidade da realidade

O glitch deixou de ser só um filtro na tela e passou a mexer no mundo. `scripts/glitch/realidade.gd` (criado pelo `sistema.gd`) guarda os eventos; `realidade_campo.gd` tem as contas (puras, testadas); `realidade_frente.gd` desenha a linha de frente por cima do mundo; `data/instabilidade.json` tem os presets (`rachadura`, `duas_realidades`, `varredura`), a velocidade e o atraso de cada categoria (objetos, personagens, parede, chão, frente, exterior) e o peso de cada operador por categoria.

Um evento nasce num ponto (a mesa da Diretoria quando o alarme toca) e se espalha como uma frente: cada objeto é alcançado quando a frente chega, na ordem mesa, objetos e personagens, parede, chão, exterior pela janela, e no fim parte dos objetos some por quadros antes de tudo voltar. A direção de arte segue o plano das silhuetas do Imageworks: o shader `assets/shaders/realidade_tinta.gdshader` (posto nas camadas do mundo só enquanto há evento) faz de cada coluna de 8 px uma pingada de tinta do teto ao chão, de ponta fina e com veia clara, e repinta o que está acima da ponta com um mapa de gradiente de três cores por preset (rachadura em violeta, magenta e ciano; duas realidades em azul, laranja e verde-água; varredura em azul e rosa), com variação por coluna como pincelada. No fim do evento as pingadas sobem. Por objeto sobram só os operadores de posição: deslocar, duas cópias fora de registro (ciano e magenta, 3 a 8 px para os lados), inclinar, inverter (exterior) e sumir. A borda leva pontilhado de quadrinho e pingos de tinta preta (`realidade_frente.gd`). Em quadros presos a 12 por segundo, com no máximo uma volta ao desenho original a cada 6 quadros. Nada é guardado nem alterado: a distorção só existe na hora de desenhar e o material sai das camadas no fim, então a volta ao normal é perfeita. As camadas de tela só complementam: o disparo pede `rgb_split` e `h_tear`, e quando a frente chega ao estagiário ele ganha o `spider_verse`; os sons do glitch tocam no disparo e na chegada. A paleta do boneco ficou fria (ciano, magenta, violeta, verde). O elevador usa `grade_tritone.gdshader` na viagem para ter a mesma paleta. "Reduzir efeitos" corta a força para 60%, as voltas ao desenho original, a inversão, o pontilhado e os pedidos de tela.

Ganchos: `dc_world._draw_tex` e `_tile` (o `dc_world` roteia céu, lua, nuvens, prédios, placas e postes por `_draw_tex`) e `subsolo._prop` e `_asset_rect`. O gancho dos personagens (`dc_world._draw_actors`) está só na cópia de trabalho, junto com as mudanças da outra sessão naquele arquivo; o teste `tests/test_realidade.gd` confere os personagens e precisa dele. Nas áreas 1 a 6 do Subsolo o shader vai na cena inteira (tudo ali é desenhado à mão), então lá a lavagem aparece, mas os deslocamentos e cópias por objeto quase não.

Gravar: `tools/sistema/gravar_rodada.gd -- realidade` (alarme da Diretoria) e `-- subsolo`.

## Oitava rodada: impacto do duelo, sons que variam e primeiro passo do mundo gerado

`andares_duelo.gd` (duelo do Colecionador na Diretoria): ele carrega por 0,4 s antes de cada disparo (anel que fecha na mão e brilho que cresce); o disparo solta clarão, anel de choque, leque de faíscas e um tranco na câmera; a célula sai a 1050 px/s e freia até 300, com rastro e esticada pela velocidade; o impacto no estagiário solta clarão, dois anéis, faíscas com gravidade e cacos, congela 0,07 s, empurra o estagiário para trás e toca a pancada; a célula que bate na parede também solta faíscas. Gravar: `gravar_rodada.gd -- duelo`.

Sons: cada efeito de glitch tem 3 ou 4 sons (`data/glitch_sfx.json`), tom de 0,8 a 1,25, variação de volume e de ponto de partida, e o mesmo som quase nunca toca duas vezes seguidas; o elevador também varia tom e volume. A lavagem de tinta ficou localizada (só parte das colunas pinga, até 130 a 480 px, e uma mancha em volta da origem) e os eventos duram de 3,5 a 4 s.

Mundo gerado, primeiro passo: `scripts/subsolo/subsolo_gerador.gd` monta a rota de plataformas do poço de subida (`poco_b`) a cada partida (passos de 100 a 120 px, vão de até 200 px entre as bordas, plataformas que caem nunca seguidas, ramos laterais, e a ponte que desaba continua ligada). O `subsolo_mapa.gd` só usa o gerador com `Mapa.gerar` ligado, que fica desligado sem janela, então os testes seguem com a rota do JSON. O corredor dos racks virou um labirinto de 5 x 3 salas (`labirinto` e `ligacoes` no mesmo arquivo): um labirinto sorteado a cada partida (percurso em profundidade e laços), com portas nas paredes e poços com 5 degraus de 120 px entre as fileiras, tudo numa área só de 6000 x 2160, sem recarregar entre as salas. As duas passagens do meio da fileira de baixo são sempre paredes, então não há como ir reto até a saída. As paredes (`solidos`) são sólidas para o estagiário (`subsolo.gd` chama `Gerador.empurrar` a cada quadro de física) e a porta da saída só vale na sala de baixo (`y_min`). Testes: `test_subsolo_gerador.gd` e `test_subsolo_labirinto.gd`; gravar: `gravar_rodada.gd -- labirinto`. Ainda falta ligar assim as outras áreas e as alas do Núcleo, tetos sólidos, profundidade em camadas (parallax) e salas especiais (loja, secreta) com saídas encaixadas.

## Nona rodada: menos glitch e setas para onde ir

A pedido do usuário as pingadas de tinta que desciam pelas paredes saíram (sobrou só a mancha em volta da origem do evento), a borda com pontilhado só aparece no estalo do começo (0,7 s), os eventos periódicos da realidade ficaram raros (a cada 25 a 45 s) e as janelas aleatórias do glitch (`assets/glitch/timeline.json`) ficaram 2,5 vezes mais espaçadas. A seta-guia (`scripts/sistema/guia.gd`, criada pelo `sistema.gd`) aponta para quem dá a missão pendente da sala, para o item mais perto, para o elevador com a sala concluída, para a saída das áreas do Subsolo e, no labirinto, para a próxima porta ou poço do caminho; fora da tela ela fica na borda. Teste: `tests/test_guia.gd`.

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


## Nona rodada: jornada de 90 dias, treinamentos regulatórios e a moldura de Jogador Nº 1

Esta rodada traz para dentro do jogo o que veio da mentoria com a Ane (Quinto Andar) e da mentoria do especialista Antonio Guaranys.

- **Moldura:** o prédio é o Nódulo-Verso, um metaverso de onboarding em que cada andar é um mundo de jogo, inspirado em Jogador Nº 1 (sem reproduzir personagens nem falas). O texto está em `data/onboarding_config.json` (`meta.wrapper_narrativo`), no menu e na primeira fala da Guilhermina.
- **Treinamentos regulatórios jogáveis:** ciber (com tempo por e-mail, como a simulação de phishing do Hacker Rangers), LGPD, assédio, compliance e fraude, em `data/regulatorias.json` e `scripts/regulatorias/regulatoria.gd`. Cada NPC (`treinamento` no JSON) abre o seu ao fim do diálogo. Errou, o jogo explica e a carta volta no fim da fila; só termina com tudo certo (conclusão de 100%). A medalha vem do acerto de primeira e a nota de utilidade (NTS) fecha o treinamento.
- **Indicadores sem vitrine** (`scripts/regulatorias/kpis.gd`, painel em `kpi_hud.gd`, tecla [H]): conclusão regulatória, utilidade (NTS), rampagem, e um sinal de risco de evasão antes do dia 90 montado com os dois padrões de turnover citados (pouca liderança por perto e quebra de expectativa). O jogo não mede turnover de verdade.
- **Trilha de 90 dias:** pontos de contato nos dias 1, 5, 15, 45 e 90 abrem uma pesquisa de um clique depois de 25 s de jogo livre, e a ofensiva (dias seguidos jogando, como no Duolingo) é guardada em `user://kpis.cfg`.
- **Abertura:** a cena 3D ficou só com as animações feitas à mão (porta, luz, sons) e o celular com as mensagens; o movimento capturado do vídeo saiu.
- Gravar: `... gravar_rodada.gd -- jornada` (e `-- abertura`). Testes novos: `test_regulatorias`; `test_intro_quarto` e `test_terralux_integration` foram adaptados.

## Décima rodada: Central de Chamados (Sala de Problemas)

Um modo de conversa difícil com esquiva, 100% original, que treina as soft skills que as empresas avaliam em estagiários (comunicação, pensamento crítico, resolução independente de problemas, gestão de agenda, resiliência e flexibilidade) e liga cada problema a um padrão de turnover dos primeiros 90 dias.

- **Como entra no jogo:** o NPC "Central de Chamados", no Open Space, tem `"treinamento": "chamados"`; `sistema.abrir_treinamento` roteia esse id para `scripts/conflito/conflito_tela.gd` (sem mexer no `game.gd`). Os cinco chamados são opcionais; a missão `chamados_resolvidos` (específica, dia 10) conclui com três resolvidos.
- **Os cinco chamados** (`data/conflito.json`), cada um com a promessa da vaga que representa: A Cadeira Vazia (1:1 semanal com o gestor), Digitando... (feedback específico), Oferta Brilhante (plano dos 90 dias), Pilha de Pedidos (prioridades combinadas) e Prazo Rachado (prazo avisado cedo).
- **Laço de turno:** quatro verbos (Ouvir, Investigar, Propor, Combinar), tensão do problema que muda o padrão de ataque, estresse da Célula dourada nas batidas, vitória em "Problema resolvido" e derrota gentil com dica, nova tentativa e Modo Apoio depois de duas falhas. "Reduzir efeitos" anda os ataques na metade da velocidade.
- **Padrões de esquiva** (`conflito_padroes.gd`): oito funções puras do tempo, com colisão círculo a círculo. `tools/conflito/simular_padroes.py` prova com busca de rota que todos têm saída (jogador a 120 px/s, folga de 6 px); `tests/test_conflito.gd` repete a prova em grade mais grossa.
- **Depois de cada chamado resolvido:** a checagem de realidade ("No seu estágio de verdade, isso acontece?": Acontece, Não acontece ou Ninguém me falou). Os KPIs guardam `conflitos{}` e `checagens{}`; o painel [H] ganhou o radar hexagonal das seis soft skills e a medalha Resolução; `Kpis.para_rh()` e `exportar_rh()` entregam o JSON para o futuro Painel RH.
- **Arte e som:** `tools/conflito/gerar_sprites.py` e `tools/audio/gerar_conflito_audio.py`; depois de gerar, rode `godot --headless --import`.
- Gravar: `... gravar_rodada.gd -- conflito`. Teste novo: `test_conflito`.

## Décima rodada: Promessa Jogável

O diferencial do pitch: cada promessa da vaga já é um chamado jogável na Central de Chamados, e agora o RH enxerga qual promessa quebrou antes de o estagiário ir embora, e os dois lados conversam.

- **Pacote da empresa** (`data/pacotes/nodulo_br.json` e `nodulo_pt.json`, lidos por `scripts/jornada/pacote.gd`): empresa, lei de dados (LGPD ou RGPD), canal de ética, vaga com cinco promessas (cada uma com dono, chamado e dia), gatilhos e mudanças de versão. Trocar Brasil por Portugal troca de verdade o treinamento de LGPD pelo de RGPD (cartas próprias, com CNPD, 72 horas e encarregado de proteção de dados), porque `Regulatoria.carregar()` aplica o override do pacote ativo. `Pacote.validar()` confere campos, ids de chamados e treinamentos e a coerência das cartas.
- **Celular de mão dupla** (tecla [M], `celular_hud.gd`; estado em `jornada.gd`): conversa com o "RH Nódulo". No dia 1 chegam as boas-vindas e as promessas da vaga. A checagem de realidade "Não acontece" ou "Ninguém me falou" aciona os gatilhos do pacote: o do estagiário chega na hora com 2 ou 3 botões de resposta, e a resposta fica gravada e volta para a Mesa. A pílula da jornada ganha o selo de mensagem não lida e um aviso aparece quando chega mensagem. Tudo vai para `user://jornada.cfg` só quando o jogo é jogado de verdade.
- **Mesa do RH** (tecla [G], `mesa_rh.gd`): cabeçalho fixo "MESA DO RH · DEMONSTRAÇÃO". Quatro abas: placar da promessa por área, coorte e risco, gatilhos e pacote. A coorte de 24 estagiários (`data/demo_coorte.json`) é simulada e determinística, e a tela diz isso o tempo todo. A visão padrão é agregada por promessa; a lista individual fica atrás do aviso de dado sensível. Os gatilhos têm o botão "Enviar ao gestor" ou "Enviar ao estagiário", que empurra a mensagem para o celular. A aba do pacote alterna Brasil e Portugal e publica a atualização v1.1. A linha "Você (real)" fica separada, no rodapé, e vem dos KPIs de quem joga.
- **Risco como regra aberta** (`Kpis.motivos_risco`): promessa que não acontece vale 1 ponto e, se o dono é o gestor, 2 (pouca liderança por perto); pulso 2 ou menos vale 2; utilidade abaixo de 3, ofensiva quebrada e conclusão abaixo de 40% depois do dia 15 valem 1 cada. De 2 a 4 pontos é médio e 5 ou mais é alto, sempre com o motivo por extenso. É um sinal, não uma previsão, e `Kpis.risco()` continua igual.
- **Publicar atualização:** a versão nova do pacote devolve ao estagiário só o item alterado (o treinamento marcado como "revisar" fica pendente de novo e aparece no painel [H]) e manda a mensagem para o celular.
- Gravar: `... gravar_rodada.gd -- mesa`. Testes novos: `test_pacote`, `test_jornada` e `test_mesa_rh`.

## Décima primeira rodada: Jogador Nº 1 como base, metodologia e apresentação

- **As Três Chaves** (`scripts/regulatorias/chaves.gd`): a meta do Nódulo-Verso, no estilo de Jogador Nº 1, mas com nomes e símbolos próprios. A Chave da Conformidade abre com os 5 treinamentos regulatórios, a da Conversa com 3 chamados resolvidos na Central, a do Núcleo ao salvar o Núcleo no Subsolo. A célula dourada do Laboratório é o Ovo. O Atalho de Onboarding (a empresa rival da planilha e do PDF) perde quando as três abrem. Cada chave vira aviso na tela e mensagem do RH no celular, uma vez só; o painel [H] mostra as chaves, o Ovo e a barra do vilão.
- **Metodologia no menu:** o item "Metodologia" explica por que o jogo ajuda o estagiário, como funciona (objetivo claro, regra que ensina, resposta rápida) e quais estratégias usa, com as referências das mentorias.
- **Apresentação** (`docs/apresentacao/apresentacao.html`): ganhou as telas de Jogador Nº 1, da dor, do método, das estratégias e do que o estagiário ganha, mais os vídeos da jornada, da Central de Chamados, da Mesa do RH e das tarefas do Subsolo. Os números e a linha do tempo foram atualizados até 09/11.
- Testes novos: `test_chaves`.
