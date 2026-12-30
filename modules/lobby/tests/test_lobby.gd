extends TestKit
## Shared lobby module: main menu entries and mode choice, the one login
## screen (seat pick, ready, min players, join key hints), the LobbySession
## hand-off and InputHub seat restore, the versus rules and the versus
## director on the authored Duel Court arena.

var _profile: TuningProfile
var _catalog: InputCatalog


func _prepare() -> void:
	LobbySession.clear()
	_profile = TuningStore.load_default()
	_profile.ensure_valid()
	_profile.round_tune.join_start_grace = 0.0
	_profile.feedback.results_lock_time = 0.0
	_profile.feedback.target_hitstop = 0.0
	_profile.feedback.enemy_hitstop = 0.0
	_catalog = InputCatalog.load_default()


func test_lobby_session_restores_seats_picks_and_button_setup() -> void:
	_prepare()
	var hub := InputHub.new()
	track(hub)
	hub.configure(_catalog, 4, 2)
	hub.debug_join(&"kb-left")
	hub.debug_join(&"kb-right")
	hub.set_button_setup(3)
	var picks := PlayerPicks.new()
	picks.reset_slot(0)
	picks.step_color(0, 2)
	picks.step_character(0, 1)
	picks.reset_slot(1)
	LobbySession.begin(LobbySession.MODE_CAMPAIGN, hub, picks)
	assert_true(LobbySession.has_session())
	assert_eq(LobbySession.mode(), &"campaign")
	assert_eq(LobbySession.scheme_count(), 2)
	var hub2 := InputHub.new()
	track(hub2)
	hub2.configure(_catalog, 2, 2)
	var picks2 := PlayerPicks.new()
	assert_true(LobbySession.apply_to(hub2, picks2), "the mode scene restores the saved session")
	assert_eq(hub2.joined_count(), 2, "both seats come back")
	assert_eq(hub2.button_setup(), 3, "the button setup picked on the login screen is restored")
	assert_eq(hub2.max_players(), 4, "the saved player limit is restored")
	assert_eq(hub2.assigned_slots(), [0, 1] as Array[int])
	assert_true(hub2.scheme_for_slot(0).family == &"kb-left", "P1 keeps the keyboard-left scheme")
	assert_true(hub2.scheme_for_slot(1).family == &"kb-right", "P2 keeps the keyboard-right scheme")
	assert_eq(picks2.color_index_of(0), 2, "the colour pick is restored")
	assert_eq(picks2.character_index_of(0), 1, "the fighter pick is restored")
	assert_eq(picks2.color_of(0), picks.color_of(0))
	assert_false(picks2.is_ready(0), "ready flags do not carry into play")
	LobbySession.clear()
	assert_false(LobbySession.has_session(), "leaving to the menu clears the session")


func test_login_screen_flow_min_players_and_join_key_hints() -> void:
	_prepare()
	var screen := LoginScreen.new()
	screen.custom_profile = _profile
	screen.custom_catalog = _catalog
	screen.custom_mode = &"versus"
	screen.navigate_enabled = false
	track(screen)
	assert_eq(screen.mode(), &"versus")
	assert_eq(screen.login.min_players, 2, "versus needs two players")
	var hub := screen.hub
	assert_eq(hub.debug_join(&"kb-left"), 0)
	screen.join_grace_left = 0.0
	screen.refresh()
	var hints := hub.join_key_labels()
	var keyboard: Array = hints.get("keyboard", [])
	var gamepad: Array = hints.get("gamepad", [])
	assert_true(keyboard.has("SPACE") and keyboard.has("L"), "the login screen names the keyboard join keys: %s" % str(keyboard))
	assert_true(gamepad.has("A") and gamepad.has("RB"), "the login screen names the gamepad join buttons: %s" % str(gamepad))
	assert_true(screen.find_children("*", "KeyHint", true, false).size() >= 3, "unjoined seat cards show the real join keys")
	var intent := PlayerIntent.new()
	intent.slot = 0
	hub.debug_set_intent_override(0, intent, true)
	intent.move_x = 1.0
	screen.tick(0.0)
	intent.move_x = 0.0
	screen.tick(0.0)
	assert_eq(screen.login.picks.color_index_of(0), 1, "RIGHT cycles the colour pick")
	intent.aim_y = -1.0
	screen.tick(0.0)
	intent.aim_y = 0.0
	screen.tick(0.0)
	assert_eq(screen.login.picks.character_index_of(0), PlayerAnim.CHARACTER_COUNT - 1, "UP cycles the fighter pick")
	intent.jump_pressed = true
	screen.tick(0.0)
	intent.jump_pressed = false
	screen.tick(0.0)
	assert_true(screen.login.picks.is_ready(0), "JUMP readies the seat")
	assert_false(screen.start(), "one player cannot start a versus duel")
	assert_false(LobbySession.has_session())
	screen.login.picks.set_ready(0, true)
	assert_eq(hub.debug_join(&"kb-right"), 1)
	screen.join_grace_left = 0.0
	screen.login.picks.set_ready(1, true)
	screen.refresh()
	assert_true(screen.start(), "two ready players hand the seats to versus")
	assert_true(LobbySession.has_session())
	assert_eq(LobbySession.mode(), &"versus")
	assert_eq(LobbySession.scheme_count(), 2)
	LobbySession.clear()


