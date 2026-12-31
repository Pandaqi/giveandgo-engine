extends TestKit
## Engine pathing support: dynamic open-cell routing with hop/drop steps,
## retargeting and interruptions (PathGrid, PathFollower) plus fixed authored
## routes with loop, ping-pong, dwell and route swaps (PathRoute, RouteFollower).

const ROWS: Array[String] = [
	"##########",
	"#...#....#",
	"#...#....#",
	"#........#",
	"#........#",
	"##########",
]
const WALLED: Array[String] = [
	"#####",
	"#...#",
	"#####",
	"#...#",
	"#####",
]


func _grid(rows: Array[String]) -> ArenaGrid:
	var spec := ArenaSpec.new()
	spec.columns = rows[0].length()
	spec.rows = rows.size()
	spec.tile_size = 32
	spec.wrap_horizontal = false
	spec.wrap_vertical = false
	spec.solid_rows = PackedStringArray(rows)
	return ArenaGrid.from_spec(spec)


func _path_grid(rows: Array[String]) -> PathGrid:
	var grid := _grid(rows)
	var path_grid := PathGrid.new()
	path_grid.setup(grid)
	return path_grid


func _finish(follower: PathFollower, seconds: float = 5.0) -> void:
	var elapsed := 0.0
	while not follower.is_done() and elapsed < seconds:
		follower.advance(1.0 / 60.0)
		elapsed += 1.0 / 60.0


func _finish_route(follower: RouteFollower, seconds: float = 5.0) -> void:
	var elapsed := 0.0
	while not follower.is_done() and elapsed < seconds:
		follower.advance(1.0 / 60.0)
		elapsed += 1.0 / 60.0


func test_grid_finds_open_cell_route_with_hops_and_drops() -> void:
	var path_grid := _path_grid(ROWS)
	var from := path_grid.center_of(Vector2i(2, 1))
	var to := path_grid.center_of(Vector2i(6, 1))
	assert_true(path_grid.is_open(Vector2i(2, 1)), "open cell reads open")
	assert_false(path_grid.is_open(Vector2i(4, 2)), "solid cell reads blocked")
	assert_false(path_grid.is_open(Vector2i(4, 1)), "the wall between the two upper rooms blocks the way")
	var steps := path_grid.find_steps(from, to)
	assert_true(steps.size() > 0, "a route exists through the open arena")
	var kinds: Array[StringName] = []
	for step in steps:
		kinds.append(step["kind"] as StringName)
		assert_true(path_grid.is_open(step["cell"] as Vector2i), "every route cell is open")
		assert_eq(step["position"], path_grid.center_of(step["cell"] as Vector2i), "waypoints sit on tile centres")
	assert_true(kinds.has(&"drop"), "the route drops down a ledge")
	assert_true(kinds.has(&"hop"), "the route hops up a ledge")
	assert_eq(steps[steps.size() - 1]["position"], to, "the route ends on the goal cell")
	var path := path_grid.find_path(from, to)
	assert_eq(path.size(), steps.size(), "find_path keeps the waypoint count")
	assert_eq(path[path.size() - 1], to)
	var near := path_grid.nearest_open(Vector2i(4, 2))
	assert_true(path_grid.is_open(near), "nearest_open finds an open cell next to a blocked one")
	var walled := _path_grid(WALLED)
	assert_eq(walled.find_steps(walled.center_of(Vector2i(1, 1)), walled.center_of(Vector2i(3, 3))).size(), 0, "a wall blocks the route")
	var direct := walled.find_steps(walled.center_of(Vector2i(1, 1)), walled.center_of(Vector2i(3, 3)), true)
	assert_eq(direct.size(), 1, "direct fallback returns one step")
	assert_eq(walled.reachable_count(walled.center_of(Vector2i(1, 1))), 3, "reachable count fits the open island")


