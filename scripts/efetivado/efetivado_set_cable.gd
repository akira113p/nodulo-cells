class_name EfetivadoSetCable
extends EfetivadoSet
## Planos 13-24: depois do clarão, o vazio azul-petróleo cheio de linhas mortas.
## As linhas são cordas escuras como raízes: grossas em cima, finas na ponta,
## com nós e galhinhos, balançando devagar. Uma passarela de grade com
## luzinhas nas bordas vai até o pilar verde. As cordas acendem em verde
## quando ele as segura e puxa (planos 16-18) e depois esfriam; as do céu
## acendem quando chicoteiam (plano 23).

const PILLAR_SHADER := preload("res://assets/shaders/efetivado_pillar.gdshader")

var pillar_layers: Array[MeshInstance3D] = []


func build() -> void:
	_build_walkway()
	_build_ropes()
	_build_core()
	obj["fog"] = fog_cloud(34, Vector3(-14, -4, -8), Vector3(14, 10, 66), Color("#2e6a6a"), 0.16, Vector2(6, 14), 33, 0.3)
	obj["fog_far"] = fog_cloud(14, Vector3(-40, -6, 20), Vector3(40, 18, 95), Color("#2a3f6a"), 0.12, Vector2(18, 34), 34, 0.3)


func _build_walkway() -> void:
	var grate_paint := func(x: int, y: int) -> Color:
		if y % 32 < 3 or x % 64 < 3:
			return Color("#0a0f10")
		return Color("#1d2628") if (x + y) % 8 > 1 else Color("#141b1c")
	var grate := painted(128, 128, grate_paint)
	add(box(1.6, 0.12, 72), std(Color.WHITE, 0.45, 0.65, {"texture": grate, "uv": Vector3(2, 90, 1)}), Vector3(0, -0.06, 29))
	# vigas laterais e travessas embaixo da grade
	var beam := std(Color("#101819"), 0.5, 0.7)
	for side in [-1.0, 1.0]:
		add(box(0.12, 0.32, 72), beam, Vector3(side * 0.86, -0.24, 29))
	for z in range(-6, 64, 2):
		add(box(1.7, 0.08, 0.1), beam, Vector3(0, -0.36, z))
	# luzinhas nas duas bordas da passarela
	var light_mat := emissive(Color("#ffe0a8"), 5.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = sphere(0.035, 8)
	mm.instance_count = 140
	var glow_pos := PackedVector3Array()
	for i in range(140):
		var x := 0.78 if i % 2 == 1 else -0.78
		var z := -6.0 + floorf(i / 2.0)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(x, 0.03, z)))
		glow_pos.append(Vector3(x, 0.05, z))
	var lights := MultiMeshInstance3D.new()
	lights.multimesh = mm
	lights.material_override = light_mat
	add_child(lights)
	points(glow_pos, Color("#ffd9a0"), 0.3, 0.8)
	# corrimão azul-esverdeado na altura do joelho
	var rail := std(Color("#1f4446"), 0.35, 0.8)
	for side in [-1.0, 1.0]:
		add(cyl(0.025, 0.025, 66, 8), rail, Vector3(side * 0.82, 0.5, 27), Vector3(PI / 2, 0, 0))
		for z in range(-6, 60, 3):
			add(cyl(0.02, 0.02, 0.5, 6), rail, Vector3(side * 0.82, 0.25, z))
	# luzes laranja embaixo da grade (plano 20)
	for z in range(0, 60, 4):
		glow_sprite(Color("#ff8a40"), 0.45, 0.35, Vector3(1.0 if z % 8 != 0 else -1.0, -0.2, z))


func _rope(pts: Array, r_tip: float, r_root: float, sway: float, mode: int, pulse: float, knots := 0.3, seg := 40) -> Dictionary:
	return {"pts": pts, "r": r_tip, "r1": r_root, "sway": sway, "mode": float(mode), "pulse": pulse, "knots": knots, "seg": seg}


