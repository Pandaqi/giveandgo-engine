class_name StageDebug
extends RefCounted
## Debug-shape bindings and live debug text for GameStage.

var stage: GameStage
var _extra: Array = []


func _init(owner_stage: GameStage) -> void:
	stage = owner_stage


## Rebinds every actor with debug_circles() to the debug overlay shapes.
func refresh() -> void:
	if stage.debug_shapes == null:
		return
	var targets: Array = []
	for slot: int in stage.players.keys():
		var player := stage.players[slot] as Player
		if player != null and is_instance_valid(player):
			targets.append(player)
	for ball in stage.balls:
		if ball != null and is_instance_valid(ball):
			targets.append(ball)
	for enemy in stage.enemies:
		if enemy != null and is_instance_valid(enemy):
			targets.append(enemy)
	for goal in stage.goals:
		if goal != null and is_instance_valid(goal):
			targets.append(goal)
	for extra: Variant in _extra:
		if extra != null and is_instance_valid(extra):
			targets.append(extra)
	stage.debug_shapes.bind(targets)


func set_extra_debug(extra: Array) -> void:
	_extra = extra.duplicate()
	refresh()


func lines() -> PackedStringArray:
	var out := PackedStringArray()
	for ball in stage.balls:
		if ball == null or not is_instance_valid(ball):
			continue
		out.append("BALL %s pos (%.0f, %.0f) vel (%.0f, %.0f) speed %.0f grounded %s touch %d" % [
			"HELD" if not ball.is_free() else "FREE",
			ball.global_position.x, ball.global_position.y,
			ball.velocity.x, ball.velocity.y, ball.speed(),
			str(ball.is_grounded), ball.last_touch_slot,
		])
	for slot: int in stage.input_hub.assigned_slots():
		var player := stage.players.get(slot) as Player
		if player == null or not is_instance_valid(player):
			continue
		out.append("P%d pos (%.0f, %.0f) vel (%.0f, %.0f) floor %s hold %s shield %d down %s" % [
			slot + 1, player.global_position.x, player.global_position.y,
			player.velocity.x, player.velocity.y,
			str(player.is_on_floor_state()), str(player.is_holding()), player.shield, str(player.is_downed()),
		])
	out.append("enemies %d  shots %d  goals %d  balls %d" % [stage.enemies.size(), stage.shots.size(), stage.goals.size(), stage.balls.size()])
	return out
