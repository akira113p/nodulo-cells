class_name EfetivadoSetEnd
extends EfetivadoSet
## Planos 25-29: o campo escuro de destroços, os degraus com veios dourados, a
## cadeira executiva dourada (o trono da Nódulo) dentro do anel quebrado e o leque de
## linhas que sobe atrás dele.

var debris: Array = []


func build() -> void:
	_build_ground()
	_build_steps()
	_build_throne()
	_build_ring()
	_build_fan()
	obj["fog"] = fog_cloud(25, Vector3(-30, 0, -50), Vector3(30, 8, 20), Color("#2c3d4a"), 0.18, Vector2(8, 18), 61, 0.3)
	obj["chest_glow"] = glow_sprite(Color("#8dffb0"), 2.5, 0.0, Vector3(0, 2.1, 0.1))


func _build_ground() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	noise.frequency = 0.25
	noise.seed = 9
	var fine := FastNoiseLite.new()
	fine.frequency = 1.3
	fine.seed = 4
	var n := 90
	var size := 140.0
	var hgt := func(x: float, z: float) -> float:
		var d := Vector2(x, z).length()
		var h := noise.get_noise_2d(x, z) * 1.1 + fine.get_noise_2d(x, z) * 0.35
		var f := clampf((d - 4.0) / 6.0, 0.0, 1.0)
		if absf(x) < 7.0 and z > -26.0 and z < 3.0:
			f *= clampf((absf(x) - 2.5) / 4.0, 0.0, 1.0)
		return h * f - 0.05
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := size / n
	for i in range(n):
		for k in range(n):
			var x0 := -size / 2 + i * step
			var z0 := -size / 2 + k * step
			var p00 := Vector3(x0, hgt.call(x0, z0), z0)
			var p10 := Vector3(x0 + step, hgt.call(x0 + step, z0), z0)
			var p01 := Vector3(x0, hgt.call(x0, z0 + step), z0 + step)
			var p11 := Vector3(x0 + step, hgt.call(x0 + step, z0 + step), z0 + step)
			for v in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(v)
	st.generate_normals()
	add(st.commit(), std(Color("#1a1f25"), 0.92, 0.1))
	# brilhos dourados espalhados no chão
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var gpos := PackedVector3Array()
	for i in range(900):
		var a := rng.randf() * TAU
		var d := 3.0 + rng.randf() * 40.0
		gpos.append(Vector3(cos(a) * d, 0.1 + rng.randf() * 0.2, sin(a) * d - 8.0))
	points(gpos, Color("#ffc860"), 0.05, 0.55)
	# destroços: rochas facetadas, algumas flutuando
	var rock := _rock_mesh(rng)
	var rock_mat := std(Color("#22272d"), 0.85, 0.1)
	for i in range(130):
		var a := rng.randf() * TAU
		var d := 5.0 + rng.randf() * 32.0
		var floats := rng.randf() < 0.35
		var s := 0.2 + rng.randf() * 0.8
		var pos := Vector3(cos(a) * d, 1.0 + rng.randf() * 9.0 if floats else 0.1, sin(a) * d - 6.0)
		var m := add(rock, rock_mat, pos, Vector3(rng.randf() * 6, rng.randf() * 6, rng.randf() * 6), Vector3.ONE * s)
		if floats:
			debris.append({"m": m, "base": pos, "sp": 0.1 + rng.randf() * 0.3, "ph": rng.randf() * 6.0})
	# cascalho miúdo por todo o chão, com lascas douradas
	var gravel := MultiMesh.new()
	gravel.transform_format = MultiMesh.TRANSFORM_3D
	gravel.mesh = rock
	gravel.instance_count = 1500
	for i in range(1500):
		var a := rng.randf() * TAU
		var d := 2.6 + pow(rng.randf(), 0.7) * 34.0
		var gp := Vector3(cos(a) * d, 0.0, sin(a) * d - 8.0)
		gp.y = hgt.call(gp.x, gp.z) + 0.02
		var sc := 0.04 + pow(rng.randf(), 2.0) * 0.22
		var basis := Basis.from_euler(Vector3(rng.randf() * 6, rng.randf() * 6, rng.randf() * 6)).scaled(Vector3(sc, sc * 0.6, sc))
		gravel.set_instance_transform(i, Transform3D(basis, gp))
	var gravel_node := MultiMeshInstance3D.new()
	gravel_node.multimesh = gravel
	gravel_node.material_override = std(Color("#1e2329"), 0.8, 0.25)
	add_child(gravel_node)
	# linhas mortas caídas no chão
	var lying: Array = []
	for i in range(90):
		var pts: Array = []
		var x := (rng.randf() - 0.5) * 70.0
		var z := -10.0 - rng.randf() * 50.0
		var ang := rng.randf() * TAU
		for k in range(8):
			pts.append(Vector3(x, 0.05 + rng.randf() * 0.1, z))
			ang += (rng.randf() - 0.5) * 0.8
			x += cos(ang) * 3.0
			z += sin(ang) * 3.0
		var lr := 0.035 + rng.randf() * 0.06
		lying.append({"pts": pts, "r": lr, "r1": lr * 0.45, "knots": 0.35})
	var lying_all: Array = lying.duplicate()
	for c in lying:
		lying_all.append_array(twigs(rng, c, 1 + rng.randi() % 2, 0.0))
	var lying_node := add(tube_mesh(lying_all, 5, 50), cable_mat(Color("#14100d")))
	lying_node.extra_cull_margin = 100.0


