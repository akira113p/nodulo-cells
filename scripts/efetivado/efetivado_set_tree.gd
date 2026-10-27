class_name EfetivadoSetTree
extends EfetivadoSet
## Planos 30-31: a explosão verde num túnel radial e, ao recuar, a árvore feita
## de linhas acesas (o organograma vivo da empresa), com nuvens, nebulosa e a
## copa cheia de cintilações roxas e rosa.

var sparkles: MeshInstance3D


func build() -> void:
	var tunnel := add(cyl(5, 5, 240, 48, true), energy_mat(Color("#8dff7a"), 0.0, -3.5, Vector2(8, 6), 1.0), Vector3(0, 40, 80), Vector3(PI / 2, 0, 0))
	obj["tunnel"] = tunnel
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var branches: Array = []
	_grow(rng, branches, Vector3(0, -6, 0), Vector3.UP, 20.0, 1.7, 0)
	for k in range(7):
		var a := TAU * k / 7.0
		branches.append({"pts": [Vector3(0, -5, 0), Vector3(cos(a) * 4, -9, sin(a) * 4), Vector3(cos(a) * 12, -14 - rng.randf() * 4, sin(a) * 12)], "r": 0.5, "t": 136.5, "seg": 24})
	var tree := add(tube_mesh(branches, 6, 24), cable_mat(Color("#10291d"), Color("#3fcf5e"), 0.45, 0.5, 0.25), Vector3(0, 0, -40))
	tree.extra_cull_margin = 200.0
	obj["tree"] = tree
	# cintilações da copa
	var palette := [Color("#c07cff"), Color("#ff7ac8"), Color("#a070ff"), Color("#e090ff"), Color("#9dffc0")]
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	for i in range(1800):
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 36.0
		var h := 14.0 + sqrt(maxf(0.0, 1.0 - d / 36.0)) * 22.0 + (rng.randf() - 0.5) * 9.0
		pos.append(Vector3(cos(a) * d, h, sin(a) * d * 0.8 - 40.0))
		col.append(palette[rng.randi() % palette.size()])
	sparkles = points(pos, Color.WHITE, 0.5, 0.0, col)
	obj["heart"] = glow_sprite(Color("#d8ffd0"), 10.0, 0.9, Vector3(0, -4, -40))
	glow_sprite(Color("#9dffb0"), 18.0, 0.35, Vector3(0, 6, -40))
	obj["fog"] = fog_cloud(36, Vector3(-60, -10, -110), Vector3(60, 50, -20), Color("#1c5a40"), 0.26, Vector2(20, 40), 71, 0.5)
	obj["neb"] = fog_cloud(14, Vector3(-80, 10, -140), Vector3(80, 60, -110), Color("#5a3a8a"), 0.22, Vector2(40, 70), 72, 0.4)
	# nuvens escuras que cortam a silhueta da árvore e nuvens roxas na copa
	obj["dark"] = fog_cloud(18, Vector3(-40, -6, -60), Vector3(40, 30, -25), Color("#06110d"), 0.55, Vector2(14, 26), 73, 0.35)
	obj["canopy"] = fog_cloud(16, Vector3(-34, 18, -62), Vector3(34, 40, -24), Color("#7a5aaa"), 0.22, Vector2(14, 24), 74, 0.3)


## Galhos que se dividem; cada galho grosso vira vários fios paralelos.
func _grow(rng: RandomNumberGenerator, out: Array, p: Vector3, dir: Vector3, length: float, rad: float, depth: int) -> void:
	var pts: Array = [p]
	var d := dir
	var q := p
	for k in range(1, 5):
		d = (d + Vector3((rng.randf() - 0.5) * 0.35, (rng.randf() - 0.5) * 0.15, (rng.randf() - 0.5) * 0.35)).normalized()
		q = q + d * (length / 4.0)
		pts.append(q)
	var strands := 9 if depth <= 1 else (4 if depth == 2 else (2 if depth == 3 else 1))
	for k in range(strands):
		# os fios se torcem em espiral em volta do eixo do galho, como uma raiz
		var r0 := rad * (0.6 + rng.randf() * 0.7)
		var a0 := TAU * k / strands + rng.randf() * 0.5
		var twist := 1.2 + rng.randf() * 1.5
		var spts: Array = []
		for i in range(pts.size()):
			var a := a0 + twist * i / 4.0
			var shrink := 1.0 if i == 0 else 1.0 - i / 6.0
			spts.append((pts[i] as Vector3) + Vector3(cos(a), 0, sin(a)) * r0 * shrink)
		# só o tronco e os primeiros galhos acendem por dentro; os galhos finos ficam escuros
		var lit_t := 136.2 + depth * 1.4 + rng.randf() * 0.6 if depth <= 2 else 1e6
		out.append({"pts": spts, "r": rad / sqrt(strands) * 0.75, "t": lit_t, "seg": 24})
	if depth >= 6:
		return
	var kids := 3 if depth < 2 else 2 + (1 if rng.randf() < 0.4 else 0)
	for k in range(kids):
		var a := TAU * k / kids + rng.randf() * 1.2 + depth
		var spread := 1.15 + depth * 0.3
		var nd := (d * 0.75 + Vector3(cos(a) * spread, 0.35 + rng.randf() * 0.45, sin(a) * spread * 0.7)).normalized()
		_grow(rng, out, q, nd, length * (0.66 + rng.randf() * 0.12), rad * 0.62, depth + 1)


func _update(vt: float) -> void:
	(sparkles.material_override as ShaderMaterial).set_shader_parameter("size", 0.45 + sin(vt * 3.0) * 0.12)
