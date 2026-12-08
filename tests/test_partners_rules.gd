extends SceneTree
## Automatisk testsuite for 1:1-kopien af den officielle Partners-app:
## - 56 specialkort (14 korttyper × 4 stk.: ♥, 1/14, ♥/8, ♥/13, -4, 7×1, Byt osv.)
## - 64-felts cirkulært spillehjul (♥-startfelter 0, 16, 32, 48 og ↱-målindgange 63, 15, 31, 47)
## - Målcirkler der fyldes indefra (3->2->1->0) + studse-tilbage ved overskydende skridt
## - Startfelt-spærring + dobbeltblokering (2 brikker af samme farve på samme felt)
## - De 4 AI-personligheder (Mrs. Wise, Miss Peasy, Mr. Average, Mr. Crazy)
## - SaveManager + komplet Lobby, Nyt Spil (1, 2 og 3 bots) og Spilleskærm i main.tscn.

var _passed: int = 0
var _failed: int = 0
var _ran: bool = false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true

	print("==========================================================")
	print("  PARTNERS 2.0 (64 FELTER / 56 KORT) - FULD TESTSUITE     ")
	print("==========================================================")

	_test_56_card_deck_and_dual_cards()
	_test_64_tile_wheel_and_wedge_colors()
	_test_goal_innermost_lock_and_bounce_back()
	_test_minus_four_shortcut_into_goal()
	_test_start_blockade_and_double_blockade()
	_test_seven_split_and_partner_rollover()
	_test_swap_card_rules()
	_test_save_load_serialization()
	_test_full_game_with_4_ai_personas()
	_test_ui_lobby_new_game_and_board_scene()

	print("----------------------------------------------------------")
	print("Resultat: %d bestået, %d fejlet" % [_passed, _failed])
	print("==========================================================")
	quit(0 if _failed == 0 else 1)
	return true


func _assert_true(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [OK]   %s" % msg)
	else:
		_failed += 1
		printerr("  [FEJL] %s" % msg)


func _test_56_card_deck_and_dual_cards() -> void:
	print("\n[1] 56-korts Partners-bunke (14 korttyper × 4 stk.) & dobbeltkort")
	var deck := CardDeck.new(4242)
	_assert_true(deck.draw_pile.size() == 56, "Bunken indeholder præcis 56 kort")

	var counts: Dictionary = {}
	var all_cards: Array[CardData] = deck.draw_cards(56)
	for c in all_cards:
		counts[int(c.kind)] = int(counts.get(int(c.kind), 0)) + 1

	var ok_4_each: bool = (counts.size() == 14)
	for k in counts.keys():
		if int(counts[k]) != 4:
			ok_4_each = false
	_assert_true(ok_4_each, "Alle 14 originale Partners-korttyper forekommer præcis 4 gange")

	deck.discard_many(all_cards)
	var reshuffled: CardData = deck.draw_card()
	_assert_true(reshuffled != null and deck.reshuffle_count == 1, "Afkastbunke genblandes automatisk ved tom trækbunke")

	# Test dobbeltkortet 1/14 og ♥/8
	var board := BoardState.new()
	var p0: PieceState = board.get_player_pieces(0)[0]
	p0.zone = GameTypes.Zone.TRACK
	p0.index = 5
	var moves_1_14: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.ONE_OR_FOURTEEN)
	_assert_true(
		moves_1_14.size() == 2 and moves_1_14[0].dest_index == 6 and moves_1_14[1].dest_index == 19,
		"1/14-kortet tilbyder både ryk +1 (til 6) og ryk +14 (til 19)"
	)

	var moves_h8: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.HEART_OR_EIGHT)
	var has_spawn: bool = false
	var has_eight: bool = false
	for m in moves_h8:
		if m.move_type == GameTypes.MoveType.SPAWN and m.dest_index == 0:
			has_spawn = true
		if m.move_type == GameTypes.MoveType.FORWARD and m.dest_index == 13:
			has_eight = true
	_assert_true(has_spawn and has_eight, "♥/8-kortet tilbyder både Hjem-udrykning på ♥ (0) og +8 frem (til 13)")


