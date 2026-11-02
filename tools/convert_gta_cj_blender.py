"""Build the local GTA-SA-style CJ cameo GLB with its original panic sprint.

Run with Blender, not CPython:
  blender --background --factory-startup --python tools/convert_gta_cj_blender.py

The proprietary inputs remain local and are never fetched or redistributed by
this script.  INU Tools is pinned because its DFF/TXD/IFP import behavior is
part of the asset contract.
"""

from __future__ import annotations

import os
from pathlib import Path
import subprocess
import sys

import bpy


PROJECT_ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = PROJECT_ROOT / "assets/models/gta_cameo/source_local"
OUTPUT_PATH = PROJECT_ROOT / "assets/models/gta_cameo/cj_fire_cameo.glb"
INU_REPOSITORY = Path(
    "/home/samuel/Documents/Codex/2026-10-25/cha/work/reference/INU_Tools-GTA-Blender"
)
INU_COMMIT = "4389b708994c708da49b29cff66c991661d10d38"
# As mãos do CJ são uma peça própria do player.img (hands.dff); sem ela ele fica sem mão.
BODY_PARTS = ("head", "torso", "vest", "legs", "feet", "hands")
# Animações originais do ped.ifp usadas na cena (todas do próprio GTA SA, nada gerado):
# corrida em pânico, mergulho, impacto no chão, rolamento para apagar o fogo, levantar,
# cansaço, olhar em volta, coçar a cabeça, a corrida normal do CJ, o pulo correndo do jogo
# (JUMP_launch_R + JUMP_glide, com que ele se joga na janela) e a queda (FALL_fall).
ANIMATIONS = ("sprint_panic", "EV_dive", "FLOOR_hit_f", "Crouch_Roll_L", "getup_front",
              "IDLE_tired", "flee_lkaround_01", "XPRESSscratch", "run_player", "Run_stop", "KO_skid_front",
              "FALL_fall", "JUMP_launch_R", "JUMP_glide")
ANIM_INFO_PATH = PROJECT_ROOT / "assets/models/gta_cameo/cj_animations.json"
ROOT_CURVES: dict = {}
TEXTURES = {
    "head": "head8bit",
    "torso": "torso",
    "vest": "vest",
    "legs": "legs",
    "feet": "feet8bit",
    "hands": "torso8bit",
}


def require_file(path: Path) -> None:
    if not path.is_file():
        raise FileNotFoundError(f"required local source is missing: {path}")


def verify_converter_pin() -> None:
    if not INU_REPOSITORY.is_dir():
        raise FileNotFoundError(f"pinned INU Tools checkout is missing: {INU_REPOSITORY}")
    actual = subprocess.check_output(
        ["git", "-C", str(INU_REPOSITORY), "rev-parse", "HEAD"], text=True
    ).strip()
    if actual != INU_COMMIT:
        raise RuntimeError(
            f"INU Tools commit mismatch: expected {INU_COMMIT}, found {actual}"
        )


def clear_scene() -> None:
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.images):
        for datablock in list(datablocks):
            if datablock.users == 0:
                datablocks.remove(datablock)


def material_for_part(mesh, part: str):
    image = bpy.data.images.get(TEXTURES[part])
    if image is None:
        raise RuntimeError(
            f"TXD decoder did not produce image '{TEXTURES[part]}' for {part}"
        )
    image.colorspace_settings.name = "sRGB"

    material = bpy.data.materials.new(name=f"CJ_{part.title()}_GTA")
    material.use_nodes = True
    material.diffuse_color = (1.0, 1.0, 1.0, 1.0)
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
    shader.inputs["Roughness"].default_value = 0.82
    texture = nodes.new("ShaderNodeTexImage")
    texture.name = f"CJ_{part.title()}_Texture"
    texture.image = image
    texture.interpolation = "Closest"
    links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    links.new(texture.outputs["Alpha"], shader.inputs["Alpha"])
    material.surface_render_method = "DITHERED"

    mesh.data.materials.clear()
    mesh.data.materials.append(material)
    return material


