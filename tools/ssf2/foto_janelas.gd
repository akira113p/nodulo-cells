extends SceneTree
## Fotos da demonstração e da luta no palco "janelas" (andar 3), para revisão. Precisa de janela.
##   godot --path . --script res://tools/ssf2/foto_janelas.gd -- <pasta de saída>

const SSF2Cena := preload("res://scripts/ssf2/ssf2_cena.gd")
const SSF2Hud := preload("res://scripts/ssf2/ssf2_hud.gd")

var pasta := "user://fotos_janelas"
var cena
var hud
var t := 0.0
var proxima := 0
# (segundos, ação): "fala" avança a demonstração, "foto" salva a tela
var roteiro := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		pasta = args[0]
	DirAccess.make_dir_recursive_absolute(pasta)
	var d: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/ssf2_lutas.json")) as Dictionary)["seguranca"]
	var o := {"palco": d.get("palco", "desk")}
	for k in ["nome_chefe", "visual_chefe", "perigos", "demonstracao"]:
		if d.has(k):
			o[k] = d[k]
	cena = SSF2Cena.new()
	root.add_child(cena)
	cena.jogador_cpu = true
	cena.iniciar(String(d["chefe"]), 5, o)
	hud = SSF2Hud.new()
	root.add_child(hud)
	hud.ligar(cena)
	var s := 1.0
	for i in (d.get("demonstracao", []) as Array).size():
		roteiro.append([s + 1.6, "foto", "demo_%d" % (i + 1)])
		roteiro.append([s + 1.8, "fala", ""])
		s += 2.0
	for seg in [4.0, 9.0, 15.0, 22.0, 30.0]:
		roteiro.append([s + seg, "foto", "luta_%02d" % int(seg)])
	roteiro.append([s + 31.0, "fim", ""])


func _process(delta: float) -> bool:
	t += delta
	while proxima < roteiro.size() and t >= float(roteiro[proxima][0]):
		var r: Array = roteiro[proxima]
		proxima += 1
		match String(r[1]):
			"fala":
				cena.avancar_demo()
			"foto":
				root.get_viewport().get_texture().get_image().save_png(pasta.path_join(String(r[2]) + ".png"))
			"fim":
				return true
	return false
