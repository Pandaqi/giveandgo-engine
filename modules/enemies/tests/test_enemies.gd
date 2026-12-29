extends TestKit
## Enemy data, ball damage rules and the four monster behaviors.

const TS := 32
const DT := 1.0 / 60.0

var _defeated: Array[int] = []
var _deflected: int = 0
var _nudged: int = 0
var _shots: Array[Vector2] = []


func _room_grid() -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = 10
	spec.rows = 6
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["##########", "#........#", "#........#", "#........#", "#........#", "##########"])
	return ArenaGrid.from_spec(spec)


func _spec(enemy_id: String) -> EnemySpec:
	return load("res://modules/enemies/specs/%s.tres" % enemy_id) as EnemySpec


func _ball_spec(name: String) -> BallSpec:
	return load("res://modules/balls/specs/%s.tres" % name) as BallSpec


func _make_ball(spec: BallSpec, grid: ArenaGrid, position: Vector2) -> Ball:
	var profile := TuningStore.load_default()
	var ball := Ball.new()
	track(ball)
	ball.setup(profile.ball, spec, grid)
	ball.reset_at(position)
	return ball


## `tune` null = no nudging (EnemyTune.NudgeMode.OFF), so the pure ball-hit
## rules can be tested without shoves; pass _nudge_tune(mode) for nudging.
func _spawn(spec: EnemySpec, grid: ArenaGrid, position: Vector2 = Vector2(100.0, 80.0), tune: EnemyTune = null) -> Enemy:
	var enemy := Enemy.new()
	track(enemy)
	enemy.setup(spec, grid, 760.0, tune)
	enemy.defeated.connect(func(_enemy: Enemy, slot: int, _position: Vector2) -> void:
		_defeated.append(slot))
	enemy.deflected.connect(func(_enemy: Enemy, _position: Vector2) -> void:
		_deflected += 1)
	enemy.nudged.connect(func(_enemy: Enemy, _position: Vector2) -> void:
		_nudged += 1)
	enemy.shot_requested.connect(func(_enemy: Enemy, origin: Vector2, _direction: Vector2) -> void:
		_shots.append(origin))
	enemy.spawn_at(position, RandomNumberGenerator.new(), 1.0, 1.0, 0)
	return enemy


func _step(enemy: Enemy, frames: int) -> void:
	for _frame in frames:
		enemy._physics_process(DT)


func test_enemy_specs_cover_four_monsters() -> void:
	var slime := _spec("slime")
	var bat := _spec("bat")
	var shellback := _spec("shellback")
	var spitter := _spec("spitter")
	for spec: EnemySpec in [slime, bat, shellback, spitter]:
		assert_true(spec != null, "spec loads")
		if spec == null:
			return
		assert_true(spec.sprite != null, "%s has a sprite" % spec.display_name)
		assert_true(spec.body_radius > 0.0)
		assert_true(spec.score > 0)
	assert_eq(slime.behavior, &"slime")
	assert_eq(bat.behavior, &"bat")
	assert_eq(shellback.behavior, &"shellback")
	assert_eq(spitter.behavior, &"spitter")
	assert_true(shellback.max_health >= 3, "shellback takes several hits")
	assert_true(bat.fly_speed > 0.0)
	assert_true(spitter.shot_interval > 0.0 and spitter.shot_speed > 0.0)


func _nudge_tune(mode: EnemyTune.NudgeMode) -> EnemyTune:
	var tune := EnemyTune.new()
	tune.nudge_mode = mode
	return tune


