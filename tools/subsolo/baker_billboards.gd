extends SceneTree
## Renderiza os modelos 3D do elenco (ULTRAKILL e GTA SA, extraídos via REA) em tiras de quadros com fundo transparente, para a
## homenagem 2D: o gesto do GTA (IDLE_tired do ped.ifp) e a parada (IDLE_stance) viram tiras animadas; os modelos do ULTRAKILL
## (posados no Idle do próprio jogo) viram um quadro. Precisa de janela. Uso:
##   godot --path . --script res://tools/subsolo/baker_billboards.gd

const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")
const SAIDA := "res://assets/rea/subsolo_elenco3d/"
const LARGURA := 256
const ALTURA := 384
const FPS := 12.0
const GIRO := -28.0  # graus: o modelo olha um pouco para a direita da tela
## os peds do GTA (o .glb do ped) olham para -Z do glTF; viram meia-volta para encarar a câmera
const GIRO_GTA := 152.0


func _initialize() -> void:
	call_deferred("_run")


func _bones_aabb(sk: Skeleton3D, raiz: Node3D) -> AABB:
	var ab: AABB
	var primeiro := true
	for i in sk.get_bone_count():
		var p: Vector3 = raiz.global_transform.affine_inverse() * (sk.global_transform * sk.get_bone_global_pose(i).origin)
		if primeiro:
			ab = AABB(p, Vector3.ZERO)
			primeiro = false
		else:
			ab = ab.expand(p)
	return ab


