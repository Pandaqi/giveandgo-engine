extends TestKit
## TileMover safety: a body that starts inside a wall is pushed out on the near
## side before it moves, so its velocity can never carry it through the wall or
## across a wrap. Pinned with hand-picked cases and a seeded fuzz sweep.

const TS := 32
const DT := 1.0 / 60.0


func _room_grid() -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = 6
	spec.rows = 4
	spec.tile_size = TS
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(["######", "#....#", "#....#", "######"])
	return ArenaGrid.from_spec(spec)


func _torus_block() -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = 10
	spec.rows = 4
	spec.tile_size = TS
	spec.wrap_horizontal = true
	spec.wrap_vertical = true
	spec.solid_rows = PackedStringArray(["..........", "....##....", "....##....", ".........."])
	return ArenaGrid.from_spec(spec)


func test_tile_mover_never_tunnels_a_body_that_starts_inside_a_wall() -> void:
	var grid := _room_grid()
	var half := Vector2(16.0, 16.0)
	# A ball pushed 3 px into the right wall (x 160..192), drifting AWAY (left).
	var inside := Vector2(160.0 - half.x + 3.0, 60.0)
	assert_true(TileMover.overlaps_solid(grid, inside, half), "the test body really starts inside the wall")
	var freed := TileMover.move(grid, inside, half, Vector2(-30.0, 0.0), DT)
	assert_eq(freed.hit_x, 0, "moving away from a wall is not a hit")
	assert_almost(freed.position.x, 160.0 - half.x - 0.5, 0.05, "the body is pushed out the near side first, then drifts left")
	assert_true(freed.position.x < 160.0 - half.x, "it never crosses to the far side of the wall")
	var into := TileMover.move(grid, inside, half, Vector2(200.0, 0.0), DT)
	assert_eq(into.hit_x, 1, "moving into the wall reports a blocked hit")
	assert_almost(into.velocity.x, 0.0)
	assert_almost(into.position.x, 160.0 - half.x - 0.001, 0.01, "the wall stops the body on the near side")
	# Sunk 4 px into the floor while moving up: lifted out, then drifts up, no hit.
	var sunk := Vector2(96.0, 96.0 - half.y + 4.0)
	assert_true(TileMover.overlaps_solid(grid, sunk, half), "the body starts inside the floor")
	var up := TileMover.move(grid, sunk, half, Vector2(0.0, -120.0), DT)
	assert_eq(up.hit_y, 0, "moving out of the floor is not a ceiling hit")
	assert_almost(up.position.y, 96.0 - half.y - 2.0, 0.05, "the body is lifted out of the floor, then moves up")
	# On the torus: a 2-tile block splitting the arena. A body squeezed into one
	# face must stay on that face instead of popping out of the opposite one.
	var torus_grid := _torus_block()
	var block_left := 4.0 * TS
	var left_face := Vector2(block_left - half.x + 3.0, 64.0)
	assert_true(TileMover.overlaps_solid(torus_grid, left_face, half))
	var away_left := TileMover.move(torus_grid, left_face, half, Vector2(-30.0, 0.0), DT)
	assert_almost(away_left.position.x, block_left - half.x - 0.5, 0.05, "the squeezed body stays left of the block")
	var block_right := 6.0 * TS
	var right_face := Vector2(block_right + half.x - 3.0, 64.0)
	assert_true(TileMover.overlaps_solid(torus_grid, right_face, half))
	var away_right := TileMover.move(torus_grid, right_face, half, Vector2(30.0, 0.0), DT)
	assert_almost(away_right.position.x, block_right + half.x + 0.5, 0.05, "and right of it when squeezed on the other face")
	var into_block := TileMover.move(torus_grid, left_face, half, Vector2(-300.0, 0.0), DT)
	assert_true(into_block.position.x < block_left - half.x, "moving into the block never teleports through it")


func test_tile_mover_fuzz_always_ends_outside_the_wall() -> void:
	# Seeded fuzz on the torus block (cols 4..5, rows 1..2 -> 2 x 2 tiles):
	# start anywhere inside the block with any velocity. Every result must be
	# free of solid tiles and outside the block, never on the far side of the
	# wrap.
	var grid := _torus_block()
	var half := Vector2(16.0, 16.0)
	var block_center := Vector2(5.0 * TS, 2.0 * TS)
	var block_half := Vector2(1.0 * TS, 1.0 * TS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var inside_count := 0
	for _sample in 400:
		var col := rng.randi_range(4, 5)
		var row := rng.randi_range(1, 2)
		var start := Vector2((float(col) + 0.5) * TS + rng.randf_range(-6.0, 6.0), (float(row) + 0.5) * TS + rng.randf_range(-6.0, 6.0))
		if TileMover.overlaps_solid(grid, start, half):
			inside_count += 1
		var velocity := Vector2(rng.randf_range(-500.0, 500.0), rng.randf_range(-500.0, 500.0))
		var result := TileMover.move(grid, start, half, velocity, DT)
		assert_false(TileMover.overlaps_solid(grid, result.position, half), "the body ends free of walls (start=%s vel=%s -> %s)" % [str(start), str(velocity), str(result.position)])
		var from_block := grid.nearest_delta(block_center, result.position)
		var still_in_block := absf(from_block.x) < block_half.x and absf(from_block.y) < block_half.y
		assert_false(still_in_block, "the body leaves the block (start=%s vel=%s -> %s)" % [str(start), str(velocity), str(result.position)])
	assert_true(inside_count > 380, "the fuzz really starts bodies inside the block (%d of 400)" % inside_count)