func test_slime_deflects_weak_or_untouched_balls_when_nudging_is_off() -> void:
	_defeated.clear()
	var grid := _room_grid()
	var slime := _spawn(_spec("slime"), grid)
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(240.0, 80.0))
	assert_eq(slime.take_hit(ball, 60.0, 0), &"deflected", "a barely rolling ball is swatted by the slime")
	assert_true(slime.active, "slow ball does not hurt the slime")
	# A fast ball no player touched is swatted away too: only balls a player
	# threw, kicked or carried can hurt monsters.
	var untouched := _spawn(_spec("slime"), grid)
	assert_eq(untouched.take_hit(ball, 800.0, -1), &"deflected", "untouched fast ball is swatted, not lethal")
	assert_true(untouched.active, "untouched ball does not hurt the slime")
	var gated := _spawn(_spec("slime"), grid)
	assert_eq(gated.take_hit(ball, 300.0, 2), &"deflected", "a player ball under the kick gate is swatted")
	assert_true(gated.active)
	assert_eq(slime.take_hit(ball, 500.0, 2), &"killed", "a fast player ball splats the slime")
	assert_false(slime.active)
	assert_eq(_defeated, [2], "defeated signal carries the ball slot")
	assert_eq(slime.take_hit(ball, 700.0, 2), &"none", "inactive enemy ignores hits")


func test_weak_hits_shove_monsters_and_strong_hits_kill() -> void:
	var grid := _room_grid()
	var tune := _nudge_tune(EnemyTune.NudgeMode.WEAK_BALLS)
	var slime := _spawn(_spec("slime"), grid, Vector2(150.0, 80.0), tune)
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(100.0, 80.0))
	ball.velocity = Vector2(300.0, 0.0)
	_nudged = 0
	_deflected = 0
	assert_eq(slime.take_hit(ball, 200.0, 0), &"nudged", "a weak player ball shoves the slime instead of killing it")
	assert_true(slime.active, "a shove deals no damage")
	assert_eq(_nudged, 1, "the nudged signal fires")
	assert_eq(_deflected, 0, "a shove is not reported as a swat")
	assert_true(slime.stagger_left > 0.0, "a shoved monster is staggered")
	assert_eq(slime.last_nudge_slot, 0, "the nudging player is remembered for spike credit")
	assert_true(slime.velocity.x > 0.0, "the monster is pushed along the ball direction")
	assert_true(ball.velocity.x < 0.0, "the ball bounces back off the shoved monster")
	# Untouched fast balls are weak too: they shove.
	var untouched := _spawn(_spec("slime"), grid, Vector2(150.0, 80.0), tune)
	assert_eq(untouched.take_hit(ball, 800.0, -1), &"nudged", "a fast ball no player touched shoves, never kills")
	assert_true(untouched.active)
	# A strong player hit still splats the slime in the default mode.
	var strong := _spawn(_spec("slime"), grid, Vector2(150.0, 80.0), tune)
	assert_eq(strong.take_hit(ball, 500.0, 1), &"killed", "a fast player ball over min_hit_speed still kills")
	assert_true(strong.spec.min_hit_speed > 200.0, "the slime needs a real kick or throw to splat it directly")
	assert_true(strong.spec.min_hit_speed < 560.0, "a plain throw still one-shots the slime")


func test_nudge_modes_every_hit_shove_only_and_off() -> void:
	var grid := _room_grid()
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(100.0, 80.0))
	ball.velocity = Vector2(600.0, 0.0)
	# EVERY_HIT: a lethal hit shoves first and still deals its damage.
	var shell := _spawn(_spec("shellback"), grid, Vector2(150.0, 80.0), _nudge_tune(EnemyTune.NudgeMode.EVERY_HIT))
	assert_eq(shell.take_hit(ball, 700.0, 0), &"damaged", "an armoured shellback takes the hit and is shoved")
	assert_true(shell.stagger_left > 0.0, "EVERY_HIT staggers on a damaging hit")
	assert_true(shell.velocity.length() > 50.0, "EVERY_HIT moves the monster on a damaging hit")
	assert_eq(shell.health, 2, "the strong hit still deals its damage")
	# SHOVE_ONLY: hits never deal damage.
	var slime := _spawn(_spec("slime"), grid, Vector2(150.0, 80.0), _nudge_tune(EnemyTune.NudgeMode.SHOVE_ONLY))
	for _hit in 3:
		slime.nudge_lock = 0.0
		assert_eq(slime.take_hit(ball, 900.0, 0), &"nudged", "SHOVE_ONLY never damages")
	assert_true(slime.active and slime.health == 1, "the slime is still alive after three strong shoves")
	# OFF: the old rules, weak balls are just swatted.
	var off := _spawn(_spec("slime"), grid, Vector2(150.0, 80.0), _nudge_tune(EnemyTune.NudgeMode.OFF))
	assert_eq(off.take_hit(ball, 100.0, 0), &"deflected", "OFF swats weak balls away")
	assert_eq(off.stagger_left, 0.0, "OFF never staggers a monster")


