"""Estagiário 3D da Nódulo: humano do MakeHuman/MPFB2 (CC0) com camisa social branca,
gravata vermelha, calça grafite, sapato preto e cabelo castanho curto, no esqueleto
"game_engine" do MPFB (compatível com animações de jogo).

Roda no Blender com o MPFB instalado num perfil isolado (não mexe no Blender do usuário):
  BLENDER_USER_RESOURCES=~/.cache/nodulo_mpfb/blender_user \
    blender -b --python tools/estagiario3d/build_estagiario.py

Duas versões do MESMO corpo e esqueleto (a cena final troca uma pela outra no meio da
caminhada):
  ... --python tools/estagiario3d/build_estagiario.py -- estagiario   (camisa branca + gravata)
  ... --python tools/estagiario3d/build_estagiario.py -- efetivado    (paletó preto)

Saída: assets/models/estagiario_3d/estagiario.glb e estagiario_efetivado.glb (+ prévias).
Assets: MakeHuman system assets (CC0) — pele young_caucasian_male, olhos, sobrancelhas,
cílios, dentes, língua, cabelo short02; male_casualsuit01 (repintado por recolor_roupa.py)
ou toigo_male_suit_3 (pacote suits01, repintado por recolor_terno.py); expressões
faciais do pacote faceunits01 (CC0, unidades no padrão ARKit) viram blend shapes.
"""
import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from bl_ext.user_default.mpfb.services.exportservice import ExportService
from bl_ext.user_default.mpfb.services.faceservice import FaceService
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.locationservice import LocationService
from bl_ext.user_default.mpfb.services.targetservice import TargetService

PROJECT = Path(__file__).resolve().parents[2]
OUT = PROJECT / "assets/models/estagiario_3d"
CACHE = Path.home() / ".cache/nodulo_mpfb/estagiario"
DATA = Path(LocationService.get_user_data())
ROUPA = CACHE / "roupa_estagiario_diffuse.png"
TERNO = CACHE / "terno_preto_diffuse.png"
VARIANTS = {
    "estagiario": {"glb": "estagiario.glb", "roupa": "male_casualsuit01", "textura": ROUPA,
                   "gravata": True, "previa": "previa"},
    "efetivado": {"glb": "estagiario_efetivado.glb", "roupa": "toigo_male_suit_3", "textura": TERNO,
                  "gravata": False, "previa": "previa_efetivado"},
}
# unidades faciais (ARKit) usadas pela cena: piscar, olhar, sobrancelhas, sorriso, choro e grito
FACE_UNITS = [
    "eyeBlinkLeft", "eyeBlinkRight", "eyeSquintLeft", "eyeSquintRight", "eyeWideLeft", "eyeWideRight",
    "eyeLookUpLeft", "eyeLookUpRight", "eyeLookDownLeft", "eyeLookDownRight",
    "eyeLookInLeft", "eyeLookInRight", "eyeLookOutLeft", "eyeLookOutRight",
    "browInnerUp", "browDownLeft", "browDownRight", "browOuterUpLeft", "browOuterUpRight",
    "jawOpen", "mouthClose", "mouthSmileLeft", "mouthSmileRight", "mouthFrownLeft", "mouthFrownRight",
    "mouthStretchLeft", "mouthStretchRight", "mouthPressLeft", "mouthPressRight",
    "mouthUpperUpLeft", "mouthUpperUpRight", "mouthLowerDownLeft", "mouthLowerDownRight",
    "mouthShrugLower", "mouthRollLower", "cheekSquintLeft", "cheekSquintRight", "noseSneerLeft", "noseSneerRight",
]

MACRO = {
    "gender": 1.0, "age": 0.43, "muscle": 0.55, "weight": 0.47, "proportions": 0.65,
    "height": 0.55, "cupsize": 0.5, "firmness": 0.5,
    "race": {"caucasian": 0.72, "african": 0.14, "asian": 0.14},
}


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