def import_body_parts(import_one_dff):
    stats = {
        "imported": 0,
        "errors": [],
        "warnings": [],
        "infos": [],
        "txd_paths": set(),
        "txd_loaded": 0,
    }
    meshes = {}
    armatures = {}
    for part in BODY_PARTS:
        path = SOURCE_DIR / f"{part}.dff"
        require_file(path)
        require_file(SOURCE_DIR / f"{part}.txd")
        before = set(bpy.context.scene.objects)
        for label in import_one_dff(
            str(path), bpy.context, stats, import_game="SA", skip_2dfx=True
        ):
            print(f"CJ_CONVERT {label}")
        created = set(bpy.context.scene.objects) - before
        part_meshes = [obj for obj in created if obj.type == "MESH"]
        part_armatures = [obj for obj in created if obj.type == "ARMATURE"]
        if len(part_meshes) != 1 or len(part_armatures) != 1:
            raise RuntimeError(
                f"{part}.dff produced {len(part_meshes)} meshes and "
                f"{len(part_armatures)} armatures; expected one of each"
            )
        meshes[part] = part_meshes[0]
        armatures[part] = part_armatures[0]
        material_for_part(part_meshes[0], part)

    if stats["errors"]:
        raise RuntimeError(f"INU import errors: {stats['errors']}")
    return meshes, armatures


def consolidate_rig(meshes, armatures):
    rig = armatures["torso"]
    rig.name = "CJ_Rig"
    rig.data.name = "CJ_Rig_Skeleton"

    expected_bones = {bone.name for bone in rig.data.bones}
    if len(expected_bones) < 32:
        raise RuntimeError(f"CJ rig has only {len(expected_bones)} bones")

    for part, mesh in meshes.items():
        source_rig = armatures[part]
        if {bone.name for bone in source_rig.data.bones} != expected_bones:
            raise RuntimeError(f"{part} skeleton does not match the shared CJ rig")
        mesh.name = f"CJ_{part.title()}"
        mesh.data.name = f"CJ_{part.title()}_Mesh"
        world = mesh.matrix_world.copy()
        mesh.parent = rig
        mesh.matrix_world = world
        modifiers = [modifier for modifier in mesh.modifiers if modifier.type == "ARMATURE"]
        if len(modifiers) != 1:
            raise RuntimeError(f"{mesh.name} does not have exactly one armature modifier")
        modifiers[0].object = rig

    for part, armature in armatures.items():
        if armature != rig:
            bpy.data.objects.remove(armature, do_unlink=True)

    rig["source_game"] = "Grand Theft Auto: San Andreas"
    rig["source_animation"] = "ped.ifp:" + ",".join(ANIMATIONS)
    rig["converter"] = f"INU Tools {INU_COMMIT}"
    return rig


def attach_animation(rig, import_ifp, apply_ifp_action):
    import json

    ifp_path = SOURCE_DIR / "ped.ifp"
    require_file(ifp_path)
    created = {action.name for action in import_ifp(str(ifp_path), bpy.context)}
    missing = [name for name in ANIMATIONS if name not in created]
    if missing:
        raise RuntimeError(f"ped.ifp does not contain {missing}")
    if rig.animation_data is None:
        rig.animation_data_create()
    info = {}
    kept = set()
    for name in ANIMATIONS:
        ok, message = apply_ifp_action(name, rig, bpy.context)
        if not ok:
            raise RuntimeError(message)
        action = bpy.data.actions.get(name)
        if action is None:
            raise RuntimeError(f"{name} action was not created")
        forward = strip_root_motion(action, "Ripped")
        start, end = action.frame_range
        info[name] = {"frames": [start, end], "seconds": (end - start) / 30.0, "root_forward_m": forward,
                      "root_forward_curve": ROOT_CURVES.get(name, [])}
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, int(start), action)
        rig.animation_data.action = None
        kept.add(name)
        print(f"CJ_CONVERT {message}; {name} {start}-{end} forward={forward:.3f}")
    for other in list(bpy.data.actions):
        if other.name not in kept:
            bpy.data.actions.remove(other)
    bpy.context.scene.render.fps = 30
    bpy.context.scene.frame_start = max(0, bpy.context.scene.frame_start)
    ANIM_INFO_PATH.write_text(json.dumps({"source": "GTA San Andreas anim/ped.ifp (Rockstar Games)",
                                          "fps": 30, "animations": info}, indent=1), encoding="utf-8")