func test_shoved_monster_slides_with_friction_and_immovable_monster_ignores_shoves() -> void:
	var grid := _room_grid()
	var slime := _spawn(_spec("slime"), grid, Vector2(150.0, 80.0), _nudge_tune(EnemyTune.NudgeMode.WEAK_BALLS))
	slime.apply_nudge(Vector2.RIGHT, 400.0, 150.0, 2.0, 2)
	assert_eq(slime.last_nudge_slot, 2, "apply_nudge records the nudging player")
	_step(slime, 1)
	var first_speed := slime.velocity.x
	assert_true(slime.global_position.x > 150.0, "a staggered monster slides on its own")
	assert_true(first_speed > 100.0 and first_speed < 400.0, "friction starts slowing the slide")
	_step(slime, 6)
	assert_true(slime.velocity.x < first_speed, "friction keeps slowing the slide")
	assert_true(slime.stagger_left > 0.0, "the monster is still staggered (its AI waits)")
	var immovable_spec := _spec("spitter").duplicate() as EnemySpec
	immovable_spec.nudge_scale = 0.0
	var immovable := _spawn(immovable_spec, grid, Vector2(150.0, 80.0), _nudge_tune(EnemyTune.NudgeMode.WEAK_BALLS))
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(100.0, 80.0))
	ball.velocity = Vector2(300.0, 0.0)
	assert_eq(immovable.take_hit(ball, 200.0, 0), &"ignored", "an immovable monster is not shoved by a weak ball")
	assert_eq(immovable.stagger_left, 0.0)
	assert_true(slime.last_nudge_slot == 2, "the nudging player stays credited on the slid monster")


func test_shellback_armor_takes_three_hits_or_two_heavy_hits() -> void:
	_defeated.clear()
	var grid := _room_grid()
	var shellback := _spawn(_spec("shellback"), grid)
	var match_ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(240.0, 80.0))
	assert_true(shellback.health >= 3)
	var start_health := shellback.health
	assert_eq(shellback.take_hit(match_ball, 800.0, 0), &"damaged")
	assert_eq(shellback.health, start_health - 1)
	assert_true(shellback.active)
	assert_eq(shellback.take_hit(match_ball, 800.0, 0), &"damaged")
	assert_eq(shellback.health, start_health - 2)
	assert_eq(shellback.take_hit(match_ball, 800.0, 0), &"killed")
	assert_false(shellback.active)
	var heavy_shellback := _spawn(_spec("shellback"), grid)
	var heavy_ball := _make_ball(_ball_spec("heavy-ball"), grid, Vector2(240.0, 80.0))
	assert_eq(heavy_shellback.take_hit(heavy_ball, 800.0, 1), &"damaged")
	assert_true(heavy_shellback.health <= maxi(heavy_shellback.spec.max_health - 2, 0), "heavy ball deals more than one damage")
	_defeated.clear()


func test_spitter_ignores_slow_ball_and_fires_shots() -> void:
	_shots.clear()
	var grid := _room_grid()
	var spitter := _spawn(_spec("spitter"), grid, Vector2(100.0, 140.0))
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(250.0, 80.0))
	assert_eq(spitter.take_hit(ball, 60.0, 0), &"ignored", "spitter does not swat slow balls")
	spitter.set_target(Vector2(260.0, 140.0))
	spitter.shot_cooldown = 0.0
	_step(spitter, 1)
	assert_eq(_shots.size(), 1, "spitter requests a shot when its cooldown is over")
	assert_true(spitter.shot_cooldown > 0.5, "shot cooldown restarts after firing")
	_step(spitter, 2)
	assert_eq(_shots.size(), 1, "no second shot while cooling down")


