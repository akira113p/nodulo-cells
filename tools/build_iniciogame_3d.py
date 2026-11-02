import bpy
import math
from pathlib import Path

# Paths
MODELS_DIR = Path("/home/samuel/.gemini/antigravity/scratch/the_office_onboarding_cells/assets/models/iniciogame")
TEXTURE_DIR = MODELS_DIR / "textures"
MODELS_DIR.mkdir(parents=True, exist_ok=True)
TEXTURE_DIR.mkdir(parents=True, exist_ok=True)

GLB_OUT_PATH = MODELS_DIR / "iniciogame_apartment_scene.glb"
RENDER_7S_PATH = MODELS_DIR / "iniciogame_render_7s.png"
RENDER_20S_PATH = MODELS_DIR / "iniciogame_render_20s.png"
PREVIEW_PATH = MODELS_DIR / "iniciogame_preview.png"

# Reset scene
bpy.ops.wm.read_factory_settings(use_empty=True)

def make_textured_material(name, img_path, roughness=0.6, metallic=0.0, base_color=(0.8, 0.8, 0.8, 1.0), is_transparent=False):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    
    node_out = nodes.new(type="ShaderNodeOutputMaterial")
    node_out.location = (400, 0)
    node_bsdf = nodes.new(type="ShaderNodeBsdfPrincipled")
    node_bsdf.location = (0, 0)
    links.new(node_bsdf.outputs["BSDF"], node_out.inputs["Surface"])
    
    node_bsdf.inputs["Roughness"].default_value = roughness
    node_bsdf.inputs["Metallic"].default_value = metallic
    
    if img_path and Path(img_path).exists():
        node_tex = nodes.new(type="ShaderNodeTexImage")
        node_tex.location = (-400, 0)
        node_tex.image = bpy.data.images.load(str(img_path))
        links.new(node_tex.outputs["Color"], node_bsdf.inputs["Base Color"])
        if is_transparent:
            links.new(node_tex.outputs["Alpha"], node_bsdf.inputs["Alpha"])
            mat.blend_method = 'BLEND'
    else:
        node_bsdf.inputs["Base Color"].default_value = base_color
        
    return mat