func test_follower_moves_retargets_and_handles_interruptions() -> void:
	var path_grid := _path_grid(ROWS)
	var from := path_grid.center_of(Vector2i(2, 1))
	var to := path_grid.center_of(Vector2i(6, 1))
	var follower := PathFollower.new()
	var seen: Array[StringName] = []
	var finished := {"count": 0}
	follower.step_started.connect(func(kind: StringName, _target: Vector2) -> void: seen.append(kind))
	follower.finished.connect(func() -> void: finished["count"] = int(finished["count"]) + 1)
	assert_true(follower.begin_at(from, to, path_grid), "the follower builds a route")
	assert_false(follower.is_done())
	_finish(follower)
	assert_true(follower.is_done(), "the follower reaches the end")
	assert_eq(follower.position, to, "the follower ends on the goal")
	assert_eq(int(finished["count"]), 1, "the finished signal fires once")
	assert_true(seen.has(&"drop") and seen.has(&"hop"), "step kinds report drops and hops")
	assert_true(follower.visual_lift() >= 0.0)
	# Pause, interrupt and hold all stop movement without losing the route.
	assert_true(follower.begin_at(from, to, path_grid))
	follower.advance(0.1)
	var mark := follower.position
	follower.pause()
	follower.advance(0.5)
	assert_eq(follower.position, mark, "a paused follower stays put")
	follower.resume()
	follower.interrupt()
	follower.advance(0.5)
	assert_eq(follower.position, mark, "an interrupted follower stays put")
	follower.resume_interrupt()
	follower.hold(0.3)
	follower.advance(0.2)
	assert_eq(follower.position, mark, "a hold waits before moving")
	follower.advance(0.2)
	assert_true(follower.position != mark, "the follower moves again after the hold")
	# Retarget while moving keeps the new goal.
	assert_true(follower.begin_at(from, to, path_grid))
	follower.advance(0.15)
	var other := path_grid.center_of(Vector2i(1, 1))
	assert_true(follower.retarget(other), "retargeting finds a new route")
	_finish(follower)
	assert_eq(follower.position, other, "the follower ends on the retargeted goal")
	# Unreachable goals report false; direct moves still work.
	var walled := _path_grid(WALLED)
	var stuck := PathFollower.new()
	assert_false(stuck.begin_at(walled.center_of(Vector2i(1, 1)), walled.center_of(Vector2i(3, 3)), walled), "no route means false")
	stuck.begin_direct(walled.center_of(Vector2i(3, 3)), walled.center_of(Vector2i(1, 1)))
	_finish(stuck)
	assert_eq(stuck.position, walled.center_of(Vector2i(3, 3)), "a direct move lands on its target")


## Grounded test arena: a full floor, one raised bridge and one high shelf
## that needs a second hop to reach.
const GROUND_ROWS: Array[String] = [
	"##########",
	"#........#",
	"#........#",
	"#...##...#",
	"#........#",
	"#....##..#",
	"#........#",
	"##########",
]
const ISLAND_ROWS: Array[String] = [
	"##########",
	"#........#",
	"#..####..#",
	"#........#",
	"#........#",
	"#........#",
	"#........#",
	"##########",
]


