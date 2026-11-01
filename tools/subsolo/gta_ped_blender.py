"""Converte um ped do GTA SA (DFF + TXD extraídos do gta3.img) em .glb com a animação parada do ped.ifp, via Blender + INU Tools
(o mesmo importador fixado de tools/convert_gta_cj_blender.py). Rodar com o Blender, não com o CPython:

  blender --background --factory-startup --python tools/subsolo/gta_ped_blender.py -- <pasta com id.dff/id.txd> <id> <saida.glb> <idle> <gesto>

Entrada e saída são locais; nada é baixado nem redistribuído.
"""
import json
import subprocess
import sys
from pathlib import Path

import bpy

INU = Path("/home/samuel/Documents/Codex/2026-10-25/cha/work/reference/INU_Tools-GTA-Blender")
INU_COMMIT = "4389b708994c708da49b29cff66c991661d10d38"
PED_IFP = Path("/home/samuel/Documents/Codex/2026-10-25/cha/work/gta_sa_thirore_extracted/anim/ped.ifp")


def main() -> None:
    pasta, pid, saida, idle, gesto = sys.argv[sys.argv.index("--") + 1:]
    atual = subprocess.check_output(["git", "-C", str(INU), "rev-parse", "HEAD"], text=True).strip()
    if atual != INU_COMMIT:
        raise RuntimeError("INU Tools fora do commit fixado: %s" % atual)
    sys.path.insert(0, str(INU))
    import INU_tools
    INU_tools.register()
    from INU_tools.ops.dff_import import import_one_dff
    from INU_tools.ops.ifp_import import apply_ifp_action, import_ifp

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    stats = {"imported": 0, "errors": [], "warnings": [], "infos": [], "txd_paths": set(), "txd_loaded": 0}
    antes = set(bpy.context.scene.objects)
    for rotulo in import_one_dff(str(Path(pasta) / ("%s.dff" % pid)), bpy.context, stats, import_game="SA", skip_2dfx=True):
        print("PED", rotulo)
    novos = set(bpy.context.scene.objects) - antes
    malhas = [o for o in novos if o.type == "MESH"]
    rigs = [o for o in novos if o.type == "ARMATURE"]
    print("PED malhas", len(malhas), "rigs", len(rigs), "txd", stats["txd_loaded"], "erros", stats["errors"])
    if stats["errors"] or not malhas or len(rigs) != 1:
        raise RuntimeError("importação do ped falhou")
    rig = rigs[0]
    for m in malhas:
        for slot in m.material_slots:
            mat = slot.material
            if mat and mat.use_nodes:
                for n in mat.node_tree.nodes:
                    if n.type == "TEX_IMAGE":
                        n.interpolation = "Closest"
    criadas = {a.name for a in import_ifp(str(PED_IFP), bpy.context)}
    info = {}
    if rig.animation_data is None:
        rig.animation_data_create()
    for nome in (idle, gesto):
        if nome not in criadas:
            raise RuntimeError("ped.ifp não tem " + nome)
        ok, msg = apply_ifp_action(nome, rig, bpy.context)
        if not ok:
            raise RuntimeError(msg)
        acao = bpy.data.actions.get(nome)
        ini, fim = acao.frame_range
        faixa = rig.animation_data.nla_tracks.new()
        faixa.name = nome
        faixa.strips.new(nome, int(ini), acao)
        rig.animation_data.action = None
        info[nome] = {"frames": [ini, fim], "segundos": (fim - ini) / 30.0}
    for outra in list(bpy.data.actions):
        if outra.name not in (idle, gesto):
            bpy.data.actions.remove(outra)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    for m in malhas:
        m.select_set(True)
    bpy.context.view_layer.objects.active = rig
    r = bpy.ops.export_scene.gltf(filepath=saida, check_existing=False, export_format="GLB", export_image_format="AUTO",
                                  export_texcoords=True, export_normals=True, export_materials="EXPORT", export_animations=True,
                                  export_animation_mode="NLA_TRACKS", export_frame_range=False, export_force_sampling=True,
                                  export_skins=True, export_all_influences=False, export_def_bones=True, export_yup=True,
                                  export_apply=False, use_selection=True)
    if "FINISHED" not in r:
        raise RuntimeError("exportação falhou: %s" % r)
    Path(saida).with_suffix(".anim.json").write_text(json.dumps({"fonte": "GTA San Andreas anim/ped.ifp", "fps": 30, "animacoes": info}, indent=1))
    print("PED escrito", saida)


main()
