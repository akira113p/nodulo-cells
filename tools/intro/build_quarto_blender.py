"""Monta no Blender o quarto da abertura e os objetos de cena e exporta em GLB para o Godot.

Recria o espaço da cena de referência (um quarto de apartamento antigo à noite: porta creme
almofadada com vidro fosco duplo e dobradiça à direita, abrindo para dentro; corredor com
lustre e janela gradeada; cômoda de mogno à esquerda com caixas em cima; cama com cobertor
xadrez em primeiro plano) com geometria e texturas próprias (tools/intro/make_intro_textures.py).
O cobertor cai sobre o colchão por simulação de pano.

As medidas estão no sistema do Godot (Y para cima, a parede da porta em z = 0 e o quarto em
+z); G() converte para o Blender (Z para cima). Luzes, câmera e animação ficam no Godot
(scripts/intro/intro_quarto.gd).

Uso: blender --background --factory-startup --python tools/intro/build_quarto_blender.py
Saída: assets/models/intro/quarto.glb e assets/models/intro/objetos.glb
"""
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
TEX = ROOT / "assets" / "textures" / "intro"
OUT = ROOT / "assets" / "models" / "intro"


def G(x, y, z):
	"""Godot (x, y, z) -> Blender."""
	return Vector((x, -z, y))


# --- materiais --------------------------------------------------------------------------

_images = {}


def image(name, non_color=False):
	if name not in _images:
		img = bpy.data.images.load(str(TEX / name))
		if non_color:
			img.colorspace_settings.name = "Non-Color"
		_images[name] = img
	return _images[name]


def material(name, color=(0.8, 0.8, 0.8), tex=None, normal=None, rough=0.6, metal=0.0, emission=None,
		emission_tex=None, strength=1.0, alpha=1.0, normal_strength=1.0, coat=0.0):
	m = bpy.data.materials.new(name)
	m.use_nodes = True
	nt = m.node_tree
	bsdf = nt.nodes.get("Principled BSDF")
	bsdf.inputs["Base Color"].default_value = (*color, 1.0)
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Metallic"].default_value = metal
	if "Coat Weight" in bsdf.inputs and coat > 0:
		bsdf.inputs["Coat Weight"].default_value = coat
	if tex:
		node = nt.nodes.new("ShaderNodeTexImage")
		node.image = image(tex)
		nt.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
	if normal:
		node = nt.nodes.new("ShaderNodeTexImage")
		node.image = image(normal, True)
		nm = nt.nodes.new("ShaderNodeNormalMap")
		nm.inputs["Strength"].default_value = normal_strength
		nt.links.new(node.outputs["Color"], nm.inputs["Color"])
		nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
	if emission is not None:
		bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
		bsdf.inputs["Emission Strength"].default_value = strength
		if emission_tex:
			node = nt.nodes.new("ShaderNodeTexImage")
			node.image = image(emission_tex)
			nt.links.new(node.outputs["Color"], bsdf.inputs["Emission Color"])
	if alpha < 1.0:
		bsdf.inputs["Alpha"].default_value = alpha
		m.blend_method = "BLEND" if hasattr(m, "blend_method") else None
	return m


# --- geometria ----------------------------------------------------------------------------

_coll = None


def link(obj):
	_coll.objects.link(obj)
	return obj


def box(name, x0, x1, y0, y1, z0, z1, mat, bevel=0.0, seg=2, uv=1.0):
	"""Caixa alinhada aos eixos (coordenadas do Godot), com UV em escala de mundo."""
	me = bpy.data.meshes.new(name)
	bm = bmesh.new()
	bmesh.ops.create_cube(bm, size=1.0)
	lo = G(x0, y0, z1)
	hi = G(x1, y1, z0)
	cmin = Vector((min(lo.x, hi.x), min(lo.y, hi.y), min(lo.z, hi.z)))
	cmax = Vector((max(lo.x, hi.x), max(lo.y, hi.y), max(lo.z, hi.z)))
	for v in bm.verts:
		v.co = Vector((cmin.x if v.co.x < 0 else cmax.x, cmin.y if v.co.y < 0 else cmax.y, cmin.z if v.co.z < 0 else cmax.z))
	box_uv(bm, uv)
	bm.to_mesh(me)
	bm.free()
	obj = link(bpy.data.objects.new(name, me))
	obj.data.materials.append(mat)
	if bevel > 0:
		md = obj.modifiers.new("Bevel", "BEVEL")
		md.width = bevel
		md.segments = seg
		md.limit_method = "ANGLE"
		md.harden_normals = False
	return obj


def box_uv(bm, scale):
	"""UV por projeção de caixa: cada face usa os dois eixos do plano dela (em metros/scale)."""
	uv = bm.loops.layers.uv.verify()
	for f in bm.faces:
		n = f.normal
		ax = max(range(3), key=lambda i: abs(n[i]))
		for lp in f.loops:
			c = lp.vert.co
			if ax == 0:
				u, v = c.y, c.z
			elif ax == 1:
				u, v = c.x, c.z
			else:
				u, v = c.x, c.y
			lp[uv].uv = (u / scale, v / scale)


