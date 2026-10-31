# Notebook Windows 11 no Open Space

No Open Space (2º andar do prédio, fase 2), `[E]` na mesa do `desk_dual` senta o estagiário e abre um Windows 11 pixel.
`Esc` desliga e levanta.

## As 5 tarefas
1. **Ligar**: boot com "Instalando atualização N de 347…" e logon.
2. **Email**: ler os 3 emails e responder o do RH.
3. **Arquivos**: arrastar os 5 arquivos de Downloads para a pasta certa (Onboarding, Contratos, Fotos).
4. **Intranet**: no navegador, `intranet.nodulo.local`, usuário e senha provisória (vem no email do Mestre Forja).
5. **Setup**: no terminal, `nodulo setup --dia1` (veja `help`).

As 5 tarefas + os 3 pergaminhos concluem a missão `notebook_configurado` e o elevador libera o 3º andar.

## Segredos e humor
`confidencial.txt` na área de trabalho, `nodulo.local/forja` no navegador, Paint negado, antivírus, licença do Office
e Teams (pop-ups), busca do menu iniciar que sempre sugere o Bing.

## Onde fica cada coisa
| Caminho | O que é |
| :--- | :--- |
| `scripts/win11/` | desktop, janelas, barra, menu iniciar, boot, pop-ups e os 5 apps |
| `scripts/win11/win11_andar.gd` | a ligação com o jogo (sentar, desktop, Esc, missão) |
| `data/win11_conteudo.json` | emails, arquivos, intranet, terminal e o confidencial |
| `assets/audio/win11/` | 14 sons do Windows 11 (fonte: realmofdarkness.net) |
| `tools/win11/aplicar_config.py` | liga a missão e o elevador no `data/onboarding_config.json` (idempotente) |
| `docs/win11/ganchos_game.patch` | os ganchos no `scripts/game.gd` |

## Ganchos e config (arquivos de outras sessões)
`scripts/game.gd` e `data/onboarding_config.json` têm mudanças de outras sessões e **não são commitados** por esta
feature. Para reaplicar num checkout limpo:

```bash
patch -p1 < docs/win11/ganchos_game.patch   # a partir da raiz (paths a/scripts/game.gd)
python3 tools/win11/aplicar_config.py
```
Nas ferramentas `tools/glitch/capturar_fusao.gd`, `rodar_cena.gd` e `capturar_efeitos.gd`, a lista de missões ganhou
`"notebook_configurado"` depois de `"dossies_cultura"` (também sem commit).

## Vídeo
`docs/win11/captures/win11.webm` mostra o fluxo inteiro (anda até a mesa, liga, email, arquivos com o antivírus, intranet, setup, desliga).
Para regravar (precisa de janela):

```bash
godot --path . --write-movie docs/win11/captures/win11.avi --fixed-fps 30 --script res://tools/win11/capturar_win11.gd
```

## Testes
`tools/glitch/rodar_testes.sh win11`