func test_ground_routing_uses_standing_cells_only() -> void:
	var path_grid := _path_grid(GROUND_ROWS)
	assert_true(path_grid.is_standable(Vector2i(1, 6)), "a floor cell is standable")
	assert_false(path_grid.is_standable(Vector2i(1, 2)), "open air above the floor is not standable")
	assert_true(path_grid.is_standable(Vector2i(4, 2)), "the top of the raised shelf is standable")
	var floor_point := path_grid.center_of(Vector2i(1, 6))
	var shelf_point := path_grid.center_of(Vector2i(4, 2))
	var steps := path_grid.find_ground_steps(floor_point, shelf_point)
	assert_true(not steps.is_empty(), "a grounded route reaches the shelf")
	var kinds: Array[StringName] = []
	for step in steps:
		var cell := step["cell"] as Vector2i
		assert_true(path_grid.is_standable(cell), "every grounded waypoint stands on a floor: %s" % str(cell))
		kinds.append(step["kind"] as StringName)
	assert_true(kinds.has(&"hop"), "the route hops up to the shelf: %s" % str(kinds))
	assert_eq(steps[steps.size() - 1]["position"], shelf_point, "the grounded route ends on the shelf")
	var down := path_grid.find_ground_steps(shelf_point, floor_point)
	var down_kinds: Array[StringName] = []
	for step in down:
		down_kinds.append(step["kind"] as StringName)
	assert_true(down_kinds.has(&"drop"), "walking back down uses a drop: %s" % str(down_kinds))
	var island := _path_grid(ISLAND_ROWS)
	assert_true(island.find_ground_steps(island.center_of(Vector2i(1, 6)), island.center_of(Vector2i(4, 1))).is_empty(), "a floating island out of jump reach has no grounded route")
	var reachable := path_grid.reachable_ground_cells(floor_point)
	assert_true(reachable.has(Vector2i(4, 2)), "the shelf is in the reachable standing set")
	assert_true(reachable.has(Vector2i(5, 4)), "the lower platform is reachable too")
	assert_false(island.reachable_ground_cells(island.center_of(Vector2i(1, 6))).has(Vector2i(4, 1)), "the unreachable island stays out")


func test_platform_follower_plays_real_gravity_arcs() -> void:
	var path_grid := _path_grid(GROUND_ROWS)
	var from := path_grid.center_of(Vector2i(1, 6))
	var to := path_grid.center_of(Vector2i(4, 2))
	var follower := PlatformFollower.new()
	var finished := {"count": 0}
	var seen: Array[StringName] = []
	follower.finished.connect(func() -> void: finished["count"] = int(finished["count"]) + 1)
	follower.step_started.connect(func(kind: StringName, _target: Vector2) -> void: seen.append(kind))
	assert_true(follower.begin_at(from, to, path_grid), "the platform follower plans a grounded route")
	assert_true(follower.grounded_route, "the follower knows it has a grounded route")
	var airborne_ticks := 0
	var max_lift := 0.0
	var lowest := from.y
	var ticks := 0
	while not follower.is_done() and ticks < 600:
		follower.advance(1.0 / 60.0)
		ticks += 1
		var cell := path_grid.cell_of(follower.position)
		assert_true(path_grid.is_open(cell), "the follower never passes through a solid tile: %s" % str(cell))
		if follower.airborne:
			airborne_ticks += 1
			max_lift = maxf(max_lift, lowest - follower.position.y)
	assert_true(follower.is_done(), "the platform follower reaches the shelf")
	assert_true(follower.position.distance_to(to) < 1.0, "the follower lands exactly on the goal cell")
	assert_true(airborne_ticks > 4, "the route really jumps and falls instead of gliding")
	assert_true(max_lift > 20.0, "the jump arc lifts the body off the ground")
	assert_eq(int(finished["count"]), 1, "finished fires once")
	assert_true(seen.has(&"hop"), "hop steps are announced")
	var island := _path_grid(ISLAND_ROWS)
	var stuck := PlatformFollower.new()
	assert_false(stuck.begin_at(island.center_of(Vector2i(1, 6)), island.center_of(Vector2i(4, 1)), island), "no grounded route means no follower route")
	assert_true(stuck.is_done() and not stuck.grounded_route)
	# Interruptions and pause keep the route; retarget plans a fresh grounded one.
	assert_true(follower.begin_at(from, to, path_grid))
	follower.advance(0.1)
	var mark := follower.position
	follower.pause()
	follower.advance(0.5)
	assert_eq(follower.position, mark, "a paused platform follower waits")
	follower.resume()
	follower.interrupt()
	follower.advance(0.5)
	assert_eq(follower.position, mark, "an interrupted platform follower waits")
	follower.resume_interrupt()
	assert_true(follower.retarget(path_grid.center_of(Vector2i(1, 6)), path_grid), "retargeting plans a new grounded route")
	ticks = 0
	while not follower.is_done() and ticks < 600:
		follower.advance(1.0 / 60.0)
		ticks += 1
	assert_true(follower.position.distance_to(from) < 1.0, "the retargeted follower walks back to the floor")