def frame_rect(name, x0, x1, y0, y1, z, mat, w=0.035, d=0.02):
	"""Moldura retangular saliente na parede (z = face da parede, para +z)."""
	parts = [
		box(name + "_b", x0, x1, y0, y0 + w, z, z + d, mat, 0.006, 2),
		box(name + "_t", x0, x1, y1 - w, y1, z, z + d, mat, 0.006, 2),
		box(name + "_l", x0, x0 + w, y0 + w, y1 - w, z, z + d, mat, 0.006, 2),
		box(name + "_r", x1 - w, x1, y0 + w, y1 - w, z, z + d, mat, 0.006, 2),
	]
	return parts


def cyl(name, center, radius, height, mat, axis="y", verts=24, cap=True):
	bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=height, end_fill_type="NGON" if cap else "NOTHING")
	obj = bpy.context.active_object
	obj.name = name
	if axis == "y":
		obj.rotation_euler = (0, 0, 0)
	elif axis == "x":
		obj.rotation_euler = (0, math.pi / 2, 0)
	else:
		obj.rotation_euler = (math.pi / 2, 0, 0)
	obj.location = G(*center)
	obj.data.materials.append(mat)
	_move(obj)
	return obj


def sphere(name, center, scale, mat, segs=24, rings=12):
	bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=1.0)
	obj = bpy.context.active_object
	obj.name = name
	obj.location = G(*center)
	obj.scale = (scale[0], scale[2], scale[1])
	obj.data.materials.append(mat)
	bpy.ops.object.shade_smooth()
	_move(obj)
	return obj


def _move(obj):
	for c in list(obj.users_collection):
		c.objects.unlink(obj)
	_coll.objects.link(obj)


def parent_keep(child, parent):
	mw = child.matrix_world.copy()
	child.parent = parent
	child.matrix_world = mw


def empty(name, at):
	e = link(bpy.data.objects.new(name, None))
	e.location = G(*at)
	return e


def smooth(obj, level=1):
	md = obj.modifiers.new("Sub", "SUBSURF")
	md.levels = level
	md.render_levels = level
	for p in obj.data.polygons:
		p.use_smooth = True
	return obj


# --- o quarto -----------------------------------------------------------------------------

M = {}


def materials():
	M["parede"] = material("Parede", (1, 1, 1), "parede.png", "parede_n.png", rough=0.92, normal_strength=0.6)
	M["moldura"] = material("Moldura", (0.93, 0.89, 0.8), "porta.png", None, rough=0.55)
	M["piso"] = material("Piso", (1, 1, 1), "piso.png", "piso_n.png", rough=0.45, normal_strength=0.8, coat=0.25)
	M["madeira"] = material("Mogno", (1, 1, 1), "madeira.png", "madeira_n.png", rough=0.38, normal_strength=0.5, coat=0.35)
	M["porta"] = material("Porta", (1, 1, 1), "porta.png", "porta_n.png", rough=0.42, normal_strength=0.6)
	M["latao"] = material("Latao", (0.78, 0.56, 0.24), rough=0.28, metal=1.0)
	M["ferro"] = material("Ferro", (0.05, 0.05, 0.05), rough=0.55, metal=0.8)
	M["vidro"] = material("VidroFosco", (0.85, 0.85, 0.82), "vidro_fosco.png", None, rough=0.35,
		emission=(1.0, 0.93, 0.8), emission_tex="vidro_fosco.png", strength=3.0)
	M["corredor"] = material("PapelCorredor", (1, 1, 1), "corredor.png", None, rough=0.85)
	M["ceu"] = material("CeuCorredor", (0.9, 0.95, 1.0), emission=(0.82, 0.88, 1.0), strength=2.4)
	M["cidade"] = material("Cidade", (0.05, 0.05, 0.08), "cidade.png", None, rough=1.0, emission=(1, 1, 1), emission_tex="cidade.png", strength=1.4)
	M["xadrez"] = material("Cobertor", (1, 1, 1), "xadrez.png", "xadrez_n.png", rough=0.95, normal_strength=0.7)
	M["tecido"] = material("Lencol", (0.86, 0.85, 0.82), rough=0.95)
	M["lampada"] = material("LuzTeto", (0.95, 0.9, 0.82), rough=0.25, emission=(1.0, 0.82, 0.55), strength=0.0)
	M["bulbo"] = material("Lampadinha", (1.0, 0.9, 0.7), rough=0.3, emission=(1.0, 0.78, 0.45), strength=6.0)
	M["cristal"] = material("Cristal", (0.95, 0.95, 1.0), rough=0.05, metal=0.3)
	M["branco"] = material("PlasticoBranco", (0.9, 0.89, 0.86), rough=0.4)
	M["vermelho"] = material("CaixaVermelha", (0.62, 0.08, 0.06), rough=0.55)
	M["laranja"] = material("CaixaLaranja", (0.86, 0.38, 0.08), rough=0.55)
	M["creme"] = material("Abajur", (0.92, 0.86, 0.7), rough=0.9, emission=(1.0, 0.8, 0.5), strength=0.0)
	M["escuro"] = material("MadeiraEscura", (0.06, 0.04, 0.03), rough=0.6)
	M["vidro_janela"] = material("VidroJanela", (0.2, 0.25, 0.3), rough=0.05, metal=0.1)
	M["cortina"] = material("Cortina", (0.55, 0.5, 0.42), rough=0.95)
	M["foto"] = material("Foto", (0.35, 0.42, 0.5), rough=0.3)


