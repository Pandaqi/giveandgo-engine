class_name ArenaSpec
extends Resource
## Data for one tile arena: map rows, wrap flags, theme and spawn points.
## Map characters: '#' solid, 'B' bouncy pad, '^' permanent spikes, 'T' timed
## (pop-up) spikes, '.' empty.
## `mirrored` marks an arena whose left half is copied onto the right half
## (solid rows stay symmetric; decorations and the backdrop may differ).

@export var display_name: String = "Arena"
@export var theme: TileTheme
@export var columns: int = 40
@export var rows: int = 22
@export var tile_size: int = 32
@export var wrap_horizontal: bool = true
@export var wrap_vertical: bool = true
@export var mirrored: bool = false
## Tight Towerfall-like arena: open ratio must stay at or below TIGHT_OPEN_RATIO.
@export var tight: bool = false
## Free-layout arenas opt in to the ArenaBalance gates: even fill in every
## quadrant, no single floor line, one-tile walls and no solid 3x3 blocks.
@export var balanced: bool = false
## Schedule of the timed spikes ('T'): one full cycle lasts this many seconds;
## the spikes are extended (deadly) for `timed_spike_on_time` of them and
## retracted (safe solid ground) for the rest. They warn shortly before they pop.
@export_range(1.0, 10.0, 0.1) var timed_spike_period: float = 3.6
@export_range(0.2, 5.0, 0.1) var timed_spike_on_time: float = 1.8
@export var solid_rows: PackedStringArray = []
@export var player_spawns: Array[Vector2] = []
@export var ball_spawns: Array[Vector2] = []
@export var enemy_spawns: Array[Vector2] = []
@export var target_spots: Array[Vector2] = []
## Named points in arena pixels, e.g. {"window": [Vector2(..), Vector2(..)]}:
## serving windows, spawn pads, cover spots. Mode code reads them through
## marker_points(); ArenaScale moves them along when the arena grows.
@export var markers: Dictionary = {}
## Growth mapping filled by ArenaScale when the arena is scaled for more
## players: base size and the base cell -> grown cell maps (empty = unscaled).
@export var base_columns: int = 0
@export var base_rows: int = 0
@export var column_map: PackedInt32Array = PackedInt32Array()
@export var row_map: PackedInt32Array = PackedInt32Array()


func size_px() -> Vector2:
	return Vector2(float(columns * tile_size), float(rows * tile_size))


func center_px() -> Vector2:
	return size_px() * 0.5


func player_spawn_for(slot: int) -> Vector2:
	if player_spawns.is_empty():
		return Vector2(size_px().x * 0.5, size_px().y * 0.5)
	return player_spawns[posmod(slot, player_spawns.size())]


func ball_spawn_for(index: int) -> Vector2:
	if ball_spawns.is_empty():
		return center_px()
	return ball_spawns[posmod(index, ball_spawns.size())]


func enemy_spawn_for(index: int) -> Vector2:
	if enemy_spawns.is_empty():
		return center_px()
	return enemy_spawns[posmod(index, enemy_spawns.size())]


## Points of the named marker group (never null). Falls back to ball spawns
## when the arena has no such markers.
func marker_points(marker_name: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var raw: Variant = markers.get(marker_name, null)
	if raw is Array:
		for point: Variant in raw:
			if point is Vector2:
				out.append(point)
	if out.is_empty():
		out.assign(ball_spawns)
	return out


## One marker point by index (wraps around the group; center as last resort).
func marker_point(marker_name: String, index: int = 0) -> Vector2:
	var points := marker_points(marker_name)
	if points.is_empty():
		return center_px()
	return points[posmod(index, points.size())]


func marker_count(marker_name: String) -> int:
	var raw: Variant = markers.get(marker_name, null)
	return (raw as Array).size() if raw is Array else 0


## True when the left half of the map equals the mirrored right half.
## Core mirroring support: author half a map and mirror it automatically.
func is_mirrored() -> bool:
	if columns % 2 != 0 or solid_rows.size() != rows:
		return false
	for row_index in rows:
		var line: String = solid_rows[row_index]
		if line.length() != columns:
			return false
		for col_index in floori(columns * 0.5):
			if line[col_index] != line[columns - 1 - col_index]:
				return false
	return true


func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if columns <= 0 or rows <= 0 or tile_size <= 0:
		errors.append("arena size must be positive")
	if solid_rows.size() != rows:
		errors.append("expected %d map rows, found %d" % [rows, solid_rows.size()])
	for row_index in solid_rows.size():
		var line: String = solid_rows[row_index]
		if line.length() != columns:
			errors.append("row %d has %d columns, expected %d" % [row_index, line.length(), columns])
		for col_index in line.length():
			if not TileKind.is_valid_char(line[col_index]):
				errors.append("row %d col %d has unknown tile '%s'" % [row_index, col_index, line[col_index]])
	if mirrored and not is_mirrored():
		errors.append("arena is marked mirrored but the right half does not match the left half")
	if timed_spike_period <= 0.0 or timed_spike_on_time <= 0.0 or timed_spike_on_time >= timed_spike_period:
		errors.append("timed spikes need 0 < on time < period (got %.1f of %.1f)" % [timed_spike_on_time, timed_spike_period])
	if theme == null:
		errors.append("arena has no theme")
	if player_spawns.is_empty():
		errors.append("arena has no player spawns")
	if ball_spawns.is_empty():
		errors.append("arena has no ball spawns")
	return errors


func is_valid() -> bool:
	return validation_errors().is_empty()
