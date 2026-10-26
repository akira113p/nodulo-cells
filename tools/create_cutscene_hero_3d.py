"""Build the cutscene-only Scranton intern as an original low-poly rigged GLB.

The model deliberately contains two wardrobe sets on the same skeleton:
``Intern_*`` meshes are the white-shirt look and ``Suit_*`` meshes are the
dark business-suit look.  Godot crossfades those groups only in the ending
cutscene; gameplay sprites are not touched.
"""

from __future__ import annotations

import math
from pathlib import Path

import bpy
from mathutils import Euler, Vector


PROJECT_ROOT = Path(__file__).resolve().parents[1]
OUTPUT_DIR = PROJECT_ROOT / "assets" / "models" / "cutscene"
BLEND_PATH = OUTPUT_DIR / "scranton_intern_transform.blend"
GLB_PATH = OUTPUT_DIR / "scranton_intern_transform.glb"
PREVIEW_PATH = OUTPUT_DIR / "scranton_intern_preview.png"


def reset_scene() -> None:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (
        bpy.data.meshes,
        bpy.data.curves,
        bpy.data.armatures,
        bpy.data.cameras,
        bpy.data.lights,
        bpy.data.materials,
        bpy.data.actions,
    ):
        for block in list(datablocks):
            datablocks.remove(block)


def make_material(name: str, color: tuple[float, float, float, float], metallic: float, roughness: float, emission=None):
    material = bpy.data.materials.new(name)
    material.diffuse_color = color
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        emission_color, energy = emission
        bsdf.inputs["Emission Color"].default_value = emission_color
        bsdf.inputs["Emission Strength"].default_value = energy
    return material


def apply_low_poly_finish(obj: bpy.types.Object, bevel: float = 0.0) -> None:
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0.0:
        modifier = obj.modifiers.new("MicroBevel", "BEVEL")
        modifier.width = bevel
        modifier.segments = 1
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    for polygon in obj.data.polygons:
        polygon.use_smooth = False
    obj.select_set(False)


def bind_rigid(obj: bpy.types.Object, armature: bpy.types.Object, bone_name: str) -> bpy.types.Object:
    obj.parent = armature
    obj.matrix_parent_inverse = armature.matrix_world.inverted()
    modifier = obj.modifiers.new("HeroRig", "ARMATURE")
    modifier.object = armature
    group = obj.vertex_groups.new(name=bone_name)
    group.add(range(len(obj.data.vertices)), 1.0, "REPLACE")
    obj["rig_bone"] = bone_name
    return obj


def add_cube(name: str, position, scale, material, armature, bone_name, bevel=0.015):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=position)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(material)
    apply_low_poly_finish(obj, bevel)
    return bind_rigid(obj, armature, bone_name)


def add_ico(name: str, position, scale, material, armature, bone_name, subdivisions=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1.0, location=position)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(material)
    apply_low_poly_finish(obj)
    return bind_rigid(obj, armature, bone_name)


def add_cylinder_between(name: str, start, end, radius, material, armature, bone_name, vertices=8):
    start_v = Vector(start)
    end_v = Vector(end)
    direction = end_v - start_v
    midpoint = (start_v + end_v) * 0.5
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=direction.length, location=midpoint)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = direction.to_track_quat("Z", "Y")
    obj.data.materials.append(material)
    apply_low_poly_finish(obj, 0.006)
    return bind_rigid(obj, armature, bone_name)


def add_cone(name: str, position, radius1, radius2, depth, material, armature, bone_name, rotation=(0, 0, 0), vertices=7):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        location=position,
        rotation=rotation,
    )
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    apply_low_poly_finish(obj)
    return bind_rigid(obj, armature, bone_name)


def add_prism(name: str, vertices, faces, material, armature, bone_name):
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    apply_low_poly_finish(obj)
    return bind_rigid(obj, armature, bone_name)