static func _rock_mesh(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 6
	var rings := 4
	var verts := {}
	for r in range(rings + 1):
		for s in range(seg):
			var ph := PI * r / rings
			var th := TAU * s / seg
			var k := 0.75 + rng.randf() * 0.5
			verts[Vector2i(r, s)] = Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th)) * k
	for r in range(rings):
		for s in range(seg):
			var a: Vector3 = verts[Vector2i(r, s)]
			var b: Vector3 = verts[Vector2i(r, (s + 1) % seg)]
			var c: Vector3 = verts[Vector2i(r + 1, s)]
			var d: Vector3 = verts[Vector2i(r + 1, (s + 1) % seg)]
			for v in [a, c, d, a, d, b]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _build_steps() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var veins := Image.create(1024, 256, false, Image.FORMAT_RGBA8)
	veins.fill(Color("#17191d"))
	for i in range(60):
		var x := rng.randf() * 1024.0
		var y := rng.randf() * 256.0
		var c := Color(0.85, 0.66, 0.3, 0.2 + rng.randf() * 0.35)
		for k in range(7):
			var nx := x + (rng.randf() - 0.3) * 120.0
			var ny := y + (rng.randf() - 0.5) * 50.0
			for q in range(64):
				var px := int(lerpf(x, nx, q / 63.0))
				var py := int(lerpf(y, ny, q / 63.0))
				if px >= 0 and px < 1024 and py >= 0 and py < 256:
					veins.set_pixel(px, py, Color("#17191d").lerp(Color(c.r, c.g, c.b), c.a))
			x = nx
			y = ny
	veins.generate_mipmaps()
	var stone := std(Color.WHITE, 0.55, 0.4, {"texture": ImageTexture.create_from_image(veins)})
	stone.emission_enabled = true
	stone.emission_texture = stone.albedo_texture
	stone.emission = Color(0.35, 0.25, 0.1)
	stone.emission_energy_multiplier = 0.06
	add(box(5, 0.9, 6), stone, Vector3(0, 0.45, 0))
	for i in range(6):
		var h := 0.15 * (i + 1)
		add(box(5, h, 0.35), stone, Vector3(0, h / 2, -3 - 0.35 * (5 - i) - 0.175))


