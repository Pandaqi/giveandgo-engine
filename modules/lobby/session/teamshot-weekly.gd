class_name TeamshotWeekly
extends RefCounted
## Seeded "Teamshot of the week": one ISO week label (UTC) and one
## deterministic seed per week, so every player (and every Give & Go game)
## plays the same week with the same RNG seed. A ruleset hash keeps local
## scores comparable only inside the same ruleset (and tune). Also the
## presentation glue for weekly mode: the HUD line and the results panel with
## the weekly best.

const SECONDS_PER_DAY := 86400


## ISO week of a unix timestamp (UTC): {"year", "week", "label", "seed"}.
## Without an explicit timestamp the current time is used.
static func week_info(unix_time: int = -1) -> Dictionary:
	var stamp := int(Time.get_unix_time_from_system()) if unix_time < 0 else int(unix_time)
	var days := floori(float(stamp) / float(SECONDS_PER_DAY))
	# 1970-01-01 was a Thursday: ISO weekday Mon=1 .. Sun=7.
	var weekday := posmod(days + 3, 7) + 1
	var thursday := days + (4 - weekday)
	var year := _year_of_day(thursday)
	var first_thursday := _first_thursday(year)
	var week := floori(float(thursday - first_thursday) / 7.0) + 1
	var label := "%04d-W%02d" % [year, week]
	return {"year": year, "week": week, "label": label, "seed": string_seed("teamshot:" + label)}


static func week_label(unix_time: int = -1) -> String:
	return str(week_info(unix_time).get("label", ""))


## Fixed RNG seed for one week (never 0).
static func weekly_seed(unix_time: int = -1) -> int:
	return int(week_info(unix_time).get("seed", 1))


## Stable 31-bit FNV-1a seed of a text (never 0); does not change between runs
## or Godot versions.
static func string_seed(text: String) -> int:
	var value := 2166136261
	for index in text.length():
		value = ((value ^ text.unicode_at(index)) * 16777619) & 0xFFFFFFFF
	var seed_value := value & 0x7FFFFFFF
	return seed_value if seed_value != 0 else 1


## Short stable hash of everything that changes Teamshot scores: ruleset id,
## chain rule and content paths, plus the shared tune numbers when given.
static func ruleset_hash(ruleset: TeamshotRuleset, tune: TeamshotTune = null) -> String:
	var parts: Array[String] = []
	if ruleset != null:
		parts.append("id=%s" % str(ruleset.id))
		parts.append("rule=%s" % str(ruleset.chain_rule))
		parts.append("arena=%s" % ",".join(ruleset.arena_paths))
		parts.append("ball=%s" % ",".join(ruleset.ball_spec_paths))
		parts.append("enemy=%s" % ",".join(ruleset.enemy_spec_paths))
	if tune != null:
		parts.append("time=%.3f" % tune.round_time)
		parts.append("lives=%d" % tune.shared_lives)
		parts.append("mult=%d" % tune.max_multiplier)
		parts.append("window=%.3f" % tune.pass_window)
		parts.append("base=%d" % tune.base_score)
		parts.append("bonus=%d" % tune.life_bonus)
		parts.append("catch=%d" % tune.catch_score)
		parts.append("ranks=%d,%d,%d" % [tune.rank_s, tune.rank_a, tune.rank_b])
	return "%08x" % string_seed("ruleset:" + "\n".join(parts))


## The "Teamshot of the week" card: week label, seed, ruleset hash and the
## local best score for that week + hash.
static func weekly_card(ruleset: TeamshotRuleset, tune: TeamshotTune = null, unix_time: int = -1, path: String = "") -> Dictionary:
	var info := week_info(unix_time)
	var label := str(info.get("label", ""))
	var hash_value := ruleset_hash(ruleset, tune)
	return {
		"label": label, "seed": int(info.get("seed", 1)), "ruleset_hash": hash_value,
		"best": TeamshotLeaderboard.best_for(label, hash_value, path),
	}