# medidas tiradas do vídeo (câmera calibrada em tools/intro/mocap/retarget.py: 395,7 px/m no plano
# da porta, horizonte a 0,69 m): folha 0,81 x 1,95 m, dobradiça à direita da imagem
DX0, DX1, DH = -0.405, 0.405, 1.95
W0, W1, ZF, H = -2.5, 2.5, 6.3, 2.75


def walls():
	box("Piso", W0, W1, -0.05, 0.0, 0.0, ZF, M["piso"], uv=2.0)
	box("Teto", W0, W1, H, H + 0.1, 0.0, ZF, M["parede"], uv=1.5)
	box("ParedePorta_E", W0, DX0, 0.0, H, -0.15, 0.0, M["parede"], uv=1.5)
	box("ParedePorta_D", DX1, W1, 0.0, H, -0.15, 0.0, M["parede"], uv=1.5)
	box("ParedePorta_T", DX0, DX1, DH + 0.01, H, -0.15, 0.0, M["parede"], uv=1.5)
	box("ParedeEsq", W0 - 0.15, W0, 0.0, H, 0.0, ZF, M["parede"], uv=1.5)
	box("ParedeDir", W1, W1 + 0.15, 0.0, H, 0.0, ZF, M["parede"], uv=1.5)
	box("ParedeFrente", W0, W1, 0.0, H, ZF, ZF + 0.15, M["parede"], uv=1.5)
	for nm, x in (("Rodape_E", (W0, DX0 - 0.09)), ("Rodape_D", (DX1 + 0.09, W1))):
		box(nm, x[0], x[1], 0.0, 0.14, 0.0, 0.022, M["moldura"], 0.004)
	box("Sanca_Fundo", W0, W1, H - 0.1, H, 0.0, 0.06, M["moldura"], 0.02, 3)
	# filete vermelho-escuro na altura do interruptor (1,31 m) e as almofadas do lambri
	box("Filete_E", W0, DX0 - 0.09, 1.30, 1.32, 0.0, 0.012, M["vermelho"], 0.003)
	box("Filete_D", DX1 + 0.09, W1, 1.30, 1.32, 0.0, 0.012, M["vermelho"], 0.003)
	for i, (x0, x1) in enumerate(((-2.35, -1.6), (-1.48, -0.62), (0.62, 1.15), (2.0, 2.38))):
		frame_rect("Almofada_baixo%d" % i, x0, x1, 0.22, 1.18, 0.0, M["moldura"])
		frame_rect("Almofada_cima%d" % i, x0, x1, 1.45, 2.45, 0.0, M["moldura"])
	frame_rect("Almofada_porta", -0.42, 0.42, 2.14, 2.42, 0.0, M["moldura"], 0.025)
	# guarnição larga (0,085 m) com o capitel em cima
	box("Batente_E", DX0 - 0.085, DX0, 0.0, DH + 0.1, 0.0, 0.028, M["moldura"], 0.008, 2)
	box("Batente_D", DX1, DX1 + 0.085, 0.0, DH + 0.1, 0.0, 0.028, M["moldura"], 0.008, 2)
	box("Batente_T", DX0 - 0.085, DX1 + 0.085, DH, DH + 0.1, 0.0, 0.028, M["moldura"], 0.008, 2)
	box("Cornija", DX0 - 0.11, DX1 + 0.11, DH + 0.1, DH + 0.135, -0.01, 0.05, M["moldura"], 0.01, 2)
	box("Vao_E", DX0, DX0 + 0.025, 0.0, DH, -0.15, 0.0, M["moldura"])
	box("Vao_D", DX1 - 0.025, DX1, 0.0, DH, -0.15, 0.0, M["moldura"])
	box("Vao_T", DX0, DX1, DH - 0.025, DH + 0.01, -0.15, 0.0, M["moldura"])
	box("Soleira", DX0, DX1, 0.0, 0.012, -0.15, 0.02, M["madeira"], 0.004)
	# interruptor (onde a mão dele bate aos 2,4 s) e a tomada embaixo
	box("Interruptor", -0.609, -0.539, 1.26, 1.38, 0.0, 0.008, M["branco"], 0.003)
	box("Interruptor_tecla", -0.586, -0.562, 1.3, 1.34, 0.008, 0.016, M["branco"], 0.002)
	box("Tomada", -0.607, -0.541, 1.11, 1.21, 0.0, 0.008, M["branco"], 0.003)