func test_static_route_loop_pingpong_and_interruptions() -> void:
	var points: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(100.0, 0.0), Vector2(100.0, 100.0)]
	var route := PathRoute.from_points(&"patrol", points)
	assert_eq(route.count(), 3)
	assert_true(route.is_valid())
	assert_eq(route.nearest_index(Vector2(99.0, 4.0)), 1, "nearest waypoint is found")
	var seen: Array[int] = []
	var done := {"count": 0}
	var walker := RouteFollower.new()
	walker.waypoint_reached.connect(func(index: int) -> void: seen.append(index))
	walker.finished.connect(func() -> void: done["count"] = int(done["count"]) + 1)
	walker.begin(route)
	assert_eq(walker.position, points[0], "the route starts on its first waypoint")
	_finish_route(walker)
	assert_true(walker.is_done(), "a one-shot route ends")
	assert_eq(walker.position, points[2], "the route ends on its last waypoint")
	assert_eq(seen, [1, 2] as Array[int], "waypoints fire in order")
	assert_eq(int(done["count"]), 1, "the finished signal fires once")
	walker.reverse()
	assert_false(walker.is_done(), "reversing revives a finished route")
	_finish_route(walker)
	assert_eq(walker.position, points[0], "the reversed route walks back home")
	# Loop with a dwell pause at each waypoint.
	var loop_route := PathRoute.from_points(&"loop", [Vector2(0.0, 0.0), Vector2(100.0, 0.0)] as Array[Vector2], true, 100.0)
	loop_route.dwell = 0.5
	var looper := RouteFollower.new()
	looper.begin(loop_route)
	looper.advance(1.5)
	assert_eq(looper.position, Vector2(100.0, 0.0), "the loop reaches its second waypoint")
	var paused_at := looper.position
	looper.advance(0.2)
	assert_eq(looper.position, paused_at, "the dwell pauses at the waypoint")
	looper.advance(0.5)
	assert_true(looper.position != paused_at, "the loop moves on after the dwell")
	for _step in 300:
		looper.advance(1.0 / 60.0)
		if looper.position.x < 50.0:
			break
	assert_false(looper.is_done(), "a looping route never finishes")
	# Ping-pong turns around at both ends.
	var ping := PathRoute.from_points(&"ping", [Vector2(0.0, 0.0), Vector2(100.0, 0.0)] as Array[Vector2], false, 100.0)
	ping.ping_pong = true
	var ponger := RouteFollower.new()
	ponger.begin(ping)
	for _step in 240:
		ponger.advance(1.0 / 60.0)
	assert_false(ponger.is_done(), "a ping-pong route never finishes")
	assert_true(ponger.position.x >= 0.0 and ponger.position.x <= 100.0, "a ping-pong route stays between its ends")
	# Pause, interrupt and hold; swapping to another route keeps the nearest spot.
	var runner := RouteFollower.new()
	runner.begin(route)
	runner.pause()
	runner.advance(1.0)
	assert_eq(runner.position, points[0], "a paused route stays put")
	runner.resume()
	runner.interrupt()
	runner.advance(1.0)
	assert_eq(runner.position, points[0], "an interrupted route stays put")
	runner.resume_interrupt()
	runner.hold(0.2)
	runner.advance(0.1)
	assert_eq(runner.position, points[0], "a route holds during a scripted pause")
	runner.advance(3.0)
	assert_eq(runner.position, points[1], "the route continues to the next waypoint after the hold")
	var other_route := PathRoute.from_points(&"other", [Vector2(100.0, 0.0), Vector2(100.0, 50.0)] as Array[Vector2])
	runner.swap_route(other_route)
	assert_false(runner.is_done())
	assert_eq(runner.position, Vector2(100.0, 0.0), "swap_route keeps the nearest waypoint")
	_finish_route(runner)
	assert_eq(runner.position, Vector2(100.0, 50.0), "the swapped route finishes on its last waypoint")
