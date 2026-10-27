# Proposed placement pass (review only)

These are suggested destinations for the preview props. They are not applied to
`scripts/world/dc_layouts.gd` or any manifest.

| Room | Prop | Layer | Reason |
| --- | --- | --- | --- |
| `saguao` | `access_sign` | wall/back | transition marker above the elevator/entry route |
| `saguao` | `coffee_station` | mid | landmark near reception without narrowing the player lane |
| `saguao` | `paper_stack` | floor | small readable clutter beside reception, outside the walkable center |
| `salao` | `printer_terminal` | mid | interactable beside desks/file storage; screen faces camera |
| `salao` | `cable_bundle` | front | controlled foreground occlusion near server equipment, never across the main route |
| `laboratorio` | `printer_terminal` | mid | technical prop near the desk/server group |
| `gabinete` | `coffee_station` | mid | office landmark beside the executive desk, leaving the elevator lane clear |

Placement constraints for the next pass:

1. Keep the center of each room readable as a combat lane.
2. Keep floor footprints on the existing ground line; no floating props.
3. Use the front layer only for shallow silhouettes that do not hide the player.
4. Do not add logos or sitcom-specific branding; office identity stays in the prop language.