func _build_ropes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	var near: Array = []
	var far: Array = []
	var fg: Array = []
	# raízes que descem do alto em diagonal, com laços: finas na ponta, grossas no alto
	for i in range(150):
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var x := side * (1.7 + pow(rng.randf(), 1.6) * 26.0)
		var z := -14.0 + rng.randf() * 82.0
		var root := 0.04 + rng.randf() * 0.08
		var c := _rope(_sprawl(rng, Vector3(x, -18 - rng.randf() * 8, z), 12 + rng.randf() * 16), root * 0.3, root, 0.15 + rng.randf() * 0.35, 0, 1.0 if rng.randf() < 0.35 else 0.0)
		if absf(x) < 5.0 and z > -2.0 and z < 22.0:
			near.append(c)
		else:
			far.append(c)
	# emaranhado: cipós presos nas duas pontas, cruzando em volta da passarela
	for i in range(160):
		var a := Vector3((rng.randf() - 0.5) * 26, rng.randf() * 9 - 1, -6 + rng.randf() * 70)
		var b := a + Vector3((rng.randf() - 0.5) * 22, (rng.randf() - 0.5) * 8, (rng.randf() - 0.5) * 22)
		if absf(a.x) < 1.6 and a.y < 3.0:
			a.x = 1.6 * signf(a.x + 0.01) + a.x
		var r := 0.025 + rng.randf() * 0.07
		far.append(_rope(sagging(rng, a, b, 1 + rng.randf() * 3), r, r * 0.6, 0.2 + rng.randf() * 0.2, 1, 1.0 if rng.randf() < 0.3 else 0.0))
	# raízes bem grossas perto das câmeras dos planos 14-17 e 24, que emolduram o quadro
	for zc in [1.5, 4.0, 7.0, 54.0, 57.0]:
		for k in range(3):
			var sx := -1.0 if rng.randf() < 0.5 else 1.0
			var a := Vector3(sx * (1.3 + rng.randf() * 1.8), 4.5 + rng.randf() * 4.0, zc + (rng.randf() - 0.5) * 3.0)
			var b := Vector3(-sx * (0.8 + rng.randf() * 3.0), -1.5 - rng.randf() * 2.0, zc + (rng.randf() - 0.5) * 4.0)
			var r := 0.07 + rng.randf() * 0.07
			fg.append(_rope(sagging(rng, a, b, 0.8 + rng.randf() * 1.5), r, r * 0.55, 0.12, 1, 0.0, 0.45))
	# cordas grossas que chicoteiam e acendem em volta da câmera do plano 23
	for i in range(14):
		var a := Vector3((rng.randf() - 0.5) * 16, 0.5 + rng.randf() * 8, 40 + rng.randf() * 16)
		var b := a + Vector3((rng.randf() - 0.5) * 14, (rng.randf() - 0.5) * 6, (rng.randf() - 0.5) * 14)
		var r := 0.05 + rng.randf() * 0.06
		var w := _rope(sagging(rng, a, b, 1 + rng.randf() * 2), r, r * 0.6, 0.6, 1, 1.0, 0.4)
		w["t"] = 93.2 + rng.randf() * 2.8
		far.append(w)
	# o caminho até o pilar fica livre, para a luz aparecer no fim da passarela
	for c in near + far:
		var pts: Array = c["pts"]
		for k in range(pts.size()):
			var p: Vector3 = pts[k]
			if p.z > 48.0 and absf(p.x) < 4.5 and p.y < 14.0:
				p.x = signf(p.x + 0.001) * (4.5 + absf(p.x) * 0.5)
				pts[k] = p
	# agenda de acender (segundos do roteiro)
	for i in range(near.size()):
		if rng.randf() < 0.45:
			near[i]["t"] = 63.5 + float(i) / near.size() * 9.0 + rng.randf() * 1.5
	for c in far:
		if rng.randf() < 0.12:
			c["t"] = 70.0 + rng.randf() * 8.0
	# galhinhos em todas as cordas (acendem quando a luz da mãe passa)
	var all := near + far
	var with_twigs: Array = all.duplicate()
	for c in all:
		with_twigs.append_array(twigs(rng, c, 1 + rng.randi() % 3, 0.5 if c["mode"] < 0.5 else 0.25))
	var ropes_mat := cable_mat(Color("#110d0a"), Color("#5dff7a"), 0.22, 0.75, 0.7)
	ropes_mat.set_shader_parameter("hold", 1.6)
	ropes_mat.set_shader_parameter("decay", 2.5)
	ropes_mat.set_shader_parameter("cool", 0.12)
	# as raízes perto do começo da passarela ficam num nó próprio (some no céu de linhas)
	var near_list: Array = []
	var far_list: Array = []
	for c in with_twigs:
		var p0: Vector3 = (c["pts"] as Array)[0]
		if absf(p0.x) < 6.0 and p0.z > -4.0 and p0.z < 24.0:
			near_list.append(c)
		else:
			far_list.append(c)
	var ropes := add(tube_mesh(far_list, 4, 32), ropes_mat)
	ropes.extra_cull_margin = 100.0
	var near_node := add(tube_mesh(near_list, 5, 40), ropes_mat)
	near_node.extra_cull_margin = 100.0
	obj["near_ropes"] = near_node
	# raízes de primeiro plano num nó só, para aparecerem só nos planos fechados
	var fg_all: Array = fg.duplicate()
	for c in fg:
		fg_all.append_array(twigs(rng, c, 2, 0.25))
	var fg_node := add(tube_mesh(fg_all, 7, 40), ropes_mat)
	fg_node.extra_cull_margin = 50.0
	fg_node.visible = false
	obj["fg_roots"] = fg_node

	# o céu de linhas: fios finos, muitos, presos nas duas pontas
	var sky: Array = []
	for i in range(170):
		var y := 9.0 + rng.randf() * 22.0
		var z := -10.0 + rng.randf() * 80.0
		var a := Vector3(-50, y + rng.randf() * 6, z + (rng.randf() - 0.5) * 30)
		var b := Vector3(50, y + rng.randf() * 6, z + (rng.randf() - 0.5) * 30)
		if rng.randf() < 0.5:
			a = Vector3((rng.randf() - 0.5) * 60, y, -30)
			b = Vector3((rng.randf() - 0.5) * 60, y + rng.randf() * 6, 90)
		var r := 0.012 + rng.randf() * 0.03
		var c := _rope(sagging(rng, a, b, 2 + rng.randf() * 5), r, r, 0.35, 1, 0.0, 0.2, 60)
		if rng.randf() < 0.45:
			c["t"] = 92.8 + rng.randf() * 4.0
		sky.append(c)
	# véu denso de fios bem finos acima do começo da passarela (plano 13)
	for i in range(220):
		var y := 7.0 + rng.randf() * 26.0
		var a := Vector3((rng.randf() - 0.5) * 70, y, -12 + rng.randf() * 50)
		var dir := Vector3(rng.randf() - 0.5, (rng.randf() - 0.5) * 0.3, rng.randf() - 0.5).normalized()
		var b := a + dir * (20 + rng.randf() * 40)
		var r := 0.005 + rng.randf() * 0.012
		sky.append(_rope(sagging(rng, a, b, 1 + rng.randf() * 3), r, r, 0.25, 1, 0.0, 0.0, 20))
	var sky_mat := cable_mat(Color("#1a1612"), Color("#5dff7a"), 0.6, 0.6, 0.7)
	sky_mat.set_shader_parameter("hold", 3.0)
	sky_mat.set_shader_parameter("decay", 3.0)
	sky_mat.set_shader_parameter("cool", 0.12)
	var sky_node := add(tube_mesh(sky, 4, 60), sky_mat)
	sky_node.extra_cull_margin = 100.0


