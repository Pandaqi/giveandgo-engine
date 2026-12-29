class_name ScoreRules
extends RefCounted
## Pure scoring rules for Target Rush.

## `chain` is the number of targets already hit since the ball last touched the floor.
static func chain_multiplier(chain: int, max_chain_bonus: int) -> int:
	return 1 + clampi(chain, 0, maxi(0, max_chain_bonus))


static func target_score(score_per_target: int, chain: int, max_chain_bonus: int) -> int:
	return maxi(0, score_per_target) * chain_multiplier(chain, max_chain_bonus)


static func time_bonus(time_left: float, time_bonus_per_second: int) -> int:
	return maxi(0, int(floor(maxf(0.0, time_left)))) * maxi(0, time_bonus_per_second)