def create_box(name, size, location, rotation=(0, 0, 0), mat=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        obj.data.materials.append(mat)
    return obj

def create_cylinder(name, radius, depth, location, rotation=(0, 0, 0), mat=None):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    return obj

def create_textured_plane(name, size, location, rotation=(0, 0, 0), mat=None):
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[1], 1.0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        obj.data.materials.append(mat)
    return obj

# 1. MATERIAIS FORENSES (PALETA EXATA DO FILME)
mat_door_accurate = make_textured_material("Mat_DoorMovieAccurate", TEXTURE_DIR / "door_movie_accurate.png", roughness=0.55)
mat_door_frame = make_textured_material("Mat_DoorFrame", None, roughness=0.70, base_color=(0.60, 0.54, 0.46, 1.0))
mat_wall = make_textured_material("Mat_WallClean", None, roughness=0.88, base_color=(0.58, 0.52, 0.44, 1.0))
mat_hall_wall = make_textured_material("Mat_HallWall", None, roughness=0.90, base_color=(0.70, 0.62, 0.52, 1.0))
mat_floor = make_textured_material("Mat_Floor", TEXTURE_DIR / "floor_wood.png", roughness=0.55, base_color=(0.18, 0.12, 0.08, 1.0))

mat_fridge = make_textured_material("Mat_Fridge", TEXTURE_DIR / "fridge_woodgrain.png", roughness=0.50)
mat_switch = make_textured_material("Mat_Switch", TEXTURE_DIR / "switch_conduit.png", roughness=0.45)
mat_plaid = make_textured_material("Mat_BedPlaid", TEXTURE_DIR / "bed_plaid_tartan.png", roughness=0.85)
mat_bed_olive = make_textured_material("Mat_BedOlive", None, roughness=0.85, base_color=(0.16, 0.18, 0.12, 1.0))
mat_iron = make_textured_material("Mat_Iron", None, roughness=0.40, metallic=0.80, base_color=(0.08, 0.08, 0.09, 1.0))
mat_brass = make_textured_material("Mat_Brass", None, roughness=0.30, metallic=0.90, base_color=(0.80, 0.65, 0.28, 1.0))

mat_peanut_butter = make_textured_material("Mat_PeanutButter", None, roughness=0.35, base_color=(0.95, 0.72, 0.08, 1.0))
mat_bread_pack = make_textured_material("Mat_BreadPack", None, roughness=0.30, base_color=(0.90, 0.90, 0.92, 1.0))
mat_jam_jar = make_textured_material("Mat_JamJar", None, roughness=0.25, base_color=(0.78, 0.12, 0.12, 1.0))

mat_peter_rotoscope = make_textured_material("Mat_PeterRotoscope", TEXTURE_DIR / "peter_parker_rotoscope.png", roughness=0.60, is_transparent=True)
mat_peter_closeup = make_textured_material("Mat_PeterCloseup", Path("/home/samuel/.gemini/antigravity/brain/cdf2e53c-158e-497e-851d-87570bbc211d/keyframe_04_peter_bed.png"), roughness=0.50)

# 2. CENÁRIO: PISO E PAREDES
create_box("Floor_Room", (6.0, 8.0, 0.1), (0.0, -1.5, -0.05), mat=mat_floor)
create_box("Floor_Hallway", (5.0, 4.0, 0.1), (0.0, 2.5, -0.05), mat=mat_floor)

create_box("Wall_Front_Left", (2.0, 0.18, 3.2), (-1.46, 0.0, 1.6), mat=mat_wall)
create_box("Wall_Front_Right", (2.0, 0.18, 3.2), (1.46, 0.0, 1.6), mat=mat_wall)
create_box("Wall_Front_Top", (0.92, 0.18, 1.05), (0.0, 0.0, 2.675), mat=mat_wall)
create_box("Wall_Hallway_Back", (5.0, 0.18, 3.5), (0.0, 3.2, 1.75), mat=mat_hall_wall)

# Batente da Porta
create_box("Door_Jamb_L", (0.07, 0.22, 2.18), (-0.46, 0.0, 1.09), mat=mat_door_frame)
create_box("Door_Jamb_R", (0.07, 0.22, 2.18), (0.46, 0.0, 1.09), mat=mat_door_frame)
create_box("Door_Jamb_T", (0.99, 0.22, 0.07), (0.0, 0.0, 2.18), mat=mat_door_frame)

# Grade de Ferro do Corredor
for gx in [-0.5, -0.25, 0.0, 0.25, 0.5]:
    create_cylinder(f"Hall_Spindle_{gx}", 0.014, 0.85, (gx, 2.4, 0.42), mat=mat_iron)
create_box("Hall_Railing_Top", (1.2, 0.05, 0.04), (0.0, 2.4, 0.85), mat=mat_iron)

# 3. A PORTA COM TEXTURA FOTOGRÁFICA EXATA
door_pivot = bpy.data.objects.new("Door_Pivot", None)
door_pivot.location = (0.43, 0.0, 0.0)
bpy.context.scene.collection.objects.link(door_pivot)

# Normal voltada diretamente para a câmera com rotação (-90, 0, 0)
door_plane = create_textured_plane(
    "Door_Leaf_Textured",
    (0.88, 2.14),
    (-0.44, 0.0, 1.07),
    rotation=(math.radians(-90), 0, 0),
    mat=mat_door_accurate
)
door_plane.parent = door_pivot

door_backing = create_box("Door_Backing", (0.88, 0.04, 2.14), (-0.44, 0.02, 1.07), mat=mat_door_frame)
door_backing.parent = door_pivot

knob = create_cylinder("Door_Knob", 0.032, 0.08, (-0.82, -0.04, 0.98), rotation=(math.radians(90), 0, 0), mat=mat_brass)
knob.parent = door_pivot
deadbolt = create_box("Door_Deadbolt", (0.07, 0.04, 0.08), (-0.82, -0.025, 1.18), mat=mat_brass)
deadbolt.parent = door_pivot

# 4. MÓVEL FRIGOBAR / ARMÁRIO E MANTIMENTOS (À ESQUERDA)
fridge = create_box("Mini_Fridge", (0.52, 0.52, 0.82), (-0.78, -0.35, 0.41), mat=mat_fridge)
create_cylinder("Peanut_Butter_Jar", 0.045, 0.12, (-0.72, -0.30, 0.88), mat=mat_peanut_butter)
create_cylinder("Peanut_Butter_Lid", 0.048, 0.02, (-0.72, -0.30, 0.95), mat=mat_peanut_butter)
create_cylinder("Jam_Jar", 0.038, 0.10, (-0.84, -0.38, 0.87), mat=mat_jam_jar)
create_box("Bread_Loaf", (0.13, 0.22, 0.12), (-0.68, -0.45, 0.88), mat=mat_bread_pack)

conduit = create_cylinder("Electrical_Conduit", 0.010, 1.8, (-0.88, -0.08, 2.1), mat=mat_door_frame)
box_upper = create_box("Electrical_Box_Upper", (0.10, 0.05, 0.13), (-0.88, -0.08, 1.65), mat=mat_switch)
box_lower = create_box("Electrical_Box_Lower", (0.10, 0.05, 0.13), (-0.88, -0.08, 1.45), mat=mat_switch)

# 5. CAMA NO PRIMEIRO PLANO DIREITO (COM A MANTA XADREZ TARTAN)
bed_base = create_box("Bed_Mattress", (1.20, 1.90, 0.38), (0.75, -2.20, 0.19), mat=mat_bed_olive)
# Face superior da manta xadrez
bed_top = create_textured_plane(
    "Bed_Plaid_Top",
    (1.18, 0.95),
    (0.75, -2.55, 0.385),
    rotation=(0, 0, 0),
    mat=mat_plaid
)
# Saia frontal da manta xadrez (voltada para a câmera)
bed_front = create_textured_plane(
    "Bed_Plaid_Front",
    (1.18, 0.38),
    (0.75, -3.02, 0.19),
    rotation=(math.radians(-90), 0, 0),
    mat=mat_plaid
)

# 6. PERSONAGEM: PETER PARKER ROTOPROCESSADO FOTORREALISTA
# Peter posicionado na entrada com a mochila tocando o batente esquerdo
peter_card = create_textured_plane(
    "Peter_Parker_Realistic",
    (0.84, 1.84),
    (-0.30, -0.42, 0.96),
    rotation=(math.radians(-90), 0, math.radians(6)),
    mat=mat_peter_rotoscope
)

# Peter Parker Close-Up no Quarto (Frame 450 a 750)
peter_portrait = create_textured_plane(
    "Peter_Parker_Closeup",
    (0.85, 1.50),
    (0.25, -1.35, 1.15),
    rotation=(math.radians(-90), 0, 0),
    mat=mat_peter_closeup
)
peter_portrait.hide_render = True

# 7. ANIMAÇÃO DE CENA SINCRONIZADA
door_pivot.rotation_euler = (0, 0, math.radians(80))
door_pivot.keyframe_insert(data_path="rotation_euler", frame=1)

door_pivot.rotation_euler = (0, 0, math.radians(16))
door_pivot.keyframe_insert(data_path="rotation_euler", frame=210)

door_pivot.rotation_euler = (0, 0, math.radians(0))
door_pivot.keyframe_insert(data_path="rotation_euler", frame=345)

peter_card.keyframe_insert(data_path="hide_render", frame=1)
peter_card.hide_render = False
peter_card.keyframe_insert(data_path="hide_render", frame=345)
peter_card.hide_render = True
peter_card.keyframe_insert(data_path="hide_render", frame=450)

peter_portrait.hide_render = True
peter_portrait.keyframe_insert(data_path="hide_render", frame=1)
peter_portrait.hide_render = True
peter_portrait.keyframe_insert(data_path="hide_render", frame=449)
peter_portrait.hide_render = False
peter_portrait.keyframe_insert(data_path="hide_render", frame=450)

# 8. CÂMERA CINEMÁTICA ENQUADRADA PERFEITAMENTE
cam_data = bpy.data.cameras.new("CinematicCameraData")
cam_data.sensor_fit = 'AUTO'
cam_data.sensor_width = 36.0
cam_data.lens = 41.0

cam_obj = bpy.data.objects.new("Cinematic_Camera", cam_data)
bpy.context.collection.objects.link(cam_obj)
bpy.context.scene.camera = cam_obj

bpy.context.scene.render.resolution_x = 576
bpy.context.scene.render.resolution_y = 1024

# Frame 1 e 210: Enquadramento geral da entrada
cam_obj.location = (0.06, -3.85, 1.38)
cam_obj.rotation_euler = (math.radians(87.5), 0, math.radians(-0.5))
cam_obj.keyframe_insert(data_path="location", frame=1)
cam_obj.keyframe_insert(data_path="rotation_euler", frame=1)
cam_obj.keyframe_insert(data_path="location", frame=210)
cam_obj.keyframe_insert(data_path="rotation_euler", frame=210)

# Frame 600 (20s): Close-up frontal na cama
cam_obj.location = (0.25, -2.55, 1.15)
cam_obj.rotation_euler = (math.radians(90.0), 0, 0)
cam_obj.keyframe_insert(data_path="location", frame=600)
cam_obj.keyframe_insert(data_path="rotation_euler", frame=600)

# 9. ILUMINAÇÃO REVERSA CHIAROSCURO
for i, offset in enumerate([(-0.15, 0.0), (0.15, 0.0), (0.0, 0.15)]):
    l_data = bpy.data.lights.new(f"Hall_Chandelier_{i}", type='POINT')
    l_data.energy = 850.0
    l_data.color = (1.0, 0.82, 0.48)
    l_obj = bpy.data.objects.new(f"Hall_Chandelier_{i}", l_data)
    l_obj.location = (offset[0], 1.5 + offset[1], 2.2)
    bpy.context.collection.objects.link(l_obj)

l_fill_data = bpy.data.lights.new("Room_Ambient_Fill", type='POINT')
l_fill_data.energy = 85.0
l_fill_data.color = (0.75, 0.68, 0.58)
l_fill_obj = bpy.data.objects.new("Room_Ambient_Fill", l_fill_data)
l_fill_obj.location = (-0.3, -1.8, 1.8)
bpy.context.collection.objects.link(l_fill_obj)

l_front_data = bpy.data.lights.new("Front_Fill_Light", type='POINT')
l_front_data.energy = 70.0
l_front_data.color = (0.82, 0.78, 0.72)
l_front_obj = bpy.data.objects.new("Front_Fill_Light", l_front_data)
l_front_obj.location = (0.2, -3.2, 1.6)
bpy.context.collection.objects.link(l_front_obj)

# Luz suave difusa para o close-up
l_face_data = bpy.data.lights.new("Portrait_Key_Light", type='POINT')
l_face_data.energy = 22.0
l_face_data.color = (1.0, 0.95, 0.90)
l_face_obj = bpy.data.objects.new("Portrait_Key_Light", l_face_data)
l_face_obj.location = (0.10, -2.10, 1.35)
bpy.context.collection.objects.link(l_face_obj)

bpy.context.scene.view_settings.view_transform = 'Filmic'
bpy.context.scene.view_settings.look = 'Medium High Contrast'
bpy.context.scene.view_settings.exposure = 0.4

# 10. RENDERIZAÇÃO
print("[INFO] Renderizando Frame 210 (7.0s - Entrada pela porta)...")
bpy.context.scene.frame_set(210)
bpy.context.scene.render.filepath = str(RENDER_7S_PATH)
bpy.ops.render.render(write_still=True)
print(f"[OK] Render 7s salvo: {RENDER_7S_PATH}")

print("[INFO] Renderizando Frame 600 (20.0s - Close Peter)...")
bpy.context.scene.frame_set(600)
bpy.context.scene.render.filepath = str(RENDER_20S_PATH)
bpy.ops.render.render(write_still=True)
print(f"[OK] Render 20s salvo: {RENDER_20S_PATH}")

bpy.context.scene.frame_set(210)
bpy.context.scene.render.filepath = str(PREVIEW_PATH)
bpy.ops.render.render(write_still=True)

# 11. EXPORTAÇÃO GLTF / GLB PARA GODOT
print("[INFO] Exportando GLB...")
bpy.ops.export_scene.gltf(
    filepath=str(GLB_OUT_PATH),
    export_format='GLB',
    use_selection=False,
    export_apply=True,
    export_animations=True,
    export_current_frame=False,
    export_lights=True,
    export_cameras=True,
)
print(f"[OK] Sucesso! GLB salvo em: {GLB_OUT_PATH}")
