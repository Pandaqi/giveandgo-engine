class_name TeamshotFeedback
extends RefCounted
## Presentation of a Teamshot run: pass and defeat pops, the results panel
## (team rank, score, life bonus and one column per teammate) and clearing the
## field when the run ends. No state lives here.

## A teammate pass: a ring on the ball, a soft tick and a PASS! pop, rising in
## pitch with the current chain.
static func pass_feedback(stage: GameStage, profile: TuningProfile, picks: PlayerPicks, slot: int, ball: Ball, multiplier: int) -> void:
	if stage == null or ball == null or not is_instance_valid(ball) or profile == null:
		return
	var color := picks.color_of(slot) if picks != null and picks.has_slot(slot) else profile.player.color_for_slot(slot)
	stage.feedback.ring(ball.global_position, color, 22.0, 0.22)
	stage.audio.play(Sfx.TARGET, profile.feedback.sfx_target_db - 8.0, 0.9 + 0.05 * float(multiplier))
	if stage.feedback.popups_enabled:
		stage.feedback.popup(ball.global_position + Vector2(0.0, -28.0), "PASS!", color)


## A defeated monster: +points pop and the chain badge when the payout had a
## multiplier; a combo stinger from x3 on.
static func defeat_feedback(stage: GameStage, profile: TuningProfile, hud: TeamshotHud, mult: int, points: int, position: Vector2) -> void:
	if stage == null or profile == null:
		return
	if hud != null and stage.feedback.popups_enabled:
		var color := profile.ui.accent if mult < 3 else profile.ui.good
		hud.show_popup(position + profile.feedback.popup_target_offset, "+%s" % UiKit.format_number(points), color)
		if mult >= 2:
			hud.show_popup(position + profile.feedback.popup_target_offset * 2.0, "CHAIN x%d" % mult, profile.ui.good)
	if mult >= 3:
		stage.audio.play(Sfx.COMBO, profile.feedback.sfx_combo_db, 1.0 + 0.03 * float(mult))


## Removes every monster and enemy shot from the field (round end).
static func clear_field(stage: GameStage) -> void:
	if stage == null:
		return
	for enemy: Enemy in stage.enemies.duplicate():
		if enemy != null and is_instance_valid(enemy):
			enemy.deactivate()
			enemy.queue_free()
	stage.enemies.clear()
	for shot: EnemyShot in stage.shots.duplicate():
		stage.remove_shot(shot)


## Opens the Teamshot results panel: team rank and score lines plus one
## portrait column per teammate with their points and passes.
static func open_results(results: ResultsPanel, rules: TeamshotRules, picks: PlayerPicks, profile: TuningProfile,
		ruleset: TeamshotRuleset, round_won: bool, rank: String, final_score: int, final_bonus: int) -> void:
	if results == null or rules == null or profile == null:
		return
	var lines := PackedStringArray([
		"TEAM RANK  %s" % rank,
		"Team score  %s" % UiKit.format_number(final_score),
		"Passes  %d  ·  Best chain  x%d" % [rules.passes, rules.best_multiplier],
		"Life bonus  +%s  (%d left)" % [UiKit.format_number(final_bonus), rules.lives_left],
	])
	var columns: Array[ResultColumn] = []
	for slot in rules.order:
		var color := picks.color_of(slot) if picks != null and picks.has_slot(slot) else profile.player.color_for_slot(slot)
		var character := picks.character_index_of(slot) if picks != null and picks.has_slot(slot) else slot
		var player_lines := PackedStringArray([
			"%s pts" % UiKit.format_number(rules.contribution_of(slot)),
			"%d passes" % rules.passes_of(slot),
		])
		var frame := PlayerAnim.Frame.WIN if round_won else PlayerAnim.Frame.LOSE
		columns.append(ResultColumn.new("P%d" % (slot + 1), color, PlayerPortrait.texture(character, color, frame), player_lines))
	var subtitle := ruleset.subtitle if ruleset != null else "Teamshot"
	var actions: Array[Dictionary] = [
		{"id": &"again", "label": "PLAY AGAIN"},
		{"id": &"menu", "label": "MAIN MENU"},
	]
	results.open(round_won, "TIME'S UP!" if round_won else "TEAM DOWN!", subtitle, lines,
		"Q: main menu", profile.ui.accent, profile.ui.good, actions, columns, &"again")
