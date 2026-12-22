# Godot Reference Project

A library of features that games and apps commonly need, written for **Godot 4.7 / GDScript**. Each demo covers one feature, and everything runs from a single launcher. It isn't a game. It's working, commented code for you (or a local LLM) to read, copy from and search.

- Every script is statically typed and commented to explain *why*, not just *what*.
- No imported art or audio. Geometry, textures and sounds are generated in code, so the project is small, has no third-party assets, and everything it does is visible in the scripts.
- Every demo was run in Godot 4.7.2. A test suite and a smoke test are included.

## Running it

1. Open the folder in Godot 4.7+ (Project Manager > Import > pick `project.godot`).
2. Press F5. The main menu lists every demo.
3. In any demo: **F1** returns to the menu, **F3** toggles the performance overlay, **Esc** pauses (in 3D demos).

## Feature index

| Feature | Where | Key APIs / ideas |
|---|---|---|
| First-person controller | `demos/player_fps/player_fps.gd` | CharacterBody3D, coyote time, jump buffer, crouch + ShapeCast3D ceiling check, head bob, FOV kick, pushing RigidBodies, interaction raycast |
| Third-person controller | `demos/player_third_person/` | SpringArm3D camera, camera-relative movement, `lerp_angle` turning, zoom |
| 2D platformer | `demos/platformer_2d/` | CharacterBody2D, variable jump, wall slide/jump, one-way collision, AnimatableBody2D moving platforms, squash & stretch |
| Vehicles + enter/exit | `demos/vehicle/car.gd`, `demos/vehicle/ball_car.gd` | Two methods side by side: VehicleBody3D/VehicleWheel3D simulation, and the arcade "rolling ball" car (one sphere RigidBody3D + a visual model aligned to the ground). Chase camera, handing control between "pawns" |
| Top-down shooter | `demos/topdown_shooter/` | ObjectPool bullets, Hitbox2D/Hurtbox2D, HealthComponent, hit-flash shader, damage numbers, CPUParticles2D, trauma screen shake, waves |
| Enemy AI | `demos/enemy_ai/` | NavigationRegion3D runtime bake, NavigationAgent3D, StateMachine (Patrol/Chase/Attack/Dead), FOV + line-of-sight raycast, hitscan weapon |
| Interaction | `demos/interaction/` | "interactable" group contract, doors (AnimatableBody3D), locked door + key, light switch, pickups, chest that remembers being looted |
| Ship loadout builder | `demos/ship_builder/` | Mouse picking with ray queries, drag & drop in 3D with snapping, mount rules (category + size) on Marker3D mount points placed in `ship.tscn`, swapping, rotating, reparenting parts to mounts, saving/loading the loadout as JSON with validation |
| Inventory | `core/inventory/`, `demos/inventory/` | ItemData custom Resource (.tres), stacking/splitting/sorting model, grid UI with drag & drop between two inventories, save/load |
| Dialogue | `demos/dialogue/` | JSON dialogue trees, typewriter text, choices with conditions, flags/gold/item/quest actions |
| Quests | `autoload/quest_manager.gd`, `demos/quests/` | Data-driven quests advanced by EventBus signals, ordered objectives, rewards |
| Save / load | `autoload/save_manager.gd`, `demos/save_load/` | JSON slots, encryption, atomic writes, versioned saves + migration, "persist" group, Resource-based saves (and why they're risky) |
| Settings | `autoload/settings.gd`, `ui/settings_menu.gd` | ConfigFile, audio bus volume (linear to dB), fullscreen/vsync/render scale/max FPS, key remapping |
| Input | `autoload/input_setup.gd` | Actions defined in one table, written to project.godot, runtime remapping, gamepad + keyboard |
| Pause menu | `ui/pause_menu.tscn` | `get_tree().paused`, `process_mode` (PAUSABLE / ALWAYS / WHEN_PAUSED) |
| Scene transitions | `autoload/scene_loader.gd` | Fade, threaded loading with progress, `change_scene_to_packed` |
| Async loading | `demos/async_loading/` | `ResourceLoader.load_threaded_request` / `_get_status` / `_get` |
| Localization | `demos/localization/` | CSV translations, `tr()`, placeholders, live locale switching, NOTIFICATION_TRANSLATION_CHANGED |
| Tweens & animation | `demos/tweens/` | Sequence/parallel/loops, easing gallery, `tween_method`, awaiting tweens, AnimationPlayer built in code (value + method tracks) |
| Day/night cycle | `demos/day_night/` | Sun rotation, Gradient-driven sky colours, signals for lamps |
| SubViewports | `demos/subviewport/` | A separate 3D scene (`diorama.tscn`, `own_world_3d`) on a TV screen, a 2D HUD scene on a 3D panel with mouse input forwarded via `push_input`, picture-in-picture from the same texture |
| Minimap | `demos/minimap/` | SubViewport + orthographic camera, render layers (`cull_mask`), circular mask shader |
| Procedural mesh | `demos/procedural_mesh/` | SurfaceTool + FastNoiseLite terrain, trimesh collision, MultiMesh scattering, ArrayMesh from raw arrays |
| Shaders | `demos/shaders/` | Anime cel shading (custom `light()`) + inverted-hull outline as `next_pass`, interior mapping (fake rooms behind a flat window), dissolve, fresnel rim, vertex-wave water, canvas_item hit flash |
| Particles | `demos/particles/particle_factory.gd` | GPUParticles3D built in code: sparks (velocity-aligned, bounce off GPUParticlesCollisionBox3D), fire, smoke, embers, one-shot explosion; colour ramps, scale curves, turbulence, additive vs alpha blending, glow |
| Threads | `demos/threading/` | WorkerThreadPool group tasks with progress, Thread + Mutex + Semaphore job queue, `call_deferred` |
| HTTP | `demos/http/` | HTTPRequest GET, JSON parsing, error handling, downloading to a file |
| Multiplayer | `demos/multiplayer/` | ENetMultiplayerPeer, MultiplayerSpawner, MultiplayerSynchronizer, `@rpc` chat |
| Audio | `autoload/audio_manager.gd` | Creating buses in code, SFX player pool, 3D one-shots, music crossfade, generating AudioStreamWAV |
| Debug overlay | `autoload/demo_overlay.gd` | `Performance` monitors (FPS, draw calls, memory) |
| Editor tooling | `core/components/rotator.gd`, `tools/editor/scene_report.gd` | `@tool` scripts, configuration warnings, EditorScript batch jobs |
| Command-line tools | `tools/write_input_map.gd` | `extends SceneTree` scripts run with `godot --headless -s` |

## Architecture and conventions

**Autoloads** (Project Settings > Globals), in load order:

| Name | Job |
|---|---|
| `EventBus` | Global signals only. Decouples gameplay from quests, UI, audio. |
| `InputSetup` | Input action table, remapping. |
| `Settings` | Player settings in `user://settings.cfg`. |
| `AudioManager` | SFX pool, music, generated beeps. |
| `GameState` | Data that survives scene changes: name, gold, flags, inventory. |
| `QuestManager` | Quest definitions and progress. |
| `SaveManager` | Save slots. |
| `SceneLoader` | Fade + threaded scene changes. |
| `DemoOverlay` | Help text, F1/F3 handling. |

**Naming rule for variables** (members, exported properties, parameters, locals, loop and lambda variables):

camelCase with a type prefix, so every use shows the type.

| Prefix | Type | Example |
|---|---|---|
| `str` | String, StringName, NodePath | `strPlayerName` |
| `int` | int, and enums (incl. `Error`, `Key`, own enums) | `intAmount` |
| `flt` | float | `fltWalkSpeed` |
| `bol` | bool | `bolIsOpen` |
| `vc3` / `vc2` | Vector3(i) / Vector2(i) | `vc3Direction` |
| `dic` | Dictionary | `dicSaveData` |
| `col` | Color | `colTint` |
| `trn` | Transform3D/2D, Basis, Quaternion | `trnBlended` |
| `nod` | anything that is a Node (engine or own class) | `nodPlayer`, `nodHealth` |
| `res` | anything that is a Resource (meshes, materials, ItemData, InputEvent...) | `resItem` |
| `obj` | other objects (Inventory, Tween, Callable, Rect2...) and untyped Variant values | `objTween` |

- Arrays take the element's prefix and end in `Array`: `strNameArray`, `intRowArray`, `nodMountArray`, `dicSlotArray`.
- Private members and unused parameters keep their leading underscore: `_fltCooldown`, `_fltDelta`.
- Use `int` in GDScript (`lng` is only for C# longs).
- Not renamed: function and signal names (and signal parameters), constants (`UPPER_CASE`), enums, engine properties, and third-party/addon code.
- Dictionary keys and save-file keys are data, not variables: they stay `snake_case` (`dicSlot.amount`, `"player_name"` in saves), so existing save files keep loading.
- Every variable is statically typed: explicit (`var fltSpeed: float`) or inferred (`var fltSpeed := 5.0`). Give loop variables a type when the list is a literal or untyped (`for intSide: int in [-1, 1]`).

**Patterns used throughout:**

- **Composition over inheritance.** Behaviour comes from small nodes you add: `HealthComponent`, `Hitbox2D`/`Hurtbox2D`, `ObjectPool`, `StateMachine`.
- **Signals go up, calls go down.** Children emit signals and parents call methods on children. Unrelated systems talk through `EventBus`.
- **Duck-typed contracts with groups.** For example, anything in the `"interactable"` group with an `interact()` method can be used by the player. Anything in the `"persist"` group with `save_data()`/`load_data()` is saved.
- **Model and view are separate.** `Inventory` and `DialogueRunner` have no UI code, so they can be tested headless and shown by any UI.
- **Frame-rate-independent smoothing** with `lerp(a, b, 1.0 - exp(-fltSpeed * fltDelta))`.
- **Physics layers** are named in project.godot and exposed as constants in `core/layers.gd` (`Layers.PLAYER`, `Layers.WORLD`...).

**Gotchas these demos handle** (all things LLMs commonly get wrong for Godot 4):

- Godot 4 names: `CharacterBody3D` (not KinematicBody), `velocity` + `move_and_slide()` with no arguments, `@export`/`@onready` annotations, `signal.emit()`/`signal.connect(callable)`, `Tween` from `create_tween()` (not a node), `instantiate()` (not `instance()`), `FileAccess`/`DirAccess` (not File/Directory).
- `VehicleBody3D` drives along **+Z**, while cameras and characters face **-Z**.
- `:=` can't infer a type from a Variant (dictionary/array element). Write `var intCount: int = dicData["count"]`.
- Disabling collision objects inside a physics callback must be deferred (see `ObjectPool.release`).
- Sub-resources are shared between scene instances. Duplicate before mutating (see the crouch capsule).
- `remap()` is a global function, so don't name your own methods `remap`.
- One key press reaches every node's `_unhandled_input` until something calls `get_viewport().set_input_as_handled()`. Without that, the E that gets you *into* a car also gets you straight back *out* (see `PlayerFPS._unhandled_input`).
- Nodes using `top_level = true` detach from their parent's transform. Position the parent *before* `add_child()` (see `BallCar`).
- Input events arrive in window pixels; `Camera3D.unproject_position()` returns viewport pixels. Convert with `get_viewport().get_screen_transform()` when synthesizing events (see the tests).
- A SubViewport camera sees the main world unless the SubViewport has `own_world_3d = true`.
- GPU particles only collide with `GPUParticlesCollision*` nodes, not with physics bodies. Additive particles add up, so keep per-particle alpha low or the centre turns white.

## Tests

```
godot --headless res://tests/run_tests.tscn     # unit tests, exit code 0 = pass
godot res://tests/smoke_test.tscn               # opens every demo for 1.5 s, watch for errors
```

## Using this with a local LLM

- Index the whole folder **except `.godot/`** (that's Godot's import cache).
- Pair it with the class reference converted by `godot_docs_to_md.py`. The API docs answer "what does this method do" and this project answers "how do I put it together".
- `README.md` (this file) is the best entry point for retrieval. The table above maps tasks to files.
- To fine-tune instead of (or as well as) retrieval, the scripts here make good examples: each one is self-contained and commented.

## Regenerating the input map

Edit `DEFAULT_ACTIONS` in `autoload/input_setup.gd`, then:

```
godot --headless -s res://tools/write_input_map.gd
```
