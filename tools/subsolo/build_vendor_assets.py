#!/usr/bin/env python3
"""Build the small, palette-locked Subsolo runtime asset set.

The checked-in vendor packages are immutable source material.  This module is
the reproducible boundary between those packages and the textures Godot loads.
"""

from __future__ import annotations

import io
import hashlib
import json
import re
import zipfile
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[2]
VENDOR = ROOT / "assets" / "vendor" / "subsolo"
DEFAULT_OUTPUT = ROOT / "assets" / "sprites" / "subsolo" / "vendor"
PRIVATE_DEVKIDD = ROOT / "assets" / "vendor_local" / "subsolo" / "devkidd_fire_v3" / "Pixel Fire Asset Pack v3.2.zip"

ENV_PALETTE = (
    (8, 12, 23),
    (12, 19, 34),
    (18, 28, 47),
    (25, 39, 61),
    (34, 51, 75),
    (45, 65, 89),
    (59, 82, 106),
    (78, 101, 124),
    (101, 124, 144),
    (132, 151, 165),
    (174, 187, 193),
    (213, 219, 216),
    (19, 76, 86),
    (27, 116, 124),
    (45, 171, 174),
    (90, 221, 213),
    (116, 62, 35),
    (173, 91, 40),
    (227, 143, 48),
    (255, 201, 89),
    (76, 38, 70),
    (130, 58, 91),
)

ENV_COOL_PALETTE = ENV_PALETTE[:16] + ENV_PALETTE[20:]

FIRE_PALETTE = (
    (35, 8, 18),
    (75, 13, 23),
    (118, 20, 26),
    (165, 34, 27),
    (205, 57, 29),
    (235, 87, 31),
    (250, 126, 38),
    (255, 168, 54),
    (255, 207, 85),
    (255, 237, 153),
)


def _nearest(rgb: tuple[int, int, int], palette: tuple[tuple[int, int, int], ...]):
    r, g, b = rgb
    return min(
        palette,
        key=lambda p: (r - p[0]) ** 2 * 3 + (g - p[1]) ** 2 * 4 + (b - p[2]) ** 2 * 2,
    )


def _palette_lock(image: Image.Image, palette=ENV_PALETTE) -> Image.Image:
    source = image.convert("RGBA")
    result = Image.new("RGBA", source.size, (0, 0, 0, 0))
    locked = []
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for r, g, b, a in source.getdata():
        if a < 128:
            locked.append((0, 0, 0, 0))
            continue
        rgb = (r, g, b)
        chosen = cache.setdefault(rgb, _nearest(rgb, palette))
        locked.append((*chosen, 255))
    result.putdata(locked)
    return result


def _zip_image(archive: Path, member: str) -> Image.Image:
    with zipfile.ZipFile(archive) as package:
        return Image.open(io.BytesIO(package.read(member))).convert("RGBA")


def _crop(image: Image.Image, box: tuple[int, int, int, int]) -> Image.Image:
    return image.crop(box).convert("RGBA")


def _numbered_frame(name: str) -> int:
    match = re.search(r"_(\d+)\.png$", name)
    return int(match.group(1)) if match else -1


def _verify_vendor_lock() -> None:
    lock_path = VENDOR / "LOCK.json"
    lock = json.loads(lock_path.read_text(encoding="utf-8"))
    for package, metadata in lock["packages"].items():
        for relative, expected in metadata.get("files", {}).items():
            payload = VENDOR / package / relative
            if not payload.is_file():
                raise FileNotFoundError(f"missing locked vendor payload: {package}/{relative}")
            actual = hashlib.sha256(payload.read_bytes()).hexdigest()
            if actual != expected:
                raise ValueError(
                    f"vendor hash mismatch for {package}/{relative}: expected {expected}, got {actual}"
                )


def _devkidd_primary() -> Image.Image:
    archive = PRIVATE_DEVKIDD
    prefix = (
        "Pixel Fire Asset Pack v3.2/Pixel Fire Asset Pack  v3.2 Floored/"
        "Pixel Fire Asset Pack v3.2 Floored Red/Group 7 - 5/Group 7 - 5_"
    )
    if archive.is_file():
        with zipfile.ZipFile(archive) as package:
            names = sorted(
                (name for name in package.namelist() if name.startswith(prefix) and name.endswith(".png")),
                key=_numbered_frame,
            )
            frames = [Image.open(io.BytesIO(package.read(name))).convert("RGBA") for name in names]
        if len(frames) != 16:
            raise ValueError(f"expected 16 Devkidd fire frames, found {len(frames)}")
        strip = Image.new("RGBA", (32 * len(frames), 54), (0, 0, 0, 0))
        for index, frame in enumerate(frames):
            strip.alpha_composite(frame.crop((0, 10, 32, 64)), (index * 32, 0))
        return _palette_lock(strip, FIRE_PALETTE)

    # The license permits use inside a game but not redistribution of the raw
    # pack. A clean checkout therefore rebuilds around the checked-in in-game
    # derivative. Owners of the pack can place the ZIP at PRIVATE_DEVKIDD to
    # regenerate it from source.
    derivative = DEFAULT_OUTPUT / "fire_wall_primary.png"
    if not derivative.is_file():
        raise FileNotFoundError(
            f"Devkidd source is private; expected local ZIP at {PRIVATE_DEVKIDD} "
            f"or checked-in game derivative at {derivative}"
        )
    image = Image.open(derivative).convert("RGBA")
    if image.size != (512, 54):
        raise ValueError(f"unexpected Devkidd derivative size: {image.size}")
    return _palette_lock(image, FIRE_PALETTE)


