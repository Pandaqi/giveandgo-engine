extends TestKit
## Bonus gates: specs, trigger, cooldown and wave gating.

var _triggered: Array[int] = []


func _spec(path: String) -> GoalSpec:
	return load(path) as GoalSpec


func test_goal_specs_cover_all_boons() -> void:
	var speed := _spec("res://giveandgo-engine/modules/goals/specs/speed-gate.tres")
	var ward := _spec("res://giveandgo-engine/modules/goals/specs/ward-gate.tres")
	var ball := _spec("res://giveandgo-engine/modules/goals/specs/ball-gate.tres")
	assert_true(speed != null and ward != null and ball != null, "three goal specs load")
	if speed == null or ward == null or ball == null:
		return
	assert_eq(speed.boon, GoalSpec.Boon.SPEED)
	assert_eq(ward.boon, GoalSpec.Boon.SHIELD)
	assert_eq(ball.boon, GoalSpec.Boon.EXTRA_BALL)
	assert_true(speed.boost_duration > 0.0)
	assert_true(ward.shield_charges >= 1)
	assert_true(ball.extra_balls >= 1)
	for spec: GoalSpec in [speed, ward, ball]:
		assert_not_empty(spec.label)
		assert_true(spec.radius > 0.0)
		assert_true(spec.cooldown > 0.0)
		assert_true(spec.bonus_score > 0)
		assert_almost(spec.radius * 2.0, GameSizes.TILE, 0.001, "a gate is exactly one tile wide")
	assert_eq(speed.shape, GoalSpec.Shape.CIRCLE, "the speed gate is round")
	assert_eq(ward.shape, GoalSpec.Shape.CIRCLE, "the ward gate is round")
	assert_eq(ball.shape, GoalSpec.Shape.SQUARE, "the ball gate uses the square option")


func test_goal_trigger_and_cooldown() -> void:
	_triggered.clear()
	var spec := GoalSpec.new()
	spec.boon = GoalSpec.Boon.SHIELD
	spec.cooldown = 2.0
	spec.bonus_score = 75
	var goal := Goal.new()
	track(goal)
	goal.setup(spec)
	goal.place(Vector2(200.0, 150.0))
	goal.triggered.connect(func(_goal: Goal, _goal_spec: GoalSpec, slot: int) -> void:
		_triggered.append(slot))
	assert_false(goal.can_trigger(), "a new goal starts disabled")
	goal.set_enabled(true)
	assert_true(goal.can_trigger())
	goal.trigger(2)
	assert_eq(_triggered, [2])
	assert_false(goal.can_trigger(), "triggered goal cools down")
	assert_almost(goal.cooldown_left, 2.0)
	goal._process(0.5)
	assert_false(goal.can_trigger())
	assert_true(goal.cooldown_fraction() > 0.0 and goal.cooldown_fraction() < 1.0)
	goal._process(2.0)
	assert_true(goal.can_trigger(), "goal is ready again after the cooldown")
	goal.set_enabled(false)
	assert_false(goal.can_trigger(), "disabled goal cannot trigger")


func test_goal_trigger_radius() -> void:
	var spec := GoalSpec.new()
	spec.radius = 24.0
	var goal := Goal.new()
	track(goal)
	goal.setup(spec)
	assert_almost(goal.trigger_radius(), 32.0)