def asset(kind, name):
    p = DATA / kind / name / f"{name}.mhclo"
    if not p.exists():
        raise FileNotFoundError(p)
    return str(p)


def build_human(variant):
    basemesh = HumanService.create_human(macro_detail_dict=MACRO)
    basemesh.name = "Estagiario_Corpo"
    # o esqueleto vem antes das peças: assim cabelo, olhos e roupa já nascem ligados a ele
    rig = HumanService.add_builtin_rig(basemesh, "game_engine")
    rig.name = "Estagiario_Rig"
    HumanService.set_character_skin(str(DATA / "skins/young_caucasian_male/young_caucasian_male.mhmat"), basemesh,
                                    skin_type="MAKESKIN")
    parts = {}
    parts["olhos"] = HumanService.add_mhclo_asset(asset("eyes", "high-poly"), basemesh, asset_type="Eyes", material_type="MAKESKIN")
    parts["sobrancelhas"] = HumanService.add_mhclo_asset(asset("eyebrows", "eyebrow001"), basemesh, asset_type="Eyebrows")
    parts["cilios"] = HumanService.add_mhclo_asset(asset("eyelashes", "eyelashes01"), basemesh, asset_type="Eyelashes")
    parts["dentes"] = HumanService.add_mhclo_asset(asset("teeth", "teeth_shape01"), basemesh, asset_type="Teeth")
    parts["lingua"] = HumanService.add_mhclo_asset(asset("tongue", "tongue01"), basemesh, asset_type="Tongue")
    parts["cabelo"] = HumanService.add_mhclo_asset(asset("hair", "short02"), basemesh, asset_type="Hair")
    parts["roupa"] = HumanService.add_mhclo_asset(asset("clothes", variant["roupa"]), basemesh, asset_type="Clothes")
    parts["sapatos"] = HumanService.add_mhclo_asset(asset("clothes", "shoes04"), basemesh, asset_type="Clothes")
    # afasta a camisa 3 mm do corpo para a pele não atravessar o tecido
    push = parts["roupa"].modifiers.new("afasta_do_corpo", "DISPLACE")
    push.direction = "NORMAL"
    push.mid_level = 0.0
    push.strength = 0.003
    parts["roupa"].modifiers.move(parts["roupa"].modifiers.find("afasta_do_corpo"), 0)
    apply_modifier(parts["roupa"], "afasta_do_corpo")
    return basemesh, rig, parts


def apply_modifier(obj, name):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=name)


def bake_body_shape(basemesh):
    """Idade, peso, etnia e proporções chegam como shape keys do MPFB; o Godot ignora o peso
    padrão das shape keys do glTF e mostraria o corpo-base (com os olhos fora do lugar).
    Por isso a mistura atual é gravada no próprio corpo antes de entrarem as expressões."""
    bpy.ops.object.select_all(action="DESELECT")
    basemesh.select_set(True)
    bpy.context.view_layer.objects.active = basemesh
    if basemesh.data.shape_keys is not None:
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)


def add_face_units(basemesh):
    """Expressões do pacote faceunits01: shape keys no corpo, copiadas para olhos, cílios,
    sobrancelhas, dentes e língua pelo próprio MPFB."""
    if not FaceService.is_faceunits01_installed(force_recheck=True):
        raise RuntimeError("pacote faceunits01 não instalado no perfil do MPFB")
    TargetService.bulk_load_targets(basemesh, [{"target": n, "value": 0.0} for n in FACE_UNITS])
    FaceService.interpolate_targets(basemesh)


def bake_leftover_modifiers(meshes):
    """Deixa só o Armature: o exportador não aplica modificadores sem perder as shape keys."""
    for obj in meshes:
        for mod in list(obj.modifiers):
            if mod.type == "ARMATURE":
                continue
            if mod.type == "SUBSURF" and mod.levels == 0:
                obj.modifiers.remove(mod)
                continue
            if obj.data.shape_keys is not None:
                ExportService._apply_modifiers_keep_shapekeys(obj, [mod.name])
            else:
                apply_modifier(obj, mod.name)


