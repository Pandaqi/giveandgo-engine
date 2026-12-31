class_name EnemyStuckProbe
extends RefCounted
## Objective "monsters never get stuck" check. It places each monster type
## on many legal spawn cells of an arena and runs the real Enemy physics
## headless for a few simulated seconds. Each monster category has its own
## success rule:
## - FALLER (slime): must wrap vertically. Every legal spawn cell is tested
##   in both walking directions, with no chasing of the fake player and no
##   alternative travel rule. A slime that never falls through a floor gap
##   and comes back in at the top is stuck in a pocket: the arena fails and
##   needs a better layout. A FALLER also needs an arena with a vertical wrap;
## - FLOATER (bat-like drifters, the roamer class): must move and visit
##   varied cells;
## - PATROLLER (shellback): must walk and visit several cells;
## - TARGETER (bat): fake targets are placed at random open-air cells and the
##   monster must reach at least two of them;
## - ROOTED (spitter): skipped.

const DT := 1.0 / 60.0
const DEFAULT_SECONDS := 12.0
## Enemy specs that can appear in a wrapping arena (campaign and lab): the
## slime (FALLER) and the bat (TARGETER); the rooted spitter is skipped.
const ARENA_ENEMIES: Array[String] = ["res://giveandgo-engine/modules/enemies/specs/slime.tres", "res://giveandgo-engine/modules/enemies/specs/bat.tres"]
## Fallers (slimes) must find a vertical wrap, which can take a few detours.
const FALLER_SECONDS := 20.0
## Targeters (bats) must reach two fake targets. In a grown arena the targets
## can lie several diagonals apart, so the probe gives them time to fly
## TARGETER_DIAGONAL_LEGS arena diagonals plus a fixed margin.
const TARGETER_DIAGONAL_LEGS := 2.5
const TARGETER_MARGIN_SECONDS := 4.0
const DEFAULT_SPAWN_COUNT := 8
const TARGETS_TO_REACH := 2
const TARGET_REACH_RADII := 0.85

## Results already computed, keyed by a digest of spec file, grid layout,
## probe settings and the engine files that drive the simulation. Authoring
## and tests probe the same arena/monster pairs from several gates (base arena
## gate, level mobility gate, grown-step gates, repeated runs); the probe is
## deterministic, so each pair is simulated once and then reused from the
## user:// cache file. Bump CACHE_VERSION whenever the probe itself changes.
const CACHE_VERSION := 2
const CACHE_PATH := "user://enemy-stuck-probe-cache.json"
## Engine code that drives the simulated enemy (recursive) and the arena
## collision helpers it uses. Other arena tools (gates, openness, scaling) are
## deliberately left out so tuning them does not invalidate cached probes.
const ENGINE_DIRS: Array[String] = ["res://giveandgo-engine/modules/enemies"]
const ENGINE_FILES: Array[String] = [
	"res://giveandgo-engine/modules/arenas/arena-grid.gd",
	"res://giveandgo-engine/modules/arenas/tile-kind.gd",
	"res://giveandgo-engine/modules/arenas/tile-mover.gd",
]
static var _cache: Dictionary = {}
static var _disk_loaded: bool = false
static var _disk_dirty: bool = false
static var _engine_stamp: String = ""


## Forgets every cached probe result (tests that edit specs by hand).
static func clear_cache(forget_disk: bool = false) -> void:
	_cache.clear()
	_disk_dirty = false
	if forget_disk:
		_disk_loaded = true
		if FileAccess.file_exists(CACHE_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE_PATH))


## Arena gate for every wrapping arena that hosts monsters (campaign and
## lab authoring): probes each ARENA_ENEMIES spec on this grid.
static func arena_problems(grid: ArenaGrid) -> PackedStringArray:
	var failures := PackedStringArray()
	for path in ARENA_ENEMIES:
		var spec: EnemySpec = load(path) as EnemySpec
		if spec == null:
			failures.append("missing enemy spec for the never-stuck probe: %s" % path)
			continue
		failures.append_array(problems(spec, grid))
	return failures