func test_main_menu_entries_and_mode_choice() -> void:
	_prepare()
	var menu := MainMenu.new()
	menu.custom_profile = _profile
	menu.custom_catalog = _catalog
	menu.navigate_enabled = false
	track(menu)
	var ids := menu.entry_ids()
	assert_eq(ids.size(), 7, "the main menu offers every mode, the lab, settings and quit")
	assert_eq(ids[0], &"campaign")
	assert_eq(ids[1], &"versus")
	assert_eq(ids[2], &"arcade")
	assert_eq(ids[3], &"teamshot")
	assert_eq(ids[4], &"lab")
	assert_eq(ids[5], &"settings")
	assert_eq(ids[6], &"quit")
	assert_eq(menu.selected_id(), &"campaign", "campaign is selected first")
	assert_true(menu.select(&"versus"))
	assert_eq(menu.selected_id(), &"versus")
	menu.activate(&"versus")
	assert_eq(LobbySession.chosen_mode(), &"versus", "picking versus tells the login screen which mode comes next")
	assert_eq(int(LoginScreen.config_for(&"versus").get("min_players", 0)), 2)
	menu.activate(&"arcade")
	assert_eq(LobbySession.chosen_mode(), &"arcade")
	menu.activate(&"teamshot")
	assert_eq(LobbySession.chosen_mode(), &"teamshot", "TEAMSHOT goes to the shared login screen")
	assert_eq(int(LoginScreen.config_for(&"teamshot").get("min_players", 0)), 1)
	menu.activate(&"settings")
	assert_true(menu.settings_panel.is_open(), "SETTINGS opens the settings panel from the main menu")
	menu.settings_panel.close()
	assert_false(menu.settings_panel.is_open())
	assert_eq(LoginScreen.config_for(&"campaign").get("scene"), "res://modules/campaign/campaign.tscn")
	assert_eq(LoginScreen.config_for(&"versus").get("scene"), "res://modules/lobby/versus/versus.tscn")
	assert_eq(LoginScreen.config_for(&"arcade").get("scene"), "res://modules/arcade/target-rush.tscn")
	assert_eq(LoginScreen.config_for(&"teamshot").get("scene"), "res://modules/lobby/teamshot/teamshot.tscn")


