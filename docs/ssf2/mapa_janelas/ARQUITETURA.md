# Arquitetura: palco "Área de Trabalho" (Janelas OS), apps que caem e a demonstração do ataque de vírus

Andar 3 (Auditoria de Segurança). Substitui o palco da luta do Meta Knight. O andar 4 (Ganondorf) continua no
palco Desk sem mesa (`palco_desk_aereo.json`).

## 1. Fluxo do andar (o que o jogador vê)

1. Fala com o Meta Knight (técnico de segurança). As falas 0 e 1 de sempre.
2. Triagem de phishing (já existe, `andares_triagem.gd`). Igual.
3. **Novo: demonstração.** Corte CRT do escritório direto para a área de trabalho (palco novo, sem lutadores). O
   Meta Knight narra numa caixa de fala em baixo da tela, uma fala por vez (J, Enter ou Espaço avança; Esc pula a
   demonstração inteira). Cada fala dispara uma ação no cenário (tabela da seção 5). No fim o vírus aparece no palco.
4. **Luta** no mesmo palco, sem novo corte: começa o 3-2-1-GO. O oponente é o **VÍRUS.EXE**: os dados de luta do
   Meta Knight (os mesmos golpes, as mesmas lições de phishing) com o visual de vírus (shader da seção 6). A
   narrativa: "o vírus copia quem você confia" (phishing é falsificar identidade), então ele tem a forma do auditor.
5. Durante a luta, **os apps caem** do alto (seção 4). Só acertam o estagiário. É para desviar.
6. Vitória: igual a hoje (missão `seguranca_aprovada`, fala 2). Derrota: cartão com a lição do que mais acertou,
   agora podendo ser também "app_caindo". "Tentar de novo" volta direto para a luta (sem repetir a demonstração).

A provocação no escritório (o taunt do Meta Knight antes do corte) **não acontece** em andar que tem demonstração.

## 2. Dados (`data/ssf2_lutas.json`, chave `seguranca`)

Campos novos (os antigos ficam):

```json
"palco": "janelas",
"nome_chefe": "VÍRUS.EXE",
"visual_chefe": "virus",
"perigos": {"tipo": "apps_caindo", "intervalo_inicial": 150, "intervalo_minimo": 55, "acelera_a_cada": 300,
            "aviso": 30, "gravidade": 0.55, "vel_max": 14.0, "dano": 7.0, "no_chao": 25, "max_simultaneos": 3},
"demonstracao": [ {"fala": "...", "acao": "..."} ],
"licoes": { "...as 4 de hoje...", "app_caindo": {"nome": "Apps caindo", "legenda": "...", "cartao": "..."} }
```

Na chave `crise`: `"palco": "desk_aereo"`. Sem `palco` = `"desk"` (o original; é o que os testes usam).
Unidades: passos de 1/30 s e px do SSF2 (y para baixo), como o resto da luta.

## 3. Palco `janelas`

### 3.1 Geração (agente Haiku) — `tools/ssf2/luta_palco_janelas.py`

Python + PIL, determinístico (semente fixa), arte 100% original (nada de logo, nome, ícone ou papel de parede reais
da Microsoft/Windows; o botão iniciar é um losango, não quatro quadrados). Saída em `assets/ssf2_janelas/`:

| arquivo | conteúdo | tamanho |
|---|---|---|
| `fundo.png` | papel de parede pixel-art (céu noturno azul com aurora, estrelas, montanhas e névoa em camadas, pontilhado/dither, sem gradiente liso) + barra de tarefas (sem ícones de app no desktop) | 3800×2800 (escala 2) |
| `janelas.png` | as 3 janelas flutuantes que são plataformas (barra de título colorida + corpo translúcido), fundo transparente | igual ao fundo |
| `solido.png` | máscara do chão sólido (vermelho = sólido) | 1 px por 0,5 unidade, igual às outras |
| `previa.png` | prévia montada (fundo + janelas + linhas das superfícies) para a revisão | — |

O desenho é feito em 1 px = 1 unidade (1900×1400) e ampliado 2× com vizinho mais próximo (pixel-art nítido).
A camada cobre de x −400 a 1500 e de y −300 a 1100 (`pos` = [−400, −300]).

Geometria (unidades do SSF2):

- **Barra de tarefas = chão** (`solido`): topo em y 560, de x 80 a x 1000; o bloco vai até o fim da imagem
  (y 1100). Ícones de app pequenos no meio da barra (desenhos próprios), relógio "10:30" à direita em fonte pixel
  desenhada no script. Bordas para agarrar nas duas pontas (`bordas`: [80, 560] lado −1 e [1000, 560] lado 1, com
  `caixa` 10×10 centrada).
- **Janelas = plataformas** (`plataforma`, atravessáveis por baixo, espessura 12): título em y 420 de x 170 a 390;
  y 420 de x 690 a 910; y 300 de x 430 a 650. O corpo da janela fica abaixo do título (só visual).