## Returns human-readable problems (empty = the monster never gets stuck on
## this arena). FALLER specs are always tested on every legal spawn cell in
## both walking directions; `spawn_count` <= 0 does the same for the other
## categories, otherwise that many shuffled cells are sampled.
static func problems(spec: EnemySpec, grid: ArenaGrid, seconds: float = DEFAULT_SECONDS, spawn_count: int = DEFAULT_SPAWN_COUNT) -> PackedStringArray:
	var failures := PackedStringArray()
	if spec == null or grid == null or spec.mobility == EnemySpec.Mobility.ROOTED:
		return failures
	_load_disk()
	var key := _cache_key(spec, grid, seconds, spawn_count)
	if _cache.has(key):
		return (_cache[key] as PackedStringArray).duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + hash(spec.id)
	var candidates := _spawn_cells(spec, grid)
	if candidates.is_empty():
		failures.append("%s: no open spawn cell to probe" % spec.display_name)
		return failures
	_shuffle(candidates, rng)
	var exhaustive := spec.mobility == EnemySpec.Mobility.FALLER
	var tested := candidates.size() if exhaustive or spawn_count <= 0 else mini(spawn_count, candidates.size())
	var directions := 2 if exhaustive else 1
	var sim_seconds := seconds
	if exhaustive:
		sim_seconds = maxf(seconds, FALLER_SECONDS)
	elif spec.mobility == EnemySpec.Mobility.TARGETER:
		sim_seconds = maxf(seconds, _targeter_seconds(spec, grid))
	for index in tested:
		for direction in directions:
			var variant := direction if exhaustive else index
			var reason := _simulate(spec, grid, candidates[index], sim_seconds, rng, variant)
			if not reason.is_empty():
				var where := ("dir %s" % ("R" if variant % 2 == 0 else "L")) if exhaustive else ("sample %d" % (index + 1))
				failures.append("%s at cell (%d,%d), %s: %s" % [spec.display_name, candidates[index].x, candidates[index].y, where, reason])
				break
	_cache[key] = failures.duplicate()
	_disk_dirty = true
	_save_disk()
	return failures


## Stable digest for one probe request. Includes the spec file contents and a
## fingerprint of the engine files that drive the simulated enemy.
static func _cache_key(spec: EnemySpec, grid: ArenaGrid, seconds: float, spawn_count: int) -> String:
	var spec_part := str(spec.id)
	if not spec.resource_path.is_empty() and FileAccess.file_exists(spec.resource_path):
		spec_part += ":" + FileAccess.get_md5(spec.resource_path)
	return ("%s|%s|%.3f|%d|%s" % [spec_part, grid.signature(), seconds, spawn_count, _engine_fingerprint()]).md5_text()


static func _engine_fingerprint() -> String:
	if not _engine_stamp.is_empty():
		return _engine_stamp
	var parts := PackedStringArray(["v%d" % CACHE_VERSION])
	var paths: Array[String] = []
	for dir_path in ENGINE_DIRS:
		_collect_gd(dir_path, paths)
	for path in ENGINE_FILES:
		if FileAccess.file_exists(path):
			paths.append(path)
	paths.sort()
	for path in paths:
		parts.append("%s:%s" % [path.get_file(), FileAccess.get_md5(path)])
	_engine_stamp = str("|".join(parts).md5_text())
	return _engine_stamp


