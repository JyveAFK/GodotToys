# Code map

Godot 4.7 / GDScript (variables follow the naming rule in CLAUDE.md: `fltSpeed`, `nodPlayer`...). A launcher (`ui/main_menu.tscn`) lists demos from `demos/demo_registry.gd`; each demo is a scene that builds most of its content in code. Shared services are **autoloads** (`autoload/`), reusable building blocks are in `core/` and `ui/`, and each feature's own code lives in its `demos/<feature>/` folder. Systems talk through `EventBus` signals rather than calling each other. For the feature-by-feature table, conventions and Godot 4 gotchas, see [README.md](README.md).

## Autoloads (`autoload/`, load order as in project.godot)

| Script | Job | Connects to |
|---|---|---|
| `event_bus.gd` | Global signals only (pickups, kills, locations, dialogue, gold, saves, settings) | Emitted/consumed everywhere |
| `input_setup.gd` | `DEFAULT_ACTIONS` input table, runtime remapping | `tools/write_input_map.gd` copies it into project.godot; `Settings` stores remaps |
| `settings.gd` | `user://settings.cfg` (ConfigFile): audio, video, gameplay, remaps | `AudioManager` buses, `InputSetup`, `ui/settings_menu.gd` |
| `audio_manager.gd` | Creates Music/SFX buses, SFX pool, 3D one-shots, music crossfade, generated `beep()` | Used by most demos for feedback sounds |
| `game_state.gd` | Persistent data: name, gold, flags, the player `Inventory` | Serialized by `SaveManager`; includes `QuestManager` state |
| `quest_manager.gd` | Data-defined quests advanced by `EventBus` events | `GameState.intGold` rewards; started from dialogue actions |
| `save_manager.gd` | JSON save slots, encryption, atomic writes, versioning, "persist" group | `GameState.to_dict/from_dict`; nodes with `save_data()/load_data()` |
| `scene_loader.gd` | Fade + threaded scene change with progress | Called by the menu, pause menu, demos |
| `demo_overlay.gd` | Help text, F1 back to menu, F3 performance overlay | Demos call `set_help()` |

## Core building blocks (`core/`)

- `layers.gd` – physics/render layer constants (`Layers.PLAYER`...), matching project.godot.
- `components/` – `HealthComponent` (+ `find_in()`), `Hitbox2D`/`Hurtbox2D`, `ObjectPool` (owns and frees its instances), `ShakeCamera2D`, `Rotator` (`@tool` example).
- `state_machine/` – `StateMachine` + `State` base; states switch by emitting `finished(name)`.
- `inventory/` – `ItemData` (Resource, `.tres` items in `demos/inventory/items/`), `ItemDatabase` (id lookup, runtime `register()`), `Inventory` (model only: stacking, move/merge, split, sort, to/from dict).
- `utils/level_builder.gd` – static helpers that build environments, floors, boxes, ramps, 2D rects; used by nearly every demo.

## Shared UI (`ui/`)

`main_menu.gd` (builds buttons from `DemoRegistry`) · `pause_menu.tscn/.gd` (drop-in, opens `SettingsMenu`) · `settings_menu.gd` (tabs + key remapping) · `player_hud.gd` (crosshair, interaction prompt, health bar, toast).

## Demos (`demos/<folder>/`)