- `limite_camera` [−14, 7, 1100, 711]; `limite_ko` [−218, −169, 1515, 1042] (os do Desk, a câmera já está afinada).
- `entradas` p1 [300, 540], p2 [780, 540]; `renascer` p1 [330, 150], p2 [750, 150].
- `camadas`: `{"png": "res://assets/ssf2_janelas/fundo.png", "pos": [-400,-300], "z": 0, "escala": 2}` e
  `{"png": "res://assets/ssf2_janelas/janelas.png", ..., "z": 1}`.

A saída também é `assets/ssf2_janelas/palco_janelas.json` (mesmo formato do `palco_desk.json`). Um `LEIAME.md` na
pasta diz que a arte é original, gerada pelo script, e não vem do REA.

### 3.2 Carregar (código)

- `ssf2_palco.gd`: em `camadas` e `mascara_solida`, `png` que começa com `res://` é usado como está; senão continua
  relativo a `RAIZ`.
- `ssf2_dados.gd`: troca o `static var aereo` por `static func palco_por_nome(nome: String)` com cache por nome:
  `"desk"` → `palco_desk.json`, `"desk_aereo"` → `palco_desk_aereo.json`, `"janelas"` →
  `res://assets/ssf2_janelas/palco_janelas.json`. `palco()` continua devolvendo o `"desk"` (testes).
- `ssf2_cena.iniciar(id_chefe, nivel_cpu, opcoes := {})`: `opcoes` = `{"palco", "nome_chefe", "visual_chefe",
  "perigos", "demonstracao"}`; quem passa é o `ssf2_andar` a partir do JSON do andar. Sem opções = como hoje.
- `ssf2_andar.gd`: tira o `SSF2Dados.aereo = true/false` e passa `palco` do JSON.

## 4. Apps que caem — `scripts/ssf2/ssf2_apps_caindo.gd`

`RefCounted`, lógica pura e determinística (`RandomNumberGenerator` com semente), testável sem tela.

- `func _init(params: Dictionary, palco, semente: int)`.
- `var apps: Array` de `{"id", "icone", "pos": Vector2, "vel": float, "estado", "t"}`. `estado`: `"aviso"` →
  `"caindo"` → `"no_chao"` → (removido).
- `func passo(partida) -> Array` (eventos). Chamado pela `ssf2_partida.passo()` depois de `_mover_projeteis()`, só
  quando `fase == "luta"`.
  - Nascer: a cada `intervalo` passos (começa em `intervalo_inicial`, cai 10 a cada `acelera_a_cada` passos até
    `intervalo_minimo`), se houver menos que `max_simultaneos`. x sorteado dentro do palco (entre a ponta esquerda
    e a direita das superfícies), y = topo da câmera − 40. Ícone sorteado de `ICONES` (os nomes do `win11_tema.gd`:
    email, explorador, navegador, bloco, terminal, pasta, arquivo, lixeira).
  - `aviso` (`aviso` passos): parado no alto, tremendo; a cena desenha a sombra vermelha no chão embaixo dele
    (`palco.chao_sob(x, ...)`). É o que deixa o jogador desviar.
  - `caindo`: `vel += gravidade` até `vel_max`, `pos.y += vel`. Para em cima da primeira superfície
    (`palco.chao_sob(x, y_antes, y_depois, false)`) → `no_chao` por `no_chao` passos e some. Passou do
    `limite_ko` → some.
  - Acerto: só no estado `caindo`, só no lutador 0 (o estagiário), caixa do app 28×28 contra `caixas_dano()`,
    `pode_ser_atingido()`; escudo bloqueia (`receber_no_escudo`). O golpe é `SSF2Motor.ataque_completo({...})` com
    `damage` = `dano`, ângulo para cima e para longe do centro do app, empurrão leve (copiar os campos de um golpe
    fraco existente, por exemplo o `a` do Meta Knight, e só trocar o dano). Conta em `partida.acertos[0]["app_caindo"]`
    e solta o evento `"acerto"` igual ao dos projéteis (o placar e a legenda já escutam), com `"golpe": "app_caindo"`.
    O app que acerta quebra (some com efeito).
- Eventos novos para a cena: `{"t": "app_aviso", "id"}`, `{"t": "app_quebra", "id", "pos"}`.
- `ssf2_partida.gd`: `var perigos: RefCounted = null`; o `ssf2_cena` cria quando `opcoes.perigos` existe.

Desenho (`ssf2_cena.gd`): um `Sprite2D` por app (textura `Win11Tema.icone(nome)`, 32×32, filtro nearest, z entre o
palco e os lutadores), tremor de 1 px no aviso, sombra (elipse vermelha translúcida) no chão no aviso, efeito de
quebra com o `effect_hit` que já existe + o som de erro do Win11 (`win11_sons.gd`, "error").

## 5. Demonstração — estado `"demo"` no `ssf2_cena`