def door():
	hinge = empty("Porta", (DX1 - 0.005, 0.0, -0.03))
	X0, X1 = DX0 + 0.004, DX1 - 0.004
	Z0, Z1 = -0.075, -0.03
	GY0, GY1 = 0.925, 1.506
	PX = ((-0.253, -0.068), (0.068, 0.253))
	parts = [
		box("Porta_baixo", X0, X1, 0.004, GY0, Z0, Z1, M["porta"], 0.004),
		box("Porta_cima", X0, X1, GY1, DH - 0.004, Z0, Z1, M["porta"], 0.004),
		box("Porta_esq", X0, PX[0][0], GY0, GY1, Z0, Z1, M["porta"], 0.004),
		box("Porta_mainel", PX[0][1], PX[1][0], GY0, GY1, Z0, Z1, M["porta"], 0.004),
		box("Porta_dir", PX[1][1], X1, GY0, GY1, Z0, Z1, M["porta"], 0.004),
	]
	glass = [box("VidroPorta_%d" % k, px[0], px[1], GY0, GY1, -0.056, -0.049, M["vidro"]) for k, px in enumerate(PX)]
	for side, z in (("q", Z1), ("c", Z0 - 0.016)):
		for k, px in enumerate(PX):
			parts += frame_rect("PortaFriso_vidro%d_%s" % (k, side), px[0] - 0.03, px[1] + 0.03, GY0 - 0.03, GY1 + 0.03, z, M["porta"], 0.025, 0.014)
		parts += frame_rect("PortaFriso_alto_" + side, -0.253, 0.265, 1.66, 1.81, z, M["porta"], 0.022, 0.012)
		parts += frame_rect("PortaFriso_baixo1_" + side, X0 + 0.11, X1 - 0.11, 0.48, 0.8, z, M["porta"], 0.025, 0.013)
		parts += frame_rect("PortaFriso_baixo2_" + side, X0 + 0.11, X1 - 0.11, 0.1, 0.42, z, M["porta"], 0.025, 0.013)
	# ornamento entalhado no painel de cima
	parts.append(box("Ornamento", -0.2, -0.15, 1.71, 1.75, Z1, Z1 + 0.008, M["escuro"], 0.004))
	# fechaduras de prédio antigo (corrente, trava, maçaneta) e o olho mágico
	for side, z, sgn in (("q", Z1, 1.0), ("c", Z0, -1.0)):
		parts.append(box("Espelho_" + side, -0.37, -0.315, 0.74, 0.93, z, z + sgn * 0.006, M["latao"], 0.004))
		parts.append(sphere("Macaneta_" + side, (-0.341, 0.83, z + sgn * 0.055), (0.028, 0.028, 0.028), M["latao"]))
		parts.append(cyl("Haste_" + side, (-0.341, 0.83, z + sgn * 0.028), 0.009, 0.05, M["latao"], axis="z", verts=12))
	parts.append(box("Trava_caixa", -0.4, -0.335, 1.19, 1.27, Z1, Z1 + 0.025, M["latao"], 0.004))
	parts.append(cyl("Trava_botao", (-0.366, 1.36, Z1 + 0.012), 0.016, 0.022, M["latao"], axis="z", verts=16))
	parts.append(cyl("OlhoMagico", (0.0, 1.40, Z1 + 0.006), 0.011, 0.014, M["ferro"], axis="z", verts=16))
	for y in (0.25, 1.0, 1.72):
		parts.append(cyl("Dobradica_%d" % int(y * 100), (DX1 - 0.003, y, -0.03), 0.009, 0.1, M["latao"], verts=12))
	for p in parts + glass:
		parent_keep(p, hinge)


