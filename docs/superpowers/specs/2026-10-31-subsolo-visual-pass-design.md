# Subsolo — passe visual híbrido do Data Center

Data: 2026-10-31

## Intenção

Transformar as seis áreas procedurais e o corredor final do Data Center em um cenário industrial de pixel art rico,
legível e descontraído, no mesmo nível visual dos melhores andares do jogo. O passe cobre fundo, paredes, chão,
plataformas, racks, cabos, tubulações, iluminação e a parede de fogo da fuga. A geometria jogável, os puzzles, a
história, os controles e a skin do estagiário não mudam.

## Direção escolhida

O usuário escolheu a abordagem **híbrida**:

- novos assets modulares próprios para dar identidade ao Data Center;
- referências e módulos CC0 pesquisados na internet, com licença preservada;
- VFX extraídos via REA já presentes no projeto para manter ligação com Dead Cells;
- composição procedural no Godot para evitar repetição e permitir parallax, variações e animação barata.

O resultado deve ser uma instalação industrial corporativa colorida e caótica, não um cenário de terror. Azul-petróleo,
ciano, aço e concreto formam a base; amarelo de segurança, verde de energia e laranja do incêndio são acentos. O vermelho
de alarme deixa de cobrir a tela inteira e passa a aparecer em luzes, sinais e pulsos locais.

## Abordagens consideradas

1. **Somente assets REA existentes.** Maior fidelidade ao material já extraído e menor custo, mas mantém a repetição e
   não oferece peças suficientes para fundos, plataformas e pisos variados.
2. **Gerar todo o cenário novamente.** Dá liberdade total, mas aumenta o risco de inconsistência entre áreas e com o
   personagem existente.
3. **Híbrida — escolhida.** Um kit modular novo define o ambiente; CC0 fornece bases comprovadas; REA fornece partículas,
   fumaça e faíscas. É o melhor equilíbrio entre qualidade, coerência, desempenho e segurança de licença.

## Referências externas e licença

Somente materiais com licença explícita podem entrar no repositório. Cada pacote admitido fica em `assets/vendor/` com
o arquivo de licença e um `SOURCE.md` contendo URL, autor, data de acesso e quais arquivos foram usados.

- **0x72 — 16x16 Industrial Tileset**, CC0: base de blocos, metal, plataformas e linguagem de tiles.
  https://0x72.itch.io/16x16-industrial-tileset
- **GiMiCkO — Industrial Punk**, CC0: referência para densidade, cabos, tubos, grades e detalhes de parede.
  https://gimicko.itch.io/industrial-punk
- **Stealthix — Animated Fires**, CC0: chama animada madura (avaliação 4,9/5) usada como base da parede de fogo.
  https://stealthix.itch.io/animated-fires
- **Free Pixel Loops — Godot Asset Store**, CC0: alternativa técnica Godot-ready para fumaça e variações de fogo;
  só entra se combinar melhor no teste visual.
  https://store.godotengine.org/asset/cs5475/free-pixel-loops/

Assets externos não serão simplesmente colados. Eles serão recoloridos, reagrupados e combinados com o kit próprio para
seguir a escala de pixel do projeto (`DcAssets.S = 2.0`). Nenhuma arte de licença incerta ou resultado de busca sem
origem será usado.

## Kit visual a produzir

### Tiles estruturais

- painéis de parede em aço, concreto e grade técnica, com cantos e transições;
- piso de chapa xadrez, piso de concreto, grade vazada e faixa de perigo;
- plataformas de passarela, viga, grade e ponte frágil, com bordas e suportes;
- pilares, vigas, trilhos, rodapés, caixas de passagem e canaletas;
- variações danificada, energizada e queimada dos módulos principais.

### Fundo e profundidade

- fundo distante em loop com salas técnicas, luzes e silhuetas de máquinas;
- camada intermediária com tubulações, cabos, ventiladores e conduítes;
- camada jogável com chão, plataformas e props de contraste maior;
- primeiro plano discreto com cabos, fumaça e estruturas que nunca escondem o jogador;
- parallax leve, sem jitter e com filtro nearest.

### Props

- racks em pelo menos quatro variações, com LEDs e portas abertas/fechadas;
- ar-condicionado industrial, ventiladores, dutos e unidades de resfriamento;
- quadros elétricos, disjuntores, módulos de backup e baias visualmente distintos;
- extintores, sprinklers, placas corporativas, relógio de ponto e sinalização de emergência;
- tubulações, válvulas, cabos grossos, feixes de fios, caixas e carrinhos técnicos;
- pequenas piadas visuais corporativas, sem texto longo nem interrupção do gameplay.

## Identidade por área

1. **Antecâmara:** concreto e aço limpos, porta de serviço, luz de emergência e leitura clara de entrada.
2. **Corredor dos racks:** densidade alta de servidores, cabos e passarelas; energia azul/ciano e curtos locais.
3. **Poço A:** profundidade visível, elevador de carga quebrado, cabos verticais, vigas e névoa no fundo.
4. **Hub:** três setores claramente reconhecíveis por forma e cor, sem depender apenas do texto do objetivo.
5. **Fuga:** estrutura queimada, sprinklers, fumaça, brasas e iluminação crescente da parede de fogo.
6. **Poço B:** tubulações de resfriamento, vapor e ponte industrial danificada.
7. **Final:** ponte visual entre o novo kit e o `dc_world` existente para evitar a troca brusca de estilo.