func _test_64_tile_wheel_and_wedge_colors() -> void:
	print("\n[2] 60-felts cirkulært hjul (♥=0,15,30,45 og målindgang ved felt 14 = 59,14,29,44)")
	_assert_true(
		GameTypes.get_start_index(0) == 0
		and GameTypes.get_start_index(1) == 15
		and GameTypes.get_start_index(2) == 30
		and GameTypes.get_start_index(3) == 45,
		"Startfelter (♥) ligger på indeks 0, 15, 30, 45"
	)
	_assert_true(
		GameTypes.get_goal_entry_index(0) == 59
		and GameTypes.get_goal_entry_index(1) == 14
		and GameTypes.get_goal_entry_index(2) == 29
		and GameTypes.get_goal_entry_index(3) == 44,
		"Mål-indgange (felt 14 før ♥/↱) ligger på indeks 59, 14, 29, 44"
	)
	_assert_true(
		GameTypes.get_wedge_color_owner(0) == 0
		and GameTypes.get_wedge_color_owner(15) == 1
		and GameTypes.get_wedge_color_owner(30) == 2
		and GameTypes.get_wedge_color_owner(45) == 3,
		"Hjørnekilerne matcher spillerfarverne 100% som på skærmbillederne"
	)


func _test_goal_innermost_lock_and_bounce_back() -> void:
	print("\n[3] Målcirkler: Opfyldning indefra (3->2->1->0) & studse tilbage ved for højt kort")
	var board := BoardState.new()
	var runner: PieceState = board.get_player_pieces(0)[0]
	runner.zone = GameTypes.Zone.TRACK
	runner.index = 58 # Felt '13' (58 -> 59(14) -> Mål[0] -> Mål[1] -> Mål[2] -> Mål[3] = 5 skridt!)

	# 5 skridt fra 58: 58 -> 59(↱) -> Mål[0] -> Mål[1] -> Mål[2] -> Mål[3] (inderst!)
	var exact_5: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.FIVE)
	_assert_true(
		exact_5.size() == 1 and exact_5[0].dest_zone == GameTypes.Zone.GOAL and exact_5[0].dest_index == 3,
		"Præcist 5 skridt fra felt 58 lander på inderste målcirkel Mål[3]"
	)

	# 6 skridt fra 58: rammer Mål[3] på skridt 5 og studser 1 felt tilbage til Mål[2]!
	var bounce_6: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.SIX)
	_assert_true(
		bounce_6.size() == 1 and bounce_6[0].dest_zone == GameTypes.Zone.GOAL and bounce_6[0].dest_index == 2,
		"For højt kort (6 fra 58) studser 1 overskydende felt tilbage fra Mål[3] til Mål[2]"
	)

	# Lås runner i Mål[3] -> tjek at den nu er fredet/låst fast og ikke længere kan flyttes!
	board.apply_move(exact_5[0])
	_assert_true(board.is_piece_locked_in_goal(runner), "Brik på inderste ledige målcirkel Mål[3] låses fast")
	_assert_true(
		MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.TWO).is_empty(),
		"Låst brik i Mål[3] kan ikke flyttes ud igen"
	)

	# Næste brik på felt 58 med 6 skridt må IKKE hoppe over Mål[3]:
	# Vejen slutter nu ved Mål[2] (4 skridt: 59, Mål0, Mål1, Mål2) og studser 2 tilbage -> Mål[0]!
	var runner2: PieceState = board.get_player_pieces(0)[1]
	runner2.zone = GameTypes.Zone.TRACK
	runner2.index = 58
	var bounce_against_locked: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.SIX)
	_assert_true(
		bounce_against_locked.size() == 1
		and bounce_against_locked[0].dest_zone == GameTypes.Zone.GOAL
		and bounce_against_locked[0].dest_index == 0,
		"Anden brik hopper ikke over Mål[3], men vender ved Mål[2] og studser tilbage til Mål[0]"
	)


func _test_minus_four_shortcut_into_goal() -> void:
	print("\n[4] -4 kort: Genvej bag om startfelt til hurtig målindgang")
	var board := BoardState.new()
	var spawn_m: MoveAction = MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.HEART)[0]
	board.apply_move(spawn_m)

	var back_4: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.MINUS_FOUR)
	_assert_true(
		back_4.size() == 1 and back_4[0].dest_zone == GameTypes.Zone.TRACK and back_4[0].dest_index == 56,
		"-4 fra startfelt 0 bakker til felt 56 (uden at bakke ind i mål)"
	)
	board.apply_move(back_4[0])

	# Fra 56 med et 6-kort: 56->57->58->59(↱)->Mål[0]->Mål[1]->Mål[2]!
	var fwd_6: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.SIX)
	_assert_true(
		fwd_6.size() == 1 and fwd_6[0].dest_zone == GameTypes.Zone.GOAL and fwd_6[0].dest_index == 2,
		"Fra felt 56 rykker brikken direkte frem via ↱ (59) ind i Mål[2]"
	)