func test_bat_flies_toward_target() -> void:
	var grid := _room_grid()
	var bat := _spawn(_spec("bat"), grid, Vector2(60.0, 60.0))
	bat.set_target(Vector2(240.0, 60.0))
	_step(bat, 30)
	assert_true(bat.global_position.x > 60.0 + 20.0, "bat drifts toward the target")
	assert_true(bat.active)
	assert_eq(bat.take_hit(_make_ball(_ball_spec("match-ball"), grid, Vector2(240.0, 80.0)), 700.0, 0), &"killed")


func test_slime_patrols_turns_at_walls_and_chases_only_nearby_players() -> void:
	var grid := _room_grid()
	var slime := _spawn(_spec("slime"), grid, Vector2(100.0, 120.0))
	slime.patrol_dir = 1.0
	slime.behavior.setup(slime)
	slime.set_target(Vector2(900.0, 120.0))
	var start_x := slime.global_position.x
	_step(slime, 60)
	assert_true(slime.global_position.x > start_x + 20.0, "slime keeps moving in its patrol direction: %.1f -> %.1f" % [start_x, slime.global_position.x])
	assert_true(slime.on_floor(), "slime stays on the floor between hops")
	assert_true(slime.global_position.y <= 160.0 - slime.half_extents().y + 0.5, "slime rests on top of the floor")
	var turned := false
	for _frame in 480:
		slime._physics_process(DT)
		if slime.velocity.x < -20.0:
			turned = true
			break
	assert_true(turned, "slime turns around when it bumps the wall")
	# A player just out of reach and below: the slime keeps patrolling past it.
	slime.global_position = Vector2(200.0, 146.0)
	slime.velocity = Vector2.ZERO
	slime.patrol_dir = 1.0
	slime.behavior.setup(slime)
	slime.set_target(Vector2(200.0, 146.0))
	_step(slime, 1)
	assert_true(slime.velocity.x > 0.0, "slime starts its patrol to the right")
	# A nearby player it can see: the slime moves toward them instead.
	slime.set_target(Vector2(90.0, 146.0))
	_step(slime, 40)
	assert_true(slime.global_position.x < 200.0 - 10.0, "slime moves toward a nearby player: %.1f" % slime.global_position.x)


func test_slime_flips_at_the_edge_of_a_higher_platform() -> void:
	var spec := ArenaSpec.new()
	spec.columns = 10
	spec.rows = 8
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray([
		"##########", "#........#", "#........#", "#........#",
		"#........#", "#...##...#", "#...##...#", "##########",
	])
	var grid := ArenaGrid.from_spec(spec)
	var slime := _spawn(_spec("slime"), grid, Vector2(64.0, 196.0))
	slime.patrol_dir = 1.0
	slime.behavior.setup(slime)
	slime.set_target(Vector2(900.0, 196.0))
	_step(slime, 20)
	slime.velocity = Vector2.ZERO
	var turned := false
	for _frame in 300:
		slime._physics_process(DT)
		if slime.velocity.x < -10.0:
			turned = true
			break
	assert_true(turned, "slime turns around at the side of a raised block")
	assert_true(slime.global_position.x < 128.0, "slime never climbs into the raised block")
	assert_true(slime.global_position.y > 170.0, "slime stays on the lower floor")