def iter_action_fcurves(action):
    direct = getattr(action, "fcurves", None)
    if direct:
        yield from direct
        return
    for layer in action.layers:
        for strip in layer.strips:
            for channelbag in strip.channelbags:
                yield from channelbag.fcurves


def strip_root_motion(action, root_bone: str) -> float:
    """Let Godot own forward travel while preserving GTA's vertical motion (bob, dive,
    roll). Returns how far the original animation moved forward, so the cutscene can
    move the actor by the same distance."""
    path = f'pose.bones["{root_bone}"].location'
    curves = [curve for curve in iter_action_fcurves(action) if curve.data_path == path]
    forward_curve = next((curve for curve in curves if curve.array_index == 1), None)
    if forward_curve is None or not forward_curve.keyframe_points:
        print(f"CJ_CONVERT {action.name}: no root motion on {path}")
        return 0.0
    points = forward_curve.keyframe_points
    forward = points[len(points) - 1].co[1] - points[0].co[1]
    # curva de avanço quadro a quadro (30 fps), para a cena mover o ator como o jogo moveria
    start, end = action.frame_range
    base = forward_curve.evaluate(start)
    ROOT_CURVES[action.name] = [round(forward_curve.evaluate(f) - base, 4) for f in range(int(start), int(end) + 1)]
    for keyframe in points:
        keyframe.co[1] = 0.0
        keyframe.handle_left[1] = 0.0
        keyframe.handle_right[1] = 0.0
    forward_curve.update()
    print(f"CJ_CONVERT stripped forward root motion (axis 1) from {path}")
    return float(forward)


def export_glb(meshes, rig) -> None:
    OUTPUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    for mesh in meshes.values():
        mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig

    result = bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT_PATH),
        check_existing=False,
        export_format="GLB",
        export_image_format="AUTO",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_frame_range=False,
        export_force_sampling=True,
        export_skins=True,
        export_all_influences=False,
        export_def_bones=True,
        export_yup=True,
        export_apply=False,
        export_extras=True,
        use_selection=True,
    )
    if "FINISHED" not in result or not OUTPUT_PATH.is_file():
        raise RuntimeError(f"GLB export failed: {result}")
    print(f"CJ_CONVERT wrote {OUTPUT_PATH} ({OUTPUT_PATH.stat().st_size} bytes)")


def main() -> None:
    verify_converter_pin()
    for name in ("ped.ifp", "head.dff", "head.txd", "torso.dff", "torso.txd",
                 "vest.dff", "vest.txd",
                 "legs.dff", "legs.txd", "feet.dff", "feet.txd",
                 "hands.dff", "hands.txd"):
        require_file(SOURCE_DIR / name)

    sys.path.insert(0, str(INU_REPOSITORY))
    import INU_tools

    INU_tools.register()
    from INU_tools.ops.dff_import import import_one_dff
    from INU_tools.ops.ifp_import import apply_ifp_action, import_ifp

    clear_scene()
    meshes, armatures = import_body_parts(import_one_dff)
    rig = consolidate_rig(meshes, armatures)
    attach_animation(rig, import_ifp, apply_ifp_action)
    export_glb(meshes, rig)


if __name__ == "__main__":
    main()
