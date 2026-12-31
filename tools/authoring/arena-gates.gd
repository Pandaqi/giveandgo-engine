extends RefCounted
## One gate set for every arena: authoring (`author-arenas.gd`,
## `author-campaign.gd`), the quick report (`tools/dev/arena-report.gd`) and
## the draft tool (`tools/dev/arena-draft.gd`) call the same functions, so a
## new arena or a new rule is checked in one place.
##
## Base gates: spec validation, named points (player, ball, enemy, target) in
## open air, 2x2 clearance graph, ArenaRules design gates, ArenaOpenness
## comfort gates, the mirrored flag, enemy spawn fairness (widest enemy body
## clear of walls, 3+ tiles from player spawns on wrapping arenas), no endless
## fall column, and player/ball spawns that land on a floor before the bottom
## edge. Gate gates: gate cells in open air, inside the 2x2 clearance graph
## joined to the ball spawns and GATE_CLEARANCE px from every ball spawn.
## Balance gates (opt in with `balanced`): ArenaBalance even-fill gates.
## Monster gates: EnemyStuckProbe on the base arena (slime on every legal cell
## in both directions, bat on fake targets) and, per level, every wave
## monster (the Shellback pass is exhaustive: every standing cell).
## Growth gates: ArenaScale.grown_problems for steps 1-2 on mirrored wrapping
## arenas (design, clearance and openness), plus optional monster probes on
## each grown step.
## Usage:
##   ArenaGates.base_problems(spec)
##   ArenaGates.problems(spec, true, true)        # base + grown + base probe
##   ArenaGates.problems(spec, true, true, true)  # plus grown probes

## Closest enemy spawn to a player spawn on wrapping campaign arenas, in tiles.
const ENEMY_PLAYER_GAP_CELLS := 3
## Gates stay at least this far from every ball spawn (a fresh ball must not
## trigger a boon for free).
const GATE_CLEARANCE := GameSizes.GATE_CLEARANCE
## Half extents of the widest enemy body (Shellback 40 x 30, Spitter 32 x 36).
const ENEMY_HALF := GameSizes.ENEMY_MAX_SIZE * 0.5


static func named_points(spec: ArenaSpec) -> Dictionary:
	var checks := {"player": spec.player_spawns, "ball": spec.ball_spawns, "enemy": spec.enemy_spawns, "target": spec.target_spots}
	for key: Variant in spec.markers.keys():
		var points: Array[Vector2] = []
		var raw: Variant = spec.markers[key]
		if raw is Array:
			for point: Variant in raw:
				if point is Vector2:
					points.append(point)
		checks["marker:%s" % str(key)] = points
	return checks


static func wrapping(spec: ArenaSpec) -> bool:
	return spec != null and spec.wrap_horizontal and spec.wrap_vertical


## True when the arena has a growth path (mirrored wrapping arenas).
static func grows(spec: ArenaSpec) -> bool:
	return wrapping(spec) and spec.mirrored and spec.base_columns == 0


## Every structural gate for one arena (no monster probes).
static func base_problems(spec: ArenaSpec) -> PackedStringArray:
	var issues := PackedStringArray()
	if spec == null:
		issues.append("arena spec is null")
		return issues
	issues.append_array(spec.validation_errors())
	var grid := ArenaGrid.from_spec(spec)
	var checks := named_points(spec)
	for key: String in checks.keys():
		for point: Vector2 in checks[key]:
			var col := int(floor(point.x / float(spec.tile_size)))
			var row := int(floor(point.y / float(spec.tile_size)))
			if spec.wrap_horizontal:
				col = posmod(col, spec.columns)
			if spec.wrap_vertical:
				row = posmod(row, spec.rows)
			if grid.cell_kind(col, row) != TileKind.Kind.EMPTY:
				issues.append("%s spawn at %s lands in a solid or hazard tile (%d,%d)" % [key, str(point), col, row])
	issues.append_array(ArenaRules.clearance_problems(spec, grid, checks))
	issues.append_array(ArenaRules.design_problems(spec, grid))
	issues.append_array(ArenaOpenness.problems(spec, grid))
	if spec.balanced:
		issues.append_array(ArenaBalance.problems(spec, grid))
	if spec.mirrored and not spec.is_mirrored():
		issues.append("mirrored flag set on asymmetric rows")
	issues.append_array(_spawn_fairness_problems(spec, grid))
	issues.append_array(_solid_column_problems(spec, grid))
	issues.append_array(_spawn_landing_problems(spec, grid))
	return issues


## Gates (by cell, centred in open air): each must sit in a 2x2 clear patch
## joined to the ball spawns and stay GATE_CLEARANCE px from every ball spawn.
static func gate_problems(arena: ArenaSpec, cells: Array[Vector2i], label: String = "gate") -> PackedStringArray:
	var issues := PackedStringArray()
	if arena == null:
		issues.append("arena is null")
		return issues
	var tile := float(arena.tile_size)
	var covered: Dictionary = ArenaRules.analyze(arena, ArenaGrid.from_spec(arena))["covered"]
	for cell in cells:
		if cell.x < 0 or cell.x >= arena.columns or cell.y < 0 or cell.y >= arena.rows or cell.y >= arena.solid_rows.size() or arena.solid_rows[cell.y][cell.x] != ".":
			issues.append("%s at cell (%d, %d) is not in open air" % [label, cell.x, cell.y])
			continue
		var center := Vector2((float(cell.x) + 0.5) * tile, (float(cell.y) + 0.5) * tile)
		if not covered.has(ArenaRules.cell_of(arena, center)):
			issues.append("%s at cell (%d, %d) is not in a 2x2 clear patch joined to the ball spawns" % [label, cell.x, cell.y])
		for spawn in arena.ball_spawns:
			if spawn.distance_to(center) < GATE_CLEARANCE:
				issues.append("%s at cell (%d, %d) sits %.0f px from a ball spawn (need %.0f)" % [label, cell.x, cell.y, spawn.distance_to(center), GATE_CLEARANCE])
				break
	return issues