def darken_hair(hair):
    """Cabelo castanho-escuro como o do estagiário 2D (o short02 vem castanho-claro)."""
    for slot in hair.material_slots:
        mat = slot.material
        if mat is None or not mat.use_nodes:
            continue
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        for node in list(nodes):
            if node.type == "TEX_IMAGE" and node.image is not None and "diffuse" in node.image.name.lower():
                for link in list(node.outputs["Color"].links):
                    mix = nodes.new("ShaderNodeMix")
                    mix.data_type = "RGBA"
                    mix.blend_type = "MULTIPLY"
                    mix.inputs["Factor"].default_value = 1.0
                    mix.inputs["B"].default_value = (0.42, 0.27, 0.18, 1.0)
                    links.new(node.outputs["Color"], mix.inputs["A"])
                    links.new(mix.outputs["Result"], link.to_socket)


def recolor_outfit(roupa, texture, mat_name):
    """Troca a textura de cor do conjunto pela versão repintada (normal e brilho ficam)."""
    img = bpy.data.images.load(str(texture), check_existing=True)
    for slot in roupa.material_slots:
        mat = slot.material
        if mat is None or not mat.use_nodes:
            continue
        for node in mat.node_tree.nodes:
            if node.type != "TEX_IMAGE" or node.image is None:
                continue
            nm = node.image.name.lower()
            if not any(k in nm for k in ("norm", "spec", "bump", "_ao", "rough")):
                node.image = img
        mat.name = mat_name


def tie_path(roupa, basemesh=None):
    """Pontos da frente da camisa no meio do peito, do colarinho ao cinto (raios de frente)."""
    dg = bpy.context.evaluated_depsgraph_get()
    bm = bmesh.new()
    for obj in [roupa] + ([basemesh] if basemesh is not None else []):
        ev = obj.evaluated_get(dg)
        mesh = ev.to_mesh()
        part = bmesh.new()
        part.from_mesh(mesh)
        part.transform(obj.matrix_world)
        tmp = bpy.data.meshes.new("tmp")
        part.to_mesh(tmp)
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        part.free()
        ev.to_mesh_clear()
    tree = BVHTree.FromBMesh(bm)
    xs = [v.co.x for v in bm.verts]
    cx = (min(xs) + max(xs)) * 0.5
    bm.free()
    return tree, cx


def build_tie(roupa, basemesh):
    tree, cx = tie_path(roupa, basemesh)
    # altura do colarinho e do cinto a partir do corpo (gola ~ 0.83 da altura, cinto ~ 0.57)
    zs = [ (basemesh.matrix_world @ v.co).z for v in basemesh.data.vertices ]
    h = max(zs) - min(zs)
    z0 = min(zs)
    # sobe até a base do pescoço: com a gola aberta fica como uma gravata afrouxada
    top, bottom = z0 + h * 0.83, z0 + h * 0.575
    rows = []
    n = 14
    for i in range(n + 1):
        t = i / n
        z = top + (bottom - top) * t
        hit = tree.ray_cast(Vector((cx, -2.0, z)), Vector((0, 1, 0)), 4.0)
        if hit[0] is None:
            continue
        y = hit[0].y - 0.006
        # largura: estreita no nó, alarga até a ponta e afina no bico
        w = (0.018 if t < 0.08 else 0.016 + 0.022 * t) * h / 1.75
        rows.append((z, y, w, t))
    bm = bmesh.new()
    prev = None
    for z, y, w, t in rows:
        a = bm.verts.new((cx - w, y, z))
        b = bm.verts.new((cx + w, y, z))
        if prev:
            bm.faces.new([prev[0], prev[1], b, a])
        prev = (a, b)
    z, y, w, t = rows[-1]
    tip = bm.verts.new((cx, y - 0.001, z - w * 1.1))
    bm.faces.new([prev[0], prev[1], tip])
    # nó: trapézio na gola (mais largo em cima, como um nó simples)
    z, y, w, _ = rows[0]
    k = bmesh.ops.create_cube(bm, size=1.0)["verts"]
    for v in k:
        up = v.co.z > 0
        v.co.x = cx + v.co.x * w * (3.0 if up else 1.9)
        v.co.y = y - 0.009 + v.co.y * 0.02
        v.co.z = z + 0.006 + v.co.z * w * 2.4
    me = bpy.data.meshes.new("Estagiario_Gravata")
    bm.to_mesh(me)
    bm.free()
    tie = bpy.data.objects.new("Estagiario_Gravata", me)
    bpy.context.scene.collection.objects.link(tie)
    sol = tie.modifiers.new("espessura", "SOLIDIFY")
    sol.thickness = 0.005
    sub = tie.modifiers.new("arredonda", "SUBSURF")
    sub.levels = 2
    sub.render_levels = 2
    mat = bpy.data.materials.new("Estagiario_Gravata")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.30, 0.004, 0.01, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.5
    me.materials.append(mat)
    return tie