## Bloco amassado: caixa subdividida com os vértices empurrados por ruído, facetada.
static func _crumpled(size: Vector3, seed: int, amount: float, jag_top := 0.0) -> ArrayMesh:
	var bm := BoxMesh.new()
	bm.size = size
	bm.subdivide_width = 8
	bm.subdivide_height = 9
	bm.subdivide_depth = 5
	var arrays := bm.get_mesh_arrays()
	var src: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 4.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in index:
		var v: Vector3 = src[i]
		var dv := Vector3(noise.get_noise_3dv(v), noise.get_noise_3dv(v + Vector3(5, 1, 2)), noise.get_noise_3dv(v + Vector3(2, 7, 3))) * amount
		if jag_top > 0.0 and v.y > size.y * 0.45:
			dv.y += (noise.get_noise_2d(v.x * 6.0, 0.0) * 0.5 + 0.5) * jag_top
		st.add_vertex(v + dv)
	st.generate_normals()
	return st.commit()


func _build_throne() -> void:
	# cadeira executiva dourada (o "trono" da Nódulo): encosto alto capitonê, braços,
	# coluna a gás e base estrela com rodízios. O assento fica na mesma altura do trono
	# antigo (0,42 acima do grupo), para a pose de sentar casar.
	var gold := std(Color("#b9882c"), 0.2, 1.0, {"emission": Color("#4a2c06"), "energy": 0.22})
	var deep := std(Color("#7c5414"), 0.3, 1.0, {"emission": Color("#2a1802"), "energy": 0.15})
	var dark := std(Color("#2a1d0a"), 0.4, 0.8)
	var throne := group(Vector3(0, 0.9, 0))
	# base estrela, rodízios e coluna
	for i in range(5):
		var a := TAU * i / 5.0 + 0.3
		var leg := group(Vector3(0, 0.07, 0.02), Vector3(0, a, 0), throne)
		add(box(0.07, 0.05, 0.42), gold, Vector3(0, 0, 0.21), Vector3(0.12, 0, 0), Vector3.ONE, leg)
		add(sphere(0.045, 12), dark, Vector3(0, -0.04, 0.42), Vector3.ZERO, Vector3.ONE, leg)
	add(cyl(0.07, 0.09, 0.12, 20), gold, Vector3(0, 0.1, 0.02), Vector3.ZERO, Vector3.ONE, throne)
	add(cyl(0.045, 0.045, 0.16, 16), deep, Vector3(0, 0.2, 0.02), Vector3.ZERO, Vector3.ONE, throne)
	# assento estofado: almofada larga com borda frontal arredondada
	add(box(0.98, 0.16, 0.78), gold, Vector3(0, 0.34, 0.06), Vector3.ZERO, Vector3.ONE, throne)
	add(cyl(0.085, 0.085, 0.98, 20), gold, Vector3(0, 0.335, 0.44), Vector3(0, 0, PI / 2), Vector3.ONE, throne)
	for i in range(3):
		add(sphere(0.022, 10), deep, Vector3(-0.3 + i * 0.3, 0.425, 0.06), Vector3.ZERO, Vector3.ONE, throne)
	# encosto alto, um pouco inclinado para trás, capitonê, com o topo arredondado
	var back := group(Vector3(0, 0.42, -0.32), Vector3(-0.14, 0, 0), throne)
	add(box(0.96, 1.3, 0.17), gold, Vector3(0, 0.67, 0), Vector3.ZERO, Vector3.ONE, back)
	add(cyl(0.085, 0.085, 0.96, 20), gold, Vector3(0, 1.33, 0), Vector3(0, 0, PI / 2), Vector3.ONE, back)
	add(box(0.96, 0.05, 0.19), deep, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3.ONE, back)
	for row in range(5):
		for col in range(3):
			var off := 0.0 if row % 2 == 0 else 0.15
			if row % 2 == 1 and col == 2:
				continue
			add(sphere(0.024, 10), deep, Vector3(-0.3 + col * 0.3 + off, 0.25 + row * 0.22, 0.09), Vector3.ZERO, Vector3.ONE, back)
	# vincos do capitonê: losangos rasos entre os botões
	for row in range(4):
		add(box(0.86, 0.012, 0.012), deep, Vector3(0, 0.36 + row * 0.22, 0.088), Vector3.ZERO, Vector3.ONE, back)
	# braços: coluna + apoio estofado
	for sx in [-1.0, 1.0]:
		add(box(0.07, 0.22, 0.07), deep, Vector3(sx * 0.53, 0.52, 0.12), Vector3.ZERO, Vector3.ONE, throne)
		add(box(0.13, 0.07, 0.58), gold, Vector3(sx * 0.54, 0.66, 0.08), Vector3.ZERO, Vector3.ONE, throne)
		add(cyl(0.035, 0.035, 0.13, 12), gold, Vector3(sx * 0.54, 0.66, 0.37), Vector3(0, 0, PI / 2), Vector3.ONE, throne)
	obj["throne"] = throne
	var shine := OmniLight3D.new()
	shine.light_color = Color("#ffd27a")
	shine.light_energy = 0.45
	shine.omni_range = 2.8
	shine.position = Vector3(0, 2.0, 1.4)
	add_child(shine)


