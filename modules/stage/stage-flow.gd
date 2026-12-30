class_name StageFlow
extends RefCounted
## Input polling, aim-assist strength and the pending timer list for GameStage.
## Every timer a mode schedules through GameStage.schedule() runs through here.

var stage: GameStage
var _pending: Array[PendingCall] = []
var _aim_origins: Dictionary = {}


func _init(owner_stage: GameStage) -> void:
	stage = owner_stage


## Reads the input hub once per tick and hands each player their intent,
## aim targets and aim-assist strength.
func poll_inputs() -> void:
	if stage.input_hub == null:
		return
	_aim_origins.clear()
	for slot: int in stage.players.keys():
		var player := stage.players[slot] as Player
		if player != null and is_instance_valid(player):
			_aim_origins[slot] = player.get_aim_origin()
	stage.input_hub.poll(_aim_origins)
	var aim := current_aim_assist()
	for slot: int in stage.players.keys():
		var player := stage.players[slot] as Player
		if player != null and is_instance_valid(player):
			var intent := stage.input_hub.intent_for_slot(slot)
			if intent != null:
				player.intent = intent
			player.aim_targets = stage.aim_targets
			player.aim_assist = aim


## Aim-assist strength for players this tick: the mode override when set, else
## the profile default; zero when the player turned aim assist off.
func current_aim_assist() -> float:
	if stage.profile == null or not stage.profile.player.aim_assist_enabled:
		return 0.0
	return stage.aim_assist_override if stage.aim_assist_override >= 0.0 else stage.profile.player.aim_assist_default


func schedule(delay: float, callback: Callable) -> void:
	_pending.append(PendingCall.after(delay, callback))


func tick_pending(delta: float) -> void:
	var index := _pending.size() - 1
	while index >= 0 and index < _pending.size():
		var pending := _pending[index]
		pending.time_left -= delta
		if pending.time_left <= 0.0:
			_pending.remove_at(index)
			if pending.callback.is_valid():
				pending.callback.call()
		index -= 1
	if not _pending.is_empty() and stage._contacts != null:
		stage._contacts.cleanup_dead_shots()


func clear_pending() -> void:
	_pending.clear()


func pending_count() -> int:
	return _pending.size()