def hallway():
	X0, X1, Z0, Z1 = -1.6, 1.6, -1.7, -0.15
	box("Corredor_piso", X0, X1, -0.05, 0.0, Z0, Z1, M["piso"], uv=2.0)
	box("Corredor_teto", X0, X1, H, H + 0.1, Z0, Z1, M["parede"])
	box("Corredor_esq", X0 - 0.1, X0, 0.0, H, Z0, Z1, M["corredor"], uv=1.2)
	box("Corredor_dir", X1, X1 + 0.1, 0.0, H, Z0, Z1, M["corredor"], uv=1.2)
	WX0, WX1, WY0, WY1 = -0.35, 0.45, 0.78, 2.25
	box("CorredorFundo_E", X0, WX0, 0.0, H, Z0 - 0.1, Z0, M["corredor"], uv=1.2)
	box("CorredorFundo_D", WX1, X1, 0.0, H, Z0 - 0.1, Z0, M["corredor"], uv=1.2)
	box("CorredorFundo_B", WX0, WX1, 0.0, WY0, Z0 - 0.1, Z0, M["corredor"], uv=1.2)
	box("CorredorFundo_T", WX0, WX1, WY1, H, Z0 - 0.1, Z0, M["corredor"], uv=1.2)
	box("Corredor_ceu", WX0 - 0.3, WX1 + 0.3, WY0 - 0.3, WY1 + 0.3, Z0 - 0.6, Z0 - 0.58, M["ceu"])
	for nm, a in (("Esq_b", (WX0, WX1, WY0, WY0 + 0.05)), ("Esq_t", (WX0, WX1, WY1 - 0.05, WY1)),
			("Esq_l", (WX0, WX0 + 0.05, WY0, WY1)), ("Esq_r", (WX1 - 0.05, WX1, WY0, WY1))):
		box("Janela" + nm, a[0], a[1], a[2], a[3], Z0 - 0.06, Z0, M["escuro"])
	# cortina fina clara na janela do corredor
	box("CortinaCorredor", 0.02, 0.4, WY0 + 0.05, WY1 - 0.05, Z0 + 0.02, Z0 + 0.03, M["branco"])
	# guarda-corpo de ferro com volutas (aparece atrás das pernas dele com a porta aberta)
	RZ = -1.05
	box("Guarda_topo", -0.9, 0.9, 0.8, 0.83, RZ - 0.015, RZ + 0.015, M["ferro"])
	box("Guarda_base", -0.9, 0.9, 0.42, 0.44, RZ - 0.01, RZ + 0.01, M["ferro"])
	for i in range(12):
		x = -0.85 + i * 0.155
		box("Guarda_%d" % i, x - 0.006, x + 0.006, 0.44, 0.8, RZ - 0.006, RZ + 0.006, M["ferro"])
		bpy.ops.mesh.primitive_torus_add(major_radius=0.05, minor_radius=0.006, major_segments=16, minor_segments=6)
		t = bpy.context.active_object
		t.name = "Voluta_%d" % i
		t.rotation_euler = (math.pi / 2, 0, 0)
		t.location = G(x + 0.077, 0.62, RZ)
		t.data.materials.append(M["ferro"])
		_move(t)
	# lustre de cinco braços
	CX, CY, CZ = 0.0, 1.85, -0.85
	cyl("Lustre_haste", (CX, (H + CY) / 2, CZ), 0.008, H - CY, M["latao"], verts=10)
	sphere("Lustre_corpo", (CX, CY, CZ), (0.05, 0.07, 0.05), M["latao"])
	for i in range(5):
		a = i / 5 * math.tau
		px, pz = CX + math.cos(a) * 0.16, CZ + math.sin(a) * 0.16
		cyl("Lustre_braco_%d" % i, ((CX + px) / 2, CY - 0.02, (CZ + pz) / 2), 0.006, 0.16, M["latao"], axis="x", verts=8).rotation_euler.z = -a
		cyl("Lustre_vela_%d" % i, (px, CY + 0.03, pz), 0.012, 0.06, M["branco"], verts=10)
		sphere("Lustre_bulbo_%d" % i, (px, CY + 0.08, pz), (0.016, 0.026, 0.016), M["bulbo"], 12, 8)


def dresser():
	# cômoda colada no batente esquerdo, tampo a 0,81 m (a borda da frente em v=652 no vídeo)
	X0, X1, Z0, Z1 = -1.45, -0.42, 0.02, 0.47
	box("Comoda_corpo", X0, X1, 0.07, 0.77, Z0, Z1, M["madeira"], 0.008, 2, uv=0.8)
	box("Comoda_tampo", X0 - 0.02, X1 + 0.01, 0.77, 0.81, Z0 - 0.01, Z1 + 0.025, M["madeira"], 0.012, 3, uv=0.8)
	for i, (x, z) in enumerate(((X0 + 0.03, Z0 + 0.03), (X1 - 0.07, Z0 + 0.03), (X0 + 0.03, Z1 - 0.07), (X1 - 0.07, Z1 - 0.07))):
		box("Comoda_pe%d" % i, x, x + 0.04, 0.0, 0.07, z, z + 0.04, M["madeira"], 0.006)
	for i, (y0, y1) in enumerate(((0.1, 0.3), (0.32, 0.52), (0.54, 0.75))):
		box("Gaveta_%d" % i, X0 + 0.03, X1 - 0.03, y0, y1, Z1, Z1 + 0.018, M["madeira"], 0.01, 3, uv=0.8)
		for k, x in enumerate((X0 + 0.25, X1 - 0.25)):
			cyl("Puxador_%d_%d" % (i, k), (x, (y0 + y1) / 2, Z1 + 0.03), 0.012, 0.025, M["latao"], axis="z", verts=12)
	# em cima, na ponta perto da porta: caixas de cereal, pote, sacola (vermelho/branco/laranja)
	box("Caixa_vermelha", -0.66, -0.5, 0.81, 1.08, 0.12, 0.2, M["vermelho"], 0.004)
	box("Caixa_laranja", -0.82, -0.68, 0.81, 1.02, 0.1, 0.19, M["laranja"], 0.004)
	box("Caixa_branca", -0.56, -0.44, 0.81, 0.93, 0.26, 0.38, M["branco"], 0.004)
	cyl("Pote_a", (-0.95, 0.89, 0.2), 0.035, 0.16, M["branco"], verts=16)
	cyl("Pote_b", (-1.04, 0.86, 0.26), 0.028, 0.1, M["laranja"], verts=16)
	box("Livros", -1.4, -1.15, 0.81, 0.87, 0.14, 0.36, M["escuro"], 0.004)
	box("Porta_retrato", -1.35, -1.22, 0.87, 1.03, 0.2, 0.22, M["latao"], 0.003)
	box("Porta_retrato_foto", -1.335, -1.235, 0.885, 1.015, 0.22, 0.222, M["foto"])


