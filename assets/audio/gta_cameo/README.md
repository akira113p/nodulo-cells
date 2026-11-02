# Áudio da participação do CJ

- `cj_on_fire_supplied.mp3`: gravação do CJ pegando fogo (grito e fogo do GTA San Andreas),
  fornecida pelo autor. Toca do começo ao fim da cena (10,37 s), em câmera lenta junto com a
  cena no salto do mergulho.
- `sa_step_1.wav` … `sa_step_9.wav`: passos originais do CJ, banco 0 do pak `FEET` do GTA SA,
  extraídos por `tools/extract_gta_audio.py`. Tocam a cada passada da animação.
- `cj_salto.wav`, `cj_vidro.wav`, `cj_queda.wav`: o pulo pela janela, montados por
  `tools/mix_cj_janela_audio.py` com sons originais do GTA SA (vidro do pak `GENRL`, banco 32;
  a voz do CJ do pak `PAIN_A`, banco 0). O grito vai sumindo enquanto ele cai e termina na
  batida num carro lá embaixo com o alarme disparando (o alarme é sintetizado).
- `fire_loop_original.wav`, `panic_footsteps_original.wav`, `panic_scream_original.wav`:
  sons sintetizados da versão anterior (`tools/synthesize_gta_cameo_audio.py`); não são
  mais usados na cena.

GTA San Andreas © Rockstar Games — uso acadêmico (ver CREDITOS.md).