## Records a finished weekly run in the local leaderboard and returns the
## result bundle used by the results panel.
static func record_round(rules: TeamshotRules, _ruleset: TeamshotRuleset, _tune: TeamshotTune,
		label: String, hash_value: String, score: int, rank: String, players: int, path: String = "") -> Dictionary:
	var entry := TeamshotLeaderboard.make_entry(score, rules.passes, rules.best_multiplier, rank, players)
	var result := TeamshotLeaderboard.submit(label, hash_value, entry, path)
	result["label"] = label
	result["ruleset_hash"] = hash_value
	result["score"] = score
	return result


## Keeps the weekly HUD line current: week label plus the local best score.
static func update_hud(director: TeamshotDirector) -> void:
	if director == null or director.hud == null or not director.weekly_mode:
		return
	var best := TeamshotLeaderboard.best_for(director.weekly_label, director.weekly_hash)
	var best_text := "BEST %s" % UiKit.format_number(best) if best > 0 else "NO BEST YET"
	director.hud.set_weekly("WEEK %s  ·  %s" % [director.weekly_label, best_text])


## Opens the round results: the normal Teamshot panel, or (in weekly mode) the
## same panel with the week label and the local best line added.
static func open_results_for(director: TeamshotDirector, rank: String, final_score: int, final_bonus: int, weekly_result: Dictionary) -> void:
	if director == null:
		return
	if not director.weekly_mode:
		TeamshotFeedback.open_results(director.results, director.rules, director.picks, director.profile,
			director.ruleset, director.round_won, rank, final_score, final_bonus)
		return
	if director.results == null:
		return
	var rules := director.rules
	var profile := director.profile
	var lines := PackedStringArray([
		"TEAM RANK  %s" % rank,
		"Team score  %s" % UiKit.format_number(final_score),
		"Passes  %d  ·  Best chain  x%d" % [rules.passes, rules.best_multiplier],
		"Life bonus  +%s  (%d left)" % [UiKit.format_number(final_bonus), rules.lives_left],
	])
	var label := str(weekly_result.get("label", director.weekly_label))
	var best := int(weekly_result.get("best", 0))
	if bool(weekly_result.get("new_best", false)):
		lines.append("WEEK %s  ·  NEW WEEKLY BEST  %s" % [label, UiKit.format_number(best)])
	elif bool(weekly_result.get("placed", false)):
		lines.append("WEEK %s  ·  #%d THIS WEEK  ·  Best %s" % [label, int(weekly_result.get("rank", 0)) + 1, UiKit.format_number(best)])
	else:
		lines.append("WEEK %s  ·  Weekly best %s" % [label, UiKit.format_number(best)])
	var columns: Array[ResultColumn] = []
	for slot in rules.order:
		var color := director.picks.color_of(slot) if director.picks.has_slot(slot) else profile.player.color_for_slot(slot)
		var character := director.picks.character_index_of(slot) if director.picks.has_slot(slot) else slot
		var player_lines := PackedStringArray([
			"%s pts" % UiKit.format_number(rules.contribution_of(slot)),
			"%d passes" % rules.passes_of(slot),
		])
		var frame := PlayerAnim.Frame.WIN if director.round_won else PlayerAnim.Frame.LOSE
		columns.append(ResultColumn.new("P%d" % (slot + 1), color, PlayerPortrait.texture(character, color, frame), player_lines))
	var base_subtitle := director.ruleset.subtitle if director.ruleset != null else "Teamshot"
	var actions: Array[Dictionary] = [
		{"id": &"again", "label": "PLAY AGAIN"},
		{"id": &"menu", "label": "MAIN MENU"},
	]
	director.results.open(director.round_won, "TIME'S UP!" if director.round_won else "TEAM DOWN!",
		"%s  ·  %s" % [base_subtitle, label], lines, "Q: main menu",
		profile.ui.accent, profile.ui.good, actions, columns, &"again")


static func _year_of_day(days: int) -> int:
	var date := Time.get_date_dict_from_unix_time(days * SECONDS_PER_DAY)
	return int(date.get("year", 1970))


static func _first_thursday(year: int) -> int:
	var jan1_stamp := int(Time.get_unix_time_from_datetime_dict({"year": year, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0}))
	var jan1 := floori(float(jan1_stamp) / float(SECONDS_PER_DAY))
	var jan1_weekday := posmod(jan1 + 3, 7) + 1
	# First Thursday on or after Jan 1: when Jan 1 is Fri..Sun it is next week.
	return jan1 + posmod(4 - jan1_weekday, 7)
