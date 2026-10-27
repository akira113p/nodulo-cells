# REA — port da cutscene “Efetivado” para Godot

## Identidade do alvo

- Fonte: `/home/samuel/Downloads/efetivado-cutscene`
- SHA-256 da árvore analisada: `1ffb4c5f6daa7712057c4172eaf04fb15e1f7b51a350a8a89ded16cb22406b9d`
- Evidence REA pai: `ev_b5985b8418e4476474edb8df316175a4ababc552b545781d08eea3d998998a19`
- Bundle completo: `docs/reverse-engineering/efetivado-cutscene-rea-evidence.json`
- Cobertura estática: 15 arquivos relevantes, 11 JavaScript analisados, 0 falhas de parsing, 41.306 nós AST.

## Observações comprovadas pelo artefato

- A cutscene é renderizada em tempo real com Three.js; nenhum frame do vídeo de referência é usado.
- A timeline usa tempos de vídeo de `2,7` a `146,5` segundos, totalizando `143,8` segundos de cutscene.
- Existem 31 planos com cortes explícitos, cinco famílias de cenário e câmera própria por plano.
- A roupa muda continuamente entre `18,3` e `28,4` segundos do vídeo; headset e antenas crescem depois, sem trocar o corpo.
- Personagem, rosto, poses, tecido, cenários, cabos, partículas, iluminação, pós-processamento e trilha são procedurais.
- O fluxo após a cutscene entra em um pequeno free-roam separado. O jogo Godot já possui seu próprio fluxo pós-cutscene, então somente o diretor cinematográfico será portado.

## Limites da evidência

- A REA analisou o JavaScript como texto inerte; relações estáticas não provam execução de todos os ramos.
- A imagem `comparacao.jpg` é evidência visual fornecida pelo artefato, não captura produzida pela REA.
- O personagem Godot existente tem rig e geometria diferentes do personagem procedural do Three.js. Câmera, timing, silhueta, roupa e VFX serão equivalentes; vértices idênticos entre engines não são possíveis.

## Contrato do port

1. Render nativo Godot/Forward+, sem vídeo ou WebView.
2. Os mesmos 31 cortes e os mesmos tempos absolutos.
3. Um único personagem rigado durante toda a transformação.
4. Camisa branca/crachá antes da transformação; terno escuro depois.
5. Dissolve contínuo, casaco/headset/antenas crescendo, sem corte de modelo parado.
6. Cenários equivalentes: antessala, controle, corredor dourado, campo de cabos, trono e árvore final.
7. VFX equivalentes: névoa, faíscas, faixas, clarões, cabos acendendo e explosão radial.
8. Teclas de pular/repetir continuam funcionando no jogo.

## Plano de implementação

1. Criar timeline determinística de 31 planos e testes de fronteira.
2. Expandir o diretor 3D de 10 para 31 planos e seis grupos de cenário.
3. Portar as curvas de câmera, movimento e pose por plano.
4. Portar transformação de roupa, headset e antenas como funções contínuas da timeline.
5. Portar VFX e estados de iluminação por plano.
6. Atualizar a camada de cutscene, legendas, duração e epílogo.
7. Capturar planos-chave em Vulkan e comparar visualmente com `comparacao.jpg`.
8. Rodar testes, smoke e revisão final antes de remover a implementação antiga.
