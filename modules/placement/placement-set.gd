class_name PlacementSet
extends RefCounted
## A live set of placed things on an arena. Each item keeps its own rule, so
## it can be checked, moved, swapped or dragged interactively after placement:
## `place` / `find_and_place` put it down, `move` relocates it, and the
## grab / drag_to / end_drag trio previews and commits a drag (a blocked drop
## leaves the item where it was). Signals tell the owner what changed.

signal placed(id: StringName, cell: Vector2i)
signal moved(id: StringName, from: Vector2i, to: Vector2i)
signal removed(id: StringName, cell: Vector2i)
signal rejected(id: StringName, cell: Vector2i, problems: Array)

var grid: ArenaGrid
var _items: Dictionary = {}
var _drag_id: StringName = &""
var _drag_from: Vector2i = PlacementSolver.NONE
var _drag_cell: Vector2i = PlacementSolver.NONE


func setup(arena_grid: ArenaGrid) -> void:
	grid = arena_grid
	_items.clear()
	_drag_id = &""
	_drag_from = PlacementSolver.NONE
	_drag_cell = PlacementSolver.NONE


func has(id: StringName) -> bool:
	return _items.has(id)


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for key: Variant in _items.keys():
		out.append(key as StringName)
	return out


func count() -> int:
	return _items.size()


func cell_of(id: StringName) -> Vector2i:
	if not _items.has(id):
		return PlacementSolver.NONE
	return (_items[id] as Dictionary)["cell"] as Vector2i


func rule_of(id: StringName) -> PlacementRule:
	if not _items.has(id):
		return null
	return (_items[id] as Dictionary)["rule"] as PlacementRule


func data_of(id: StringName) -> Variant:
	if not _items.has(id):
		return null
	return (_items[id] as Dictionary).get("data")


## Every cell of every placed footprint (except `exclude_id`), used as the
## blocked map for solver searches.
func occupied_cells(exclude_id: StringName = &"") -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in _items.keys():
		if key == exclude_id:
			continue
		var entry: Dictionary = _items[key] as Dictionary
		var cell: Vector2i = entry["cell"] as Vector2i
		var size := _footprint(entry["rule"] as PlacementRule)
		for dy in size.y:
			for dx in size.x:
				out[Vector2i(cell.x + dx, cell.y + dy)] = true
	return out


## All problems for placing `rule` at `cell` while keeping every other item:
## the arena rule checks plus overlap with the other footprints.
func problems_for(id: StringName, cell: Vector2i, rule: PlacementRule) -> Array[String]:
	var out := PlacementSolver.problems(grid, cell, rule)
	if rule == null:
		return out
	var size := _footprint(rule)
	var other_id := _drag_id if _drag_id != &"" else id
	for key: Variant in _items.keys():
		if key == id or key == other_id:
			continue
		var entry: Dictionary = _items[key] as Dictionary
		if _overlaps(cell, size, entry["cell"] as Vector2i, _footprint(entry["rule"] as PlacementRule)):
			out.append("occupied")
			break
	return out


func can_place(id: StringName, cell: Vector2i, rule: PlacementRule) -> bool:
	return problems_for(id, cell, rule).is_empty()


func place(id: StringName, cell: Vector2i, rule: PlacementRule, data: Variant = null) -> bool:
	var problems := problems_for(id, cell, rule)
	if not problems.is_empty():
		rejected.emit(id, cell, problems)
		return false
	_items[id] = {"cell": cell, "rule": rule, "data": data}
	placed.emit(id, cell)
	return true


## Picks the best valid cell near `origin` and places the item there. Returns
## the chosen cell, or PlacementSolver.NONE when no spot was found.
func find_and_place(id: StringName, origin: Vector2i, rule: PlacementRule, data: Variant = null,
		max_radius: int = 12) -> Vector2i:
	var spot := PlacementSolver.find(grid, origin, rule, occupied_cells(), max_radius)
	if spot == PlacementSolver.NONE:
		rejected.emit(id, origin, ["no valid spot nearby"])
		return PlacementSolver.NONE
	if not place(id, spot, rule, data):
		return PlacementSolver.NONE
	return spot


func move(id: StringName, cell: Vector2i) -> bool:
	if not _items.has(id):
		return false
	var entry: Dictionary = _items[id] as Dictionary
	var from := entry["cell"] as Vector2i
	if from == cell:
		return true
	var rule := entry["rule"] as PlacementRule
	var problems := problems_for(id, cell, rule)
	if not problems.is_empty():
		rejected.emit(id, cell, problems)
		return false
	entry["cell"] = cell
	_items[id] = entry
	moved.emit(id, from, cell)
	return true


func remove(id: StringName) -> bool:
	if not _items.has(id):
		return false
	var cell := (_items[id] as Dictionary)["cell"] as Vector2i
	if _drag_id == id:
		_drag_id = &""
		_drag_cell = PlacementSolver.NONE
	_items.erase(id)
	removed.emit(id, cell)
	return true


## Replaces the constraints of a placed item. Only takes effect when the item
## still fits at its current cell under the new rule.
func set_rule(id: StringName, rule: PlacementRule) -> bool:
	if not _items.has(id) or rule == null:
		return false
	var entry: Dictionary = _items[id] as Dictionary
	var cell := entry["cell"] as Vector2i
	if not problems_for(id, cell, rule).is_empty():
		rejected.emit(id, cell, problems_for(id, cell, rule))
		return false
	entry["rule"] = rule
	_items[id] = entry
	return true


func change_data(id: StringName, data: Variant) -> bool:
	if not _items.has(id):
		return false
	var entry: Dictionary = _items[id] as Dictionary
	entry["data"] = data
	_items[id] = entry
	return true


# --- Interactive move ------------------------------------------------------

func grab(id: StringName) -> bool:
	if not _items.has(id):
		return false
	_drag_id = id
	_drag_from = cell_of(id)
	_drag_cell = _drag_from
	return true


func is_dragging() -> bool:
	return _drag_id != &""


func drag_id() -> StringName:
	return _drag_id


## Preview cell of the carried item. False (and the preview stays put) when
## the new cell breaks the rule or overlaps another item.
func drag_to(cell: Vector2i) -> bool:
	if not _items.has(_drag_id):
		return false
	var rule := rule_of(_drag_id)
	if not problems_for(_drag_id, cell, rule).is_empty():
		return false
	_drag_cell = cell
	return true


func drag_cell() -> Vector2i:
	return _drag_cell


## Commits the drag. Returns the final cell (the old one when the drag never
## moved or was cancelled).
func end_drag() -> Vector2i:
	if not _items.has(_drag_id):
		_drag_id = &""
		_drag_cell = PlacementSolver.NONE
		return PlacementSolver.NONE
	var id := _drag_id
	var from := _drag_from
	var target := _drag_cell
	_drag_id = &""
	_drag_cell = PlacementSolver.NONE
	if target != from:
		move(id, target)
	return cell_of(id)


func cancel_drag() -> void:
	_drag_id = &""
	_drag_cell = PlacementSolver.NONE


static func _footprint(rule: PlacementRule) -> Vector2i:
	if rule == null:
		return Vector2i.ONE
	return Vector2i(maxi(rule.size.x, 1), maxi(rule.size.y, 1))


static func _overlaps(a: Vector2i, a_size: Vector2i, b: Vector2i, b_size: Vector2i) -> bool:
	return a.x < b.x + b_size.x and a.x + a_size.x > b.x and a.y < b.y + b_size.y and a.y + a_size.y > b.y
