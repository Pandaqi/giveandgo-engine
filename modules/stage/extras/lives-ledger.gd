class_name LivesLedger
extends RefCounted
## Per-player lives for one campaign run. Pure rules, no nodes.
## Losing a life at zero downes the player. A new wave only helps a downed
## player: they revive with one life. Living players keep the lives they have.

var max_lives: int = 4
var start_lives: int = 3
var _lives: Dictionary = {}


func configure(mode_start_lives: int, mode_max_lives: int) -> void:
	start_lives = maxi(mode_start_lives, 1)
	max_lives = maxi(mode_max_lives, start_lives)
	_lives.clear()


func add_player(slot: int) -> void:
	if _lives.has(slot):
		return
	_lives[slot] = clampi(start_lives, 1, max_lives)


func remove_player(slot: int) -> void:
	_lives.erase(slot)


## Moves a player's lives with them when the seats close a gap (same rules as
## InputHub slot compaction).
func move_player(from_slot: int, to_slot: int) -> void:
	if from_slot == to_slot or not _lives.has(from_slot):
		return
	_lives[to_slot] = _lives[from_slot]
	_lives.erase(from_slot)


func has_player(slot: int) -> bool:
	return _lives.has(slot)


func player_count() -> int:
	return _lives.size()


func slots() -> Array[int]:
	var result: Array[int] = []
	for slot: int in _lives.keys():
		result.append(slot)
	result.sort()
	return result


func lives_of(slot: int) -> int:
	return int(_lives.get(slot, 0))


func is_downed(slot: int) -> bool:
	return _lives.has(slot) and lives_of(slot) <= 0


## New wave: a downed player revives with one life. Living players are left
## alone. Returns the life total after the call.
func grant_wave_life(slot: int) -> int:
	if not _lives.has(slot):
		return 0
	var current := lives_of(slot)
	if current <= 0:
		current = 1
		_lives[slot] = current
	return current


## Skill reward (flow surge): one bonus life that may pass the mode cap by up
## to `bonus_cap` extra lives. Returns the new total.
func grant_bonus_life(slot: int, bonus_cap: int = 2) -> int:
	if not _lives.has(slot):
		return 0
	var current := lives_of(slot)
	if current < max_lives + maxi(bonus_cap, 0):
		current += 1
		_lives[slot] = current
	return current


func lose_life(slot: int) -> int:
	if not _lives.has(slot):
		return 0
	var current := maxi(lives_of(slot) - 1, 0)
	_lives[slot] = current
	return current


func grant_life(slot: int, amount: int = 1) -> int:
	if not _lives.has(slot):
		return 0
	var current := clampi(lives_of(slot) + maxi(amount, 0), 0, max_lives)
	_lives[slot] = current
	return current


## True when at least one player joined and every joined player is downed.
func all_downed() -> bool:
	if _lives.is_empty():
		return false
	for slot: int in _lives.keys():
		if int(_lives[slot]) > 0:
			return false
	return true