def make_armature() -> bpy.types.Object:
    data = bpy.data.armatures.new("ScrantonInternRig")
    armature = bpy.data.objects.new("ScrantonInternRig", data)
    bpy.context.collection.objects.link(armature)
    armature.show_in_front = True
    armature["character_role"] = "cutscene_only"
    armature["height_meters"] = 1.78

    bpy.context.view_layer.objects.active = armature
    armature.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent=None):
        edit_bone = data.edit_bones.new(name)
        edit_bone.head = head
        edit_bone.tail = tail
        if parent is not None:
            edit_bone.parent = data.edit_bones[parent]
        return edit_bone

    bone("root", (0, 0, 0.02), (0, 0, 0.20))
    bone("pelvis", (0, 0, 0.83), (0, 0, 1.02), "root")
    bone("spine", (0, 0, 0.98), (0, 0, 1.28), "pelvis")
    bone("chest", (0, 0, 1.23), (0, 0, 1.49), "spine")
    bone("neck", (0, 0, 1.47), (0, 0, 1.60), "chest")
    bone("head", (0, 0, 1.58), (0, 0, 1.78), "neck")

    bone("upper_arm.L", (0.19, 0, 1.43), (0.46, 0, 1.23), "chest")
    bone("forearm.L", (0.46, 0, 1.23), (0.55, -0.01, 0.96), "upper_arm.L")
    bone("hand.L", (0.55, -0.01, 0.96), (0.57, -0.02, 0.84), "forearm.L")
    bone("upper_arm.R", (-0.19, 0, 1.43), (-0.46, 0, 1.23), "chest")
    bone("forearm.R", (-0.46, 0, 1.23), (-0.55, -0.01, 0.96), "upper_arm.R")
    bone("hand.R", (-0.55, -0.01, 0.96), (-0.57, -0.02, 0.84), "forearm.R")

    bone("thigh.L", (0.115, 0, 0.88), (0.12, 0.01, 0.50), "pelvis")
    bone("shin.L", (0.12, 0.01, 0.50), (0.12, 0.00, 0.13), "thigh.L")
    bone("foot.L", (0.12, 0.00, 0.13), (0.12, -0.22, 0.08), "shin.L")
    bone("thigh.R", (-0.115, 0, 0.88), (-0.12, 0.01, 0.50), "pelvis")
    bone("shin.R", (-0.12, 0.01, 0.50), (-0.12, 0.00, 0.13), "thigh.R")
    bone("foot.R", (-0.12, 0.00, 0.13), (-0.12, -0.22, 0.08), "shin.R")
    bone("tie", (0, -0.135, 1.43), (0, -0.15, 1.12), "chest")

    bpy.ops.object.mode_set(mode="OBJECT")
    armature.select_set(False)
    return armature