## Raiz que sai do chão escuro e sobe em diagonal fazendo laços até um ponto alto.
static func _sprawl(rng: RandomNumberGenerator, bottom: Vector3, top_y: float) -> Array:
	var top := bottom + Vector3((rng.randf() - 0.5) * 18.0, top_y - bottom.y, (rng.randf() - 0.5) * 18.0)
	var pts: Array = []
	var wander := Vector3.ZERO
	for i in range(10):
		var k := i / 9.0
		wander += Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5) * 3.5
		wander *= 0.85
		var p := bottom.lerp(top, k) + wander * sin(k * PI) * 1.6
		p.y += sin(k * 7.0 + rng.randf()) * 1.2
		pts.append(p)
	return pts


func _build_core() -> void:
	# o pilar verde no fim da passarela: três camadas de chama, do núcleo claro à borda
	var pillar := group(Vector3(0, 12, 66))
	for layer in [[1.3, Color("#f2fff0"), Color("#8dffa0"), 0.6], [2.6, Color("#b8ffc8"), Color("#4dff7a"), 0.9], [4.4, Color("#7dffa0"), Color("#2fd060"), 1.3]]:
		var m := ShaderMaterial.new()
		m.shader = PILLAR_SHADER
		m.set_shader_parameter("core_color", layer[1])
		m.set_shader_parameter("edge_color", layer[2])
		m.set_shader_parameter("wobble", layer[3])
		m.set_shader_parameter("opacity", 0.0)
		timed_mats.append(m)
		var cyl_mesh := cyl(layer[0], layer[0], 80, 32, true)
		cyl_mesh.rings = 40
		var node := add(cyl_mesh, m, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, pillar)
		node.extra_cull_margin = 20.0
		pillar_layers.append(node)
	obj["pillar"] = pillar
	obj["pillar_glow"] = glow_sprite(Color("#7dffa0"), 40.0, 0.0, Vector3(0, 5, 63))
	obj["core_flash"] = glow_sprite(Color("#c8ffe0"), 16.0, 0.0, Vector3(0, 2, 62))
	obj["after"] = glow_sprite(Color("#ffd6a0"), 45.0, 0.0, Vector3(-12, 9, 20))
	var spire := CylinderMesh.new()
	spire.top_radius = 0.0
	spire.bottom_radius = 1.1
	spire.height = 4.5
	spire.radial_segments = 4
	obj["spire"] = add(spire, std(Color("#5a3e1c"), 0.35, 0.9), Vector3(0, 0.2, 4.2))
	obj["spire"].visible = false
	# moldura escura da janela (plano 21)
	var frame := group(Vector3(0, 0, 26))
	var fm := std(Color("#050909"), 0.6, 0.4)
	for x in [-1.75, 1.75]:
		add(box(1.2, 6, 0.3), fm, Vector3(x, 2.6, 0), Vector3.ZERO, Vector3.ONE, frame)
	add(box(4.7, 0.6, 0.3), fm, Vector3(0, 4.0, 0), Vector3.ZERO, Vector3.ONE, frame)
	frame.visible = false
	obj["frame"] = frame


func pillar_on(k: float) -> void:
	for node in pillar_layers:
		node.visible = k > 0.001
		(node.material_override as ShaderMaterial).set_shader_parameter("opacity", 0.75 * k)
	set_glow(obj["pillar_glow"], 0.55 * k)