def bed():
	# no comprido, apontando para a porta: pé em z=1,98 (onde ele senta), cabeceira em 3,93;
	# tampo do colchão a 0,57 m (a câmera fica só 12 cm acima)
	X0, X1, Z0, Z1 = -0.15, 1.25, 1.98, 3.93
	for nm, a in (("Cama_lado_e", (X0, X0 + 0.05, 0.14, 0.34, Z0, Z1)), ("Cama_lado_d", (X1 - 0.05, X1, 0.14, 0.34, Z0, Z1)),
			("Cama_pe", (X0, X1, 0.14, 0.38, Z0, Z0 + 0.05)), ("Cama_cabeceira", (X0, X1, 0.14, 0.36, Z1 - 0.06, Z1))):
		box(nm, a[0], a[1], a[2], a[3], a[4], a[5], M["madeira"], 0.012, 3, uv=0.8)
	for i, (x, z) in enumerate(((X0, Z0), (X1 - 0.06, Z0), (X0, Z1 - 0.06), (X1 - 0.06, Z1 - 0.06))):
		box("Cama_perna%d" % i, x, x + 0.06, 0.0, 0.16, z, z + 0.06, M["madeira"], 0.01, 2)
	box("Colchao", X0 + 0.04, X1 - 0.04, 0.33, 0.555, Z0 + 0.04, Z1 - 0.06, M["tecido"], 0.05, 4)
	# cobertor xadrez: liso em cima, dobra arredondada e cai pelo pé e pelos lados com pregas
	mx0, mx1, mz0, mz1, top = X0 + 0.04, X1 - 0.04, Z0 + 0.04, Z1 - 0.06, 0.57
	hang_side, hang_foot, rad = 0.3, 0.32, 0.05
	sx0, sx1 = mx0 - (hang_side + rad * 1.6), mx1 + (hang_side + rad * 1.6)
	sz0, sz1 = mz0 - (hang_foot + rad * 1.6), mz1 + (hang_foot + rad * 1.6)
	nx, nz = 64, 96
	me = bpy.data.meshes.new("Cobertor")
	bm = bmesh.new()
	uvl = bm.loops.layers.uv.verify()
	rows = []
	for j in range(nz + 1):
		row = []
		for i in range(nx + 1):
			gx = sx0 + (sx1 - sx0) * i / nx
			gz = sz0 + (sz1 - sz0) * j / nz
			cx = min(max(gx, mx0), mx1)
			cz = min(max(gz, mz0), mz1)
			ox, oz = gx - cx, gz - cz
			o = math.hypot(ox, oz)
			wr = 0.008 * math.sin(gx * 11.0 + math.sin(gz * 6.0)) * math.sin(gz * 8.0 + 1.3)
			if o < 1e-6:
				p = (gx, top + 0.012 + wr, gz)
			else:
				dx, dz = ox / o, oz / o
				a = min(o / rad, math.pi / 2)
				arc = rad * math.pi / 2
				down = max(0.0, o - arc)
				along = gz if abs(dx) > abs(dz) else gx
				fold = 0.022 * math.sin(along * 21.0 + 0.7) * min(1.0, down / 0.12) + 0.008 * math.sin(along * 47.0)
				out = rad * math.sin(a) + fold
				p = (cx + dx * out, top + 0.012 - rad * (1.0 - math.cos(a)) - down, cz + dz * out)
			row.append(bm.verts.new(G(*p)))
		rows.append(row)
	for j in range(nz):
		for i in range(nx):
			f = bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
			for lp, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
				lp[uvl].uv = (a / nx * 2.0, b / nz * 2.8)
	bm.to_mesh(me)
	bm.free()
	blanket = link(bpy.data.objects.new("Cobertor", me))
	blanket.data.materials.append(M["xadrez"])
	for poly in blanket.data.polygons:
		poly.use_smooth = True
	blanket.modifiers.new("Espessura", "SOLIDIFY").thickness = 0.01