def build_character(armature):
    skin = make_material("MAT_SkinWarm", (0.58, 0.31, 0.20, 1.0), 0.0, 0.76)
    skin_light = make_material("MAT_SkinHighlight", (0.78, 0.48, 0.32, 1.0), 0.0, 0.68)
    skin_shadow = make_material("MAT_SkinShadow", (0.38, 0.17, 0.11, 1.0), 0.0, 0.82)
    hair = make_material("MAT_HairBrown", (0.055, 0.022, 0.012, 1.0), 0.0, 0.82)
    eye_white = make_material("MAT_EyeWhite", (0.82, 0.88, 0.85, 1.0), 0.0, 0.52)
    eye_blue = make_material("MAT_EyeBlue", (0.08, 0.36, 0.50, 1.0), 0.08, 0.36, ((0.05, 0.22, 0.30, 1.0), 0.4))
    shirt = make_material("MAT_InternWhite", (0.72, 0.75, 0.72, 1.0), 0.0, 0.72)
    shirt_shadow = make_material("MAT_InternShadow", (0.42, 0.47, 0.49, 1.0), 0.0, 0.84)
    suit = make_material("MAT_SuitCharcoal", (0.018, 0.028, 0.046, 1.0), 0.12, 0.46)
    suit_edge = make_material("MAT_SuitEdge", (0.045, 0.10, 0.14, 1.0), 0.16, 0.36)
    pants = make_material("MAT_Trousers", (0.025, 0.045, 0.07, 1.0), 0.05, 0.68)
    shoe = make_material("MAT_Shoes", (0.012, 0.016, 0.020, 1.0), 0.32, 0.24)
    tie = make_material("MAT_TieBurgundy", (0.40, 0.018, 0.035, 1.0), 0.12, 0.40)
    accent = make_material("MAT_ArchiveEmerald", (0.02, 0.48, 0.28, 1.0), 0.16, 0.28, ((0.02, 0.72, 0.39, 1.0), 2.2))

    # Head, face and intentionally uneven hair make this a unique protagonist,
    # not a generic mannequin or an actor likeness.
    add_ico("Body_Head", (0, 0, 1.67), (0.125, 0.105, 0.145), skin, armature, "head", 2)
    add_cube("Body_Jaw", (0, -0.018, 1.59), (0.085, 0.078, 0.055), skin, armature, "head", 0.018)
    add_cylinder_between("Body_Neck", (0, 0, 1.47), (0, 0, 1.58), 0.055, skin_shadow, armature, "neck", 8)
    for side, x in (("L", 0.052), ("R", -0.052)):
        add_ico(f"Body_EyeWhite.{side}", (x, -0.100, 1.694), (0.027, 0.012, 0.018), eye_white, armature, "head", 1)
        add_ico(f"Body_EyeIris.{side}", (x, -0.112, 1.694), (0.010, 0.006, 0.011), eye_blue, armature, "head", 1)
        add_cube(f"Body_Brow.{side}", (x, -0.113, 1.727), (0.032, 0.006, 0.007), hair, armature, "head", 0.003)
    add_cone("Body_Nose", (0, -0.121, 1.665), 0.022, 0.006, 0.052, skin_light, armature, "head", (math.radians(90), 0, 0), 6)
    add_cube("Body_Mouth", (0, -0.108, 1.616), (0.035, 0.005, 0.006), hair, armature, "head", 0.002)
    add_ico("Body_HairCap", (0, 0.018, 1.775), (0.132, 0.108, 0.075), hair, armature, "head", 2)
    hair_spikes = [
        (-0.090, -0.018, 1.838, -16), (-0.045, -0.032, 1.852, 9),
        (0.000, -0.038, 1.858, -5), (0.050, -0.030, 1.849, 18),
        (0.090, -0.010, 1.828, 28), (-0.115, 0.020, 1.806, -32),
    ]
    for index, (x, y, z, tilt) in enumerate(hair_spikes):
        add_cone(f"Body_HairSpike_{index:02d}", (x, y, z), 0.034, 0.006, 0.11, hair, armature, "head", (0, math.radians(tilt), 0), 6)

    # Shared lower body.
    add_cube("Body_Waist", (0, 0, 0.90), (0.165, 0.105, 0.105), pants, armature, "pelvis", 0.018)
    for side, sign in (("L", 1.0), ("R", -1.0)):
        x = 0.115 * sign
        add_cylinder_between(f"Body_Thigh.{side}", (x, 0, 0.86), (x, 0, 0.52), 0.082, pants, armature, f"thigh.{side}", 7)
        add_cylinder_between(f"Body_Shin.{side}", (x, 0, 0.49), (x, 0, 0.15), 0.066, pants, armature, f"shin.{side}", 7)
        add_cube(f"Body_Shoe.{side}", (x, -0.075, 0.082), (0.077, 0.145, 0.054), shoe, armature, f"foot.{side}", 0.018)

    # White-shirt intern outfit. Prefixes are the runtime wardrobe API.
    add_cube("Intern_ShirtTorso", (0, 0, 1.25), (0.205, 0.115, 0.245), shirt, armature, "chest", 0.025)
    add_cube("Intern_ShirtLower", (0, 0, 1.03), (0.17, 0.105, 0.10), shirt_shadow, armature, "spine", 0.018)
    for side, sign in (("L", 1.0), ("R", -1.0)):
        shoulder = (0.21 * sign, 0, 1.42)
        elbow = (0.46 * sign, 0, 1.23)
        wrist = (0.55 * sign, -0.01, 0.96)
        hand = (0.57 * sign, -0.02, 0.86)
        add_cylinder_between(f"Intern_UpperSleeve.{side}", shoulder, elbow, 0.073, shirt, armature, f"upper_arm.{side}", 7)
        add_cylinder_between(f"Intern_ForeSleeve.{side}", elbow, wrist, 0.060, shirt_shadow, armature, f"forearm.{side}", 7)
        add_ico(f"Body_Hand.{side}", hand, (0.048, 0.041, 0.065), skin, armature, f"hand.{side}", 1)

    # Dark business suit, stored separately so Godot can materialize it.
    add_cube("Suit_JacketTorso", (0, 0.006, 1.26), (0.222, 0.128, 0.252), suit, armature, "chest", 0.032)
    add_cube("Suit_JacketLower", (0, 0.012, 1.04), (0.188, 0.120, 0.115), suit, armature, "spine", 0.025)
    for side, sign in (("L", 1.0), ("R", -1.0)):
        shoulder = (0.215 * sign, 0.004, 1.42)
        elbow = (0.46 * sign, 0.004, 1.23)
        wrist = (0.55 * sign, -0.006, 0.96)
        add_cylinder_between(f"Suit_UpperSleeve.{side}", shoulder, elbow, 0.084, suit, armature, f"upper_arm.{side}", 7)
        add_cylinder_between(f"Suit_ForeSleeve.{side}", elbow, wrist, 0.069, suit_edge, armature, f"forearm.{side}", 7)

    # White shirt insert, asymmetrical lapels, tie and tiny archive pin.
    add_prism(
        "Suit_ShirtInsert",
        [(-0.075, -0.132, 1.46), (0.075, -0.132, 1.46), (0.055, -0.137, 1.19), (-0.055, -0.137, 1.19),
         (-0.075, -0.145, 1.46), (0.075, -0.145, 1.46), (0.055, -0.150, 1.19), (-0.055, -0.150, 1.19)],
        [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (3, 2, 6, 7)],
        shirt, armature, "chest",
    )
    add_prism(
        "Suit_Lapel.L",
        [(0.0, -0.158, 1.42), (0.18, -0.144, 1.43), (0.082, -0.162, 1.19),
         (0.0, -0.166, 1.42), (0.18, -0.152, 1.43), (0.082, -0.170, 1.19)],
        [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2)], suit_edge, armature, "chest",
    )
    add_prism(
        "Suit_Lapel.R",
        [(0.0, -0.159, 1.42), (-0.18, -0.144, 1.43), (-0.070, -0.163, 1.18),
         (0.0, -0.167, 1.42), (-0.18, -0.152, 1.43), (-0.070, -0.171, 1.18)],
        [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4)], suit_edge, armature, "chest",
    )
    add_prism(
        "Body_BurgundyTie",
        [(-0.025, -0.166, 1.42), (0.025, -0.166, 1.42), (0.040, -0.175, 1.18), (0.0, -0.182, 1.12), (-0.040, -0.175, 1.18),
         (-0.025, -0.181, 1.42), (0.025, -0.181, 1.42), (0.040, -0.190, 1.18), (0.0, -0.197, 1.12), (-0.040, -0.190, 1.18)],
        [(0, 1, 2, 3, 4), (5, 9, 8, 7, 6), (0, 5, 6, 1), (1, 6, 7, 2), (2, 7, 8, 3), (3, 8, 9, 4)], tie, armature, "tie",
    )
    add_cube("Suit_ArchivePin", (0.125, -0.162, 1.335), (0.018, 0.008, 0.018), accent, armature, "chest", 0.004)