## Grown 1..steps gates for a mirrored wrapping arena: ArenaScale design,
## clearance and openness. Empty when the arena does not grow.
static func growth_problems(spec: ArenaSpec, steps: int = 2) -> PackedStringArray:
	if not grows(spec):
		return PackedStringArray()
	return ArenaScale.grown_problems(spec, steps)


## Monster never-stuck probe on the base arena and, when `grown_steps` > 0, on
## each grown step 1..grown_steps. Empty when the arena does not wrap or has
## no enemy spawns (a versus or target arena hosts no monsters).
static func probe_problems(spec: ArenaSpec, grown_steps: int = 0) -> PackedStringArray:
	var issues := PackedStringArray()
	if not wrapping(spec) or spec.enemy_spawns.is_empty():
		return issues
	issues.append_array(EnemyStuckProbe.arena_problems(ArenaGrid.from_spec(spec)))
	if grown_steps > 0 and grows(spec):
		for step in range(1, mini(grown_steps, ArenaScale.MAX_STEPS) + 1):
			var grown_grid := ArenaGrid.from_spec(ArenaScale.scaled(spec, step))
			for message in EnemyStuckProbe.arena_problems(grown_grid):
				issues.append("grown %d: %s" % [step, message])
	return issues


## Full gate check: base gates, growth gates for mirrored wrapping arenas and,
## when `probe` is true, the monster probe (with grown steps when
## `probe_grown` is true).
static func problems(spec: ArenaSpec, check_growth: bool = true, probe: bool = false, probe_grown: bool = false, steps: int = 2) -> PackedStringArray:
	var issues := base_problems(spec)
	if spec == null:
		return issues
	if check_growth and grows(spec):
		issues.append_array(growth_problems(spec, steps))
	if probe and wrapping(spec) and not spec.enemy_spawns.is_empty():
		issues.append_array(probe_problems(spec, steps if probe_grown else 0))
	return issues


## Enemy spawns must clear walls for the widest enemy body, and on wrapping
## campaign arenas no enemy may spawn within a few tiles of a player spawn.
static func _spawn_fairness_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var issues := PackedStringArray()
	var ts := float(spec.tile_size)
	for point in spec.enemy_spawns:
		var settled := TileMover.depenetrate(grid, point, ENEMY_HALF)
		if absf(settled.x - point.x) > 4.0 or settled.y > point.y + 0.01:
			issues.append("enemy spawn at %s touches a wall for a %s body" % [str(point), str(ENEMY_HALF * 2.0)])
		if not spec.wrap_horizontal:
			continue
		var ecol := int(floor(point.x / ts))
		var erow := int(floor(point.y / ts))
		var half_cols := floori(spec.columns * 0.5)
		var half_rows := floori(spec.rows * 0.5)
		for player_point in spec.player_spawns:
			var pcol := int(floor(player_point.x / ts))
			var prow := int(floor(player_point.y / ts))
			var gap_x := absi(posmod(ecol - pcol + half_cols, spec.columns) - half_cols)
			var gap_y := absi(posmod(erow - prow + half_rows, spec.rows) - half_rows)
			if maxi(gap_x, gap_y) < ENEMY_PLAYER_GAP_CELLS:
				issues.append("enemy spawn at (%d,%d) is too close to player spawn (%d,%d)" % [ecol, erow, pcol, prow])
	return issues


## Wrapping arenas must not have a column without any solid tile: a body that
## falls into such a shaft would loop around the arena forever.
static func _solid_column_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var issues := PackedStringArray()
	if not spec.wrap_vertical:
		return issues
	for col in spec.columns:
		var has_floor := false
		for row in spec.rows:
			var kind := grid.cell_kind(col, row)
			if kind == TileKind.Kind.SOLID or kind == TileKind.Kind.BOUNCY:
				has_floor = true
				break
		if not has_floor:
			issues.append("column %d has no solid tile (endless fall shaft)" % col)
	return issues


## A player or ball spawn must have a floor in its own column below it before
## the bottom edge: nobody should start a level by falling through a wrap pit.
static func _spawn_landing_problems(spec: ArenaSpec, grid: ArenaGrid) -> PackedStringArray:
	var issues := PackedStringArray()
	var ts := float(spec.tile_size)
	var checks := {"player": spec.player_spawns, "ball": spec.ball_spawns}
	for key: String in checks.keys():
		for point: Vector2 in checks[key]:
			var col := posmod(int(floor(point.x / ts)), spec.columns)
			var row := posmod(int(floor(point.y / ts)), spec.rows)
			var has_floor := false
			for r in range(row + 1, spec.rows):
				if grid.raw_kind(col, r) != TileKind.Kind.EMPTY:
					has_floor = true
					break
			if not has_floor:
				issues.append("%s spawn at cell (%d,%d) has no floor below before the bottom edge (it would fall through a wrap shaft)" % [key, col, row])
	return issues