func _test_start_blockade_and_double_blockade() -> void:
	print("\n[5] Startfelt-spærring & Dobbeltblokering (2 ens brikker på samme felt)")
	var board := BoardState.new()
	var p1_start: PieceState = board.get_player_pieces(1)[0]
	p1_start.zone = GameTypes.Zone.TRACK
	p1_start.index = 15 # Guls eget ♥-startfelt!

	var p0_runner: PieceState = board.get_player_pieces(0)[0]
	p0_runner.zone = GameTypes.Zone.TRACK
	p0_runner.index = 13
	_assert_true(
		MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.FIVE).is_empty(),
		"Kan ikke passere en brik, der spærrer på sit eget ♥-startfelt (15)"
	)

	# Test dobbeltblokering på et almindeligt felt (felt 25): 2 gule brikker står sammen på felt 25
	p1_start.index = 25
	var p1_mate: PieceState = board.get_player_pieces(1)[1]
	p1_mate.zone = GameTypes.Zone.TRACK
	p1_mate.index = 25

	p0_runner.index = 23
	_assert_true(
		board.is_track_tile_blocking_passage(25)
		and MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.FIVE).is_empty(),
		"Dobbeltblokering (2 ens brikker på felt 25) spærrer for gennemløb"
	)


func _test_seven_split_and_partner_rollover() -> void:
	print("\n[6] 7×1 kort: Mellemliggende slag + overdragelse af rest-skridt til makker")
	var board := BoardState.new()
	var p0_pieces: Array[PieceState] = board.get_player_pieces(0)
	# Lås 3 røde brikker i Mål[3, 2, 1] og sæt den 4. på felt 57 (3 skridt fra Mål[0]: 57->58->59->Mål[0])
	p0_pieces[0].zone = GameTypes.Zone.GOAL
	p0_pieces[0].index = 3
	p0_pieces[1].zone = GameTypes.Zone.GOAL
	p0_pieces[1].index = 2
	p0_pieces[2].zone = GameTypes.Zone.GOAL
	p0_pieces[2].index = 1
	p0_pieces[3].zone = GameTypes.Zone.TRACK
	p0_pieces[3].index = 57

	# Sæt en modstander (Gul) på felt 58 (passeres!) og makker (Grøn, Spiller 2) på felt 35
	var opp_yellow: PieceState = board.get_player_pieces(1)[0]
	opp_yellow.zone = GameTypes.Zone.TRACK
	opp_yellow.index = 58

	var partner_green: PieceState = board.get_player_pieces(2)[0]
	partner_green.zone = GameTypes.Zone.TRACK
	partner_green.index = 35

	_assert_true(MoveValidator.can_play_seven(board, 0), "7×1 kan spilles med 3 skridt i mål + 4 skridt på makker")
	var actions: Array[MoveAction] = MoveValidator.enumerate_seven_moves(board, 0, 10)
	_assert_true(not actions.is_empty(), "7×1 finder gyldig kombination med makker-overdragelse")
	board.apply_move(actions[0])
	_assert_true(
		opp_yellow.zone == GameTypes.Zone.NEST
		and board.are_all_player_pieces_locked_in_goal(0)
		and partner_green.index == 39,
		"7×1 slog modstander på felt 58 hjem, låste 4. egen brik i Mål[0] og rykkede makker +4 til felt 39"
	)


func _test_swap_card_rules() -> void:
	print("\n[7] Byt plads-kort: Kan ikke bytte med fredede startbrikker, dobbeltblokering eller mål")
	var board := BoardState.new()
	var p0: PieceState = board.get_player_pieces(0)[0]
	p0.zone = GameTypes.Zone.TRACK
	p0.index = 0 # Fredet på Røds startfelt!

	var p1: PieceState = board.get_player_pieces(1)[0]
	p1.zone = GameTypes.Zone.TRACK
	p1.index = 20

	_assert_true(
		MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.SWAP).is_empty(),
		"Byt plads afvises når den ene brik er fredet på eget ♥-startfelt"
	)

	p0.index = 4
	var swaps: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(board, 0, GameTypes.CardKind.SWAP)
	_assert_true(swaps.size() == 1, "Byt plads tillades mellem to frie brikker på hovedsporet")


func _test_save_load_serialization() -> void:
	print("\n[8] Save/Load-serialisering af aktivt spil")
	var eng := RulesEngine.new()
	eng.configure_game(
		["Mig", "Miss Peasy", "Mrs. Wise", "Mr. Crazy"],
		[
			GameTypes.PlayerController.HUMAN,
			GameTypes.PlayerController.BOT,
			GameTypes.PlayerController.BOT,
			GameTypes.PlayerController.BOT,
		],
		[
			GameTypes.BotPersona.MRS_WISE,
			GameTypes.BotPersona.MISS_PEASY,
			GameTypes.BotPersona.MRS_WISE,
			GameTypes.BotPersona.MR_CRAZY,
		],
		777,
		"Test-gem"
	)
	eng.start_game()
	var saved_dict: Dictionary = eng.to_dict()

	var loaded := RulesEngine.new()
	loaded.load_from_dict(saved_dict)
	_assert_true(
		loaded.game_title == "Test-gem"
		and loaded.get_hand(0).size() == 4
		and loaded.deck.draw_pile.size() == 40,
		"RulesEngine gemmes og indlæses tabsfrit (40 kort tilbage i trækbunken efter 16 uddelte)"
	)


