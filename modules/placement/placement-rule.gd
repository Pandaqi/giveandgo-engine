class_name PlacementRule
extends Resource
## Constraints for placing one thing on a tile arena. A rule says what holds
## the thing up, how big its footprint is and whether the footprint must be
## clear. Rules are plain data, so authoring, runtime placement and an in-game
## editor all share the same check.
##
##   floor item:   needs_floor = true  (a solid tile must sit directly below)
##   wall item:    needs_floor = false, wall_hang = true  (hangs from a wall)
##   ceiling item: needs_floor = false, ceiling_hang = true
##   floor or wall: needs_floor = false, wall_hang = true (floor still works)
##   floating item: needs_support = false (anything open is fine)

const WALL_LEFT := 1
const WALL_RIGHT := 2
const WALL_TOP := 4
const WALL_BOTTOM := 8
const WALL_HORIZONTAL := WALL_LEFT | WALL_RIGHT
const WALL_ANY := WALL_LEFT | WALL_RIGHT | WALL_TOP | WALL_BOTTOM

## Footprint in tiles starting at the placed cell (x right, y down).
@export var size: Vector2i = Vector2i(1, 1)
## True: a solid floor tile is required directly below the footprint.
## False: any enabled support (floor, wall, ceiling) is enough.
@export var needs_floor: bool = true
## False: the thing may float in open air with no support at all.
@export var needs_support: bool = true
## When `needs_floor` is false the footprint may hang from a solid wall side.
@export var wall_hang: bool = false
## Which wall sides can hold the thing (PlacementRule.WALL_* bits).
@export var wall_mask: int = WALL_ANY
## When `needs_floor` is false the footprint may hang from a solid ceiling.
@export var ceiling_hang: bool = false
## Footprint cells must be empty (no solid tile, spike or hazard).
@export var clear_footprint: bool = true
## Free label the owner can use (for example &"chair" or &"shelf").
@export var tag: StringName = &""


static func floor_item(item_tag: StringName = &"", width: int = 1) -> PlacementRule:
	var rule := PlacementRule.new()
	rule.size = Vector2i(maxi(width, 1), 1)
	rule.needs_floor = true
	rule.tag = item_tag
	return rule


static func wall_item(item_tag: StringName = &"", mask: int = WALL_HORIZONTAL) -> PlacementRule:
	var rule := PlacementRule.new()
	rule.needs_floor = false
	rule.wall_hang = true
	rule.wall_mask = mask
	rule.tag = item_tag
	return rule


static func ceiling_item(item_tag: StringName = &"") -> PlacementRule:
	var rule := PlacementRule.new()
	rule.needs_floor = false
	rule.ceiling_hang = true
	rule.tag = item_tag
	return rule


static func floor_or_wall(item_tag: StringName = &"", mask: int = WALL_HORIZONTAL) -> PlacementRule:
	var rule := PlacementRule.new()
	rule.needs_floor = false
	rule.wall_hang = true
	rule.wall_mask = mask
	rule.tag = item_tag
	return rule


static func floating(item_tag: StringName = &"") -> PlacementRule:
	var rule := PlacementRule.new()
	rule.needs_floor = false
	rule.needs_support = false
	rule.tag = item_tag
	return rule