def window_and_room_extras():
	# janela na parede da porta, à direita (luz azulada da rua), aquecedor embaixo
	JX0, JX1, JY0, JY1 = 1.3, 2.15, 0.95, 2.2
	for nm, a in (("JanDir_b", (JX0 - 0.06, JX1 + 0.06, JY0 - 0.06, JY0)), ("JanDir_t", (JX0 - 0.06, JX1 + 0.06, JY1, JY1 + 0.06)),
			("JanDir_l", (JX0 - 0.06, JX0, JY0, JY1)), ("JanDir_r", (JX1, JX1 + 0.06, JY0, JY1)),
			("JanDir_m", ((JX0 + JX1) / 2 - 0.02, (JX0 + JX1) / 2 + 0.02, JY0, JY1)), ("JanDir_h", (JX0, JX1, 1.6, 1.64))):
		box(nm, a[0], a[1], a[2], a[3], 0.0, 0.05, M["moldura"], 0.006)
	box("JanDir_vidro", JX0, JX1, JY0, JY1, -0.04, -0.035, M["vidro_janela"])
	box("Cidade", JX0 - 1.4, JX1 + 1.4, JY0 - 0.9, JY1 + 0.9, -1.6, -1.58, M["cidade"], uv=4.0)
	box("ParedeJanela_fundo", JX0 - 0.1, JX1 + 0.1, 0.0, JY0, -0.15, -0.04, M["parede"])
	for i in range(12):
		x = JX0 + 0.05 + i * (JX1 - JX0 - 0.1) / 11
		box("Aquecedor_%d" % i, x - 0.022, x + 0.022, 0.16, 0.74, 0.05, 0.15, M["moldura"], 0.012, 3)
	box("Aquecedor_base", JX0, JX1, 0.12, 0.16, 0.05, 0.15, M["moldura"], 0.006)
	# luminária de teto à esquerda e na frente da porta (a sombra dele cai na porta, à direita)
	cyl("Luminaria_base", (-0.9, 2.735, 1.5), 0.12, 0.03, M["latao"], verts=24)
	bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.17)
	dome = bpy.context.active_object
	dome.name = "Luminaria_cupula"
	bm = bmesh.new()
	bm.from_mesh(dome.data)
	bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z > 0.01], context="VERTS")
	bm.to_mesh(dome.data)
	bm.free()
	dome.scale = (1.0, 1.0, 0.55)
	dome.location = G(-0.9, 2.72, 1.5)
	dome.data.materials.append(M["lampada"])
	bpy.ops.object.shade_smooth()
	_move(dome)
	# estante escura na parede da câmera (fundo desfocado do close)
	box("Estante", -0.6, 1.4, 0.0, 2.2, ZF - 0.4, ZF, M["madeira"], 0.01, 2, uv=0.8)
	for k in range(5):
		box("Estante_prat%d" % k, -0.58, 1.38, 0.3 + k * 0.42, 0.33 + k * 0.42, ZF - 0.42, ZF - 0.39, M["escuro"])
	for k in range(14):
		x = -0.5 + k * 0.13
		box("Livro_%d" % k, x, x + 0.07, 0.33 + (k % 4) * 0.42, 0.6 + (k % 4) * 0.42, ZF - 0.36, ZF - 0.1,
			M["vermelho"] if k % 3 == 0 else M["escuro"], 0.003)
	box("Cabideiro", -2.2, -2.15, 0.0, 1.75, 0.5, 0.55, M["escuro"], 0.01)


# --- objetos de cena (outro GLB) -------------------------------------------------------------