- `ssf2_cena.iniciar(...)` com `opcoes.demonstracao` não vazia começa em `modo = "demo"`: o palco e os apps são
  desenhados, os lutadores não, a `partida` não anda. Termina → `modo = "luta"`, `partida` começa no `pronto`.
- Os apps da demo são decorativos: grade de 8 ícones no canto esquerdo do desktop (como uma área de trabalho de
  verdade), parados até a ação mandar.
- A caixa de fala é do `ssf2_hud` (`hud.fala(texto)`, reaproveitando `_texto_na_tela` e a fonte de texto; retrato
  `npc_idle.png` do Meta Knight à esquerda). Avança com J/Enter/Espaço; Esc pula para a luta.
- Ações (`acao` de cada fala):

| acao | efeito |
|---|---|
| `nada` | — |
| `popup_premio` | janelinha falsa "Você ganhou um prêmio! [CLIQUE AQUI]" no meio da tela, e um cursor pixel que anda até o botão e clica |
| `infectar` | tela pisca verde, os 8 ícones tremem, som de glitch (`sfx_glitch.gd` já existe) |
| `apps_caem` | 3 ícones da grade caem e quebram no chão |
| `virus_surge` | o vírus (sprite parado `stand` do Meta Knight com o shader de vírus) surge com glitch no lugar de entrada p2 |

- Falas (em `demonstracao`, nesta ordem):
  1. `nada` — "Meta Knight: Esta é a área de trabalho de um colega. Tudo em ordem... por enquanto."
  2. `popup_premio` — "Meta Knight: Veja o que acontece quando alguém clica num prêmio sem conferir o link."
  3. `infectar` — "Meta Knight: Pronto. O vírus entrou calado e começou a corromper os programas."
  4. `apps_caem` — "Meta Knight: Os apps caem um atrás do outro. Arquivos somem, senhas vazam, a rede inteira fica exposta."
  5. `virus_surge` — "Meta Knight: E ele copia quem você confia. Hoje ele está com a minha cara."
  6. `nada` — "Meta Knight: Isso não pode acontecer na sua máquina. Derrote o vírus e desvie dos apps que caírem!"
- Lição nova `app_caindo`: legenda "Apps caindo: o vírus derruba o que está instalado." Cartão: "Os apps caindo te
  pegaram: é assim que um vírus se espalha pela máquina. Não instale programa de fonte estranha, mantenha tudo
  atualizado e, se algo travar de repente, avise a TI na hora."

## 6. Visual do vírus

- `SHADER_BRILHO` ganha `uniform float virus = 0.0` e `uniform float tempo`. Com `virus = 1`: a luminância do
  pixel vira um mapa de duas cores (verde-ácido `#7CFF4F` nas luzes, roxo `#3B1460` nas sombras), linhas de
  varredura horizontais que correm, e de vez em quando (determinístico por `tempo`) uma faixa deslocada 2 px. O
  `brilho` de acerto continua por cima. Só o sprite do chefe (índice 1) usa `virus = 1`.
- Placar e resultado: o nome mostrado vem de `opcoes.nome_chefe` quando houver ("VÍRUS.EXE venceu!").
- "Reduzir efeitos" (opção do jogo): sem as faixas deslocadas.

## 7. Testes (todos em `tests/`, rodar com `tools/glitch/rodar_testes.sh ssf2`)

- `test_ssf2_apps_caindo.gd`: mesma semente → mesma sequência; nasce só depois de `intervalo_inicial`; fica em
  `aviso` exatamente `aviso` passos antes de cair; para em cima da plataforma/chão; acerta o lutador 0 e não o 1;
  escudo bloqueia; conta `app_caindo` em `acertos[0]`; respeita `max_simultaneos`; intervalo acelera até o mínimo.
- `test_ssf2_palco_janelas.gd`: o JSON carrega; plataformas e chão dentro da câmera; entradas acima de uma
  superfície (`chao_sob`); `renascer` cai numa superfície; as PNGs existem.
- `test_ssf2_andar.gd` (atualizar): no andar `seguranca` a demonstração aparece depois da triagem, sem provocação;
  Esc pula para a luta; "Tentar de novo" não repete a demonstração; o andar `crise` segue com provocação e
  `desk_aereo`.
- CPU contra CPU no palco `janelas` termina a partida (como o `test_ssf2_cpu` faz no Desk).
- Os testes atuais continuam passando (eles usam o palco `desk`).

## 8. Divisão do trabalho

- **Haiku:** só a seção 3.1 (script, PNGs, JSON, prévia, LEIAME). Não mexe em `scripts/`, `data/`, `tests/`.
- **Sonnet:** seções 2, 3.2, 4, 5, 6 e 7. Não mexe nos arquivos do Haiku.
- **Opus:** revisa os dois (prévia, código, testes, um vídeo/print da luta).
- Sem commits. Não mexer em mudanças de outras sessões.
