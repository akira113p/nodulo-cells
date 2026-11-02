extends RefCounted
## Remenda as fontes bitmap do Dead Cells: elas não têm o "•", os travessões, "›", as setas, "…" nem "★", e o Godot desenha no lugar um
## quadrado com o código do caractere (aparecia no rótulo da fase, no banner de cada andar, no menu, nos rodapés e nos diálogos).
## Copia para o lugar deles o glifo parecido que a própria fonte tem (ponto médio, hífen, > < ^ v, * ! # % : | _), no estilo dela; o que não tem
## parecido (…, ★, ✓...) sai da fonte padrão do Godot, só nesses glifos (`fallbacks`). Como `dc_assets.gd` guarda cada fonte uma
## vez só, remendar uma vez vale para o jogo inteiro.

const COPIAS := {8226: 183, 8211: 45, 8212: 45, 8250: 62, 8249: 60, 8593: 94, 8595: 118, 8594: 62, 8592: 60, 9654: 62, 9664: 60, 9650: 94, 9660: 118,
	# símbolos que nem a fonte do Dead Cells nem a padrão do Godot têm (apareciam como quadrado com o código): ★ ⚠ ♪ ● □ ◄ ✓ e os blocos do
	# texto corrompido do glitch █ ▓ ▒ ░ ▀ ▄ ▌ ▐
	9733: 42, 9888: 33, 9834: 42, 9679: 111, 9633: 79, 9668: 60, 10003: 118, 9608: 35, 9619: 35, 9618: 37, 9617: 58, 9600: 94, 9604: 95, 9612: 124, 9616: 124}  # destino ← origem


## Remenda `fonte` (se for uma FontFile bitmap) e devolve quantos glifos copiou.
static func remendar(fonte: Font) -> int:
	if not (fonte is FontFile):
		return 0
	var f := fonte as FontFile
	if f.fixed_size <= 0:
		return 0  # fonte vetorial: já tem o que precisa
	var tam := Vector2i(f.fixed_size, 0)
	var copiados := 0
	for destino in COPIAS:
		var origem: int = COPIAS[destino]
		# `has_char` olharia também as reservas (e acharia o "•" da fonte padrão): vale só o que a própria fonte tem
		if _tem(f, destino) or not _tem(f, origem):
			continue
		f.set_glyph_advance(0, f.fixed_size, destino, f.get_glyph_advance(0, f.fixed_size, origem))
		f.set_glyph_offset(0, tam, destino, f.get_glyph_offset(0, tam, origem))
		f.set_glyph_size(0, tam, destino, f.get_glyph_size(0, tam, origem))
		f.set_glyph_uv_rect(0, tam, destino, f.get_glyph_uv_rect(0, tam, origem))
		f.set_glyph_texture_idx(0, tam, destino, f.get_glyph_texture_idx(0, tam, origem))
		copiados += 1
	if f.fallbacks.is_empty():
		var reserva: Array[Font] = [ThemeDB.fallback_font]
		f.fallbacks = reserva
	return copiados


## A própria fonte tem este caractere? (glifo com largura; as reservas não contam)
static func _tem(f: FontFile, caractere: int) -> bool:
	return f.get_glyph_advance(0, f.fixed_size, caractere).x > 0.0