func test_versus_rules_lives_scoring_and_last_standing() -> void:
	var rules := VersusRules.new()
	rules.begin([0, 1, 2], 3)
	assert_eq(rules.lives_of(0), 3)
	assert_eq(rules.alive_slots().size(), 3)
	assert_false(rules.match_over())
	var first := rules.register_hit(1, 0)
	assert_false(bool(first.get("ignored", true)))
	assert_eq(rules.lives_of(1), 2, "a hit costs one life")
	assert_eq(rules.score_of(0), 1, "the attacker earns a hit point")
	assert_eq(int(first.get("scored", -1)), 0)
	assert_eq(int(first.get("winner", 0)), -1, "the duel keeps going while two are alive")
	var own := rules.register_hit(0, 0)
	assert_eq(rules.lives_of(0), 2, "a self-inflicted hit still costs a life")
	assert_eq(rules.score_of(0), 1, "a self-inflicted hit earns no hit point")
	assert_false(bool(own.get("ignored", true)))
	rules.register_hit(1, 0)
	var out_p1 := rules.register_hit(1, 0)
	assert_true(rules.is_eliminated(1), "zero lives eliminates the player")
	assert_true(bool(out_p1.get("eliminated", false)))
	assert_false(rules.match_over(), "one elimination is not the end with three players")
	assert_true(bool(rules.register_hit(1, 0).get("ignored", false)), "an eliminated player cannot lose more lives")
	rules.register_hit(2, 0)
	rules.register_hit(2, 0)
	var final_hit := rules.register_hit(2, 0)
	assert_true(bool(final_hit.get("eliminated", false)))
	assert_eq(int(final_hit.get("winner", -1)), 0, "the last player standing wins the duel")
	assert_eq(rules.winner(), 0)
	assert_true(rules.match_over())
	var moved := VersusRules.new()
	moved.begin([0, 1], 3)
	moved.register_hit(1, 0)
	moved.move_slot(1, 2)
	assert_eq(moved.lives_of(2), 2, "lives move with the player when seats close a gap")
	assert_eq(moved.lives_of(1), 0)
	assert_eq(moved.winner(), -1)


func test_versus_director_ball_hit_costs_a_life_and_winner_takes_the_duel() -> void:
	_prepare()
	_profile.round_tune.random_seed = 5
	var duel := VersusDirector.new()
	duel.custom_profile = _profile
	duel.custom_catalog = _catalog
	track(duel)
	assert_eq(duel.state_name(), "WAITING", "versus waits for at least two players")
	var hub := duel.stage.input_hub
	assert_eq(hub.debug_join(&"kb-left"), 0)
	assert_eq(hub.debug_join(&"kb-right"), 1)
	await wait_physics(2)
	assert_eq(duel.state_name(), "PLAYING", "two joined players start the duel")
	assert_true(duel.hud.visible, "the duel scoreboard is on screen")
	assert_eq(duel.rules.lives_of(0), VersusRules.START_LIVES)
	assert_eq(duel.rules.lives_of(1), VersusRules.START_LIVES)
	var p0 := duel.stage.players[0] as Player
	var p1 := duel.stage.players[1] as Player
	assert_true(p0 != null and p1 != null)
	if p0 == null or p1 == null:
		return
	p0.invulnerable_left = 0.0
	p1.invulnerable_left = 0.0
	var ball: Ball = duel.stage.balls[0] if not duel.stage.balls.is_empty() else null
	assert_true(ball != null, "the duel starts with balls")
	if ball == null:
		return
	ball.reset_at(p1.global_position)
	ball.velocity = Vector2(360.0, 0.0)
	ball.last_touch_slot = 0
	ball.throw_slot = 0
	await wait_physics(2)
	assert_eq(duel.rules.lives_of(1), VersusRules.START_LIVES - 1, "a fast ball hit costs a life")
	assert_eq(duel.rules.score_of(0), 1, "the attacker earns a hit point")
	assert_true(p1.respawning, "the victim starts a short respawn")
	assert_eq(duel.state_name(), "PLAYING")
	duel._apply_hit({"slot": 1, "player": p1, "key": ""}, 0)
	duel._apply_hit({"slot": 1, "player": p1, "key": ""}, 0)
	assert_true(duel.rules.is_eliminated(1), "zero lives knocks P2 out")
	assert_eq(duel.state_name(), "ROUND_OVER", "the last player standing ends the duel")
	assert_eq(duel.winner_slot, 0)
	assert_true(duel.results.visible, "the duel results are on screen")
	assert_eq(duel.results.selected_action(), &"again")
	duel.results.move_selection(1)
	assert_eq(duel.results.selected_action(), &"menu", "the second action returns to the main menu")
	duel.results.move_selection(-1)
	duel._on_results_action(&"again")
	assert_eq(duel.state_name(), "PLAYING", "REMATCH restarts the duel")
	assert_eq(duel.rules.lives_of(1), VersusRules.START_LIVES, "the rematch brings every duelist back at full lives")