def reset_pose(armature):
    for pose_bone in armature.pose.bones:
        pose_bone.rotation_mode = "XYZ"
        pose_bone.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
        pose_bone.location = Vector((0.0, 0.0, 0.0))
        pose_bone.scale = Vector((1.0, 1.0, 1.0))


def key_pose(armature, frame, rotations=None, locations=None):
    reset_pose(armature)
    rotations = rotations or {}
    locations = locations or {}
    for bone_name, rotation in rotations.items():
        armature.pose.bones[bone_name].rotation_euler = Euler(rotation, "XYZ")
    for bone_name, location in locations.items():
        armature.pose.bones[bone_name].location = Vector(location)
    for pose_bone in armature.pose.bones:
        pose_bone.keyframe_insert(data_path="rotation_euler", frame=frame, group=pose_bone.name)
        pose_bone.keyframe_insert(data_path="location", frame=frame, group=pose_bone.name)


def create_action(armature, name, end_frame, poses, cyclic=True):
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    armature.animation_data_create()
    armature.animation_data.action = action
    for frame, rotations, locations in poses:
        key_pose(armature, frame, rotations, locations)
    if cyclic:
        try:
            for fcurve in action.fcurves:
                modifier = fcurve.modifiers.new("CYCLES")
                modifier.mode_before = "REPEAT"
                modifier.mode_after = "REPEAT"
                for keyframe in fcurve.keyframe_points:
                    keyframe.interpolation = "BEZIER"
        except AttributeError:
            pass
    action["end_frame"] = end_frame
    return action