def bind_to_rig(obj, rig, bones):
    """Gravata segue o peito: pesos para os ossos da coluna (de cima para baixo)."""
    zs = [v.co.z for v in obj.data.vertices]
    top, bottom = max(zs), min(zs)
    groups = [obj.vertex_groups.new(name=b) for b in bones]
    for v in obj.data.vertices:
        t = (top - v.co.z) / max(top - bottom, 1e-6)
        if t < 0.5:
            groups[0].add([v.index], 1.0 - t * 2.0, "REPLACE")
            groups[1].add([v.index], t * 2.0, "REPLACE")
        else:
            groups[1].add([v.index], 1.0 - (t - 0.5) * 2.0, "REPLACE")
            groups[2].add([v.index], (t - 0.5) * 2.0, "REPLACE")
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    obj.parent = rig


def relax_arms(rig):
    """Do A-pose para braços soltos ao lado do corpo, cotovelo levemente dobrado (prévias)."""
    for name, side in (("upperarm_l", 1.0), ("upperarm_r", -1.0)):
        pb = rig.pose.bones.get(name)
        if pb is None:
            continue
        cur = (pb.tail - pb.head).normalized()
        want = Vector((side * 0.22, 0.04, -0.97)).normalized()
        rot = cur.rotation_difference(want).to_matrix().to_4x4()
        pb.matrix = Matrix.Translation(pb.head) @ rot @ Matrix.Translation(-pb.head) @ pb.matrix
        bpy.context.view_layer.update()
    for name, side in (("lowerarm_l", 1.0), ("lowerarm_r", -1.0)):
        pb = rig.pose.bones.get(name)
        if pb is None:
            continue
        cur = (pb.tail - pb.head).normalized()
        want = Vector((side * 0.12, -0.25, -0.96)).normalized()
        rot = cur.rotation_difference(want).to_matrix().to_4x4()
        pb.matrix = Matrix.Translation(pb.head) @ rot @ Matrix.Translation(-pb.head) @ pb.matrix
        bpy.context.view_layer.update()


def set_expression(meshes, values):
    for m in meshes:
        keys = m.data.shape_keys
        if keys is None:
            continue
        for kb in keys.key_blocks:
            if kb.name in FACE_UNITS:
                kb.value = values.get(kb.name, 0.0)


