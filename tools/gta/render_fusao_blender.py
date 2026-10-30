"""Peças do GTA San Andreas para a fusão de realidades no corredor do Data Center.

Renderiza, a partir dos arquivos do próprio jogo do usuário (gta3.img, vehicle.txd e
ped.ifp, copiados para assets/models/gta_fusao/source_local por tools/extract_gta_img.py),
sprites em pixel art na escala do corredor: o Greenwood em vários ângulos (a derrapagem) com
as rodas girando, postes, hidrante, orelhão e dois pedestres comuns com as animações do
ped.ifp. Nada é gerado: modelo, textura, cor (carcols.dat) e animação são os do jogo.

Rode com o Blender (não com o Python do sistema):
  blender --background --factory-startup --python tools/gta/render_fusao_blender.py

Saída: assets/sprites/gta_fusao/*.png e manifest.json (quadros, âncora no chão, px/m).
Os arquivos originais ficam só na pasta local; o script não baixa nem redistribui nada.
"""

from __future__ import annotations

import json
import math
import subprocess
import sys
from pathlib import Path

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Euler, Vector

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/models/gta_fusao/source_local"
OUT = ROOT / "assets/sprites/gta_fusao"
TMP = Path("/tmp/claude-1000/gta_fusao_frames")
INU_REPOSITORY = Path("/home/samuel/Documents/Codex/2026-10-25/cha/work/reference/INU_Tools-GTA-Blender")
INU_COMMIT = "4389b708994c708da49b29cff66c991661d10d38"

# 38 px por metro no sprite; o jogo desenha em 2x (76 px/m, a escala do corredor)
PX_PER_M = 38.0
PITCH = math.radians(12.0)  # câmera um pouco acima, como os outros sprites 2,5D do jogo
# carcols.dat, par "52,69" do Greenwood: petrol blue green poly + alabaster solid
GREENWOOD_COLORS = ((77, 98, 104), (171, 152, 143))
# carcols.dat, linha "taxi, 6,1": 6 = (215,142,16) amarelo-taxi, 1 = (245,245,245) branco
TAXI_COLORS = ((215, 142, 16), (245, 245, 245))
# cores-marcador do GTA SA nos materiais dos carros
PRIMARY = (60, 255, 0)
SECONDARY = (255, 0, 175)
LIGHTS = {(255, 175, 0): "head", (0, 255, 200): "head", (185, 255, 0): "tail", (255, 60, 0): "tail"}

PROPS = {
    # nome: (yaw da frente em graus, txd)
    "streetlamp2": (-20.0,),
    "streetlamp1": (-20.0,),
    "fire_hydrant": (-30.0,),
    "phonebooth1": (-25.0,),
    "bollardlight": (-25.0,),
}
# semáforo da fusão (a escolha foi feita olhando o preview: ver task-2-report); entra como prop "semaforo"
SEMAFORO_MODELO = "cj_traffic_light3"
SEMAFORO_YAW = -90.0  # a frente (as lentes) para a câmera
SEMAFORO_CANDIDATOS = ["cj_traffic_light3", "cj_traffic_light4", "cj_traffic_light5", "mtraffic1"]
# carro: direções em graus na tela (0 = para a direita, -90 = vindo para a câmera, 180 = esquerda)
CAR_HEADINGS = list(range(-60, -231, -10))
WHEEL_PHASES = 4
# pedestres: animações do ped.ifp, a 15 quadros por segundo
PEDS = {
    "wmybu": {"heading": -160.0, "anims": ["WALK_civi", "IDLE_stance", "roadcross", "sprint_panic", "EV_dive",
                                          "getup_front", "XPRESSscratch", "flee_lkaround_01"]},
    "bfyst": {"heading": -160.0, "anims": ["WOMAN_walknorm", "IDLE_stance", "roadcross_female", "sprint_panic",
                                          "EV_dive", "getup_front", "handsup"]},
}
LOOPS = {"WALK_civi", "WOMAN_walknorm", "IDLE_stance", "sprint_panic"}
ANIM_STEP = 2  # 30 fps do IFP -> 15 fps no sprite


