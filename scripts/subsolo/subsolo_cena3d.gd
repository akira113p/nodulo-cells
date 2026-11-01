extends RefCounted
## O elenco na cena 3D: os mesmos personagens e os mesmos lugares da despedida 2D, agora na antessala 3D (x = 0 no meio da
## porta, z = 0 na linha onde se anda, a parede e a porta do Núcleo em z = -2,6). Ficam todos do lado de fora da porta; a
## câmara do Núcleo (atrás da parede) é só do estagiário.

const Homenagem := preload("res://scripts/subsolo/subsolo_homenagem.gd")
const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")
const Ator := preload("res://scripts/subsolo/subsolo_ator3d.gd")

## espelham dc_sacrificio.gd e efetivado_set_antessala.gd (o teste confere)
const PX_PER_M := 76.0
const DOOR_X := 2480.0
const WALL_Z := -2.6
## o menor recuo da parede (m): ninguém encosta na porta
const FOLGA_PAREDE := 0.7


## [{id, x, z, altura_m}] em coordenadas da antessala, calculadas das posições da despedida 2D.
static func posicoes_mundo(elenco: Array) -> Array:
	var h: Node2D = Homenagem.new()
	h.montar(elenco)
	var r := []
	for p in h.posicoes("despedida"):
		var id := String(p["id"])
		r.append({
			"id": id,
			"x": (float(p["x"]) - DOOR_X) / PX_PER_M,
			"z": maxf(float(p["y"]) / PX_PER_M, WALL_Z + FOLGA_PAREDE),
			"altura_m": Homenagem.altura(id) * float(p["prof"]) / PX_PER_M,
			"ordem": r.size(),
		})
	h.free()
	return r


static func montar(palco: Node3D, elenco: Array) -> Array[Node3D]:
	var por_id := {}
	for it in elenco:
		por_id[String(it["id"])] = it
	var nos: Array[Node3D] = []
	for p in posicoes_mundo(elenco):
		var it: Dictionary = por_id[p["id"]]
		var ator: Node3D = Ator.new()
		ator.name = "Elenco_%s" % p["id"]
		ator.set("id", p["id"])
		ator.set("atraso", 0.35 + 0.12 * float(p["ordem"]))
		palco.add_child(ator)
		ator.position = Vector3(float(p["x"]), 0.0, float(p["z"]))
		# olham para a porta (o estagiário está à direita deles), 3/4 para a câmera
		if String(it["formato"]) == "3d":
			_modelo(ator, it, float(p["altura_m"]))
		else:
			_sprite(ator, it, float(p["altura_m"]))
		_camada_elenco(ator)
		nos.append(ator)
	return nos


## o elenco vive na camada 2: o fundo vivo do 2D (câmera só da camada 1) não o mostra, para ninguém aparecer duas vezes
static func _camada_elenco(n: Node) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = 2
	for c in n.get_children():
		_camada_elenco(c)


static func _modelo(ator: Node3D, it: Dictionary, altura_m: float) -> void:
	var cena := load(String(it["glb"])) as PackedScene
	var no: Node3D = cena.instantiate()
	var caixa := _caixa(no, Transform3D.IDENTITY)
	var esc := altura_m / maxf(caixa.size.y, 0.01)
	no.scale = Vector3.ONE * esc
	# o pé no chão e o centro do corpo sobre o ponto do personagem
	no.position = -Vector3(caixa.position.x + caixa.size.x * 0.5, caixa.position.y, caixa.position.z + caixa.size.z * 0.5) * esc
	# a frente do ULTRAKILL é +Z e a do ped do GTA é -Z: os dois viram 30 graus para a porta (+X), de frente para a câmera
	ator.rotation_degrees.y = 30.0 if String(it["jogo"]) == "ULTRAKILL" else -150.0
	ator.add_child(no)
	var ap := no.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var gesto := String(it["gesto"].get("clipe", "")) if it["gesto"].get("clipe") != null else ""
	var idle := String(it.get("idle", gesto))
	ator.call("configurar_modelo", ap, idle, gesto)


static func _sprite(ator: Node3D, it: Dictionary, altura_m: float) -> void:
	var tiras := {}
	var h_px := 1.0
	for tipo in ["idle", "gesto"]:
		var f: Dictionary = it["arquivos"][tipo]
		tiras[tipo] = {"tex": load(String(f["arquivo"])) as Texture2D, "frames": int(f["frames"]), "fps": maxf(float(f["fps"]), 1.0)}
		h_px = float(f["h"])
	var s := Sprite3D.new()
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = true
	s.vframes = 1
	s.pixel_size = altura_m / h_px
	s.position = Vector3(0.0, h_px * s.pixel_size * 0.5, 0.0)
	ator.add_child(s)
	ator.call("configurar_sprite", s, tiras)


static func _caixa(n: Node, xf: Transform3D) -> AABB:
	var r := AABB()
	var primeiro := true
	var pilha: Array = [[n, xf]]
	while not pilha.is_empty():
		var par: Array = pilha.pop_back()
		var no: Node = par[0]
		var t: Transform3D = par[1]
		if no is Node3D and no != n:
			t = t * (no as Node3D).transform
		if no is MeshInstance3D:
			var a: AABB = t * (no as MeshInstance3D).get_aabb()
			r = a if primeiro else r.merge(a)
			primeiro = false
		for c in no.get_children():
			pilha.append([c, t])
	return r
