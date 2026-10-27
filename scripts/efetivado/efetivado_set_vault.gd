class_name EfetivadoSetVault
extends EfetivadoSet
## Planos 1-2: a antessala escura. Atrás dele, um anel enorme feito de gomos
## arredondados (como vértebras) com luzinhas vermelhas no alto; ao fundo,
## brilho ferrugem à esquerda e névoa azul-petróleo à direita.


func build() -> void:
	var paint := func(x: int, y: int) -> Color:
		var c := Color("#050708")
		c = _blob(c, x, y, 0.36, 0.42, 0.3, Color(0.47, 0.18, 0.12, 0.85))
		c = _blob(c, x, y, 0.7, 0.4, 0.32, Color(0.16, 0.33, 0.37, 0.7))
		c = _blob(c, x, y, 0.55, 0.75, 0.35, Color(0.1, 0.18, 0.2, 0.6))
		return c
	var tex := painted(256, 160, paint)
	var back := StandardMaterial3D.new()
	back.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	back.albedo_texture = tex
	back.disable_fog = true
	add(quad(9, 5.6), back, Vector3(0, 1.5, -3.2))

	# anel de gomos atrás dele
	var ring_mat := std(Color("#0c1a1c"), 0.55, 0.6)
	var ring := group(Vector3(0, 0.7, -1.0))
	torus_xy(1.2, 0.07, Vector3.ZERO, ring_mat, ring, 96)
	var seg := sphere(1.0, 14)
	for i in range(44):
		var a := TAU * i / 44
		add(seg, ring_mat, Vector3(cos(a) * 1.22, sin(a) * 1.22, 0.02), Vector3(0, 0, a), Vector3(0.2, 0.1, 0.19), ring)
	torus_xy(1.42, 0.03, Vector3(0, 0.7, -1.15), std(Color("#2b4d52"), 0.35, 0.8))
	torus_xy(1.62, 0.05, Vector3(0, 0.7, -1.3), std(Color("#0e1c1e"), 0.4, 0.7))
	# luzinhas vermelhas no topo do anel
	var red := emissive(Color("#ff3a24"), 2.5)
	for i in range(3):
		var a := PI * (0.38 + 0.12 * i)
		add(sphere(0.014, 8), red, Vector3(cos(a) * 1.42, 0.7 + sin(a) * 1.42, -0.98))
	obj["ring"] = ring
	fog_cloud(10, Vector3(-3, 0.3, -2.8), Vector3(3, 2.8, -1.4), Color("#2f4d52"), 0.12, Vector2(2, 4), 5, 0.08)


static func _blob(base: Color, x: int, y: int, cx: float, cy: float, r: float, c: Color) -> Color:
	var d := Vector2(x / 256.0 - cx, (y / 160.0 - cy) * 0.625).length() / r
	var k := clampf(1.0 - d, 0.0, 1.0) * c.a
	return base.lerp(Color(c.r, c.g, c.b), k * k)
