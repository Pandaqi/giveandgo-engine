class_name TeamshotHazards
extends RefCounted
## Hazard checks and respawn placement for Teamshot: spikes, enemy shots,
## touching monsters, safe-ground memory and a safe respawn spot. The campaign
## module has a richer version (ThreatSweep/LivesLedger); modules never share
## classes across modes, so Teamshot keeps this compact one of its own.

const SPIKE_BACKOFF := Vector2(24.0, 28.0)
## How far below the feet a spike cell still counts: feet level with the top
## edge of a spike tile are touching it, open floor above stays safe.
const SPIKE_SURFACE_PROBE := 4.0
## Small contact slack so boxes that visually touch always count.
const ENEMY_CONTACT_SLACK := 2.0


## First hazard touching `player` this tick: an empty dictionary when safe,
## otherwise {kind, source, shot} where kind is "spike", "shot" or "enemy".
static func find_hit(stage: GameStage, player: Player) -> Dictionary:
	var grid := stage.grid
	if grid == null or player == null or not is_instance_valid(player):
		return {}
	var position := player.global_position
	var body_half := player.half_extents()
	var half := player.hurt_half_extents()
	var hurt_radius := maxf(half.x, half.y)
	if touches_spikes(grid, position, half, body_half.y):
		return {
			"kind": "spike",
			"source": position + Vector2(-player.facing * SPIKE_BACKOFF.x, SPIKE_BACKOFF.y),
			"shot": null,
		}
	for shot in stage.shots:
		if shot == null or not is_instance_valid(shot) or not shot.active:
			continue
		if grid.nearest_distance(position, shot.global_position) <= shot.radius + hurt_radius:
			return {"kind": "shot", "source": shot.global_position, "shot": shot}
	for enemy in stage.enemies:
		if enemy == null or not is_instance_valid(enemy) or not enemy.active:
			continue
		if enemy.spec == null or not enemy.spec.contact_hurts:
			continue
		var enemy_half := enemy.half_extents()
		var delta := grid.nearest_delta(enemy.global_position, position)
		if absf(delta.x) < enemy_half.x + half.x + ENEMY_CONTACT_SLACK and absf(delta.y) < enemy_half.y + half.y + ENEMY_CONTACT_SLACK:
			return {"kind": "enemy", "source": enemy.global_position, "shot": null}
	return {}


## True when a body box (plus a small surface probe below the feet) overlaps
## a spike tile.
static func touches_spikes(grid: ArenaGrid, position: Vector2, half: Vector2, feet_half_y: float = -1.0) -> bool:
	if grid == null:
		return false
	if grid.overlaps_kind(position, half, TileKind.Kind.SPIKE):
		return true
	var feet := feet_half_y if feet_half_y > 0.0 else half.y
	var shift := maxf(feet - half.y, 0.0) + SPIKE_SURFACE_PROBE
	return grid.overlaps_kind(position + Vector2(0.0, shift), Vector2(half.x, maxf(half.y, feet)), TileKind.Kind.SPIKE)


## Remembers where each grounded player last stood on safe ground (keyed by
## the Player instance so seat changes keep the spot).
static func track_safe_spots(grid: ArenaGrid, players: Dictionary, safe_spots: Dictionary) -> void:
	if grid == null:
		return
	for slot_value: int in players.keys():
		var player := players[slot_value] as Player
		if player == null or not is_instance_valid(player) or player.downed or player.respawning or not player.is_on_floor_state():
			continue
		if is_unsafe_spot(grid, player.global_position, player.half_extents()):
			continue
		safe_spots[player.get_instance_id()] = player.global_position


## True when a body at `position` touches spikes or has no floor under it.
static func is_unsafe_spot(grid: ArenaGrid, position: Vector2, half: Vector2) -> bool:
	if grid == null:
		return false
	if touches_spikes(grid, position, half, half.y):
		return true
	var ts := float(grid.tile_size)
	var left := int(floor((position.x - half.x + 1.0) / ts))
	var right := int(floor((position.x + half.x - 1.0) / ts))
	var top := int(floor((position.y + half.y + 1.0) / ts))
	var bottom := int(floor((position.y + half.y + 26.0) / ts))
	for row in range(top, bottom + 1):
		for col in range(left, right + 1):
			if grid.is_solid(col, row):
				return false
	return true


## Keeps the death spot when it is safe; otherwise falls back to the player's
## last safe spot on the ground, then to the arena spawn. A respawn never
## lands in spikes or over a pit, so there is no respawn loop.
static func respawn_position(player: Player, death_position: Vector2, fallback: Vector2, grid: ArenaGrid, safe_spots: Dictionary) -> Vector2:
	if grid == null or player == null or not is_instance_valid(player):
		return death_position
	var half := player.half_extents()
	if not is_unsafe_spot(grid, death_position, half):
		return death_position
	var safe: Variant = safe_spots.get(player.get_instance_id())
	if safe != null and not is_unsafe_spot(grid, safe as Vector2, half):
		return safe as Vector2
	if fallback != Vector2.INF and not is_unsafe_spot(grid, fallback, half):
		return fallback
	return fallback if fallback != Vector2.INF else death_position
