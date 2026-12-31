extends TestKit
## PlayerGate: features with `min_players` switch on only when enough players
## have joined, so co-op-only mechanics stay optional in solo play.


func test_min_players_gating() -> void:
	var features: Array = [
		{"id": &"pass_growth", "min_players": 2},
		{"id": &"back_strike", "min_players": 2},
		{"id": &"basic_orders"},
	]
	assert_eq(PlayerGate.min_players(features[0]), 2)
	assert_eq(PlayerGate.min_players(features[2]), 1, "a feature without min_players needs one player")
	assert_false(PlayerGate.active(features[0], 1), "a two-player feature stays off solo")
	assert_true(PlayerGate.active(features[2], 1), "a basic feature works solo")
	assert_eq(PlayerGate.active_ids(features, 1), [&"basic_orders"] as Array[StringName])
	assert_eq(PlayerGate.active_ids(features, 2), [&"pass_growth", &"back_strike", &"basic_orders"] as Array[StringName])
	assert_true(PlayerGate.has_feature(features, &"pass_growth", 2))
	assert_false(PlayerGate.has_feature(features, &"pass_growth", 1))
	assert_true(PlayerGate.has_feature(features, &"missing", 8) == false, "unknown features are off")
	assert_eq(PlayerGate.active_features(features, 1).size(), 1)
	assert_eq(PlayerGate.label(features[0]), "2+ PLAYERS")
	assert_eq(PlayerGate.label(features[2]), "1 PLAYERS")