func _malhas_aabb(n: Node, raiz: Node3D, acc: Array) -> void:
	if n is MeshInstance3D:
		var a: AABB = raiz.global_transform.affine_inverse() * (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
		acc[0] = a if acc[0] == null else (acc[0] as AABB).merge(a)
	for c in n.get_children():
		_malhas_aabb(c, raiz, acc)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAIDA))
	var catalogo := {}
	var cat_arq := ProjectSettings.globalize_path(SAIDA + "catalogo_billboards.json")
	if FileAccess.file_exists(cat_arq):
		var antigo = JSON.parse_string(FileAccess.get_file_as_string(cat_arq))
		if antigo is Dictionary:
			catalogo = antigo
	for p in Elenco.carregar():
		if String(p["formato"]) != "3d":
			continue
		var id := String(p["id"])
		var so := OS.get_environment("BAKE_IDS")
		if so != "" and not (id in so.split(",")):
			continue
		var cena := load(String(p["glb"])) as PackedScene
		var vp := SubViewport.new()
		vp.size = Vector2i(LARGURA, ALTURA)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var modelo := Node3D.new()
		modelo.rotation_degrees.y = GIRO_GTA if String(p["jogo"]) == "GTA San Andreas" else GIRO
		vp.add_child(modelo)
		var no: Node3D = cena.instantiate()
		modelo.add_child(no)
		var ap := no.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var luz := DirectionalLight3D.new()
		luz.rotation_degrees = Vector3(-35.0, 40.0, 0.0)
		vp.add_child(luz)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_CLEAR_COLOR
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
		vp.add_child(env)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		vp.add_child(cam)
		var tipos := {"idle": str(p.get("idle", "")), "gesto": str(p["gesto"].get("clipe", "") if p["gesto"].get("clipe", "") != null else "")}
		var entrada := {}
		var caixa: AABB
		var tem := false
		var faixas := {}
		var rot_base := GIRO_GTA if String(p["jogo"]) == "GTA San Andreas" else GIRO
		modelo.rotation_degrees.y = rot_base
		var esc_base := no.scale
		for tipo in tipos:
			var anim: String = tipos[tipo]
			var n := 1
			var dur := 0.0
			var proc_3d := false
			if ap != null and ap.has_animation(anim):
				dur = ap.get_animation(anim).length
				n = clampi(int(ceil(dur * FPS)), 1, 24)
			elif ap != null and tipo == "gesto":
				faixas[tipo] = faixas["idle"]
				continue
			else:
				# Modelos 3D com pose assada (ULTRAKILL): gera tira animada de respiração (idle, 12 quadros)
				# e reverência/saudação solene (gesto, 15 quadros) para não ficarem congelados em 1 quadro.
				proc_3d = true
				n = 15 if tipo == "gesto" else 12
				dur = float(n) / FPS
			var imgs: Array[Image] = []
			for k in n:
				if ap != null and ap.has_animation(anim):
					ap.play(anim)
					ap.seek(dur * float(k) / float(n), true)
					ap.pause()
				elif proc_3d:
					var u := float(k) / float(n)
					if tipo == "idle":
						var resp := sin(u * TAU) * 0.024
						no.scale = Vector3(esc_base.x * (1.0 - resp * 0.4), esc_base.y * (1.0 + resp), esc_base.z * (1.0 - resp * 0.4))
						modelo.rotation_degrees = Vector3(sin(u * TAU) * 1.6, rot_base + cos(u * TAU) * 2.2, 0.0)
					else:
						var arco := sin(u * PI)
						no.scale = Vector3(esc_base.x, esc_base.y * (1.0 - arco * 0.03), esc_base.z)
						modelo.rotation_degrees = Vector3(arco * 16.0, rot_base - arco * 8.0, 0.0)
				await process_frame
				await process_frame
				if not tem:
					var sk := no.find_child("Skeleton3D", true, false) as Skeleton3D
					var acc := [null]
					_malhas_aabb(no, modelo, acc)
					caixa = _bones_aabb(sk, modelo) if sk != null else (acc[0] as AABB)
					# a pose sem animação pode estar deitada: vale a maior dimensão como altura
					if sk != null and ap != null:
						var alt := maxf(caixa.size.y, 0.001)
						if caixa.size.x > alt * 1.3 or caixa.size.z > alt * 1.3:
							print("aviso: ", id, " caixa estranha ", caixa)
					tem = true
					var h := maxf(caixa.size.y * 1.18, 0.5)
					cam.size = h
					var cen: Vector3 = modelo.transform * (caixa.position + caixa.size * 0.5)
					cam.position = cen + Vector3(0.0, 0.0, 6.0)
					cam.look_at(cen)
					await process_frame
					await process_frame
				imgs.append(vp.get_texture().get_image())
			var tira := Image.create(LARGURA * imgs.size(), ALTURA, false, Image.FORMAT_RGBA8)
			for k in imgs.size():
				tira.blit_rect(imgs[k], Rect2i(0, 0, LARGURA, ALTURA), Vector2i(k * LARGURA, 0))
			var arq := "%s/%s_strip.png" % [id, tipo]
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAIDA + id))
			tira.save_png(ProjectSettings.globalize_path(SAIDA + arq))
			faixas[tipo] = {"arquivo": arq, "frames": imgs.size(), "fps": FPS if dur > 0.0 else 1.0, "w": LARGURA, "h": ALTURA}
		entrada = {"arquivos": faixas, "altura_modelo_m": snappedf(caixa.size.y, 0.01)}
		catalogo[id] = entrada
		print("baked ", id, " ", faixas["idle"]["frames"], "+", faixas["gesto"]["frames"], " altura ", caixa.size.y)
		vp.queue_free()
	var f := FileAccess.open(ProjectSettings.globalize_path(SAIDA + "catalogo_billboards.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(catalogo, " ", true) + "\n")
	f.close()
	var prov_arq := ProjectSettings.globalize_path(SAIDA + "REA_PROVENIENCIA.json")
	if FileAccess.file_exists(prov_arq):
		var prov = JSON.parse_string(FileAccess.get_file_as_string(prov_arq))
		if prov is Dictionary and prov.has("arquivos"):
			var arqs: Dictionary = prov["arquivos"]
			for rel in arqs.keys():
				var p_abs := ProjectSettings.globalize_path(SAIDA + String(rel))
				if FileAccess.file_exists(p_abs):
					arqs[rel] = FileAccess.get_sha256(p_abs)
			var fp := FileAccess.open(prov_arq, FileAccess.WRITE)
			fp.store_string(JSON.stringify(prov, " ", true) + "\n")
			fp.close()
	quit(0)
