class_name ThreatSweep
extends RefCounted
## Hazard sweep shared by the campaign and every mode built on the stage:
## reports which living players touch spikes, an enemy shot or a hurting
## monster body this tick, and applies one hit. `run` is duck-typed: it needs
## is_playing(), respawn_spots and respawn_position(...) (see CampaignRun).
## Fairness: every check tests the player's secret hurtbox (the body box inset
## by PlayerTune.hurt_inset), so a near miss never kills. Spikes test the
## hurt box plus a few pixels below the visual feet, so a player standing on
## top of a spike tile still hurts the moment invulnerability ends, while the
## side of a spike tile is a solid wall (TileMover spikes_block) that never
## kills. Monster contact uses the hurt box too, so monster bodies are
## effectively harder to bump into.

const PLAYER_RADIUS := 12.0
const SPIKE_BACKOFF := Vector2(24.0, 28.0)
## How far below the feet a spike cell still counts: a body standing right on
## top of a spike tile (feet level with its top edge) is touching the spikes,
## not standing safely above them. Open floor above a spike cell stays safe
## because the probe only reaches 4 px.
const SPIKE_SURFACE_PROBE := 4.0
## Small contact slack so boxes that visually touch always count.
const ENEMY_CONTACT_SLACK := 2.0
const HIT_IGNORED := "ignored"
const HIT_ABSORBED := "absorbed"
const HIT_HURT := "hurt"
const HIT_DOWNED := "downed"
const HIT_ALL_DOWNED := "all_downed"


## One player in danger this tick: what touched them, where it came from and
## which shot (if any) has to be removed when the hit is applied.
class Hit:
	extends RefCounted
	var slot: int = 0
	var kind: String = "spike"
	var source: Vector2 = Vector2.ZERO
	var shot: EnemyShot = null
	var player: Player = null


## True when `half` at `position` overlaps spikes or its feet rest within a
## hair of a spike tile's top edge (standing on spikes). `feet_half_y` is the
## visual body half height when `half` is a smaller hurt box: the surface
## probe always reaches SPIKE_SURFACE_PROBE px below the visual feet. Shared
## by the threat sweep and tests.
static func touches_spikes(grid: ArenaGrid, position: Vector2, half: Vector2, feet_half_y: float = -1.0) -> bool:
	if grid.overlaps_kind(position, half, TileKind.Kind.SPIKE):
		return true
	var feet := feet_half_y if feet_half_y > 0.0 else half.y
	var shift := maxf(feet - half.y, 0.0) + SPIKE_SURFACE_PROBE
	var probe_half := Vector2(half.x, maxf(half.y, feet))
	return grid.overlaps_kind(position + Vector2(0.0, shift), probe_half, TileKind.Kind.SPIKE)


## Returns one Hit per player in danger (kinds: "spike", "shot", "enemy").
static func find_hits(stage: GameStage, ledger: LivesLedger, players: Dictionary) -> Array[Hit]:
	var hits: Array[Hit] = []
	var grid := stage.grid
	if grid == null:
		return hits
	for slot in ledger.slots():
		var player := players.get(slot) as Player
		if player == null or not is_instance_valid(player) or not player.can_be_hurt():
			continue
		var position := player.global_position
		var body_half := player.half_extents()
		var half := player.hurt_half_extents()
		var hurt_radius := maxf(half.x, half.y)
		if touches_spikes(grid, position, half, body_half.y):
			hits.append(_hit(slot, "spike", position + Vector2(-player.facing * SPIKE_BACKOFF.x, SPIKE_BACKOFF.y), null, player))
			continue
		var hit_shot: EnemyShot = null
		for shot in stage.shots:
			if shot == null or not is_instance_valid(shot) or not shot.active:
				continue
			if grid.nearest_distance(position, shot.global_position) <= shot.radius + hurt_radius:
				hit_shot = shot
				break
		if hit_shot != null:
			hits.append(_hit(slot, "shot", hit_shot.global_position, hit_shot, player))
			continue
		for enemy in stage.enemies:
			if enemy == null or not is_instance_valid(enemy) or not enemy.active:
				continue
			if enemy.spec == null or not enemy.spec.contact_hurts:
				continue
			var enemy_half := enemy.half_extents()
			var delta := grid.nearest_delta(enemy.global_position, position)
			if absf(delta.x) < enemy_half.x + half.x + ENEMY_CONTACT_SLACK and absf(delta.y) < enemy_half.y + half.y + ENEMY_CONTACT_SLACK:
				hits.append(_hit(slot, "enemy", enemy.global_position, null, player))
				break
	return hits