func test_shellback_patrols_stays_on_its_platform_and_sees_nearby_players() -> void:
	var grid := _room_grid()
	var walker := _spawn(_spec("shellback"), grid, Vector2(120.0, 145.0))
	walker.patrol_dir = 1.0
	walker.behavior.setup(walker)
	walker.set_target(Vector2(900.0, 145.0))
	_step(walker, 30)
	assert_true(walker.global_position.x > 120.0 + 5.0, "shellback patrols in its direction")
	assert_true(walker.on_floor(), "shellback stays on the floor")
	# Reaching the right wall it turns around, never leaves the floor.
	var start_y := walker.global_position.y
	var turned := false
	for _frame in 480:
		walker._physics_process(DT)
		assert_almost(walker.global_position.y, start_y, 0.6, "shellback stays on its platform")
		if walker.velocity.x < -5.0:
			turned = true
			break
	assert_true(turned, "shellback turns around at a ledge edge or wall")
	# A nearby player it sees makes it turn toward them.
	walker.global_position = Vector2(180.0, 145.0)
	walker.velocity = Vector2.ZERO
	walker._hit_wall = 0
	walker.set_target(Vector2(100.0, 145.0))
	_step(walker, 40)
	assert_true(walker.global_position.x < 180.0 - 5.0, "shellback moves toward a visible nearby player")


func test_health_bonus_from_mode_applies() -> void:
	var grid := _room_grid()
	var enemy := Enemy.new()
	track(enemy)
	enemy.setup(_spec("slime"), grid)
	enemy.spawn_at(Vector2(100.0, 80.0), RandomNumberGenerator.new(), 1.0, 1.0, 1)
	assert_eq(enemy.health, enemy.spec.max_health + 1, "harder modes can add health to monsters")


func test_enemy_spawn_clears_walls_and_does_not_climb() -> void:
	var grid := _room_grid()
	# Slime half-width is 17: one pixel inside the left wall at rest height.
	var slime_half := Vector2(17.0, 14.0)
	var slime := _spawn(_spec("slime"), grid, Vector2(32.0 + slime_half.x - 1.0, 160.0 - slime_half.y))
	assert_false(TileMover.overlaps_solid(grid, slime.global_position, slime.half_extents()), "slime spawn clears the wall")
	assert_almost(slime.global_position.x, 32.0 + slime_half.x, 0.01, "only the overlapping pixel is pushed out")
	# A Shellback spawned 1 px inside the wall walks along the floor, never climbs.
	var walker := _spawn(_spec("shellback"), grid, Vector2(32.0 + 20.0 - 1.0, 160.0 - 15.0))
	walker.patrol_dir = 1.0
	walker.behavior.setup(walker)
	walker.set_target(Vector2(150.0, 145.0))
	var start_x := walker.global_position.x
	for _frame in 90:
		walker._physics_process(DT)
		assert_false(TileMover.overlaps_solid(grid, walker.global_position, walker.half_extents()), "walker stays out of walls")
		assert_almost(walker.global_position.y, 160.0 - 15.0, 0.5, "walker stays on the floor instead of climbing")
	assert_true(walker.global_position.x > start_x + 5.0, "walker moves away from the wall")
	# A Spitter is taller than a tile cell: spawned 2 px into the floor it lifts straight up.
	var spitter := _spawn(_spec("spitter"), grid, Vector2(122.0, 160.0 - 18.0 + 2.0))
	assert_false(TileMover.overlaps_solid(grid, spitter.global_position, spitter.half_extents()), "spitter spawn clears the floor")
	assert_almost(spitter.global_position.x, 122.0, 0.01)
	assert_almost(spitter.global_position.y, 160.0 - 18.0, 0.01)


