extends SceneTree
## Grava uma luta do SSF2 e mede o FPS. Precisa de janela (o desenho não roda em --headless):
##   godot --path . --script res://tools/ssf2/capturar_luta.gd -- --chefe=meta_knight --cpu-vs-cpu --segundos=60 \
##       --gravar=/tmp/luta.webm [--nivel=5] [--quadros=<pasta>]   (.webm sai em VP9 960×540, o resto em H.264)
## Sem --gravar: roda em tempo real e imprime "FPS media/p1/p99" a cada trecho de 10 s (p1 = o FPS do 1% de
## quadros mais lentos; p99 = o tempo de quadro, em ms, que 99% não passam).
## Com --gravar: avança a luta passo a passo (30/s), salva cada quadro e junta com o ffmpeg.

const Cena := preload("res://scripts/ssf2/ssf2_cena.gd")
const Hud := preload("res://scripts/ssf2/ssf2_hud.gd")


func _initialize() -> void:
	call_deferred("_rodar")


func _arg(nome: String, padrao: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + nome:
			return "1"
		if a.begins_with("--" + nome + "="):
			return a.substr(nome.length() + 3)
	return padrao


func _rodar() -> void:
	var chefe := _arg("chefe", "meta_knight")
	var segundos := float(_arg("segundos", "20"))
	var gravar := _arg("gravar", "")
	var nivel := int(_arg("nivel", "5"))
	root.size = Vector2i(1280, 720)
	var cena = Cena.new()
	root.add_child(cena)
	cena.iniciar(chefe, nivel)
	cena.jogador_cpu = _arg("cpu-vs-cpu", "") != ""
	var hud = Hud.new()
	root.add_child(hud)
	hud.ligar(cena)
	cena.terminou.connect(func(venceu, _a): print("terminou: venceu=%s" % venceu))
	if gravar != "":
		cena.set_process(false)  # só os passos de 1/30 s: a mesma luta a cada gravação
	await process_frame
	if gravar == "":
		await _medir(cena, segundos)
	else:
		hud.set_process(false)
		await _gravar(cena, hud, segundos, gravar)
	cena.liberar()
	quit(0)


func _medir(cena, segundos: float) -> void:
	var tempos: Array = []
	var t0 := Time.get_ticks_usec()
	var antes := t0
	var trecho := 0
	while (Time.get_ticks_usec() - t0) / 1000000.0 < segundos:
		await process_frame
		var agora := Time.get_ticks_usec()
		tempos.append((agora - antes) / 1000.0)
		antes = agora
		if (agora - t0) / 1000000.0 >= (trecho + 1) * 10.0:
			_imprimir("trecho %d" % trecho, tempos)
			tempos.clear()
			trecho += 1
	if not tempos.is_empty():
		_imprimir("trecho %d" % trecho, tempos)


func _imprimir(nome: String, tempos: Array) -> void:
	var ord := tempos.duplicate()
	ord.sort()
	var soma := 0.0
	for t in ord:
		soma += float(t)
	var media := soma / ord.size()
	var p99: float = ord[mini(ord.size() - 1, int(ord.size() * 0.99))]
	var p1_fps := 1000.0 / maxf(p99, 0.001)
	print("FPS %s: media %.1f p1 %.1f p99 %.2f ms (%d quadros)" % [nome, 1000.0 / media, p1_fps, p99, ord.size()])


func _gravar(cena, hud, segundos: float, arquivo: String) -> void:
	var pasta := _arg("quadros", OS.get_cache_dir().path_join("ssf2_luta_quadros"))
	DirAccess.make_dir_recursive_absolute(pasta)
	for f in DirAccess.get_files_at(pasta):
		DirAccess.remove_absolute(pasta.path_join(f))
	var n := int(segundos * 30.0)
	for i in n:
		cena._process(1.0 / 30.0)
		hud._process(1.0 / 30.0)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png(pasta.path_join("%05d.png" % i))
		if cena.partida.fase == "fim" and i > 60 and cena.partida.tick > 0 and _arg("ate-o-fim", "") != "":
			break
	var saida := []
	OS.execute("ffmpeg", ["-y", "-loglevel", "error", "-framerate", "30", "-i", pasta.path_join("%05d.png")]
		+ codec_do_video(arquivo) + [arquivo], saida, true)
	print("gravado: %s (%d quadros) %s" % [arquivo, n, "".join(saida)])


## .webm em VP9 (vídeos que vão para docs/), o resto em H.264.
static func codec_do_video(arquivo: String) -> Array:
	if arquivo.ends_with(".webm"):
		return ["-vf", "scale=960:-2", "-c:v", "libvpx-vp9", "-b:v", "0", "-crf", "40", "-row-mt", "1", "-deadline", "good",
			"-cpu-used", "5", "-pix_fmt", "yuv420p"]
	return ["-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20"]
