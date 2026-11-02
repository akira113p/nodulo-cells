# Data Center — passe final de VFX e SFX

Data: 2026-11-01

## Escopo aprovado

O passe fica restrito às áreas do Data Center/Subsolo. Não altera boss fights, combate, geometria, colisões,
plataformas, puzzles, progressão, skin ou velocidade/posição da parede de fogo. O tom continua descontraído:
caos de escritório e infraestrutura falhando, sem transformar o jogo em terror sombrio.

Os pacotes CATHODE, PLUME, PYRECAST, SCORCH e HARDEDGE são referência de ritmo, silhueta, paleta e composição.
Os efeitos finais do passe são originais e procedurais; nenhum sprite, shader ou áudio desses samplers é carregado
pelo compositor final.

## Direção visual aprovada

- alta intensidade e atividade ambiental constante, sem esconder jogador, plataformas ou prompts;
- energia ciano com pequenas falhas magenta/multicoloridas;
- luminárias de emergência alternando vermelho e âmbar;
- fantasmas, rastros e desaparecimentos breves apenas em objetos decorativos;
- glitch leve e episódico na interface, nunca filtro permanente;
- fumaça escura em blocos pixelados, especialmente junto do fogo;
- parede de fogo com camadas industriais, brasas, calor pulsante e corrupção digital;
- marcas queimadas e brasas ficam visualmente atrás da parede;
- explosões pequenas frequentes e explosões grandes raras;
- detritos distinguíveis de metal, vidro, papel e eletrônicos;
- arcos curtos, descargas longas e energia percorrendo cabos;
- tremor proporcional à distância; flash somente em explosões importantes;
- culling horizontal e vertical e teto global de eventos.

## Direção sonora aprovada

- reutilizar exclusivamente áudio já pertencente ao projeto;
- máquina, eletricidade e fogo formam camas variáveis por área;
- o fogo cresce conforme o jogador se aproxima da parede;
- impactos e explosões variam discretamente de pitch e intensidade;
- explosão grande é exagerada, mas fogo permanece realista;
- não introduzir silêncio preparatório, sirene nova, sons de terminal, música interferida ou água.

## Fora de escopo

Terminais/monitores, vapor, sprinklers, comportamento novo das lâmpadas, sirene/alarme sonoro, interfaces,
portais, música e qualquer alteração em boss fight ou gameplay ficam intocados.

## Regras técnicas

- `fuga.fogo_x(t)` continua sendo a única autoridade da posição da parede;
- VFX não alteram colisão, dano ou movimento;
- o modo reduzido corta camadas secundárias, glitch, flashes e metade dos emissores;
- efeitos fora da câmera mais uma margem documentada não são amostrados;
- eventos procedurais respeitam um teto duro;
- no máximo três flashes por segundo permanece válido no compositor legado;
- a área final recebe fade completo do ambiente sonoro;
- capturas em 1280×720 validam leitura, escala e composição.

## Critérios de aceite

- testes de polimento, áudio, integração, parede de fogo, VFX e fluxo passam no Godot 4.7.2;
- nenhuma referência direta aos sprites/áudios dos samplers existe no compositor final;
- explosões pequenas não piscam a tela e explosões importantes piscam dentro do governador;
- culling funciona também nos poços verticais;
- capturas comprovam que jogador, chão, plataformas e perigos permanecem legíveis;
- qualquer falha anterior ou concorrente é registrada separadamente e não mascarada.