func test_new_monster_specs_have_sprite_behavior_and_special_fields() -> void:
	for id: String in ["grub", "mole", "crow", "wisp", "pod"]:
		var spec := _spec(id)
		assert_true(spec != null, "%s spec loads" % id)
		if spec == null:
			continue
		assert_true(spec.sprite != null, "%s has a sprite" % spec.display_name)
		assert_eq(spec.behavior, StringName(id), "%s uses its own behavior" % spec.display_name)
		assert_true(spec.score > 0, "%s scores points" % spec.display_name); assert_true(spec.body_radius > 0.0)
	var grub := _spec("grub")
	assert_eq(grub.mobility, EnemySpec.Mobility.PATROLLER); assert_true(grub.shot_speed > 0.0 and grub.shot_interval > 0.0, "grub spits thorns")
	var mole := _spec("mole")
	assert_eq(mole.mobility, EnemySpec.Mobility.PATROLLER); assert_true(mole.lunge_speed > mole.move_speed and mole.lunge_time > 0.0, "mole rolls faster than it walks")
	var crow := _spec("crow")
	assert_eq(crow.mobility, EnemySpec.Mobility.TARGETER); assert_true(crow.lunge_count >= 2 and crow.lunge_speed > crow.fly_speed, "crow chains two dashes")
	var wisp := _spec("wisp")
	assert_eq(wisp.mobility, EnemySpec.Mobility.TARGETER); assert_true(wisp.dodge_distance > 0.0 and wisp.dodge_cooldown > 0.0, "wisp dodges once and recovers")
	var pod := _spec("pod")
	assert_eq(pod.mobility, EnemySpec.Mobility.FLOATER); assert_true(pod.burst_shots > 0 and pod.burst_swell > 0.0, "pod bursts in a ring")


func test_grub_crawls_spits_thorns_and_splats_with_a_fast_ball() -> void:
	_shots.clear()
	var grid := _room_grid()
	var grub := _spawn(_spec("grub"), grid, Vector2(80.0, 130.0))
	grub.patrol_dir = 1.0
	grub.behavior.setup(grub)
	grub.set_target(Vector2(900.0, 130.0))
	_step(grub, 30)
	assert_true(grub.global_position.x > 80.0 + 20.0, "grub crawls along the floor")
	assert_true(grub.on_floor(), "grub stays on the floor")
	assert_true(_shots.is_empty(), "grub does not shoot with no visible player")
	grub.set_target(Vector2(grub.global_position.x + 80.0, grub.global_position.y))
	grub.shot_cooldown = 0.0
	_step(grub, 1)
	assert_eq(_shots.size(), 1, "grub spits a thorn at a nearby visible player")
	_step(grub, 5)
	assert_eq(_shots.size(), 1, "thorn cooldown stops a second spit at once")
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(240.0, 80.0))
	assert_eq(grub.take_hit(ball, 600.0, 0), &"killed", "a fast ball splats the grub")
	assert_false(grub.active)


func test_mole_walks_rolls_at_a_nearby_player_and_takes_two_hits() -> void:
	_defeated.clear()
	var grid := _room_grid()
	var mole := _spawn(_spec("mole"), grid, Vector2(160.0, 140.0))
	mole.patrol_dir = 1.0
	mole.behavior.setup(mole)
	mole.set_target(Vector2(900.0, 140.0))
	_step(mole, 20)
	assert_true(mole.global_position.x > 160.0 + 8.0, "mole walks its platform")
	assert_true(mole.on_floor(), "mole stays on the floor")
	var rolling_seen := false
	mole.set_target(Vector2(mole.global_position.x - 90.0, mole.global_position.y))
	for _frame in 80:
		mole._physics_process(DT)
		if absf(mole.velocity.x) > mole.spec.move_speed * 1.8:
			rolling_seen = true
			break
	assert_true(rolling_seen, "mole curls up and rolls at a nearby player on its level")
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(240.0, 80.0))
	assert_eq(mole.take_hit(ball, 600.0, 0), &"damaged", "mole survives one fast hit")
	assert_eq(mole.health, 1)
	assert_eq(mole.take_hit(ball, 600.0, 0), &"killed", "second fast hit defeats the mole")


func test_crow_makes_two_dash_lunges_in_a_row() -> void:
	var grid := _room_grid()
	var crow := _spawn(_spec("crow"), grid, Vector2(80.0, 80.0))
	crow.set_target(Vector2(230.0, 80.0))
	var dash_threshold := crow.spec.lunge_speed * 0.9
	var dashes := 0
	var in_dash := false
	for _frame in 90:
		crow._physics_process(DT)
		var dashing := crow.velocity.length() >= dash_threshold
		if dashing and not in_dash:
			dashes += 1
		in_dash = dashing
	assert_eq(dashes, 2, "crow chains two quick dash lunges, then rests")
	assert_true(crow.active)
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(240.0, 80.0))
	assert_eq(crow.take_hit(ball, 600.0, 0), &"killed", "one fast ball pops the crow")