def props():
	red = material("CapaceteVermelho", (0.72, 0.05, 0.04), rough=0.22, coat=0.8)
	black = material("BorrachaPreta", (0.03, 0.03, 0.03), rough=0.7)
	white = material("FaixaBranca", (0.9, 0.9, 0.88), rough=0.3)
	grey = material("ColeteSolto", (1, 1, 1), "colete.png", "colete_n.png", rough=0.45, normal_strength=1.0)
	bag = material("Mochila", (1, 1, 1), "mochila.png", "mochila_n.png", rough=0.7)
	steel = material("Aco", (0.7, 0.7, 0.72), rough=0.3, metal=1.0)
	# capacete: casca vermelha com faixa branca, aba e jugular
	root = empty("Capacete", (0, 0, 0))
	bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=1.0)
	shell = bpy.context.active_object
	shell.name = "Capacete_casco"
	bm = bmesh.new()
	bm.from_mesh(shell.data)
	bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.15], context="VERTS")
	bm.to_mesh(shell.data)
	bm.free()
	shell.scale = (0.125, 0.15, 0.135)
	shell.location = G(0, 0.03, 0)
	shell.data.materials.append(red)
	shell.modifiers.new("Esp", "SOLIDIFY").thickness = 0.12
	bpy.ops.object.shade_smooth()
	_move(shell)
	parent_keep(shell, root)
	band = box("Capacete_faixa", -0.012, 0.012, 0.03, 0.17, -0.155, 0.155, white, 0.01, 3)
	band.modifiers.new("Sub", "SUBSURF").levels = 2
	parent_keep(band, root)
	brim = box("Capacete_aba", -0.08, 0.08, 0.02, 0.035, 0.13, 0.19, black, 0.01, 2)
	parent_keep(brim, root)
	# mochila: corpo arredondado, bolso, alça de mão e alças de ombro (vestida; origem nas costas)
	mroot = empty("Mochila", (0, 0, 0))
	body = box("Mochila_corpo", -0.15, 0.15, -0.21, 0.21, -0.16, 0.0, bag, 0.05, 4, uv=0.3)
	pocket = box("Mochila_bolso", -0.11, 0.11, -0.19, 0.0, -0.2, -0.13, bag, 0.035, 3, uv=0.3)
	zip_ = box("Mochila_ziper", -0.12, 0.12, 0.155, 0.165, -0.165, -0.15, black)
	handle = box("Mochila_alca_mao", -0.04, 0.04, 0.2, 0.235, -0.07, -0.05, black, 0.01, 2)
	for p in (body, pocket, zip_, handle):
		parent_keep(p, mroot)
	for side in (-1, 1):
		x = side * 0.09
		pts = [(x, 0.2, -0.01), (x, 0.26, 0.06), (x, 0.2, 0.16), (x, 0.0, 0.17), (x, -0.18, 0.1), (x, -0.2, 0.0)]
		cu = bpy.data.curves.new("Alca_%d" % side, "CURVE")
		cu.dimensions = "3D"
		cu.bevel_depth = 0.012
		cu.bevel_resolution = 2
		sp = cu.splines.new("BEZIER")
		sp.bezier_points.add(len(pts) - 1)
		for bp, p in zip(sp.bezier_points, pts):
			bp.co = G(*p)
			bp.handle_left_type = bp.handle_right_type = "AUTO"
		o = link(bpy.data.objects.new("Mochila_alca_%d" % side, cu))
		o.scale = (1, 1, 1)
		o.data.materials.append(black)
		o.data.extrude = 0.02
		parent_keep(o, mroot)
	# colete solto (amassado, na mão e depois jogado na cama)
	vroot = empty("ColeteSolto", (0, 0, 0))
	# duas folhas acolchoadas (frente e costas) com cavas, meio dobradas, como um colete jogado
	for nm, z0, bend in (("ColeteSolto_frente", 0.012, 0.35), ("ColeteSolto_costas", -0.012, -0.25)):
		me = bpy.data.meshes.new(nm)
		bm = bmesh.new()
		uvl = bm.loops.layers.uv.verify()
		cols, rows = 16, 20
		vs = []
		for r in range(rows + 1):
			row = []
			for c in range(cols + 1):
				u, v = c / cols, r / rows
				x = (u - 0.5) * 0.46
				y = (v - 0.5) * 0.58
				z = z0 + math.sin(u * math.pi) * 0.03 + bend * (v - 0.5) ** 2 * 0.25 + math.sin(u * 9.0 + v * 5.0) * 0.008
				row.append(bm.verts.new(G(x, y, z)))
			vs.append(row)
		for r in range(rows):
			for c in range(cols):
				u, v = (c + 0.5) / cols, (r + 0.5) / rows
				# cavas: sem faces nos cantos de cima
				if v > 0.62 and (u < 0.2 or u > 0.8):
					continue
				if v > 0.86 and 0.38 < u < 0.62:
					continue
				f = bm.faces.new((vs[r][c], vs[r][c + 1], vs[r + 1][c + 1], vs[r + 1][c]))
				for lp, (a, b) in zip(f.loops, ((c, r), (c + 1, r), (c + 1, r + 1), (c, r + 1))):
					lp[uvl].uv = (a / cols, b / rows * 1.3)
		bm.to_mesh(me)
		bm.free()
		o = link(bpy.data.objects.new(nm, me))
		o.data.materials.append(grey)
		o.modifiers.new("Esp", "SOLIDIFY").thickness = 0.018
		smooth(o, 1)
		parent_keep(o, vroot)
	# chaves
	kroot = empty("Chaves", (0, 0, 0))
	bpy.ops.mesh.primitive_torus_add(major_radius=0.016, minor_radius=0.002, major_segments=20, minor_segments=6)
	ring = bpy.context.active_object
	ring.name = "Chaves_argola"
	ring.data.materials.append(steel)
	_move(ring)
	parent_keep(ring, kroot)
	for i, a in enumerate((0.4, -0.3)):
		k = box("Chave_%d" % i, -0.005, 0.005, -0.06, -0.012, -0.0015, 0.0015, steel, 0.001)
		k.rotation_euler = (0, a, 0)
		parent_keep(k, kroot)


def export(path, names_root=None):
	OUT.mkdir(parents=True, exist_ok=True)
	bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_apply=True, export_yup=True,
		export_cameras=False, export_lights=False)


def fresh(name):
	global _coll
	bpy.ops.wm.read_factory_settings(use_empty=True)
	_images.clear()
	M.clear()
	_coll = bpy.data.collections.new(name)
	bpy.context.scene.collection.children.link(_coll)


def main():
	fresh("Quarto")
	materials()
	walls()
	door()
	hallway()
	dresser()
	bed()
	window_and_room_extras()
	export(OUT / "quarto.glb")
	print("ok quarto.glb")
	fresh("Objetos")
	props()
	export(OUT / "objetos.glb")
	print("ok objetos.glb")


main()