func _build_ring() -> void:
	var rm := std(Color("#121c22"), 0.45, 0.6)
	var ring := group(Vector3(0, 4.5, -2))
	var arcs: Array = []
	for seg in [[0.25, 1.05], [1.35, 0.9], [2.45, 1.3], [3.95, 0.7], [4.85, 1.1]]:
		var a0: float = seg[0]
		var length: float = seg[1]
		var pts: Array = []
		for k in range(13):
			var a := a0 + length * k / 12.0
			pts.append(Vector3(cos(a) * 8.0, sin(a) * 8.0, 0))
		arcs.append({"pts": pts, "r": 0.7, "seg": 30})
		for k in range(3):
			var aa := a0 + length * (k + 0.5) / 3.0
			torus_xy(0.45, 0.14, Vector3(cos(aa) * 8.0, sin(aa) * 8.0, 0.6), rm, ring, 20)
		# gancho enrolado na ponta de cada pedaço
		var tip := a0 + length
		var hook: Array = []
		for k in range(9):
			var hk := k / 8.0
			var center := Vector3(cos(tip) * 8.0, sin(tip) * 8.0, 0)
			var r := 0.9 * (1.0 - hk * 0.6)
			var ang := tip + PI / 2 + hk * 4.5
			hook.append(center + Vector3(cos(ang) * r, sin(ang) * r, 0) - Vector3(cos(tip + PI / 2) * 0.9, sin(tip + PI / 2) * 0.9, 0))
		arcs.append({"pts": hook, "r": 0.28, "seg": 20})
	add(tube_mesh(arcs, 10), rm, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, ring)


func _build_fan() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var fan := group(Vector3(0, 1.9, -0.5))
	var list: Array = []
	for i in range(150):
		var a := (rng.randf() - 0.5) * 2.6
		var up := 0.4 + rng.randf() * 1.0
		var length := 30.0 + rng.randf() * 40.0
		var end := Vector3(sin(a) * length, cos(a) * length * up + 6.0, -10.0 - rng.randf() * 40.0)
		var mid := end * 0.35 + Vector3((rng.randf() - 0.5) * 3, 1 + rng.randf() * 2, -2)
		var fr := 0.035 + rng.randf() * 0.07
		list.append({"pts": [Vector3((rng.randf() - 0.5) * 0.3, (rng.randf() - 0.5) * 0.4, 0), mid, end], "r": fr, "r1": fr * 0.35, "t": 129.4 + rng.randf() * 0.8, "seg": 40, "knots": 0.3})
	var node := add(tube_mesh(list, 5), cable_mat(Color("#14100d"), Color("#5dff7a"), 0.9, 1.0), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, fan)
	node.extra_cull_margin = 100.0
	obj["fan"] = fan


func _update(vt: float) -> void:
	for d in debris:
		var m: MeshInstance3D = d["m"]
		var base: Vector3 = d["base"]
		m.position.y = base.y + sin(vt * d["sp"] + d["ph"]) * 0.4 + vt * 0.02
		m.rotation.y = vt * d["sp"] * 0.5 + d["ph"]
