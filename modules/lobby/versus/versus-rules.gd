class_name VersusRules
extends RefCounted
## Pure rules of a Versus free-for-all duel: every joined player starts with
## the same number of lives. A fast ball hit or a spike costs one life; the
## opponent who last touched the ball earns a hit point. At zero lives the
## player is out. The last player standing wins the duel. No nodes, so the
## whole rule set is testable without a stage.


const START_LIVES := 3
## Minimum ball speed (px/s) for a hit to count.
const HIT_SPEED := 180.0
## Seconds before the same ball can hit the same player again.
const HIT_COOLDOWN := 0.4
## Seconds after losing a life before the player is back in the duel.
const RESPAWN_DELAY := 1.2
## Invulnerability granted when a player comes back.
const RESPAWN_INVULNERABILITY := 1.6

var order: Array[int] = []
var lives: Dictionary = {}
var scores: Dictionary = {}
var eliminated: Dictionary = {}


func begin(slots: Array, start_lives: int = START_LIVES) -> void:
	order.clear()
	lives.clear()
	scores.clear()
	eliminated.clear()
	for raw: Variant in slots:
		add_slot(int(raw), start_lives)


func add_slot(slot: int, start_lives: int = START_LIVES) -> void:
	if slot < 0 or lives.has(slot):
		return
	order.append(slot)
	lives[slot] = maxi(start_lives, 1)
	scores[slot] = 0
	eliminated[slot] = false


## A player left the duel (or the seat closed): their entry is removed.
func remove_slot(slot: int) -> void:
	order.erase(slot)
	lives.erase(slot)
	scores.erase(slot)
	eliminated.erase(slot)


## A higher seat slid down to `to_slot` when a lower player left: the duel
## entry (lives, hits, eliminated state) moves with the player.
func move_slot(from_slot: int, to_slot: int) -> void:
	if from_slot == to_slot or not lives.has(from_slot):
		return
	lives[to_slot] = lives[from_slot]
	scores[to_slot] = scores.get(from_slot, 0)
	eliminated[to_slot] = eliminated.get(from_slot, false)
	lives.erase(from_slot)
	scores.erase(from_slot)
	eliminated.erase(from_slot)
	var index := order.find(from_slot)
	if index >= 0:
		order[index] = to_slot


func lives_of(slot: int) -> int:
	return int(lives.get(slot, 0))


func score_of(slot: int) -> int:
	return int(scores.get(slot, 0))


func is_eliminated(slot: int) -> bool:
	return bool(eliminated.get(slot, false))


func player_count() -> int:
	return order.size()


func alive_slots() -> Array[int]:
	var alive: Array[int] = []
	for slot in order:
		if not is_eliminated(slot) and lives_of(slot) > 0:
			alive.append(slot)
	return alive


## True once at most one player is left in a duel that had players.
func match_over() -> bool:
	return not order.is_empty() and alive_slots().size() <= 1


## Winning slot, or -1 while the duel is still running (or nobody started).
func winner() -> int:
	if not match_over():
		return -1
	var alive := alive_slots()
	return alive[0] if alive.size() == 1 else -1


## Registers a hit on `victim`. `attacker` is the slot that last touched the
## ball (or -1 for hazards and self-inflicted hits): only a living opponent
## earns a hit point. Returns {ignored, eliminated, winner, scored}.
func register_hit(victim: int, attacker: int) -> Dictionary:
	var out := {"ignored": true, "eliminated": false, "winner": -1, "scored": -1}
	if not lives.has(victim) or is_eliminated(victim) or lives_of(victim) <= 0:
		return out
	out["ignored"] = false
	lives[victim] = maxi(lives_of(victim) - 1, 0)
	var scored := -1
	if attacker >= 0 and attacker != victim and lives.has(attacker) and not is_eliminated(attacker):
		scores[attacker] = score_of(attacker) + 1
		scored = attacker
	var out_slot := lives_of(victim) <= 0
	if out_slot:
		eliminated[victim] = true
	out["eliminated"] = out_slot
	out["scored"] = scored
	out["winner"] = winner()
	return out
