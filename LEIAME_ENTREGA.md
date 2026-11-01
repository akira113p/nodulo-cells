# Nódulo Cells — pacote de entrega (Linux)

Onboarding de estagiários num prédio onde cada andar é um jogo. Trabalho acadêmico, sem fins lucrativos.

## Como jogar

1. Descompacte a pasta (os dois arquivos precisam ficar juntos): `nodulo_cells.x86_64` e `nodulo_cells.pck`.
2. No terminal: `chmod +x nodulo_cells.x86_64 && ./nodulo_cells.x86_64`.
3. A primeira tela demora uns 10 a 25 segundos para abrir (o jogo carrega todos os andares). Não é preciso instalar o Godot.

**Requisitos:** Linux 64 bits, placa de vídeo com Vulkan (testado numa Intel UHD 620, 1280×720), cerca de 1 GB livre.

## Teclas

| Tecla | O que faz |
| :--- | :--- |
| `A` / `D` | correr |
| `Espaço` | pulo duplo (também confirma nos menus) |
| `Shift` | rolar |
| `E` | conversar, abrir portas, chamar o elevador, usar o notebook, impressora, bebedouro, fliperama |
| `W` / `S` | escolhem o andar no elevador |
| `P` ou `Esc` | pausa (quando nada está aberto): continuar, opções, reiniciar andar, menu principal |
| `Esc` | dentro de um desafio, luta ou notebook: sai ou pula |
| `1` `2` `3` | respostas nos desafios (triagem, quadro de riscos, duelo) |
| `Tab` | pula o tutorial do primeiro dia |
| `F1` | menu de admin (pular de andar, para quem for testar) |

**Controle (gamepad):** analógico esquerdo ou direcional = andar (e escolher nos menus); `A` = Espaço (pular, confirmar); `X` = E (conversar, usar); `B` = Shift (rolar); `LB`, `Y` e `RB` = 1, 2 e 3 (respostas dos desafios); `Start` = Esc (pausa, sair). Dá para desligar nas Opções.

O jogo salva sozinho ao concluir uma missão e ao chegar num andar (`~/.local/share/godot/app_userdata/`, pasta `Nódulo Cells…`). "Continuar" aparece no menu quando há save. As opções (volumes, tela cheia, reduzir efeitos, pular a abertura, controle) ficam no painel Opções do menu e da pausa. Depois da primeira vez que a abertura do quarto passa, o jogo a pula sozinho (Opções → "Pular a abertura" desligado para rever). Ao chegar ao fim do jogo ("FIM — obrigado por jogar"), ele gera o certificado de efetivação em PNG (`certificado_efetivacao.png` na mesma pasta do save e, se existir, `Nodulo_Cells_certificado.png` na pasta Imagens).

## O que tem

Sete andares: Recepção, Open Space (com um notebook Windows 11 de verdade), Laboratório de Jogos (fliperama jogável), Auditoria de Segurança (triagem de phishing e luta do Meta Knight), Sala de Crise (quadro de riscos e luta do Ganondorf), Diretoria (duelo de perguntas do Colecionador) e o Subsolo (o Data Center e o final). Cada andar ensina uma parte do onboarding: cultura, acessos, segurança, comunicação de prazos e pedir ajuda cedo.

## Aviso sobre os arquivos de terceiros

Este pacote contém arquivos lidos dos jogos originais com engenharia reversa (REA), para uso acadêmico e sem fins lucrativos: Dead Cells (Motion Twin / Evil Empire), Super Smash Flash 2 (McLeodGaming), GTA San Andreas (Rockstar Games), Minecraft (Mojang / Microsoft), ULTRAKILL (Hakita / New Blood Interactive), Dark Souls (FromSoftware / Bandai Namco), além de pacotes CC0 do OpenGameArt. As origens, os hashes e as licenças estão em `CREDITOS.md` e em `assets/rea/*/REA_PROVENIENCIA.json` do projeto. **Não publique este pacote**: a entrega é privada, para avaliação.

## Como foi gerado

`godot --headless --export-release "Linux" build/nodulo_cells.x86_64` com o preset do `export_presets.cfg`. O template de exportação Linux foi baixado com `tools/baixar_template_linux.py`.
