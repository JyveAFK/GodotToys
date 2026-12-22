class_name Layers
## Physics layer bit values, matching [layer_names] in project.godot.
##
## Use these instead of magic numbers:
##     collision_layer = Layers.PLAYER
##     collision_mask = Layers.WORLD | Layers.ENEMY
## Layer N in the editor UI is bit (N - 1), i.e. value 1 << (N - 1).

const WORLD := 1 << 0          # layer 1
const PLAYER := 1 << 1         # layer 2
const ENEMY := 1 << 2          # layer 3
const INTERACTABLE := 1 << 3   # layer 4
const PROJECTILE := 1 << 4     # layer 5
const PICKUP := 1 << 5         # layer 6

## 3D render (visual) layers, used by Camera3D.cull_mask and VisualInstance3D.layers.
const RENDER_DEFAULT := 1 << 0
const RENDER_MINIMAP_ONLY := 1 << 1
