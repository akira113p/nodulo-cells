extends SceneTree
## Grava uma luta do SSF2 e mede o FPS. Precisa de janela (o desenho não roda em --headless):
##   godot --path . --script res://tools/ssf2/capturar_luta.gd -- --chefe=meta_knight --cpu-vs-cpu --segundos=60 \
##       --gravar=/tmp/luta.webm [--nivel=5] [--quadros=<pasta>]   (.webm sai em VP9 960×540, o resto em H.264)
## Sem --gravar: roda em tempo real e imprime "FPS media/p1/p99" a cada trecho de 10 s (p1 = o FPS do 1% de
## quadros mais lentos; p99 = o tempo de quadro, em ms, que 99% não passam).
## Com --gravar: avança a luta passo a passo (30/s), salva cada quadro e junta com o ffmpeg.

const Cena := preload("res://scripts/ssf2/ssf2_cena.gd")
const Hud := preload("res://scripts/ssf2/ssf2_hud.gd")
const Dados := preload("res://scripts/ssf2/ssf2_dados.gd")


## --demo-golpes: o estagiário mostra os golpes novos (J,J,J, rajada e finalizador, os três carregados) contra o
## chefe parado. Entra no lugar do computador do estagiário (decidir(partida, i), como o SSF2CPU).
class Roteiro:
	var t := -1  # passos desde que chegou perto do chefe
	var _dx_antes := 0.0
	var _parado := 0

	func decidir(partida, i: int) -> Dictionary:
		var e: Dictionary = Dados.entrada_vazia()
		if partida.fase != "luta":
			return e
		var dx: float = partida.lutadores[1 - i].pos.x - partida.lutadores[i].pos.x
		var lado := 1 if dx > 0.0 else -1
		if t < 0:
			if absf(dx) > 40.0:
				e["x"] = lado
				_parado = _parado + 1 if absf(absf(dx) - _dx_antes) < 0.5 else 0
				_dx_antes = absf(dx)
				if _parado > 6:  # travou num degrau (a gaveta da mesa): pula
					e["pulo_p"] = true
					e["pulo"] = true
					_parado = 0
				return e
			t = 0
		t += 1
		if t in [1, 5, 9]:  # J,J,J
			e["ataque_p"] = true
			e["ataque"] = true
		elif t >= 40 and t < 80:  # J apertado sem parar: rajada; solto: finalizador
			e["ataque_p"] = true
			e["ataque"] = true
		elif t >= 140 and t < 190:  # K parado segurado: Soco Gigante
			e["especial"] = true
			e["especial_p"] = t == 140
		elif t >= 260 and t < 290:  # K para o lado segurado: Skull Bash
			e["especial"] = true
			e["especial_p"] = t == 260
			e["x"] = lado
			e["x_toque"] = t == 260
		elif t >= 380 and t < 400:  # K para baixo segurado: o golpe do Ichigo
			e["especial"] = true
			e["especial_p"] = t == 380
			e["y"] = 1
			e["y_toque"] = t == 380
		elif t > 330 and t < 375 and absf(dx) < 70.0:
			e["x"] = -lado  # o b_down de hoje acerta no quadro 0: colado no chefe, ele não vira carregado
		elif absf(dx) > 50.0 and (t < 140 or (t > 200 and t < 255)):
			e["x"] = lado  # volta para perto antes do próximo golpe
		return e


class Parado:
	func decidir(_partida, _i: int) -> Dictionary:
		return Dados.entrada_vazia()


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
	if _arg("demo-golpes", "") != "":
		cena.jogador_cpu = true
		cena._cpu_jogador = Roteiro.new()
		cena._cpu_chefe = Parado.new()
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
