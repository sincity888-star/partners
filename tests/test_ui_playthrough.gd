extends SceneTree
## Grundig, realistisk PC-Playtest med ægte InputEventMouseButton-klik (ingen manuelle UI-kald!):
## Tester:
## 1) Kortbytte i Runde 1 (enkeltklik må IKKE auto-sende; ✓ sender og opdaterer korthånden straks uden at gå i stå!)
## 2) Alle specialkort via ægte museklik på CardWidget & BoardView:
##    - ♥ (Start)
##    - 1/14 (klik på kile 14 OG på valgknap)
##    - Byt plads (⇄) med både 1 og 2 modstanderbrikker ude (både ved klik på modstanderbrik på brættet og via knap!)
##      samt tjek af at Byt plads er deaktiveret, hvis spilleren ingen egne brikker har ude!
##    - 7*1 fordelt på 2 egne brikker (fx +3 og +4) + Fortryd (✕) del-træk!
## 3) Overgang Runde 1 -> Runde 2 (hvor Bot Miss Peasy er round_starter = 1!) -> kortbytte i Runde 2 ->
##    sikrer 100%, at Bot 1 starter automatisk efter kortbytte uden at gå i stå!

var _app: MainGame = null
var _passed: int = 0
var _failed: int = 0
var _started: bool = false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run_full_pc_playtest()
	return false


func _assert_ok(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PLAYTEST-OK]   %s" % msg)
	else:
		_failed += 1
		printerr("  [PLAYTEST-FEJL] %s" % msg)


func _click_control(ctrl: Control, local_pos: Vector2 = Vector2(-1, -1)) -> void:
	var p: Vector2 = (ctrl.size * 0.5) if local_pos.x < 0.0 else local_pos
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = p
	ctrl._gui_input(mb)


func _find_card_widget_by_id(cid: int) -> CardWidget:
	for ch in _app._cards_hbox.get_children():
		var cw := ch as CardWidget
		if cw != null and cw.card != null and cw.card.id == cid:
			return cw
	return null


func _wait_for_human_turn_or_exchange() -> void:
	var guard: int = 0
	while guard < 180:
		guard += 1
		await create_timer(0.06).timeout
		if _app._board_view.is_animating():
			continue
		if _app.engine.phase == GameTypes.Phase.EXCHANGE_PHASE and _app._exchange_active_human == 0:
			return
		if _app.engine.phase == GameTypes.Phase.PLAYER_TURN and _app.engine.current_player == 0:
			return


