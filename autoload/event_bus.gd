extends Node
## Global signal hub ("event bus") - autoloaded as `EventBus`.
##
## Systems that shouldn't know about each other talk through here. A coin
## doesn't need a reference to the quest system; it just emits
## `EventBus.item_picked_up.emit(&"coin", 1)` and anything interested connects:
##     EventBus.item_picked_up.connect(_on_item_picked_up)
##
## Keep this file to *signals only*. If you need state, put it in GameState.
## The @warning_ignore lines silence "signal declared but never emitted in this
## class" - expected here, since other scripts emit them.

@warning_ignore("unused_signal")
signal item_picked_up(item_id: StringName, amount: int)
@warning_ignore("unused_signal")
signal enemy_killed(enemy_type: StringName)
@warning_ignore("unused_signal")
signal location_reached(location_id: StringName)
@warning_ignore("unused_signal")
signal dialogue_started(dialogue_id: StringName)
@warning_ignore("unused_signal")
signal dialogue_finished(dialogue_id: StringName)
@warning_ignore("unused_signal")
signal flag_changed(flag: StringName, value: bool)
@warning_ignore("unused_signal")
signal gold_changed(new_amount: int)
@warning_ignore("unused_signal")
signal player_health_changed(current: float, maximum: float)
@warning_ignore("unused_signal")
signal game_saved(slot: int)
@warning_ignore("unused_signal")
signal game_loaded(slot: int)
@warning_ignore("unused_signal")
signal settings_changed()