static func _hit(slot: int, kind: String, source: Vector2, shot: EnemyShot, player: Player) -> Hit:
	var hit := Hit.new()
	hit.slot = slot
	hit.kind = kind
	hit.source = source
	hit.shot = shot
	hit.player = player
	return hit


## Applies one hazard hit: a shield absorbs it. Otherwise the player loses a
## life: with lives left they start a short respawn (handled by the mode),
## with zero lives they are downed. Returns one of the HIT_* outcomes.
static func hurt(stage: GameStage, ledger: LivesLedger, slot: int, player: Player, source_position: Vector2, player_tune: PlayerTune, absorb_invulnerability: float) -> String:
	if player == null or not is_instance_valid(player):
		return HIT_IGNORED
	if player.try_absorb_hit():
		stage.feedback.player_hit(slot, player.global_position, true)
		player.start_invulnerability(absorb_invulnerability)
		return HIT_ABSORBED
	var remaining := ledger.lose_life(slot)
	stage.feedback.player_hit(slot, player.global_position, false)
	if remaining <= 0:
		player.knockback_from(source_position)
		player.start_invulnerability(player_tune.hurt_invulnerability_time)
		player.set_downed()
		stage.feedback.player_downed(slot, player.global_position)
		return HIT_ALL_DOWNED if ledger.all_downed() else HIT_DOWNED
	player.begin_respawn()
	return HIT_HURT


## Applies one Hit from find_hits(): removes its shot and hurts the player.
## A player who keeps a life respawns at a safe spot, never inside spikes or
## over a pit. Returns the HIT_* outcome; the director adds the life-lost stat,
## tells flow, finishes the run when everyone is down and refreshes the HUD.
static func apply_hit(stage: GameStage, run: Variant, profile: TuningProfile, ledger: LivesLedger, hit: Hit) -> String:
	if hit == null:
		return HIT_IGNORED
	stage.remove_shot(hit.shot)
	var player := hit.player
	var outcome := hurt(stage, ledger, hit.slot, player, hit.source, profile.player, profile.player.absorb_invulnerability_time)
	if outcome == HIT_HURT and player != null and is_instance_valid(player):
		var fallback := stage.arena_spec.player_spawn_for(hit.slot) if stage.arena_spec != null else Vector2.INF
		var spot: Vector2 = run.respawn_position(hit.slot, player.global_position, stage.grid, player.half_extents(), fallback)
		schedule_respawn(stage, run, profile, hit.slot, spot)
	return outcome


## Starts the respawn timer of a player who just lost a life at `position`.
## The timer is bound to the Player node, not the slot: when seats close a gap
## while the player is down, they still come back in their new slot.
static func schedule_respawn(stage: GameStage, run: Variant, profile: TuningProfile, slot: int, position: Vector2) -> void:
	run.respawn_spots[slot] = position
	var player := stage.players.get(slot) as Player
	if player == null or not is_instance_valid(player):
		return
	stage.schedule(profile.player.respawn_delay, respawn.bind(stage, run, profile, player))


## Brings a respawning player back after their respawn delay, with a blast that
## clears monsters around the spawn point. Returns false when nothing happened.
static func respawn(stage: GameStage, run: Variant, profile: TuningProfile, player: Player) -> bool:
	if not run.is_playing() or player == null or not is_instance_valid(player) or not player.respawning:
		return false
	var slot := player.slot
	var fallback := stage.arena_spec.player_spawn_for(slot) if stage.arena_spec != null else Vector2(512.0, 288.0)
	var position: Vector2 = run.respawn_spots.get(slot, fallback)
	run.respawn_spots.erase(slot)
	var radius := profile.player.respawn_blast_radius
	player.revive_at(position, profile.player.respawn_invulnerability_time)
	stage.blast_enemies(position, radius)
	stage.feedback.player_respawned(slot, position, radius)
	return true
