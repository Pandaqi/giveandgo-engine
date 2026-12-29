class_name EnemyBehaviors
extends RefCounted
## Registry that turns an EnemySpec.behavior id into a fresh behavior instance.


static func create(behavior_id: StringName) -> EnemyBehavior:
	match behavior_id:
		&"slime":
			return SlimeBehavior.new()
		&"bat":
			return BatBehavior.new()
		&"shellback":
			return ShellbackBehavior.new()
		&"spitter":
			return SpitterBehavior.new()
		&"grub":
			return GrubBehavior.new()
		&"mole":
			return MoleBehavior.new()
		&"crow":
			return CrowBehavior.new()
		&"wisp":
			return WispBehavior.new()
		&"pod":
			return PodBehavior.new()
		_:
			return SlimeBehavior.new()
