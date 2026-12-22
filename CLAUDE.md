# Notes for Claude

- Read [CODEMAP.md](CODEMAP.md) first to find the right files before searching the project.
- Any PR that adds, moves, renames or repurposes a script must update CODEMAP.md.
- New demos must be added to `demos/demo_registry.gd` (the menu and smoke test read it).
- Tests: `godot --headless res://tests/run_tests.tscn` (exit code 0 = pass).

## Naming rule (all GDScript in this project)

- Variables (members, exported properties, parameters, locals, loop and lambda variables) are camelCase with a type prefix:
  `str` (String/StringName/NodePath), `int` (int and enums), `flt` (float), `bol` (bool), `vc3` (Vector3), `vc2` (Vector2),
  `dic` (Dictionary), `col` (Color), `trn` (Transform/Basis/Quaternion), `nod` (nodes), `res` (resources), `obj` (own non-node classes, other objects, untyped Variant).
- Arrays use the element prefix and end in `Array`: `strUsefulArray`, `intNumberArray`, `nodMountArray`.
- Names must be clear words, not single letters (coordinates like `fltX` are fine). Keep a leading `_` for private members and unused parameters.
- Use `int` in GDScript; `lng` only in C#.
- Leave function names, signal names, constants and enums alone. Don't rename third-party/addon code.
- Dictionary keys and save-file keys stay `snake_case` (they are data; renaming them breaks existing saves).
- Every variable is statically typed (explicit type or `:=`). Type loop variables over literal or untyped lists.
- Full table with examples: README.md, "Architecture and conventions".
