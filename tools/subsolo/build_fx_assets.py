#!/usr/bin/env python3
"""Normaliza somente os VFX/SFX licenciados realmente usados pelo Subsolo."""

from __future__ import annotations

import hashlib
import io
import json
import shutil
import zipfile
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
DOWNLOADS = Path.home() / "Downloads"
DEFAULT_SPRITES = ROOT / "assets" / "sprites" / "subsolo" / "fx"
DEFAULT_AUDIO = ROOT / "assets" / "audio" / "subsolo_fx"
DEFAULT_SHADERS = ROOT / "assets" / "shaders" / "subsolo_fx"

SOURCE_ARCHIVES = {
    "plume": (DOWNLOADS / "plume-smoke-dust-debris-vfx-free-sampler.zip", "4503eafda0e5319e597f9c7ed715c01137caab51c26fcba3a431673b9746eae6"),
    "pyrecast": (DOWNLOADS / "pyrecast-godot-fire-vfx-free-sampler.zip", "c6a0b5b8d244e2dc69db78b07b0cf480d87f276178d6da6f11368722e7e43272"),
}

VISUAL_SPECS = {
    "smoke_wisp": ("plume", "sheets_rgba/thin-wisp.png", 256, 32, 24, 8, 4, 64, True, "smoke_loop"),
    "grinder_sparks": ("plume", "sheets_rgba/grinder-sparks.png", 256, 24, 24, 8, 3, 64, False, "machine_impact"),
    "plume_rock_shatter": ("plume", "sheets_rgba/rock-shatter.png", 256, 24, 24, 8, 3, 96, False, "metal_debris"),
    "plume_wood_splinters": ("plume", "sheets_rgba/wood-splinters.png", 256, 24, 24, 8, 3, 64, False, "office_debris"),
    "pyre_firestorm_wall": ("pyrecast", "sheets_rgba/firestorm-wall.png", 512, 40, 24, 8, 5, 128, True, "fire_wall_layer"),
    "pyre_siege_detonation": ("pyrecast", "sheets_rgba/siege-detonation.png", 512, 36, 26, 6, 6, 128, False, "important_explosion"),
}

VISUAL_ANCHORS = {
    "smoke_wisp": (0.5, 0.86),
    "grinder_sparks": (0.26, 0.4),
    "plume_rock_shatter": (0.5, 0.86),
    "plume_wood_splinters": (0.5, 0.5),
    "pyre_firestorm_wall": (0.5, 0.88),
    "pyre_siege_detonation": (0.5, 0.62),
}

AUDIO_SPECS = {}

SHADER_SPECS = {}


def _sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _verify_sources() -> None:
    for source, (path, expected) in SOURCE_ARCHIVES.items():
        if not path.is_file():
            raise FileNotFoundError(f"missing licensed source archive for {source}: {path}")
        actual = _sha(path)
        if actual != expected:
            raise ValueError(f"source hash mismatch for {source}: expected {expected}, got {actual}")


def _zip_bytes(source: str, member: str) -> bytes:
    with zipfile.ZipFile(SOURCE_ARCHIVES[source][0]) as archive:
        return archive.read(member)


def _sheet(source: str, member: str, source_cell: int, frames: int, columns: int, rows: int, target_cell: int) -> Image.Image:
    original = Image.open(io.BytesIO(_zip_bytes(source, member))).convert("RGBA")
    expected = (source_cell * columns, source_cell * rows)
    if original.size != expected:
        raise ValueError(f"unexpected sheet size for {source}/{member}: expected {expected}, got {original.size}")
    result = Image.new("RGBA", (target_cell * columns, target_cell * rows), (0, 0, 0, 0))
    for index in range(frames):
        sx = (index % columns) * source_cell
        sy = (index // columns) * source_cell
        frame = original.crop((sx, sy, sx + source_cell, sy + source_cell))
        if target_cell != source_cell:
            frame = frame.resize((target_cell, target_cell), Image.Resampling.NEAREST)
        result.alpha_composite(frame, ((index % columns) * target_cell, (index // columns) * target_cell))
    return result


def _write_bytes(path: Path, payload: bytes) -> dict:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(payload)
    return {"path": path.name, "sha256": _sha(path)}


def build(
    sprite_root: Path = DEFAULT_SPRITES,
    audio_root: Path = DEFAULT_AUDIO,
    shader_root: Path = DEFAULT_SHADERS,
) -> dict:
    _verify_sources()
    sprite_root, audio_root, shader_root = Path(sprite_root), Path(audio_root), Path(shader_root)
    sprite_root.mkdir(parents=True, exist_ok=True)
    audio_root.mkdir(parents=True, exist_ok=True)
    shader_root.mkdir(parents=True, exist_ok=True)

    assets = {}
    for asset_id, spec in VISUAL_SPECS.items():
        source, member, source_cell, frames, fps, columns, rows, cell, loop, role = spec
        image = _sheet(source, member, source_cell, frames, columns, rows, cell)
        path = sprite_root / f"{asset_id}.png"
        image.save(path, format="PNG", optimize=False, compress_level=9)
        assets[asset_id] = {
            "path": path.name,
            "w": cell,
            "h": cell,
            "frames": frames,
            "fps": fps,
            "columns": columns,
            "rows": rows,
            "loop": loop,
            "role": role,
            "source": source,
            "anchor": list(VISUAL_ANCHORS.get(asset_id, (0.5, 0.5))),
            "sha256": _sha(path),
        }

    audio = {}
    for audio_id, member in AUDIO_SPECS.items():
        payload = _zip_bytes("deadkey", "DEADKEY_Free_Sampler/OGG/" + member)
        audio[audio_id] = _write_bytes(audio_root / f"{audio_id}.ogg", payload)
        audio[audio_id]["source"] = "deadkey"

    shaders = {}
    for shader_id, member in SHADER_SPECS.items():
        shaders[shader_id] = _write_bytes(shader_root / f"{shader_id}.gdshader", _zip_bytes("conduit", member))
        shaders[shader_id]["source"] = "conduit"

    manifest = {"version": 1, "assets": assets, "audio": audio, "shaders": shaders}
    (sprite_root / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
    )
    return manifest


if __name__ == "__main__":
    built = build()
    print(f"built {len(built['assets'])} VFX, {len(built['audio'])} SFX and {len(built['shaders'])} shaders")
