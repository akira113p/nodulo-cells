class_name EfetivadoSetControl
extends EfetivadoSet
## Plano 3: a sala azul-petróleo antes da porta. Paredes de painéis, armário
## iluminado com a caneca e o troféu, gavetas, canos, grade de ventilação,
## o leitor de crachá (vermelho -> verde) e o anel escuro de gomos à direita.


func build() -> void:
	add(plane(14, 10), std(Color("#0e1818"), 0.55, 0.3))
	var wall_paint := func(x: int, y: int) -> Color:
		var cw := 384.0 / 12.0
		var chh := 160.0 / 5.0
		var gx := int(x / cw)
		var gy := int(y / chh)
		var lx := fmod(x, cw)
		var ly := fmod(y, chh)
		var c := Color("#21666a") if (gx + gy) % 3 != 0 else Color("#1b5559")
		if lx < 2.0 or ly < 2.0 or lx > cw - 2.0 or ly > chh - 2.0:
			return Color("#0f2e30")
		if lx < 4.0 or ly < 4.0:
			return c.lightened(0.12)
		if (gx * 7 + gy * 3) % 5 == 0 and lx > 6 and lx < cw - 6 and int(ly) % 6 < 2:
			return c.darkened(0.35)
		return c
	var wall_tex := painted(384, 160, wall_paint)
	add(quad(12, 5), std(Color.WHITE, 0.5, 0.35, {"texture": wall_tex}), Vector3(0, 2.5, -2.2))
	# canos verticais e um feixe de canos à direita que dobra
	var pipe := std(Color("#123c40"), 0.35, 0.8)
	for x in [-3.4, -0.6, 2.2]:
		add(cyl(0.06, 0.06, 5, 12), pipe, Vector3(x, 2.5, -2.05))
	for i in range(5):
		var x := 2.55 + i * 0.09
		add(cyl(0.035, 0.035, 2.4, 10), pipe, Vector3(x, 2.9 - i * 0.12, -2.08))
		add(cyl(0.035, 0.035, 0.6 + i * 0.12, 10), pipe, Vector3(x + 0.3 + i * 0.06, 1.7 - i * 0.12, -2.08), Vector3(0, 0, PI / 2))
	# armário iluminado (à esquerda do centro)
	var case_g := group(Vector3(-1.55, 1.55, -2.05))
	add(box(1.0, 1.1, 0.25), std(Color("#123335"), 0.4, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, case_g)
	add(quad(0.8, 0.85), emissive(Color("#9fd0c4"), 0.35), Vector3(0, 0, 0.13), Vector3.ZERO, Vector3.ONE, case_g)
	# dois globos de luz sobre suportes de latão, atrás do vidro
	var brass := std(Color("#b08a4a"), 0.3, 0.9)
	for gx in [-0.2, 0.2]:
		add(sphere(0.085, 16), emissive(Color("#fff1d6"), 1.6), Vector3(gx, 0.18, 0.06), Vector3.ZERO, Vector3.ONE, case_g)
		add(cyl(0.012, 0.012, 0.3, 8), brass, Vector3(gx, -0.05, 0.06), Vector3.ZERO, Vector3.ONE, case_g)
		add(cyl(0.05, 0.06, 0.04, 12), brass, Vector3(gx, -0.22, 0.06), Vector3.ZERO, Vector3.ONE, case_g)
	add(box(0.8, 0.02, 0.18), std(Color("#0c2224"), 0.5, 0.5), Vector3(0, -0.29, 0.17), Vector3.ZERO, Vector3.ONE, case_g)
	var frame_m := std(Color("#0d2a2c"), 0.4, 0.7)
	for fx in [-0.5, 0.0, 0.5]:
		add(box(0.04, 1.1, 0.04), frame_m, Vector3(fx, 0, 0.15), Vector3.ZERO, Vector3.ONE, case_g)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.9, 0.88, 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	add(quad(1.0, 1.1), glass, Vector3(0, 0, 0.16), Vector3.ZERO, Vector3.ONE, case_g)
	# gavetas embaixo do armário, com puxadores
	var drawer := std(Color("#1d5d61"), 0.45, 0.4)
	var knob := std(Color("#9fb8b8"), 0.3, 0.9)
	for i in range(2):
		for k in range(2):
			var p := Vector3(-1.8 + k * 0.5, 0.35 + i * 0.4, -2.0)
			add(box(0.44, 0.34, 0.08), drawer, p)
			add(sphere(0.02, 8), knob, p + Vector3(0, 0, 0.05))
	# grade de ventilação perto do leitor
	var grille := std(Color("#0b2224"), 0.5, 0.6)
	add(box(0.55, 0.9, 0.04), grille, Vector3(1.05, 2.15, -2.16))
	for i in range(9):
		add(box(0.025, 0.82, 0.05), std(Color("#163f42"), 0.4, 0.7), Vector3(0.84 + i * 0.052, 2.15, -2.13))
	add(sphere(0.12, 12), emissive(Color("#dff6ff"), 3.0), Vector3(-0.4, 4.6, -1.2))
	# anel escuro de gomos na borda direita
	var hatch := group(Vector3(3.0, 1.9, -1.0), Vector3(0, -0.5, 0))
	var hm := std(Color("#0a1315"), 0.45, 0.7)
	torus_xy(1.9, 0.3, Vector3.ZERO, hm, hatch, 80)
	for i in range(40):
		var a := TAU * i / 40
		add(box(0.1, 0.75, 0.75), hm, Vector3(cos(a) * 1.9, sin(a) * 1.9, 0), Vector3(0, 0, a), Vector3.ONE, hatch)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.6
	disc.bottom_radius = 1.6
	disc.height = 0.01
	disc.radial_segments = 48
	var hatch_glow_mat := unlit(Color(1.0, 0.78, 0.48, 0.0))
	hatch_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	obj["hatch_glow"] = add(disc, hatch_glow_mat, Vector3(0, 0, -0.25), Vector3(PI / 2, 0, 0), Vector3.ONE, hatch)
	# leitor de crachá
	var reader := group(Vector3(1.62, 1.32, -0.75), Vector3(0, -0.6, 0))
	add(box(0.16, 0.24, 0.06), std(Color("#0b1112"), 0.4, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, reader)
	obj["reader"] = add(quad(0.11, 0.08), emissive(Color("#ff3030"), 2.0), Vector3(0, 0.04, 0.031), Vector3.ZERO, Vector3.ONE, reader)