def _stealthix_embers() -> Image.Image:
    return _palette_lock(
        _zip_image(VENDOR / "stealthix_fires" / "Fires.zip", "Fireball_68x9.png"),
        FIRE_PALETTE,
    )


def _asset(path: str, w: int, h: int, frames: int, fps: float, source: str, role: str, columns=1, rows=1):
    return {
        "path": path,
        "w": w,
        "h": h,
        "frames": frames,
        "fps": fps,
        "source": source,
        "role": role,
        "columns": columns,
        "rows": rows,
    }


def build(output_root: Path = DEFAULT_OUTPUT) -> dict:
    """Build all runtime sprites into *output_root* and return the manifest."""
    _verify_vendor_lock()
    output_root = Path(output_root)
    output_root.mkdir(parents=True, exist_ok=True)

    industrial = _zip_image(
        VENDOR / "industrial_punk" / "IndustrialPunk_AssetPack.zip",
        "IndustrialPunk_Tileset.png",
    )
    industrial_72 = Image.open(VENDOR / "0x72_industrial" / "industrial.v2.png").convert("RGBA")
    ben_fire = Image.open(VENDOR / "ben_hickling_fire" / "fire4_64.png").convert("RGBA")

    images = {
        "wall_panel": _palette_lock(_crop(industrial, (288, 0, 304, 16)), ENV_COOL_PALETTE),
        "floor_tile": _palette_lock(_crop(industrial, (0, 80, 16, 96)), ENV_COOL_PALETTE),
        "platform_edge": _palette_lock(_crop(industrial_72, (0, 192, 48, 208)), ENV_COOL_PALETTE),
        "support_beam": _palette_lock(_crop(industrial_72, (192, 0, 240, 16)), ENV_COOL_PALETTE),
        "pipe_cluster": _palette_lock(_crop(industrial, (64, 112, 112, 144))),
        "vent_unit": _palette_lock(_crop(industrial, (144, 64, 176, 96)), ENV_COOL_PALETTE),
        "server_rack": _palette_lock(_crop(industrial, (288, 192, 320, 240)), ENV_COOL_PALETTE),
        "glass_panel": _palette_lock(_crop(industrial, (288, 64, 304, 80))),
        "fire_wall_primary": _devkidd_primary(),
        "fire_wall_secondary": _palette_lock(ben_fire, FIRE_PALETTE),
        "fire_embers": _stealthix_embers(),
    }

    # Tiles estruturais chegam em 16 px; o jogo trabalha visualmente em grade de
    # 32 px. Pré-escalar aqui evita milhares de draw calls e mantém nearest.
    for asset_id in ("wall_panel", "floor_tile", "platform_edge", "support_beam", "glass_panel"):
        image = images[asset_id]
        images[asset_id] = image.resize((image.width * 2, image.height * 2), Image.Resampling.NEAREST)

    entries = {
        "wall_panel": _asset("wall_panel.png", 32, 32, 1, 0, "industrial_punk", "wall_fill"),
        "floor_tile": _asset("floor_tile.png", 32, 32, 1, 0, "industrial_punk", "floor_fill"),
        "platform_edge": _asset("platform_edge.png", 96, 32, 1, 0, "0x72_industrial", "platform_edge"),
        "support_beam": _asset("support_beam.png", 96, 32, 1, 0, "0x72_industrial", "support"),
        "pipe_cluster": _asset("pipe_cluster.png", 48, 32, 1, 0, "industrial_punk", "pipe_detail"),
        "vent_unit": _asset("vent_unit.png", 32, 32, 1, 0, "industrial_punk", "vent_detail"),
        "server_rack": _asset("server_rack.png", 32, 48, 1, 0, "industrial_punk", "server_detail"),
        "glass_panel": _asset("glass_panel.png", 32, 32, 1, 0, "industrial_punk", "glass_fill"),
        "fire_wall_primary": _asset("fire_wall_primary.png", 32, 54, 16, 12, "devkidd_fire_v3", "hazard_front", 16, 1),
        "fire_wall_secondary": _asset("fire_wall_secondary.png", 64, 64, 60, 15, "ben_hickling_fire", "hazard_body", 10, 6),
        "fire_embers": _asset("fire_embers.png", 68, 9, 60, 18, "stealthix_fires", "hazard_embers", 10, 6),
    }

    for asset_id, image in images.items():
        image.save(output_root / entries[asset_id]["path"], format="PNG", optimize=False, compress_level=9)

    manifest = {"version": 1, "assets": entries}
    (output_root / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
    )
    return manifest


if __name__ == "__main__":
    built = build()
    print(f"built {len(built['assets'])} Subsolo runtime assets in {DEFAULT_OUTPUT}")