def build_actions(armature):
    idle_a = {
        "upper_arm.L": (0.04, 0.0, -0.02), "upper_arm.R": (-0.04, 0.0, 0.02),
        "tie": (0.02, 0.0, 0.03), "head": (0.0, 0.0, -0.018),
    }
    idle_b = {
        "upper_arm.L": (-0.035, 0.0, 0.02), "upper_arm.R": (0.035, 0.0, -0.02),
        "tie": (-0.025, 0.0, -0.04), "head": (0.0, 0.0, 0.018),
    }
    create_action(armature, "Idle", 48, [(0, idle_a, {}), (24, idle_b, {"chest": (0, 0, 0.012)}), (48, idle_a, {})])

    walk_forward = {
        "upper_arm.L": (-0.55, 0, 0), "upper_arm.R": (0.55, 0, 0),
        "thigh.L": (0.52, 0, 0), "thigh.R": (-0.52, 0, 0),
        "shin.L": (-0.24, 0, 0), "forearm.R": (-0.22, 0, 0), "tie": (-0.08, 0, 0.10),
    }
    walk_back = {
        "upper_arm.L": (0.55, 0, 0), "upper_arm.R": (-0.55, 0, 0),
        "thigh.L": (-0.52, 0, 0), "thigh.R": (0.52, 0, 0),
        "shin.R": (-0.24, 0, 0), "forearm.L": (-0.22, 0, 0), "tie": (0.08, 0, -0.10),
    }
    create_action(armature, "Walk", 24, [(0, walk_forward, {}), (12, walk_back, {"pelvis": (0, 0, 0.025)}), (24, walk_forward, {})])

    run_forward = {
        "upper_arm.L": (-0.92, 0, 0), "upper_arm.R": (0.92, 0, 0),
        "forearm.L": (-0.55, 0, 0), "forearm.R": (-0.72, 0, 0),
        "thigh.L": (0.88, 0, 0), "thigh.R": (-0.80, 0, 0), "shin.L": (-0.72, 0, 0),
        "spine": (0.18, 0, 0), "tie": (-0.18, 0, 0.20),
    }
    run_back = {
        "upper_arm.L": (0.92, 0, 0), "upper_arm.R": (-0.92, 0, 0),
        "forearm.L": (-0.72, 0, 0), "forearm.R": (-0.55, 0, 0),
        "thigh.L": (-0.80, 0, 0), "thigh.R": (0.88, 0, 0), "shin.R": (-0.72, 0, 0),
        "spine": (0.18, 0, 0), "tie": (0.18, 0, -0.20),
    }
    create_action(armature, "Run", 16, [(0, run_forward, {"root": (0, 0, 0.04)}), (8, run_back, {"root": (0, 0, 0.12)}), (16, run_forward, {"root": (0, 0, 0.04)})])

    jump_takeoff = {
        "thigh.L": (0.72, 0, 0), "thigh.R": (0.56, 0, 0), "shin.L": (-1.0, 0, 0), "shin.R": (-0.82, 0, 0),
        "upper_arm.L": (-1.1, 0, -0.18), "upper_arm.R": (-1.1, 0, 0.18), "spine": (-0.10, 0, 0),
    }
    jump_air = {
        "thigh.L": (-0.25, 0, 0), "thigh.R": (0.30, 0, 0), "shin.L": (-0.55, 0, 0), "shin.R": (-0.60, 0, 0),
        "upper_arm.L": (-1.55, 0, -0.28), "upper_arm.R": (-1.55, 0, 0.28), "forearm.L": (-0.35, 0, 0), "forearm.R": (-0.35, 0, 0),
        "tie": (-0.35, 0, 0.25),
    }
    create_action(armature, "Jump", 30, [(0, jump_takeoff, {"root": (0, 0, 0)}), (12, jump_air, {"root": (0, 0, 0.42)}), (24, jump_takeoff, {"root": (0, 0, 0.08)}), (30, {}, {})], False)

    climb_a = {
        "upper_arm.L": (-1.35, 0, -0.25), "forearm.L": (-0.72, 0, 0),
        "upper_arm.R": (-0.42, 0, 0.18), "forearm.R": (-0.85, 0, 0),
        "thigh.L": (0.82, 0, 0), "shin.L": (-0.92, 0, 0), "thigh.R": (-0.22, 0, 0),
    }
    climb_b = {
        "upper_arm.L": (-0.42, 0, -0.18), "forearm.L": (-0.85, 0, 0),
        "upper_arm.R": (-1.35, 0, 0.25), "forearm.R": (-0.72, 0, 0),
        "thigh.L": (-0.22, 0, 0), "thigh.R": (0.82, 0, 0), "shin.R": (-0.92, 0, 0),
    }
    create_action(armature, "Climb", 24, [(0, climb_a, {}), (12, climb_b, {"root": (0, 0, 0.08)}), (24, climb_a, {})])

    pull_ready = {
        "spine": (0.26, 0, 0), "upper_arm.L": (-0.95, 0, -0.28), "upper_arm.R": (-0.95, 0, 0.28),
        "forearm.L": (-0.55, 0, 0), "forearm.R": (-0.55, 0, 0), "thigh.L": (0.28, 0, 0), "thigh.R": (0.28, 0, 0),
    }
    pull_peak = {
        "spine": (-0.34, 0, 0), "chest": (-0.22, 0, 0), "upper_arm.L": (-0.18, 0, -0.34), "upper_arm.R": (-0.18, 0, 0.34),
        "forearm.L": (-1.20, 0, 0), "forearm.R": (-1.20, 0, 0), "thigh.L": (-0.30, 0, 0), "thigh.R": (-0.30, 0, 0),
        "tie": (0.30, 0, -0.20),
    }
    create_action(armature, "Pull", 36, [(0, pull_ready, {}), (18, pull_peak, {"root": (0, 0.08, 0)}), (36, pull_ready, {})])

    reveal = {
        "upper_arm.L": (-1.25, 0, -0.58), "upper_arm.R": (-1.25, 0, 0.58),
        "forearm.L": (-0.24, 0, 0), "forearm.R": (-0.24, 0, 0), "chest": (-0.10, 0, 0),
        "head": (0.06, 0, 0), "tie": (-0.22, 0, 0.18),
    }
    create_action(armature, "Transform", 52, [(0, {}, {}), (20, reveal, {"root": (0, 0, 0.05)}), (40, reveal, {"root": (0, 0, 0.08)}), (52, idle_a, {})], False)

    hero_pose = {
        "upper_arm.L": (-0.18, 0, -0.08), "upper_arm.R": (-0.18, 0, 0.08),
        "forearm.L": (-0.34, 0, 0), "forearm.R": (-0.34, 0, 0), "head": (-0.04, 0, -0.05),
        "tie": (0.02, 0, 0.02),
    }
    create_action(armature, "HeroPose", 48, [(0, hero_pose, {}), (24, {**hero_pose, "head": (0.03, 0, 0.05)}, {"chest": (0, 0, 0.012)}), (48, hero_pose, {})])
    armature.animation_data.action = bpy.data.actions.get("Idle")


