<div align="center">

# NÓDULO CELLS

**Onboarding de estagiários, num prédio onde cada andar é um jogo.**

🏆 **1º lugar no Games on Go — Modo História (Mileto)**

[**⬇️ Baixar para Windows**](https://github.com/akira113p/nodulo-cells/releases/latest/download/NoduloCells-Windows.zip) · [Todas as versões](https://github.com/akira113p/nodulo-cells/releases) · [Créditos](CREDITOS.md)

![Recepção da Nódulo](docs/readme/recepcao.jpg)

</div>

---

## O jogo

Você é o estagiário no primeiro dia na **Nódulo**, um prédio de escritórios onde **cada andar é uma fase**: Térreo (Recepção), Open Space, Laboratório de Jogos, Segurança, Crise, Diretoria, o 6º andar (Centro de Operações) e o Subsolo (Data Center). O elevador só libera o próximo andar quando a fase atual termina.

No fim, o banco de dados central da empresa entra em colapso e alguém precisa entrar no Núcleo para segurá-lo por dentro. O estagiário se oferece, desce ao Subsolo, e o quadro 2D se parte como vidro enquanto a câmera voa para dentro de um cenário 3D, até o epílogo de volta ao 2D.

Cada andar ensina uma parte do onboarding de verdade: cultura, acessos, segurança (triagem de phishing), comunicação de prazos e pedir ajuda cedo.

| | |
| :---: | :---: |
| ![Open Space](docs/readme/open-space.jpg) | ![Auditoria de Segurança](docs/readme/seguranca.jpg) |
| **Open Space** — pergaminhos, colegas e missões | **Auditoria de Segurança** — phishing e luta de chefe |
| ![Diretoria](docs/readme/diretoria.jpg) | ![Subsolo](docs/readme/subsolo-combate.jpg) |
| **Diretoria** — o desafio do Colecionador | **Subsolo** — combate no Data Center |

![Diálogo e fim de fase](docs/readme/dialogo.jpg)

## Como jogar

1. Baixe o **[NoduloCells-Windows.zip](https://github.com/akira113p/nodulo-cells/releases/latest/download/NoduloCells-Windows.zip)** (cerca de 300 MB).
2. Extraia o `.zip` e abra o **`NoduloCells.exe`**. É um arquivo só, não precisa instalar nada nem ter o Godot.
3. A primeira tela demora alguns segundos para abrir, porque o jogo carrega todos os andares.

> **Windows SmartScreen:** como o executável não é assinado, o Windows pode mostrar "O Windows protegeu o computador". Clique em **Mais informações → Executar assim mesmo**.

**Requisitos:** Windows 10/11 64 bits, placa de vídeo com suporte a Vulkan, uns 2 GB de RAM livres e cerca de 1 GB de disco.

### Controles

| Tecla | Ação |
| :--- | :--- |
| `A` / `D` | correr |
| `Espaço` | pulo duplo (também confirma nos menus) |
| `Shift` | rolar |
| `E` | conversar, abrir portas, chamar o elevador, usar objetos |
| `W` / `S` | escolher o andar no elevador |
| `X` / `Z` / `Q` | golpe, estilingue e café (combate do Subsolo) |
| `1` `2` `3` | respostas nos desafios |
| `P` ou `Esc` | pausa |
| `F1` | menu de admin, para pular de andar e testar |

Também funciona com **controle** (analógico, `A` pula, `X` interage, `B` rola, `Start` pausa). O jogo salva sozinho; o botão **Continuar** aparece no menu.

## Rodar pelo código

Precisa do [Godot 4.7](https://godotengine.org/download). Abra a pasta no editor e rode, ou:

```bash
godot --path .
```

Para gerar o executável do Windows (precisa dos *export templates* instalados):

```bash
godot --headless --export-release "Windows Desktop" build/NoduloCells.exe
```

As notas técnicas (estrutura de pastas, como mudar o escritório, o personagem e a história) estão em [docs/DESENVOLVIMENTO.md](docs/DESENVOLVIMENTO.md). As decisões de design estão em [DECISIONS.md](DECISIONS.md).

## Equipe

**Marina**, **Caio** e **Samuel**.

## Aviso sobre material de terceiros

Este é um **trabalho acadêmico, sem fins lucrativos**. O escritório é pixel art original, mas parte dos sprites, sons, interface e modelos foi lida dos arquivos de jogos existentes (Dead Cells, Super Smash Flash 2, GTA San Andreas, Minecraft, ULTRAKILL e Dark Souls), além de pacotes CC0. Todos os direitos desses materiais pertencem aos respectivos donos. As origens e licenças estão em [CREDITOS.md](CREDITOS.md). Se você é titular de algum direito e quer que algo seja removido, abra uma *issue*.
