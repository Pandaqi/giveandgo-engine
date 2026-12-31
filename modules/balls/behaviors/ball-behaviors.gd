class_name BallBehaviors
extends RefCounted
## Registry that turns a BallSpec.behavior id into a fresh behavior instance.


static func create(behavior_id: StringName) -> BallBehavior:
	match behavior_id:
		&"boomerang":
			return BoomerangBallBehavior.new()
		&"sticky":
			return StickyBallBehavior.new()
		_:
			return StandardBallBehavior.new()