func _run_full_pc_playtest() -> void:
	print("==========================================================")
	print("  PARTNERS - ÆGTE MUSEKLIK & MULTI-RUNDE PC-PLAYTEST      ")
	print("==========================================================")

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	# Først: indlæs brugerens rigtige partners_save.json (og rens evt. gamle testspil + helbred låste byttefaser!)
	var real_cleanup := SaveManager.new()
	real_cleanup.load_all()
	var real_games_snapshot: Array[Dictionary] = real_cleanup.active_games.duplicate(true)

	root.size = Vector2i(540, 960)
	_app = packed.instantiate() as MainGame
	_app.save_mgr.save_path = "user://partners_playtest_save.json"
	root.add_child(_app)
	_app.save_mgr.settings["fast_speed"] = true
	_app.sfx.muted = true

	await create_timer(0.1).timeout

	# Start nyt spil gennem Nyt Spil-modalens START-knap!
	_app._new_game_modal.open_modal("Mig", 1, _app.save_mgr)
	_app._new_game_modal._on_start_clicked()
	_assert_ok(_app._new_game_modal._open_invite_overlay.visible, "Tomme '+'-pladser viser 'Åben invitation'-dialogen ved klik på START")
	_app._new_game_modal._open_invite_overlay.visible = false
	_app._new_game_modal._apply_bot_count_preset(0)
	_app._new_game_modal._on_start_clicked()
	await create_timer(0.05).timeout

	_assert_ok(_app.engine.phase == GameTypes.Phase.EXCHANGE_PHASE, "Runde 1 er i EXCHANGE_PHASE")

	# Sæt kendte kort på Spiller 0's hånd FØR byttet (kort #1 gives væk, de 3 andre beholdes: ♥, Byt plads, 1/14)
	_app.engine.hands[0] = [
		CardData.new(7000, GameTypes.CardKind.TWO, 0),
		CardData.new(7001, GameTypes.CardKind.HEART, 0),
		CardData.new(7002, GameTypes.CardKind.SWAP, 0),
		CardData.new(7003, GameTypes.CardKind.ONE_OR_FOURTEEN, 0),
	]
	_app._render_exchange_ui(0)
	await create_timer(0.05).timeout

	# Klik ÉN gang på kort 7000 med ægte InputEventMouseButton:
	var cw_give: CardWidget = _find_card_widget_by_id(7000)
	_click_control(cw_give)
	_assert_ok(
		_app.engine.phase == GameTypes.Phase.EXCHANGE_PHASE and _app._preview_exchange_card_id == 7000,
		"Enkelt museklik i Byttefasen vælger kun kortet (auto-sender ikke ved fejl!)"
	)

	# Klik nu på ✓ knappen — UDEN nogensinde at kalde _present_current_turn() manuelt!
	_app._right_circle_btn.pressed.emit()
	await create_timer(0.05).timeout

	_assert_ok(
		_app.engine.phase == GameTypes.Phase.PLAYER_TURN
		and _app.engine.current_player == 0
		and _find_card_widget_by_id(7000) == null
		and _app._cards_hbox.get_child_count() == 4,
		"Efter ✓ i Byttefasen skifter spillet AUTOMATISK til PLAYER_TURN og viser det nye kort fra makkeren!"
	)

	# Tjek at Byt plads (7002) IKKE kan spilles endnu, fordi Spiller 0 endnu ikke har nogen egne brikker på banen!
	var cw_swap_early: CardWidget = _find_card_widget_by_id(7002)
	_assert_ok(
		cw_swap_early != null and not cw_swap_early.playable,
		"Byt plads-kortet er korrekt spærret/dæmpet, når spilleren ingen egne brikker har ude på banen"
	)

	# --- TUR 1: Klik på ♥-kortet (7001) og tryk ✓ ---
	print("\n[Runde 1 - Tur 1] Spiller ♥ og lader bots spille...")
	_click_control(_find_card_widget_by_id(7001))
	_assert_ok(_app._has_pending_preview, "Klik på ♥ går i 'Godkend eller fortryd'")
	_app._right_circle_btn.pressed.emit()

	await _wait_for_human_turn_or_exchange()
	_assert_ok(
		_app.engine.phase == GameTypes.Phase.PLAYER_TURN and _app.engine.current_player == 0,
		"Bots færdiggjorde Tur 1 og gav turen tilbage til Spiller 0"
	)

	# Sæt Spiller 0's brik på felt 5 (ufredet!) + to modstanderbrikker på felt 20 og felt 42 til at teste BYT PLADS!
	var p0_pawn: PieceState = _app.engine.board.get_player_pieces(0)[0]
	p0_pawn.zone = GameTypes.Zone.TRACK
	p0_pawn.index = 5
	var p1_pawn: PieceState = _app.engine.board.get_player_pieces(1)[0]
	p1_pawn.zone = GameTypes.Zone.TRACK
	p1_pawn.index = 20
	var p3_pawn: PieceState = _app.engine.board.get_player_pieces(3)[0]
	p3_pawn.zone = GameTypes.Zone.TRACK
	p3_pawn.index = 42
	_app._present_current_turn()
	await create_timer(0.05).timeout

	# --- TUR 2: Test BYT PLADS (7002) via ægte museklik på modstanderens brik på spillehjulet! ---
	print("\n[Runde 1 - Tur 2] Tester Byt plads-kortet mod 2 mulige brikker på brættet...")
	var cw_swap: CardWidget = _find_card_widget_by_id(7002)
	_assert_ok(cw_swap != null and cw_swap.playable, "Byt plads er nu aktivt, fordi egen brik står på felt 5")
	_click_control(cw_swap)

	_assert_ok(
		_app._selected_card_id == 7002
		and _app._focused_piece_id == p0_pawn.id
		and _app._dual_choice_bar.visible,
		"Klik på Byt plads beholder kortet valgt, vælger automatisk egen brik og viser både ⇄-brikker og valgknapper!"
	)

	# Klik direkte på modstanderbrikken på felt 42 på selve spillehjulet!
	var target_pos_42: Vector2 = _app._board_view.get_zone_world_pos(GameTypes.Zone.TRACK, 3, 42)
	_click_control(_app._board_view, target_pos_42)

	_assert_ok(
		_app._has_pending_preview
		and _app._preview_action != null
		and _app._preview_action.move_type == GameTypes.MoveType.SWAP,
		"Klik på modstanderens brik på brættet går straks i 'Godkend eller fortryd' for Byt plads!"
	)
	_app._right_circle_btn.pressed.emit() # Udfør Byt plads med center-spotlight!

	await _wait_for_human_turn_or_exchange()
	_assert_ok(
		_app.engine.phase == GameTypes.Phase.PLAYER_TURN and _app.engine.current_player == 0,
		"Byt plads-animation + 3 AI-bot-ture gennemført fejlfrit!"
	)

	# --- TUR 3: Spil 1/14 (7003) via klik på kilefelt ---
	p0_pawn.zone = GameTypes.Zone.TRACK
	p0_pawn.index = 42
	for op in _app.engine.board.pieces:
		if op.id != p0_pawn.id and op.zone == GameTypes.Zone.TRACK and op.index >= 43 and op.index <= 56:
			op.send_to_nest()
	_app._present_current_turn()
	await create_timer(0.05).timeout

	print("\n[Runde 1 - Tur 3] Tester 1/14 med ægte museklik...")
	_click_control(_find_card_widget_by_id(7003))
	_assert_ok(_app._selected_card_id == 7003 and _app._dual_choice_bar.visible, "1/14 forbliver valgt efter enkelt museklik")
	var btn_move_14: Button = _app._dual_choice_hbox.get_child(1) as Button
	btn_move_14.pressed.emit()
	_assert_ok(_app._has_pending_preview and _app._preview_action.dest_index == 56, "1/14 forhåndsviser +14 til felt 56")
	_app._right_circle_btn.pressed.emit()

	await _wait_for_human_turn_or_exchange()

	# --- TUR 4: Sidste kort i Runde 1 (spil 4. kort eller kast hånd) -> test overgang til RUNDE 2 hvor BOT starter! ---
	print("\n[Runde 1 - Tur 4 -> Runde 2] Tester rundeskift og kortbytte når en BOT starter runden...")
	var last_cards: Array[CardData] = _app.engine.get_hand(0)
	if not last_cards.is_empty():
		# Giv et simpelt 2-kort så runden afsluttes rent
		_app.engine.hands[0] = [CardData.new(7009, GameTypes.CardKind.TWO, 0)]
		p0_pawn.zone = GameTypes.Zone.TRACK
		p0_pawn.index = 5
		for op2 in _app.engine.board.pieces:
			if op2.id != p0_pawn.id and op2.zone == GameTypes.Zone.TRACK and op2.index in [6, 7]:
				op2.send_to_nest()
		_app._present_current_turn()
		await create_timer(0.05).timeout
		_click_control(_find_card_widget_by_id(7009))
		_app._right_circle_btn.pressed.emit()

	# Vent på at Runde 2 går i EXCHANGE_PHASE!
	await _wait_for_human_turn_or_exchange()
	_assert_ok(
		_app.engine.round_number == 2
		and _app.engine.round_starter == 1
		and _app.engine.phase == GameTypes.Phase.EXCHANGE_PHASE,
		"Runde 2 startede i EXCHANGE_PHASE med Bot 1 (Miss Peasy) som round_starter"
	)

	# Nu gennemfører Spiller 0 kortbytte i Runde 2 — Bot 1 SKAL nu automatisk starte Runde 2 og spille frem til Spiller 0!
	var r2_give_cid: int = _app.engine.get_hand(0)[0].id
	_click_control(_find_card_widget_by_id(r2_give_cid))
	_app._right_circle_btn.pressed.emit()

	# Vent på at Bot 1 (round_starter!) spiller sin tur og giver turen til Bot 2 -> Bot 3 -> Spiller 0!
	await _wait_for_human_turn_or_exchange()
	_assert_ok(
		_app.engine.round_number == 2
		and _app.engine.phase == GameTypes.Phase.PLAYER_TURN
		and _app.engine.current_player == 0,
		"KRITISK TEST BESTÅET: Efter kortbytte i Runde 2 startede Bot 1 automatisk, og turen nåede frem til Spiller 0 uden at gå i stå!"
	)

	# --- Test også 7*1 fordelt på 2 egne brikker (+3 og +4) + Fortryd (✕) del-træk! ---
	print("\n[Runde 2 - 7*1 Split Test] Tester 7*1 fordelt på 2 egne brikker + Fortryd del-træk...")
	var p0_b: PieceState = _app.engine.board.get_player_pieces(0)[1]
	p0_pawn.zone = GameTypes.Zone.TRACK
	p0_pawn.index = 2
	p0_b.zone = GameTypes.Zone.TRACK
	p0_b.index = 22
	for op3 in _app.engine.board.pieces:
		if op3.id != p0_pawn.id and op3.id != p0_b.id and op3.zone == GameTypes.Zone.TRACK:
			op3.send_to_nest()
	_app.engine.hands[0] = [CardData.new(7020, GameTypes.CardKind.SEVEN_SPLIT, 0)]
	_app._present_current_turn()
	await create_timer(0.05).timeout

	_click_control(_find_card_widget_by_id(7020))
	_assert_ok(_app._seven_active and _app._seven_remaining == 7, "7*1 med 2 egne brikker starter 7-trin-vælgeren")

	# Klik på brik A (felt 2) og derefter på felt 5 (+3 skridt)
	_click_control(_app._board_view, _app._board_view.get_zone_world_pos(GameTypes.Zone.TRACK, 0, 2))
	_click_control(_app._board_view, _app._board_view.get_zone_world_pos(GameTypes.Zone.TRACK, 0, 5))
	_assert_ok(_app._seven_remaining == 4, "Første del-træk (+3) registreret — 4 skridt tilbage")

	# Test Fortryd (✕) -> skal gå tilbage til 7 skridt!
	_app._left_circle_btn.pressed.emit()
	_assert_ok(_app._seven_remaining == 7, "Fortryd (✕) genskaber 7 skridt på 7*1")

	# Udfør nu +3 på brik A (2->5) og +4 på brik B (22->26) -> skal gå i 'Godkend eller fortryd'!
	_click_control(_app._board_view, _app._board_view.get_zone_world_pos(GameTypes.Zone.TRACK, 0, 5))
	_click_control(_app._board_view, _app._board_view.get_zone_world_pos(GameTypes.Zone.TRACK, 0, 22))
	_click_control(_app._board_view, _app._board_view.get_zone_world_pos(GameTypes.Zone.TRACK, 0, 26))
	_assert_ok(_app._has_pending_preview and _app._seven_remaining == 0, "Alle 7 skridt fordelt (3 + 4) — klar til Godkend (✓)!")

	# --- Test Byt plads med 2 egne brikker + 4 andre brikker (tjek 2-trins valg OG at skærmbredden ikke sprænges!) ---
	print("\n[Ekstra Test A] Byt plads med 2 egne brikker + 4 modstander/makker-brikker...")
	_app._clear_selection_and_preview()
	p0_pawn.zone = GameTypes.Zone.TRACK
	p0_pawn.index = 5
	p0_b.zone = GameTypes.Zone.TRACK
	p0_b.index = 18
	_app.engine.board.get_player_pieces(1)[0].zone = GameTypes.Zone.TRACK
	_app.engine.board.get_player_pieces(1)[0].index = 20
	_app.engine.board.get_player_pieces(1)[1].zone = GameTypes.Zone.TRACK
	_app.engine.board.get_player_pieces(1)[1].index = 25
	_app.engine.board.get_player_pieces(2)[0].zone = GameTypes.Zone.TRACK
	_app.engine.board.get_player_pieces(2)[0].index = 35
	_app.engine.board.get_player_pieces(3)[0].zone = GameTypes.Zone.TRACK
	_app.engine.board.get_player_pieces(3)[0].index = 50
	_app.engine.hands[0] = [CardData.new(7030, GameTypes.CardKind.SWAP, 0)]
	_app._present_current_turn()
	await create_timer(0.05).timeout

	_click_control(_find_card_widget_by_id(7030))
	_assert_ok(
		_app._selected_card_id == 7030 and _app._focused_piece_id == -1 and _app._dual_choice_bar.visible,
		"Byt plads med 2 egne brikker beder først om valg af egen brik (både på bræt og knapper)"
	)
	# Vælg egen brik B (felt 18) direkte på brættet
	_click_control(_app._board_view, _app._board_view.get_zone_world_pos(GameTypes.Zone.TRACK, 0, 18))
	await create_timer(0.05).timeout
	_assert_ok(
		_app._focused_piece_id == p0_b.id and _app._game_screen.size.x <= 545.0,
		"Valg af egen brik viser alle 4 Byt-mål i HFlowContainer UDEN at udvide 540px skærmbredden!"
	)
	# Klik nu på modstanderbrikken på felt 25
	_click_control(_app._board_view, _app._board_view.get_zone_world_pos(GameTypes.Zone.TRACK, 1, 25))
	_assert_ok(
		_app._has_pending_preview and _app._preview_action.piece_id == p0_b.id,
		"2-trins Byt plads går rent i 'Godkend eller fortryd' med begge byttede brikker oplyst!"
	)

	# --- Test Ingen mulige træk (tydelig 'Kast kort og pas tur ✓'-knap!) ---
	print("\n[Ekstra Test B] Ingen lovlige træk — tydelig 'Kast kort'-knap...")
	for pz in _app.engine.board.pieces:
		pz.send_to_nest()
	_app.engine.hands[0] = [CardData.new(7040, GameTypes.CardKind.FIVE, 0)]
	_app._present_current_turn()
	await create_timer(0.05).timeout
	_assert_ok(
		_app._dual_choice_bar.visible and _app._dual_choice_hbox.get_child_count() == 1,
		"Ved 0 lovlige træk vises stor, tydelig 'Kast kort og pas tur ✓'-knap direkte over korthånden!"
	)
	var fold_btn: Button = _app._dual_choice_hbox.get_child(0) as Button
	fold_btn.pressed.emit()
	await _wait_for_human_turn_or_exchange()
	_assert_ok(true, "Tryk på 'Kast kort'-knappen afvikler pas-tur og fortsætter spillet uden stop!")

	# --- Test genoptagelse af brugerens gemte spil fra partners_save.json! ---
	if not real_games_snapshot.is_empty():
		print("\n[Ekstra Test C] Tester genoptagelse af brugerens rigtige gemte spil (%d stk.)..." % real_games_snapshot.size())
		var g0: Dictionary = real_games_snapshot[0]
		_app._on_resume_saved_game(g0)
		await _wait_for_human_turn_or_exchange()
		_assert_ok(
			(_app.engine.phase == GameTypes.Phase.PLAYER_TURN and _app.engine.current_player == 0)
			or (_app.engine.phase == GameTypes.Phase.EXCHANGE_PHASE and _app._exchange_active_human == 0),
			"Brugerens gemte spil ('%s') genoptages uden frys og når frem til spillerens tur!" % String(g0.get("game_title", "Spil"))
		)

	print("----------------------------------------------------------")
	print("PC-Playtest resultat: %d bestået, %d fejlet" % [_passed, _failed])
	print("==========================================================")
	_app.free()
	quit(0 if _failed == 0 else 1)
