# Asset Preview V1 — Dead Cells Office

This folder is an isolated art spike. Nothing here is referenced by the game,
the sprite manifest, the room layouts, or the data files.

The five props use a small shared ramp and dark selout so they read as one set:

- `paper_stack` — floor clutter / collectible anchor
- `printer_terminal` — mid-layer interactable
- `coffee_station` — mid-layer office landmark
- `cable_bundle` — foreground obstacle/occlusion prop
- `access_sign` — back/wall transition marker

Regenerate with:

```bash
python3 build.py
```

The board and the individual `@6x` PNGs are the review exports. Integration is
intentionally blocked until the user accepts the direction.
