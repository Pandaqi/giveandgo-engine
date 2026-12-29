class_name FlowMeter
extends RefCounted
## Reusable charge meter: skilled plays add charge; reaching the threshold
## fires a surge (add() returns true) and carries the overflow. Pure rules, no
## nodes, so the campaign FLOW meter can also drive any other mode.

const DEFAULT_THRESHOLD := 100.0

var threshold: float = DEFAULT_THRESHOLD
var charge: float = 0.0
var surges: int = 0


func _init(charge_threshold: float = DEFAULT_THRESHOLD) -> void:
	threshold = maxf(charge_threshold, 1.0)


## Adds charge. Returns true when the meter filled and fired a surge.
func add(amount: float) -> bool:
	charge += maxf(amount, 0.0)
	if charge < threshold:
		return false
	charge = fmod(charge, threshold)
	surges += 1
	return true


## Current fill, 0..1.
func fraction() -> float:
	return clampf(charge / threshold, 0.0, 1.0)


func reset() -> void:
	charge = 0.0
	surges = 0