def verify_pin() -> None:
    actual = subprocess.check_output(["git", "-C", str(INU_REPOSITORY), "rev-parse", "HEAD"], text=True).strip()
    if actual != INU_COMMIT:
        raise RuntimeError(f"INU Tools commit mismatch: expected {INU_COMMIT}, found {actual}")


def clear() -> None:
    for o in list(bpy.data.objects):
        if o.type not in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.actions):
        for b in list(coll):
            if b.users == 0:
                coll.remove(b)


def setup_scene() -> None:
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.cycles.pixel_filter_type = "BOX"
    sc.cycles.filter_width = 0.01  # sem antisserrilhado: borda de pixel art
    sc.cycles.max_bounces = 2
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.resolution_percentage = 100
    world = bpy.data.worlds.new("fusao") if not bpy.data.worlds else bpy.data.worlds[0]
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.62, 0.6, 0.58, 1.0)
    bg.inputs["Strength"].default_value = 0.55
    # luz principal quente vindo da frente-esquerda-alto (o "pré-iluminado" do GTA fica no ambiente)
    sun_data = bpy.data.lights.new("sol", "SUN")
    sun_data.energy = 1.2
    sun_data.color = (1.0, 0.95, 0.86)
    sun = bpy.data.objects.new("sol", sun_data)
    sun.rotation_euler = Euler((math.radians(50), math.radians(-25), math.radians(-35)))
    sc.collection.objects.link(sun)
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    # a câmera olha para +Y (para dentro da tela), inclinada para baixo
    cam.rotation_euler = Euler((math.radians(90) - PITCH, 0.0, 0.0))


def frame_camera(center: Vector, width_m: float, height_m: float) -> None:
    sc = bpy.context.scene
    cam = sc.camera
    w = int(math.ceil(width_m * PX_PER_M)) + 4
    h = int(math.ceil(height_m * PX_PER_M)) + 4
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    cam.data.ortho_scale = max(w, h) / PX_PER_M
    cam.data.sensor_fit = "AUTO"
    back = Vector((0.0, -1.0, 0.0))
    back.rotate(cam.rotation_euler)
    fwd = Vector((0.0, 0.0, -1.0))
    fwd.rotate(cam.rotation_euler)
    cam.location = center - fwd * 30.0


def multiply_material_colors() -> None:
    """GTA = textura x cor do material (o INU liga só a textura na Base Color)."""
    for mat in bpy.data.materials:
        if not mat.use_nodes or "inu_dff_color" not in mat:
            continue
        nt = mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            continue
        bsdf.inputs["Roughness"].default_value = 0.85
        col = tuple(mat["inu_dff_color"])
        link = next((l for l in nt.links if l.to_socket == bsdf.inputs["Base Color"]), None)
        if link is None:
            continue
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        nt.links.new(link.from_socket, mix.inputs[6])
        mix.inputs[7].default_value = (srgb_to_linear(col[0]), srgb_to_linear(col[1]), srgb_to_linear(col[2]), 1.0)
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        mat["fusao_mix"] = mix.name
        if link.from_node.type == "TEX_IMAGE":
            link.from_node.interpolation = "Closest"


def srgb_to_linear(v: float) -> float:
    """As cores de soquete do Blender são lineares; as do GTA (carcols, DFF) são sRGB."""
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def set_material_color(mat, rgb) -> None:
    c = tuple(srgb_to_linear(v / 255.0) for v in rgb)
    nt = mat.node_tree
    if "fusao_mix" in mat:
        nt.nodes[mat["fusao_mix"]].inputs[7].default_value = (*c, 1.0)
    else:
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (*c, 1.0)


def paint_vehicle(colors=GREENWOOD_COLORS) -> None:
    for mat in bpy.data.materials:
        if "inu_dff_color" not in mat:
            continue
        rgb = tuple(int(round(v * 255)) for v in tuple(mat["inu_dff_color"])[:3])
        bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if rgb == PRIMARY:
            set_material_color(mat, colors[0])
            bsdf.inputs["Roughness"].default_value = 0.45
            if "Specular IOR Level" in bsdf.inputs:
                bsdf.inputs["Specular IOR Level"].default_value = 0.35
        elif rgb == SECONDARY:
            set_material_color(mat, colors[1])
        elif rgb in LIGHTS:
            kind = LIGHTS[rgb]
            glow = (1.0, 0.96, 0.82) if kind == "head" else (0.9, 0.08, 0.05)
            set_material_color(mat, tuple(int(v * 255) for v in glow))
            bsdf.inputs["Emission Color"].default_value = (*(srgb_to_linear(v) for v in glow), 1.0)
            bsdf.inputs["Emission Strength"].default_value = 1.6 if kind == "head" else 0.8


