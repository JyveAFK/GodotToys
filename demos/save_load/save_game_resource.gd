class_name SaveGameResource
extends Resource
## Alternative save format: a custom Resource written with ResourceSaver.
##
## Pros: typed @export fields, saves engine types (Vector3, Color, arrays of
##       Resources) with zero conversion code, .tres is human-readable.
## Cons: SECURITY - a .tres/.res file can embed a script that runs when it's
##       loaded. Never load resource saves that players can share/download.
##       Prefer JSON (SaveManager) for anything that leaves the player's PC.

@export var strPlayerName := ""
@export var intGold := 0
@export var fltPlayTime := 0.0
@export var vc2TokenPositionArray: Array[Vector2] = []
@export var colTokenColorArray: Array[Color] = []
@export var strSavedAt := ""
