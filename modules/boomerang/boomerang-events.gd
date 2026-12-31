class_name BoomerangEvents
extends RefCounted
## Small event table for one-throw boomerang scoring. A mode owns its table
## (rows are data, not hardcoded branches): each row has an id, a callout
## title, base points and flow charge. `points()` multiplies the base by the
## combo index, so tables stay easy to retune and to test.

var _rows: Dictionary = {}


func add(id: StringName, event_title: String, base_points: int = 0, flow_charge: float = 0.0) -> BoomerangEvents:
	_rows[id] = {"title": event_title, "points": base_points, "charge": flow_charge}
	return self


func has(id: StringName) -> bool:
	return _rows.has(id)


func title(id: StringName) -> String:
	return str((_rows[id] as Dictionary).get("title", "")) if _rows.has(id) else ""


func charge(id: StringName) -> float:
	return float((_rows[id] as Dictionary).get("charge", 0.0)) if _rows.has(id) else 0.0


## Points for one event at `combo_index` (1-based; clamped to 1).
func points(id: StringName, combo_index: int = 1) -> int:
	if not _rows.has(id):
		return 0
	return int((_rows[id] as Dictionary).get("points", 0)) * maxi(combo_index, 1)


## Default table from docs/mode-boomerang.md.
static func default_table() -> BoomerangEvents:
	var table := BoomerangEvents.new()
	table.add(&"target", "HIT!", 100, 0.1)
	table.add(&"bank", "BANK!", 50, 0.05)
	table.add(&"double_bank", "DOUBLE!", 150, 0.15)
	table.add(&"pinball", "PINBALL!", 500, 0.35)
	table.add(&"long_catch", "LONG CATCH!", 200, 0.2)
	table.add(&"perfect", "PERFECT!", 250, 0.25)
	return table