def import_dff(import_one_dff, name: str):
    stats = {"imported": 0, "errors": [], "warnings": [], "infos": [], "txd_paths": set(), "txd_loaded": 0}
    before = set(bpy.data.objects)
    for _ in import_one_dff(str(SRC / f"{name}.dff"), bpy.context, stats, import_game="SA", skip_2dfx=True):
        pass
    if stats["errors"]:
        raise RuntimeError(f"{name}: {stats['errors']}")
    return [o for o in bpy.data.objects if o not in before]


def hide_extra(objs) -> None:
    for o in objs:
        n = o.name.lower()
        if o.type == "MESH" and (n.endswith("_dam") or "_vlo" in n or "_col" in n or n.startswith("col")
                                 or "_dam." in n):
            o.hide_render = True
        if "col_sphere" in n:
            o.hide_render = True


def render_to(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def ground_px(point: Vector) -> tuple:
    sc = bpy.context.scene
    co = world_to_camera_view(sc, sc.camera, point)
    return (co.x * sc.render.resolution_x, (1.0 - co.y) * sc.render.resolution_y)


def world_bounds(objs) -> tuple:
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    bpy.context.view_layer.update()
    for o in objs:
        if o.type != "MESH" or o.hide_render:
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def heading_to_rot(deg: float) -> float:
    """Direção na tela (0 = direita, 90 = para dentro) -> rotação Z de um modelo do GTA (frente = +Y)."""
    return math.radians(deg - 90.0)


def framing(lo: Vector, hi: Vector, pad: float = 0.4) -> None:
    center = (lo + hi) * 0.5
    size = (hi - lo).length + pad
    frame_camera(center, size, size)


# ------------------------------------------------------------------ montagem das folhas
# O Python do Blender não tem o Pillow: aqui só se anotam os quadros; quem recorta, contorna e
# monta as folhas é tools/gta/montar_fusao.py (Python do sistema), chamado no fim.

JOBS: list = []


def finish(paths: list, anchor: tuple, dest: Path, cols: int, extra: dict, section: str, key: str) -> None:
    JOBS.append({"quadros": [str(p) for p in paths], "ancora": list(anchor), "destino": str(dest), "colunas": cols,
                 "extra": extra, "secao": section, "chave": key})


# ------------------------------------------------------------------ peças

def render_props(import_one_dff, manifest: dict, items=None, dff_de=None, teste: bool = False) -> None:
    for name, (heading,) in (items or PROPS).items():
        clear()
        objs = import_dff(import_one_dff, (dff_de or {}).get(name, name))
        multiply_material_colors()
        hide_extra(objs)
        root = next(o for o in objs if o.parent is None and o.type == "MESH")
        root.rotation_euler = Euler((0.0, 0.0, heading_to_rot(heading)))
        lo, hi = world_bounds(objs)
        framing(lo, hi)
        p = TMP / f"{name}.png"
        render_to(p)
        if teste:
            print(f"FUSAO teste {name} altura {hi.z - lo.z:.2f} m")
            continue
        anchor = ground_px(Vector((0.0, 0.0, 0.0)))
        top = ground_px(Vector((0.0, 0.0, hi.z)))
        finish([p], anchor, OUT / f"{name}.png", 1, {"altura_m": round(hi.z - lo.z, 3), "topo_px_bruto": round(top[1], 1), "ancora_quadro": 0},
               "props", name)
        print(f"FUSAO prop {name}")


def render_car(import_one_dff, import_txd, manifest: dict, dff: str = "greenwoo", txd: str = "vehicle",
               cores: tuple = GREENWOOD_COLORS, chave: str = "carro", carcols: tuple = (52, 69),
               comprimento_m: float = 5.46) -> None:
    clear()
    objs = import_dff(import_one_dff, dff)
    import_txd(str(SRC / f"{txd}.txd"), assign_to_materials=True)
    multiply_material_colors()
    paint_vehicle(cores)
    hide_extra(objs)
    root = next(o for o in objs if o.name == dff)
    wheel = next(o for o in objs if o.name == "wheel")
    dummies = {n: bpy.data.objects[n] for n in ("wheel_lf_dummy", "wheel_lb_dummy", "wheel_rb_dummy", "wheel_rf_dummy")}
    wheels = {}
    for dn, d in dummies.items():
        w = wheel if dn == "wheel_rf_dummy" else wheel.copy()
        if w is not wheel:
            w.data = wheel.data
            bpy.context.scene.collection.objects.link(w)
            w.parent = d
            w.matrix_parent_inverse = wheel.matrix_parent_inverse.copy()
            w.location = wheel.location.copy()
            w.rotation_euler = wheel.rotation_euler.copy()
            w.scale = wheel.scale.copy()
            if dn.startswith("wheel_l"):
                w.scale.x = -abs(w.scale.x)
        wheels[dn] = w
    base_rot = {k: w.rotation_euler.copy() for k, w in wheels.items()}
    # o carro em pé no chão: o ponto mais baixo das rodas vai para z = 0
    root.rotation_euler = Euler((0.0, 0.0, 0.0))
    lo, hi = world_bounds([o for o in bpy.data.objects if o.type == "MESH"])
    root.location.z -= lo.z
    lo, hi = world_bounds([o for o in bpy.data.objects if o.type == "MESH"])
    length = (hi - lo).length + 0.6
    frame_camera(Vector((0.0, 0.0, (hi.z - lo.z) * 0.5)), length, length * 0.62)
    paths = []
    for heading in CAR_HEADINGS:
        root.rotation_euler = Euler((0.0, 0.0, heading_to_rot(heading)))
        for ph in range(WHEEL_PHASES):
            for k, w in wheels.items():
                r = base_rot[k].copy()
                r.x += (math.pi * 0.5) * ph / WHEEL_PHASES  # roda de 4 raios: 1/4 de volta fecha o laço
                w.rotation_euler = r
            p = TMP / f"{dff}_{heading}_{ph}.png"
            render_to(p)
            paths.append(p)
    anchor = ground_px(Vector((0.0, 0.0, 0.0)))
    finish(paths, anchor, OUT / f"{dff}.png", WHEEL_PHASES, {"headings": CAR_HEADINGS, "wheel_phases": WHEEL_PHASES,
           "comprimento_m": comprimento_m, "cores_carcols": list(carcols)}, "", chave)
    print(f"FUSAO {chave}")


def iter_fcurves(action):
    direct = getattr(action, "fcurves", None)
    if direct:
        yield from direct
        return
    for layer in action.layers:
        for strip in layer.strips:
            for bag in strip.channelbags:
                yield from bag.fcurves


def strip_root(action) -> list:
    """Tira o avanço do osso raiz (o jogo move o sprite); devolve a curva de avanço por quadro (m)."""
    curves = [c for c in iter_fcurves(action) if c.data_path.endswith(".location") and c.array_index == 1]
    if not curves:
        return []
    root = max(curves, key=lambda c: abs(c.keyframe_points[-1].co[1] - c.keyframe_points[0].co[1]) if c.keyframe_points else 0)
    start, end = action.frame_range
    base = root.evaluate(start)
    fwd = [round(root.evaluate(f) - base, 4) for f in range(int(start), int(end) + 1, ANIM_STEP)]
    for kp in root.keyframe_points:
        kp.co[1] = 0.0
        kp.handle_left[1] = 0.0
        kp.handle_right[1] = 0.0
    root.update()
    return fwd


def render_peds(import_one_dff, import_ifp, apply_ifp_action, manifest: dict) -> None:
    for ped, cfg in PEDS.items():
        clear()
        objs = import_dff(import_one_dff, ped)
        multiply_material_colors()
        rig = next(o for o in objs if o.type == "ARMATURE")
        rig.rotation_euler = Euler((0.0, 0.0, heading_to_rot(cfg["heading"])))
        created = {a.name for a in import_ifp(str(SRC / "ped.ifp"), bpy.context)}
        # a origem do pedestre do GTA é a pélvis: os pés (na pose parada) vão para z = 0
        ok, msg = apply_ifp_action("IDLE_stance", rig, bpy.context)
        if not ok:
            raise RuntimeError(msg)
        rig.animation_data.action = bpy.data.actions["IDLE_stance"]
        bpy.context.scene.frame_set(int(bpy.data.actions["IDLE_stance"].frame_range[0]))
        mesh = next(o for o in objs if o.type == "MESH")
        dg = bpy.context.evaluated_depsgraph_get()
        ev = mesh.evaluated_get(dg)
        low = min((ev.matrix_world @ v.co).z for v in ev.data.vertices)
        rig.location.z -= low
        frame_camera(Vector((0.0, 0.0, 0.8)), 3.2, 2.6)
        anchor = ground_px(Vector((0.0, 0.0, 0.0)))
        anims = {}
        all_paths = []
        spans = {}
        for anim in cfg["anims"]:
            if anim not in created:
                raise RuntimeError(f"ped.ifp não tem {anim}")
            ok, msg = apply_ifp_action(anim, rig, bpy.context)
            if not ok:
                raise RuntimeError(msg)
            action = bpy.data.actions[anim]
            fwd = strip_root(action)
            rig.animation_data.action = action
            start, end = action.frame_range
            first = len(all_paths)
            for f in range(int(start), int(end) + 1, ANIM_STEP):
                bpy.context.scene.frame_set(f)
                p = TMP / f"{ped}_{anim}_{f:03d}.png"
                render_to(p)
                all_paths.append(p)
            spans[anim] = (first, len(all_paths) - first)
            anims[anim] = {"primeiro": first, "quadros": len(all_paths) - first, "fps": 30 // ANIM_STEP,
                           "laco": anim in LOOPS, "avanco_m": fwd}
        finish(all_paths, anchor, OUT / f"{ped}.png", 12, {"anims": anims, "ancora_quadro": anims["IDLE_stance"]["primeiro"]},
               "pedestres", ped)
        print(f"FUSAO ped {ped} {len(all_paths)} quadros")


def main() -> None:
    verify_pin()
    sys.path.insert(0, str(INU_REPOSITORY))
    import INU_tools
    INU_tools.register()
    from INU_tools.ops.dff_import import import_one_dff
    from INU_tools.ops.ifp_import import apply_ifp_action, import_ifp
    from INU_tools.ops.txd_import import import_txd
    only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    setup_scene()
    OUT.mkdir(parents=True, exist_ok=True)
    mpath = OUT / "manifest.json"
    manifest = json.loads(mpath.read_text()) if mpath.is_file() else {}
    manifest.update({"fonte": "GTA San Andreas (Rockstar Games): gta3.img, vehicle.txd, carcols.dat, ped.ifp",
                     "px_por_m": PX_PER_M, "escala_no_jogo": 2})
    manifest.setdefault("props", {})
    manifest.setdefault("pedestres", {})
    if not only or "props" in only:
        render_props(import_one_dff, manifest)
    if not only or "carro" in only:
        render_car(import_one_dff, import_txd, manifest)
    if "taxi" in only:
        # vehicle.txd tem as texturas comuns; o taxi.txd (se houver) acrescenta as próprias
        render_car(import_one_dff, import_txd, manifest, "taxi", "vehicle", TAXI_COLORS, "taxi", (6, 1), 4.4)
    if "semaforo_teste" in only:
        render_props(import_one_dff, manifest, {n: (-25.0,) for n in SEMAFORO_CANDIDATOS}, teste=True)
    if "semaforo" in only:
        render_props(import_one_dff, manifest, {"semaforo": (SEMAFORO_YAW,)}, {"semaforo": SEMAFORO_MODELO})
    if not only or "peds" in only:
        render_peds(import_one_dff, import_ifp, apply_ifp_action, manifest)
    mpath.write_text(json.dumps(manifest, indent=1, ensure_ascii=False) + "\n")
    jobs = TMP / "jobs.json"
    jobs.write_text(json.dumps(JOBS))
    subprocess.check_call(["python3", str(ROOT / "tools/gta/montar_fusao.py"), str(jobs), str(mpath)])
    print(f"FUSAO escreveu {mpath}")


main()
