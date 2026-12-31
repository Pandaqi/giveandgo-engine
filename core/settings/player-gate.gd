class_name PlayerGate
extends RefCounted
## Player-count gating for game features. A feature is a dictionary with an
## optional `min_players` field (default 1). `active` answers whether the
## feature belongs in the current session: features that need a second cook
## stay off in solo play and switch on as soon as enough players have joined.
## The same table shape works for team mechanics, modes and cosmetics.


static func min_players(feature: Variant) -> int:
	if feature is Dictionary:
		return maxi(int((feature as Dictionary).get("min_players", 1)), 1)
	if feature is int or feature is float:
		return maxi(int(feature), 1)
	return 1


## True when a session with `player_count` joined players meets the feature's
## `min_players` requirement.
static func active(feature: Variant, player_count: int) -> bool:
	return maxi(player_count, 0) >= min_players(feature)


## The features (dictionaries) that are active for this player count.
static func active_features(features: Array, player_count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for feature: Variant in features:
		if feature is Dictionary and active(feature, player_count):
			out.append(feature as Dictionary)
	return out


## The `id` values of the features that are active for this player count.
static func active_ids(features: Array, player_count: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for feature in active_features(features, player_count):
		out.append(StringName(feature.get("id", &"")))
	return out


## True when one feature id is active in `features` for this player count.
static func has_feature(features: Array, feature_id: StringName, player_count: int) -> bool:
	for feature: Variant in features:
		if feature is Dictionary and StringName((feature as Dictionary).get("id", &"")) == feature_id:
			return active(feature as Dictionary, player_count)
	return false


## Short label such as "2+ PLAYERS" for menus and hint lines.
static func label(feature: Variant) -> String:
	var needed := min_players(feature)
	return "%d PLAYERS" % needed if needed <= 1 else "%d+ PLAYERS" % needed