static func _collect_gd(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if dir.current_is_dir():
			_collect_gd(dir_path.path_join(entry), out)
		elif entry.ends_with(".gd"):
			out.append(dir_path.path_join(entry))
		entry = dir.get_next()
	dir.list_dir_end()


static func _load_disk() -> void:
	if _disk_loaded:
		return
	_disk_loaded = true
	if not FileAccess.file_exists(CACHE_PATH):
		return
	var file := FileAccess.open(CACHE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return
	for raw_key: Variant in (parsed as Dictionary).keys():
		var raw_value: Variant = (parsed as Dictionary)[raw_key]
		if raw_value is Array:
			var messages := PackedStringArray()
			for message: Variant in raw_value as Array:
				messages.append(str(message))
			_cache[str(raw_key)] = messages


static func _save_disk() -> void:
	if not _disk_dirty:
		return
	var data := {}
	for key: String in _cache.keys():
		data[key] = Array(_cache[key] as PackedStringArray)
	var file := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(data))
	_disk_dirty = false


static func _simulate(spec: EnemySpec, grid: ArenaGrid, cell: Vector2i, seconds: float, rng: RandomNumberGenerator, variant: int) -> String:
	var enemy := Enemy.new()
	enemy.patrol_dir = 1.0 if variant % 2 == 0 else -1.0
	enemy.setup(spec, grid, 760.0, null)
	var ts := float(maxi(grid.tile_size, 1))
	var start := Vector2((float(cell.x) + 0.5) * ts, (float(cell.y) + 0.5) * ts)
	enemy.place_for_probe(start, rng, 1.0)
	var mobility := spec.mobility
	var targeter := mobility == EnemySpec.Mobility.TARGETER
	var target := enemy.global_position
	var open := PackedVector2Array()
	if targeter:
		open = _open_points(grid)
		if open.is_empty():
			enemy.free()
			return "no open-air fake target cell"
		target = _next_target(enemy.global_position, open, rng)
	elif mobility != EnemySpec.Mobility.FALLER:
		target = _lure_point(enemy, grid, spec, rng)
	# Fallers never see or chase the fake player, and floaters ignore it too
	# (a pod would otherwise swell and burst next to the fake target): the
	# probe tests whether the arena lets them move on their own.
	enemy.blind_to_target = mobility == EnemySpec.Mobility.FALLER or mobility == EnemySpec.Mobility.FLOATER
	enemy.set_target(target)
	var steps := int(ceil(seconds / DT))
	var prev := enemy.global_position
	var wrapped_y := false
	var travelled := 0.0
	var visited := {}
	var last_cell := cell
	var reached := 0
	for _step in steps:
		if targeter and enemy.delta_to(target).length() <= ts * TARGET_REACH_RADII:
			reached += 1
			if reached >= TARGETS_TO_REACH:
				break
			target = _next_target(enemy.global_position, open, rng)
			enemy.set_target(target)
		enemy._physics_process(DT)
		var now := enemy.global_position
		travelled += grid.nearest_delta(prev, now).length()
		if grid.wrap_y and absf(now.y - prev.y) > grid.size().y * 0.5:
			wrapped_y = true
			if mobility == EnemySpec.Mobility.FALLER:
				break
		last_cell = Vector2i(int(floor(now.x / ts)), int(floor(now.y / ts)))
		visited[last_cell] = true
		prev = now
	enemy.free()
	match mobility:
		EnemySpec.Mobility.FALLER:
			if not grid.wrap_y:
				return "needs an arena with a vertical wrap"
			if not wrapped_y:
				return "no vertical wrap in %.0f s (travelled %.0f px through %d cells, ended at cell (%d,%d))" % [seconds, travelled, visited.size(), last_cell.x, last_cell.y]
		EnemySpec.Mobility.FLOATER:
			if travelled < ts * 3.0 or visited.size() < 2:
				return "hardly moved: %.0f px through %d cells in %.0f s" % [travelled, visited.size(), seconds]
		EnemySpec.Mobility.PATROLLER:
			if travelled < ts * 6.0 or visited.size() < 3:
				return "only travelled %.0f px through %d cells in %.0f s" % [travelled, visited.size(), seconds]
		EnemySpec.Mobility.TARGETER:
			if reached < TARGETS_TO_REACH:
				return "reached only %d of %d fake targets in %.0f s" % [reached, TARGETS_TO_REACH, seconds]
	return ""


## Time budget for a flyer to reach two fake targets anywhere in the arena.
static func _targeter_seconds(spec: EnemySpec, grid: ArenaGrid) -> float:
	var ts := float(maxi(grid.tile_size, 1))
	var diagonal := Vector2(float(grid.columns) * ts, float(grid.rows) * ts).length()
	return diagonal * TARGETER_DIAGONAL_LEGS / maxf(spec.fly_speed, 1.0) + TARGETER_MARGIN_SECONDS


## Legal probe spawn cells: floor-standing cells with air above for ground
## monsters, any open-air cell for flyers.
static func _spawn_cells(spec: EnemySpec, grid: ArenaGrid) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var flyer := spec.mobility == EnemySpec.Mobility.TARGETER or spec.mobility == EnemySpec.Mobility.FLOATER
	for row in range(1, grid.rows - 1):
		for col in range(1, grid.columns - 1):
			if grid.cell_kind(col, row) != TileKind.Kind.EMPTY:
				continue
			if grid.cell_kind(col, row - 1) != TileKind.Kind.EMPTY:
				continue
			if flyer:
				cells.append(Vector2i(col, row))
				continue
			var below := grid.cell_kind(col, row + 1)
			if below == TileKind.Kind.SOLID or below == TileKind.Kind.BOUNCY:
				cells.append(Vector2i(col, row))
	return cells


static func _open_points(grid: ArenaGrid) -> PackedVector2Array:
	var points := PackedVector2Array()
	var ts := float(maxi(grid.tile_size, 1))
	for row in grid.rows:
		for col in grid.columns:
			if grid.cell_kind(col, row) == TileKind.Kind.EMPTY:
				points.append(Vector2((float(col) + 0.5) * ts, (float(row) + 0.5) * ts))
	return points


static func _next_target(from: Vector2, points: PackedVector2Array, rng: RandomNumberGenerator) -> Vector2:
	var best := points[rng.randi_range(0, points.size() - 1)]
	var i := 0
	while i < 8:
		var pick := points[rng.randi_range(0, points.size() - 1)]
		if WrapMath.nearest_distance(from, pick, Vector2.ZERO, false, false) >= 96.0:
			return pick
		best = pick
		i += 1
	return best


## A fake player position far outside the monster's senses so ground
## monsters patrol normally instead of chasing the probe.
static func _lure_point(enemy: Enemy, grid: ArenaGrid, spec: EnemySpec, rng: RandomNumberGenerator) -> Vector2:
	var ts := float(maxi(grid.tile_size, 1))
	var reach := maxf(spec.aggro_range, spec.aggro_height) + ts * 2.0
	for attempt in 10:
		var col := rng.randi_range(0, grid.columns - 1)
		var row := rng.randi_range(0, grid.rows - 1)
		var candidate := Vector2((float(col) + 0.5) * ts, (float(row) + 0.5) * ts)
		if enemy.delta_to(candidate).length() >= reach:
			return candidate
	return enemy.global_position + Vector2(reach * 2.0, reach * 2.0)


static func _shuffle(list: Array[Vector2i], rng: RandomNumberGenerator) -> void:
	for index in range(list.size() - 1, 0, -1):
		var swap := rng.randi_range(0, index)
		var held := list[index]
		list[index] = list[swap]
		list[swap] = held