def render_previews(target_objs, prefix):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 900
    scene.render.resolution_y = 1200
    scene.render.film_transparent = False
    world = bpy.data.worlds.new("fundo")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.06, 0.09, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.35
    zs = []
    for o in target_objs:
        if o.type == "MESH":
            zs += [(o.matrix_world @ Vector(c)).z for c in o.bound_box]
    h = max(zs)
    center = Vector((0, 0, h * 0.5))

    def light(name, loc, energy, color, size=1.5):
        l = bpy.data.lights.new(name, "AREA")
        l.energy = energy
        l.size = size
        l.color = color
        o = bpy.data.objects.new(name, l)
        scene.collection.objects.link(o)
        o.location = loc
        o.rotation_euler = (center - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    light("chave", (-1.6, -2.4, 2.6), 520, (1.0, 0.93, 0.85))
    light("recorte", (1.8, 1.6, 2.2), 420, (0.6, 0.75, 1.0))
    light("preenche", (2.0, -2.2, 0.9), 130, (1.0, 0.85, 0.75))
    cam_data = bpy.data.cameras.new("cam")
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    smile = {"mouthSmileLeft": 0.55, "mouthSmileRight": 0.55, "cheekSquintLeft": 0.3, "cheekSquintRight": 0.3,
             "browInnerUp": 0.45, "eyeSquintLeft": 0.25, "eyeSquintRight": 0.25}
    scream = {"jawOpen": 0.75, "mouthStretchLeft": 0.5, "mouthStretchRight": 0.5, "browDownLeft": 0.8,
              "browDownRight": 0.8, "noseSneerLeft": 0.5, "noseSneerRight": 0.5, "eyeSquintLeft": 0.6,
              "eyeSquintRight": 0.6, "mouthUpperUpLeft": 0.5, "mouthUpperUpRight": 0.5}
    shots = [("frente", 0.0, h * 0.5, 4.6, 50, {}), ("tres_quartos", 0.55, h * 0.5, 4.6, 50, {}),
             ("rosto", 0.35, h * 0.9, 1.1, 85, {}), ("rosto_sorriso", 0.2, h * 0.92, 0.8, 85, smile),
             ("rosto_grito", 0.2, h * 0.92, 0.8, 85, scream)]
    for name, ang, zc, dist, lens, expr in shots:
        set_expression(target_objs, expr)
        cam_data.lens = lens
        target = Vector((0, 0, zc))
        cam.location = target + Vector((math.sin(ang) * dist, -math.cos(ang) * dist, 0.05))
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = str(OUT / f"{prefix}_{name}.png")
        bpy.ops.render.render(write_still=True)


def export_glb(rig, meshes, basemesh, filename):
    # o próprio MPFB "assa" as formas do corpo, aplica as máscaras (pele sob a roupa sai)
    # e remove os auxiliares antes de exportar; as expressões continuam como shape keys
    ExportService.bake_modifiers_remove_helpers(basemesh, bake_masks=True)
    bake_leftover_modifiers(meshes)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(filepath=str(OUT / filename), export_format="GLB", use_selection=True,
                              export_apply=False, export_skins=True, export_animations=False,
                              export_morph=True, export_morph_normal=False, export_try_sparse_sk=True,
                              export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    name = args[0] if args else "estagiario"
    variant = VARIANTS[name]
    OUT.mkdir(parents=True, exist_ok=True)
    clear_scene()
    basemesh, rig, parts = build_human(variant)
    recolor_outfit(parts["roupa"], variant["textura"], "Efetivado_Terno" if name == "efetivado" else "Estagiario_Roupa")
    darken_hair(parts["cabelo"])
    extra = []
    if variant["gravata"]:
        tie = build_tie(parts["roupa"], basemesh)
        bind_to_rig(tie, rig, ["neck_01", "spine_03", "spine_02"])
        extra.append(tie)
    bake_body_shape(basemesh)
    add_face_units(basemesh)
    meshes = [basemesh] + extra + [p for p in parts.values() if p is not None]
    export_glb(rig, meshes, basemesh, variant["glb"])
    relax_arms(rig)
    render_previews(meshes, variant["previa"])
    print("OK", OUT / variant["glb"])


if __name__ == "__main__":
    main()