| Folder | Key scripts | Builds on |
|---|---|---|
| `player_fps` | `player_fps.gd` (controller + "interactable" raycast contract) | Reused by vehicle, interaction, enemy_ai |
| `player_third_person` | `player_third_person.gd` (SpringArm3D) | Reused by day_night, minimap |
| `platformer_2d` | `player_platformer.gd` | `EventBus` coins |
| `vehicle` | `car.gd` (VehicleBody3D, faces +Z), `ball_car.gd` (rolling ball, model faces -Z), `chase_camera.gd`, `vehicle_demo.gd` (enter/exit) | `PlayerFPS`, `PlayerHUD` |
| `topdown_shooter` | `player_topdown.gd`, `enemy_topdown.gd`, `bullet.gd` | `ObjectPool`, hit/hurtboxes, `HealthComponent`, `shaders/hit_flash.gdshader` |
| `enemy_ai` | `enemy_3d.gd` + `states/` (patrol, chase, attack, dead), `hitscan_weapon.gd` | `StateMachine`, `HealthComponent`, runtime navmesh bake |
| `interaction` | `door.gd`, `light_switch.gd`, `pickup.gd`, `chest.gd` (persist) | `PlayerFPS` contract, `GameState.objInventory` |
| `inventory` | `inventory_grid_ui.gd`, `inventory_slot_ui.gd` (drag & drop) | `core/inventory`, `SaveManager` |
| `dialogue` | `dialogue_runner.gd` (logic), `dialogue_box.gd` (UI), `merchant.json`, `guard.json` | `GameState`, `QuestManager`, `ItemDatabase` |
| `quests` | `quest_demo.gd` (UI only) | `QuestManager`, `EventBus` |
| `ship_builder` | `ship.tscn` (mount points placed here), `mount_point.gd` (`@tool`, rules), `ship_part.gd`, `part_catalog.gd` (part data + placeholder meshes), `ship_builder_demo.gd` (picking, drag/snap/swap, JSON save/load) | `Layers`, `Rotator` |
| `save_load` | `draggable_token.gd` (persist), `save_game_resource.gd` | `SaveManager` |
| `settings_menu`, `pause_menu` | small wrappers | `ui/settings_menu.gd`, `ui/pause_menu.tscn` |
| `day_night` | `day_night_cycle.gd` (reusable) | |
| `minimap` | `minimap_demo.gd`, `minimap_circle.gdshader` | Render layers, `PlayerThirdPerson` |
| `subviewport` | `subviewport_demo.gd` (input forwarding), `diorama.tscn` (own World3D), `hud_panel.tscn` | |
| `shaders` | `toon`, `outline`, `interior_mapping`, `dissolve`, `fresnel_rim`, `water_wave`, `hit_flash` `.gdshader` | `Rotator` |
| `particles` | `particle_factory.gd` (sparks, fire, smoke, embers, explosion) | `Rotator` |
| `procedural_mesh` | `terrain_generator.gd` (SurfaceTool, MultiMesh) | |
| `localization` | `translations.csv` (registered in project.godot) | |
| `async_loading`, `tweens`, `threading`, `http`, `multiplayer` (`mp_player.gd`) | one demo script each | |

## Tests and tools

- `tests/run_tests.gd` – unit and behaviour tests (`test_*` methods), exit code for CI. `tests/smoke_test.gd` – opens every registered demo.
- `tools/write_input_map.gd` – CLI: writes `InputSetup.DEFAULT_ACTIONS` to project.godot. `tools/editor/scene_report.gd` – EditorScript example. `tools/godot_docs_to_md.py` – converts Godot's class reference XML to Markdown (not part of the game).

## Reusing code in another project

`core/` has no autoload dependencies. `HealthComponent`, `Hitbox2D`/`Hurtbox2D`, `StateMachine`/`State`, `ObjectPool`, `ShakeCamera2D` and `Rotator` copy as-is. `LevelBuilder` needs `core/layers.gd`. `Inventory` needs `ItemData` + `ItemDatabase` (change `ItemDatabase.ITEMS_DIR` to your items folder). Demo scripts call autoloads by name (`EventBus`, `GameState`, `AudioManager`, `Settings`, `InputSetup`): copy those autoloads too, or remove the calls. Input actions must exist (copy `input_setup.gd` or define the same action names).

## Where to start for common jobs

- **Add a demo:** make `demos/<name>/<name>_demo.tscn`, add an entry to `demos/demo_registry.gd`, call `DemoOverlay.set_help()`; the smoke test picks it up automatically.
- **New input action:** `autoload/input_setup.gd` → run `tools/write_input_map.gd`.
- **New item:** add a `.tres` in `demos/inventory/items/` (`ItemData`).
- **New ship part or mount:** `part_catalog.gd` (`PARTS`, `build_visual`), mount points in `ship.tscn`.
- **Something saveable:** add it to the `"persist"` group with `save_data()/load_data()`, or extend `GameState.to_dict()`.
- **New global event:** add a signal to `autoload/event_bus.gd`.
- **Change a car's handling:** exports at the top of `car.gd` / `ball_car.gd`.
