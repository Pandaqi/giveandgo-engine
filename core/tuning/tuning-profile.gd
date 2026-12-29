class_name TuningProfile
extends Resource
## One complete, swappable tuning preset. Every system reads its values from here.

@export var player: PlayerTune = PlayerTune.new()
@export var ball: BallTune = BallTune.new()
@export var target: TargetTune = TargetTune.new()
## Rules and pacing of a Target Rush round (target counts, timers, chain bonus).
@export var round_tune: RoundTune = RoundTune.new()
@export var feedback: FeedbackTune = FeedbackTune.new()
@export var enemy: EnemyTune = EnemyTune.new()
@export var ui: UiTune = UiTune.new()
## Extra tune sections added by gameplay modules: appended after the built-in
## ones, so a new mode or mechanic can ship its own tunables without editing
## the profile, the tuning panel or the store.
@export var extra_sections: Array[Resource] = []


## Returns every tune section in the order the tuning panel shows them.
func get_sections() -> Array[Resource]:
	var sections: Array[Resource] = [player, ball, target, round_tune, feedback, enemy, ui]
	for section in extra_sections:
		if section != null:
			sections.append(section)
	return sections


## Replaces missing sections with defaults so old or partial files still work.
func ensure_valid() -> void:
	if player == null:
		player = PlayerTune.new()
	if ball == null:
		ball = BallTune.new()
	if target == null:
		target = TargetTune.new()
	if round_tune == null:
		round_tune = RoundTune.new()
	if feedback == null:
		feedback = FeedbackTune.new()
	if enemy == null:
		enemy = EnemyTune.new()
	if ui == null:
		ui = UiTune.new()
	for index in range(extra_sections.size() - 1, -1, -1):
		if extra_sections[index] == null:
			extra_sections.remove_at(index)
