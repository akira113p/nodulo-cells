# Subsolo visual pass — verification

Final capture and automated evidence for the approved industrial Data Center kit.

- `contact_sheet.png`: 17 runtime captures covering the seven Subsolo areas.
- `areas/`: full-resolution 1280×720 captures.
- `project_doctor.json`: Godot Clarity Project Doctor; 0 errors and 0 warnings.
- `import.log`: clean Godot 4.7.2 headless import.
- `godot_tests.log`: all eight `test_subsolo_*` scripts passed.
- `python_tests.log`: 102 Python tests passed; one opt-in slow determinism test skipped.

The capture shows the final 32 px structural grid, per-area visual profiles, vendor-derived
floor/platform/rack/pipe/vent assets, and the layered chase fire wall. Gameplay geometry and
the hazard authority remain in `data/subsolo_mapa.json` and `Fuga.fogo_x(t)` respectively.
