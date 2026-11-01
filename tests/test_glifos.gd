extends SceneTree

# As fontes bitmap do Dead Cells não têm "•" nem travessão (o Godot desenhava um quadrado com o código do caractere): scripts/sistema/glifos.gd
# copia o ponto médio e o hífen para o lugar deles; remendar duas vezes não muda nada, fonte vetorial fica como está e, com o jogo aberto,
# todas as fontes compartilhadas já saem remendadas.

const Glifos := preload("res://scripts/sistema/glifos.gd")
const Assets := preload("res://scripts/world/dc_assets.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var nomes: Array = Assets.manifest().get("fonts", {}).keys()
	expect(nomes.size() >= 4, "o jogo tem várias fontes (%d)" % nomes.size())

	# uma fonte recém-carregada, sem remendo
	var f := FontFile.new()
	expect(f.load_bitmap_font("res://assets/fonts/dc/adys_12.fnt") == OK, "carrega a fonte adys_12")
	expect(not f.has_char(8226) and f.has_char(183), "a fonte não tem o • mas tem o ponto médio")
	var copiados: int = Glifos.remendar(f)
	expect(copiados >= 1 and f.has_char(8226), "remendar põe o • (%d glifos copiados)" % copiados)
	expect(f.get_glyph_advance(0, f.fixed_size, 8226) == f.get_glyph_advance(0, f.fixed_size, 183), "o • tem a largura do ponto médio")
	expect(f.get_string_size("a • b").x == f.get_string_size("a · b").x, "e o texto com • mede o mesmo que com ·")
	expect(Glifos.remendar(f) == 0, "remendar de novo não muda nada")
	expect(f.fallbacks.size() == 1, "o que não tem parecido (…, ★) sai da fonte padrão, uma só reserva")
	expect(Glifos.remendar(ThemeDB.fallback_font) == 0, "fonte vetorial fica como está")
	for nome in nomes:
		var g := FontFile.new()
		g.load_bitmap_font("res://assets/fonts/dc/%s.fnt" % nome)
		Glifos.remendar(g)
		for destino in Glifos.COPIAS:
			expect(g.get_glyph_advance(0, g.fixed_size, destino).x > 0.0 and g.get_glyph_advance(0, g.fixed_size, destino) == g.get_glyph_advance(0, g.fixed_size, Glifos.COPIAS[destino]),
				"a fonte %s tem o glifo %d próprio, igual ao de %d" % [nome, destino, Glifos.COPIAS[destino]])

	# com o jogo aberto, as fontes compartilhadas já vêm remendadas
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	for nome in nomes:
		var fc: FontFile = Assets.font(nome) as FontFile
		expect(fc.get_glyph_advance(0, fc.fixed_size, 8226) == fc.get_glyph_advance(0, fc.fixed_size, 183) and fc.get_glyph_advance(0, fc.fixed_size, 8250).x > 0.0 and fc.get_glyph_advance(0, fc.fixed_size, 8593).x > 0.0,
			"a fonte compartilhada %s já vem remendada" % nome)
	game.queue_free()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("GLIFOS falhou: %d" % falhas)
		quit(1)
		return
	print("GLIFOS ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