## Parede de fogo

A parede atual — um sprite gigante sobre retângulos laranja — será removida. A substituta é um sistema em camadas:

1. faixa de calor e luz atrás da parede, sem textura sólida cobrindo a tela;
2. 12 a 18 chamas menores CC0, com fases, escala e altura variadas, formando uma coluna contínua;
3. fumaça REA subindo e ficando mais transparente;
4. brasas e faíscas REA avançando alguns pixels à frente;
5. iluminação laranja local sobre cenário e personagem;
6. distorção sutil na borda quente, desativada quando “Reduzir efeitos” estiver ativo;
7. câmera e colisão continuam usando a mesma posição `fuga.fogo_x(t)`.

A chama não pode esconder o jogador quando ele estiver à frente dela, ocupar mais de aproximadamente um terço da tela
nem produzir flashes acima do limite existente de três por segundo. Todas as cópias usam atlas compartilhado e fases
determinísticas, evitando centenas de nós ou redraw caro.

## Integração

- `scripts/subsolo/subsolo.gd`: troca os retângulos simples pelo compositor modular e pelos temas de cada área.
- `scripts/subsolo/subsolo_vfx.gd`: ganha o compositor determinístico da parede de fogo, brasas e luz local; mantém a
  API atual. Ele substitui tanto os blocos laranja quanto as chamas aleatórias criadas a cada 0,12 s, evitando efeitos
  duplicados.
- `data/subsolo_mapa.json`: recebe somente metadados visuais (tema, variantes e pontos de decoração), sem alterar
  colisões, spawns, plataformas ou saídas.
- `assets/sprites/subsolo/`: kit próprio normalizado e atlas final.
- `scripts/subsolo/subsolo_assets.gd`: manifesto e carregador dedicado ao kit novo, sem misturá-lo ao catálogo REA de
  `DcAssets`.
- `assets/vendor/`: fontes CC0, licenças e proveniência.
- `tools/subsolo/`: normalização, montagem de atlas e folha de contato reproduzível.
- `scripts/world/dc_world.gd` ou `scripts/world/dc_sacrificio.gd`: somente uma ponte visual/overlay localizada para a
  área `final`, já que nessa área o compositor procedural é escondido e o `dc_world` volta a ser o dono do cenário.

## Metas

- todas as sete áreas reconhecíveis em uma única captura;
- chão e plataformas claramente separados do fundo;
- eliminar grandes regiões vazias e repetição óbvia de painéis;
- manter o personagem como foco de maior contraste;
- parede de fogo legível, animada e ameaçadora sem cobrir a tela;
- não regredir mais de 5% em relação ao baseline medido no hardware atual; atingir 60 FPS continua como meta geral do
  projeto, mas não amplia este passe exclusivamente visual para uma refatoração de desempenho;
- preservar todos os testes atuais do Subsolo.

## Não-metas

- mudar o caminho, colisões, dificuldade, duração ou lógica dos puzzles;
- adicionar inimigos, armas, missões ou diálogos;
- alterar o HUD fora do necessário para não conflitar com o novo cenário;
- mudar o jogador, NPCs, final 3D ou outras fases;
- redesenhar a narrativa do Núcleo.

## Anti-metas

- um sprite de fogo enorme ou blocos laranja cobrindo a cena;
- filtro vermelho constante sobre a tela inteira;
- fundos escuros vazios com plataformas representadas apenas por linhas;
- misturar escalas de pixel, antialiasing ou assets sem licença comprovada;
- colocar decoração à frente do jogador ou de perigos importantes;
- alterar a geometria jogável durante um passe exclusivamente visual.

## Validação

- captura automatizada dos mesmos 17 pontos usados na análise anterior e folha de contato antes/depois;
- percurso visual de todas as áreas em 1280x720;
- comparação congelada dos campos de gameplay de `data/subsolo_mapa.json` (`largura`, `altura`, `ground_y`, `spawn`,
  `plataformas`, `saida` e `checkpoints`) para provar que colisões e progressão não mudaram; metadados visuais novos
  ficam fora dessa comparação;
- testes `test_subsolo_*` verdes no Godot 4.7.2;
- medição de FPS na fuga com parede de fogo, fumaça, brasas e três explosões simultâneas, comparada ao baseline anterior
  com tolerância máxima de regressão de 5%;
- inspeção de licenças/proveniência de todo arquivo em `assets/vendor/`;
- verificação de filtro nearest, transparência e ausência de bordas/halos nos sprites.

## Pronto quando

O Data Center deixa de parecer geometria de teste: cada área tem fundo, piso, plataformas e props coerentes; as três
alas do hub são visualmente diferentes; os poços transmitem profundidade; a fuga possui uma parede de fogo animada em
camadas; e a transição para o corredor final não causa uma troca brusca de estilo, tudo sem mudar o gameplay existente.
