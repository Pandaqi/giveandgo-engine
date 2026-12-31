class_name TeamshotRules
extends RefCounted
## Pure rules of a Teamshot run: ONE team score, ONE shared life pool and a
## team chain raised by passing the ball to a teammate. The next scoring event
## cashes the chain in (points x multiplier) and starts the chain over. No
## nodes, so the whole rule set is testable on its own.

const RANK_LETTERS: Array[String] = ["S", "A", "B", "C"]

var order: Array[int] = []
var chain_rule: StringName = &"pass"
var score: int = 0
var lives_left: int = 5
var time: float = 0.0
var passes: int = 0
var pass_chain: int = 0
var scores: int = 0
var best_multiplier: int = 1
var final_bonus: int = 0
var points_by: Dictionary = {}
var passes_by: Dictionary = {}
var last_touch_slot: int = -1
var last_touch_time: float = -100000.0


func begin(slots: Array, shared_lives: int, rule: StringName = &"pass") -> void:
	order = []
	for slot_value: int in slots:
		var slot := int(slot_value)
		if not order.has(slot):
			order.append(slot)
	chain_rule = rule
	score = 0
	lives_left = maxi(shared_lives, 0)
	time = 0.0
	passes = 0
	pass_chain = 0
	scores = 0
	best_multiplier = 1
	final_bonus = 0
	points_by = {}
	passes_by = {}
	last_touch_slot = -1
	last_touch_time = -100000.0


func add_slot(slot: int) -> void:
	if slot < 0 or order.has(slot):
		return
	order.append(slot)


func remove_slot(slot: int) -> void:
	order.erase(slot)
	points_by.erase(slot)
	passes_by.erase(slot)
	if last_touch_slot == slot:
		last_touch_slot = -1


## Seat numbers can close a gap when a player leaves: keep their stats and
## their claim on the live chain with the player.
func move_slot(from_slot: int, to_slot: int) -> void:
	if from_slot == to_slot:
		return
	var index := order.find(from_slot)
	if index >= 0:
		order[index] = to_slot
	if points_by.has(from_slot):
		points_by[to_slot] = int(points_by.get(to_slot, 0)) + int(points_by.get(from_slot, 0))
		points_by.erase(from_slot)
	if passes_by.has(from_slot):
		passes_by[to_slot] = int(passes_by.get(to_slot, 0)) + int(passes_by.get(from_slot, 0))
		passes_by.erase(from_slot)
	if last_touch_slot == from_slot:
		last_touch_slot = to_slot


## Records who touched the ball at the current `time`. A touch from a
## different teammate inside the pass window raises the chain and counts as a
## pass; the same player touching again just refreshes the window. Returns
## true when the touch was a pass.
func register_touch(slot: int, max_multiplier: int, pass_window: float) -> bool:
	if slot < 0 or not order.has(slot):
		return false
	if last_touch_slot >= 0 and (time - last_touch_time) > pass_window:
		pass_chain = 0
		last_touch_slot = -1
	var was_pass := last_touch_slot >= 0 and last_touch_slot != slot
	if was_pass:
		pass_chain = mini(pass_chain + 1, maxi(max_multiplier - 1, 0))
		passes += 1
		passes_by[last_touch_slot] = int(passes_by.get(last_touch_slot, 0)) + 1
	last_touch_slot = slot
	last_touch_time = time
	return was_pass


## Records a clean pass from one teammate to another. Unlike `register_touch`
## this never uses a time window: the Ball only reports a pass when the ball
## travelled from the passer to the receiver without resting in between.
func register_pass(from_slot: int, to_slot: int, max_multiplier: int) -> bool:
	if from_slot < 0 or to_slot < 0 or from_slot == to_slot:
		return false
	if not order.has(from_slot) or not order.has(to_slot):
		return false
	pass_chain = mini(pass_chain + 1, maxi(max_multiplier - 1, 0))
	passes += 1
	passes_by[from_slot] = int(passes_by.get(from_slot, 0)) + 1
	last_touch_slot = to_slot
	last_touch_time = time
	return true


func multiplier(max_multiplier: int) -> int:
	return 1 + clampi(pass_chain, 0, maxi(max_multiplier - 1, 0))


## A scoring event cashes in the live chain: points = base x multiplier. In
## the default pass rule the chain resets and the scorer's contribution grows.
## In the boomerang rule each hit instead raises the chain one step, so one
## throw that hits several monsters keeps climbing until the returning ball is
## caught (register_catch cashes it in). `slot` may be -1 (an environmental
## defeat such as a respawn blast) to score without credit.
func register_score(slot: int, base_points: int, max_multiplier: int) -> Dictionary:
	var mult := multiplier(max_multiplier)
	var points := maxi(base_points, 0) * mult
	score += points
	scores += 1
	best_multiplier = maxi(best_multiplier, mult)
	if slot >= 0 and order.has(slot):
		points_by[slot] = contribution_of(slot) + points
	if chain_rule == &"boomerang":
		pass_chain = mini(pass_chain + 1, maxi(max_multiplier - 1, 0))
		last_touch_slot = -1
		last_touch_time = time
	else:
		pass_chain = 0
		last_touch_slot = -1
	return {"points": points, "multiplier": mult, "slot": slot}


## Boomerang chain: catching the returning ball cashes the chain in
## (points = catch_base x multiplier) and starts it over. With no chain
## (multiplier 1) there is nothing to cash: zero points, chain unchanged.
func register_catch(slot: int, catch_base: int, max_multiplier: int) -> Dictionary:
	var mult := multiplier(max_multiplier)
	if chain_rule != &"boomerang" or mult <= 1 or catch_base <= 0:
		return {"points": 0, "multiplier": mult, "slot": slot, "cashed": false}
	var points := catch_base * mult
	score += points
	best_multiplier = maxi(best_multiplier, mult)
	if slot >= 0 and order.has(slot):
		points_by[slot] = contribution_of(slot) + points
	pass_chain = 0
	last_touch_slot = -1
	return {"points": points, "multiplier": mult, "slot": slot, "cashed": true}


func lose_life() -> int:
	lives_left = maxi(lives_left - 1, 0)
	return lives_left


func is_over() -> bool:
	return lives_left <= 0


## Adds the end-of-round life bonus (one per shared life still in the pool).
func finish(life_bonus: int) -> int:
	final_bonus = maxi(lives_left, 0) * maxi(life_bonus, 0)
	return final_bonus


func total_score() -> int:
	return score + final_bonus


func contribution_of(slot: int) -> int:
	return int(points_by.get(slot, 0))


func passes_of(slot: int) -> int:
	return int(passes_by.get(slot, 0))


static func rank_for(total: int, rank_s: int, rank_a: int, rank_b: int) -> String:
	if total >= rank_s:
		return "S"
	if total >= rank_a:
		return "A"
	if total >= rank_b:
		return "B"
	return "C"
