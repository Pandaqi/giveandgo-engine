class_name StageLoadout
extends RefCounted
## Ball loadout rules for GameStage: one ball per joined player, built from
## the level's ball list. Keeps the live ball list in sync with the players.

var stage: GameStage


func _init(owner_stage: GameStage) -> void:
	stage = owner_stage


## Makes the live ball list match the given loadout: extra balls are removed,
## missing ones are created and every ball returns to its spawn point.
func reset_to_loadout(specs: Array[BallSpec]) -> void:
	var balls := stage.balls
	while balls.size() > specs.size():
		var extra := balls[balls.size() - 1]
		balls.remove_at(balls.size() - 1)
		if is_instance_valid(extra):
			stage.ball_removed.emit(extra)
			extra.queue_free()
	for index in specs.size():
		var spec := specs[index]
		var spawn := stage.arena_spec.ball_spawn_for(index) if stage.arena_spec != null else Vector2(640.0, 350.0)
		if index < balls.size():
			var existing := balls[index]
			if existing.spec != spec:
				existing.apply_spec(spec)
			existing.reset_at(spawn)
		else:
			stage.create_ball(spec, spawn)
	for ball in balls:
		if is_instance_valid(ball):
			ball.bind_arena(stage.grid)
			ball.apply_tune(stage.profile.ball)
	stage._debug.refresh()


## One ball per joined player: the level's loadout is cycled across the seats.
func player_loadout(specs: Array[BallSpec], slots: Array) -> Array[BallSpec]:
	var out: Array[BallSpec] = []
	if specs.is_empty():
		return out
	for index in maxi(slots.size(), 1):
		var spec := specs[index % specs.size()]
		if spec != null:
			out.append(spec)
	return out


## Resets the live ball list to one ball per joined player.
func reset_for_players(specs: Array[BallSpec]) -> void:
	reset_to_loadout(player_loadout(specs, stage.players.keys()))


## Adds balls so every joined player has one, without moving balls already in
## play (used when a player joins mid-run or the ball count lags behind).
func ensure_ball_per_player(specs: Array[BallSpec]) -> void:
	if specs.is_empty() or stage.arena_spec == null or stage.grid == null:
		return
	var wanted := maxi(stage.players.size(), 1)
	while stage.balls.size() < wanted:
		var spec := specs[stage.balls.size() % specs.size()]
		if spec == null:
			break
		var index := stage.balls.size()
		var spawn := stage.arena_spec.ball_spawn_for(index)
		var ball := stage.create_ball(spec, spawn, Vector2(0.0, GameStage.EXTRA_BALL_POP_SPEED))
		if ball != null:
			ball.bind_arena(stage.grid)
			ball.apply_tune(stage.profile.ball)