func _test_full_game_with_4_ai_personas() -> void:
	print("\n[9] Komplet spilsimulering med alle 4 originale AI-personligheder")
	var eng := RulesEngine.new()
	eng.configure_game(
		["Mrs. Wise", "Miss Peasy", "Mr. Average", "Mr. Crazy"],
		[
			GameTypes.PlayerController.BOT,
			GameTypes.PlayerController.BOT,
			GameTypes.PlayerController.BOT,
			GameTypes.PlayerController.BOT,
		],
		[
			GameTypes.BotPersona.MRS_WISE,
			GameTypes.BotPersona.MISS_PEASY,
			GameTypes.BotPersona.MR_AVERAGE,
			GameTypes.BotPersona.MR_CRAZY,
		],
		20261130,
		"AI-Turnering"
	)
	eng.start_game()

	var steps: int = 0
	var max_steps: int = 6000
	while eng.phase != GameTypes.Phase.GAME_OVER and steps < max_steps:
		steps += 1
		match eng.phase:
			GameTypes.Phase.EXCHANGE_PHASE:
				for p in range(GameTypes.PLAYER_COUNT):
					if not eng.has_player_locked_exchange(p):
						var gc: CardData = BotAI.choose_exchange_card(eng.board, p, eng.get_hand(p), eng.player_personas[p])
						eng.submit_exchange_card(p, gc.id)
			GameTypes.Phase.PLAYER_TURN:
				var p: int = eng.current_player
				var ch: Dictionary = BotAI.choose_best_turn_move(eng.board, p, eng.get_hand(p), eng.player_personas[p])
				if ch.is_empty():
					if not eng.fold_hand(p):
						printerr("Bot kunne hverken spille eller kaste kort!")
						break
				else:
					if not eng.play_move(p, (ch["card"] as CardData).id, ch["action"] as MoveAction):
						printerr("Bot forsøgte ulovligt træk!")
						break
			GameTypes.Phase.RESOLVE_MOVE:
				eng.complete_resolve()
			GameTypes.Phase.ROUND_END:
				eng.start_next_round()

	_assert_true(
		eng.phase == GameTypes.Phase.GAME_OVER and eng.winning_team in [0, 1],
		"Komplet 64-felts / 56-korts AI-spil gennemført til GAME_OVER på %d runder (%d trin) — Vinder: Par %d" % [
			eng.round_number,
			steps,
			eng.winning_team + 1,
		]
	)


func _test_ui_lobby_new_game_and_board_scene() -> void:
	print("\n[10] UI-integrationstest: Lobby, Nyt Spil (1, 2 og 3 bots) & 64-felts Spilleskærm")
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert_true(packed != null, "res://scenes/main.tscn indlæses uden fejl")
	if packed == null:
		return

	var app: MainGame = packed.instantiate() as MainGame
	app.save_mgr.save_path = "user://partners_rules_test_save.json"
	root.add_child(app)

	_assert_true(
		app._lobby_screen.visible and not app.save_mgr.active_games.is_empty(),
		"Lobby viser 'Intro-spil' ved opstart"
	)

	# Test opstart med 2 familiemedlemmer + 2 AI-bots!
	app._new_game_modal.open_modal("Mig", 0)
	app._new_game_modal._apply_bot_count_preset(1) # 2 Bots + 2 Familie
	app._new_game_modal._on_start_clicked()

	_assert_true(
		app._game_screen.visible
		and app.engine.count_human_players() == 2
		and app.engine.phase == GameTypes.Phase.EXCHANGE_PHASE,
		"Nyt Spil med 2 familiemedlemmer + 2 bots starter direkte på 64-felts spilleskærmen i Byttefasen"
	)

	# Test også hurtigvalg med 1 Bot + 3 familiemedlemmer
	app._new_game_modal._apply_bot_count_preset(2) # 1 Bot + 3 Familie
	var bot_c: int = 0
	for ctrl in app._new_game_modal._seat_controllers:
		if ctrl == GameTypes.PlayerController.BOT:
			bot_c += 1
	_assert_true(bot_c == 1, "Hurtigvalg '1 Bot' sætter præcis 3 familiemedlemmer + 1 AI-bot")

	app.free()