func test_wisp_dodges_one_strong_ball_then_recovers() -> void:
	var grid := _room_grid()
	var tanky := _spec("wisp").duplicate() as EnemySpec
	tanky.max_health = 2
	var wisp := _spawn(tanky, grid, Vector2(150.0, 80.0))
	wisp.set_target(Vector2(280.0, 80.0))
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(60.0, 80.0))
	ball.velocity = Vector2(600.0, 0.0)
	var start := wisp.global_position
	assert_eq(wisp.take_hit(ball, 600.0, 0), &"dodged", "wisp dodges the first strong ball")
	assert_true(wisp.active and wisp.health == 2, "the dodge takes no damage")
	assert_true(absf(wisp.global_position.x - start.x) < 1.0 and absf(wisp.global_position.y - start.y) > 30.0, "the wisp slides sideways out of the ball line")
	assert_eq(wisp.take_hit(ball, 600.0, 0), &"damaged", "during the recovery cooldown the wisp can be hit")
	assert_eq(wisp.health, 1)
	_step(wisp, 1)
	assert_true(wisp.modulate.a < 0.9, "the wisp dims while its dodge recharges")
	_step(wisp, int(ceil(tanky.dodge_cooldown * 60.0)) + 2)
	assert_almost(wisp.modulate.a, 1.0, 0.01, "the wisp brightens again when the dodge is ready")
	assert_eq(wisp.take_hit(ball, 600.0, 0), &"dodged", "after the cooldown the wisp dodges again")
	assert_eq(wisp.take_hit(ball, 600.0, 0), &"killed", "the next hit during recovery defeats it")


func test_pod_swells_bursts_into_a_thorn_ring_and_pops_with_a_ball() -> void:
	_shots.clear()
	_defeated.clear()
	var grid := _room_grid()
	var pod := _spawn(_spec("pod"), grid, Vector2(120.0, 110.0))
	pod.set_target(Vector2(170.0, 110.0))
	_step(pod, 50)
	assert_false(pod.active, "a pod near a visible player swells and bursts")
	assert_eq(pod.defeat_source, &"burst", "the burst is recorded as the defeat source")
	assert_eq(_shots.size(), 8, "the burst throws a ring of eight thorns")
	_shots.clear()
	_defeated.clear()
	var other := _spawn(_spec("pod"), grid, Vector2(120.0, 60.0))
	other.set_target(Vector2(120.0, 140.0))
	var ball := _make_ball(_ball_spec("match-ball"), grid, Vector2(240.0, 80.0))
	assert_eq(other.take_hit(ball, 600.0, 0), &"killed", "a fast ball pops the pod")
	assert_eq(_shots.size(), 8, "a popped pod still bursts into its ring")


func test_new_monsters_pass_the_never_stuck_probe_on_campaign_arenas() -> void:
	var campaign := CampaignStore.load_campaign()
	assert_true(campaign != null, "campaign loads")
	if campaign == null:
		return
	# Two contrasting shipped arenas: the tight opener and the open final keep.
	var checked: Array[int] = [0]
	if campaign.level_count() > 4:
		checked.append(4)
	for id: String in ["grub", "mole", "crow", "wisp", "pod"]:
		var spec := _spec(id)
		assert_true(spec != null, "%s spec loads" % id)
		if spec == null:
			continue
		for index in checked:
			var arena := campaign.levels[index].arena
			if arena == null:
				continue
			var problems := EnemyStuckProbe.problems(spec, ArenaGrid.from_spec(arena))
			assert_eq(problems.size(), 0, "%s never gets stuck in level %d: %s" % [spec.display_name, index + 1, str(problems)])