def aim_at(obj: bpy.types.Object, target) -> None:
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def render_preview(armature):
    for obj in bpy.context.scene.objects:
        if obj.name.startswith("Intern_"):
            obj.hide_render = True
        elif obj.name.startswith("Suit_"):
            obj.hide_render = False

    armature.animation_data.action = bpy.data.actions.get("HeroPose")
    bpy.context.scene.frame_set(14)

    bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 0, 0))
    floor = bpy.context.object
    floor.name = "PreviewFloor"
    floor.data.materials.append(make_material("MAT_PreviewFloor", (0.006, 0.012, 0.024, 1.0), 0.20, 0.36))

    bpy.ops.object.light_add(type="AREA", location=(2.4, -3.0, 3.6))
    key = bpy.context.object
    key.name = "PreviewWarmKey"
    key.data.energy = 900
    key.data.color = (1.0, 0.58, 0.30)
    key.data.shape = "DISK"
    key.data.size = 3.0
    aim_at(key, (0, 0, 1.1))

    bpy.ops.object.light_add(type="AREA", location=(-2.6, 0.8, 2.6))
    rim = bpy.context.object
    rim.name = "PreviewEmeraldRim"
    rim.data.energy = 1200
    rim.data.color = (0.02, 1.0, 0.48)
    rim.data.size = 2.2
    aim_at(rim, (0, 0, 1.2))

    bpy.ops.object.light_add(type="POINT", location=(0.2, -1.2, 0.8))
    fill = bpy.context.object
    fill.name = "PreviewFaceFill"
    fill.data.energy = 130
    fill.data.color = (0.24, 0.46, 1.0)

    bpy.ops.object.camera_add(location=(2.75, -4.7, 2.20))
    camera = bpy.context.object
    camera.name = "PreviewCamera"
    camera.data.lens = 68
    aim_at(camera, (0, 0, 1.02))
    bpy.context.scene.camera = camera

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 768
    scene.render.resolution_y = 768
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(PREVIEW_PATH)
    scene.render.film_transparent = False
    scene.render.image_settings.color_mode = "RGBA"
    scene.world.color = (0.003, 0.007, 0.018)
    scene.view_settings.look = "AgX - Medium High Contrast"
    bpy.ops.render.render(write_still=True)

    # Preview-only objects never enter the GLB.
    for obj in (floor, key, rim, fill, camera):
        bpy.data.objects.remove(obj, do_unlink=True)
    for obj in bpy.context.scene.objects:
        obj.hide_render = False
    armature.animation_data.action = bpy.data.actions.get("Idle")
    bpy.context.scene.frame_set(0)


def export_assets(armature):
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    render_preview(armature)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=str(GLB_PATH),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_extras=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_anim_slide_to_zero=True,
        export_skins=True,
        export_all_influences=True,
        export_lights=False,
        export_cameras=False,
        export_yup=True,
    )


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    reset_scene()
    armature = make_armature()
    build_character(armature)
    build_actions(armature)
    export_assets(armature)
    print(f"CUTSCENE_HERO_GLB={GLB_PATH}")
    print(f"CUTSCENE_HERO_BLEND={BLEND_PATH}")
    print(f"CUTSCENE_HERO_PREVIEW={PREVIEW_PATH}")
    print(f"ANIMATIONS={','.join(sorted(action.name for action in bpy.data.actions))}")


if __name__ == "__main__":
    main()
