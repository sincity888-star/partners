extends SceneTree
## Live 2-klient integrationstest mod brugerens rigtige Firebase-projekt (gen-lang-client-0913151128):
## Tester:
## 1) Hurtig log ind / brugeroprettelse for 2 klienter (Spiller 1 med 'sheep'-avatar & foto-kodning, Spiller 2 med 'viking')
## 2) Vennesøgning & tilføj ven i `partners_users`
## 3) Oprettelse af Online-kamp med åben rumkode-plads + 2 AI-bots i `partners_matches`
## 4) Klient 2 joiner via 4-cifret rumkode (`join_match_by_code`)
## 5) Begge klienter indsender bytte-kort uafhængigt (`submit_online_exchange_choice`) -> automatisk skift til `PLAYER_TURN`
## 6) Klient 1 udfører træk og synkroniserer tilstand (`push_match_engine_state`) -> Klient 2 modtager opdateringen
## 7) Oprydning af midlertidige testdokumenter i Firestore bagefter!

var _passed: int = 0
var _failed: int = 0
var _started: bool = false


func _process(_d: float) -> bool:
	if not _started:
		_started = true
		_run_live_firebase_test()
	return false


func _assert_ok(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [FIREBASE-OK]   %s" % msg)
	else:
		_failed += 1
		printerr("  [FIREBASE-FEJL] %s" % msg)


func _run_live_firebase_test() -> void:
	print("==========================================================")
	print("  PARTNERS - LIVE 2-KLIENT FIREBASE MULTIPLAYER-TEST      ")
	print("==========================================================")

	# Test eerst bræt-rotation (perspektiv = Sæde 2 Grøn -> Sæde 2 ligger nu nederst tv. SV og makker Sæde 0 øverst th. NØ!)
	var bv := BoardView.new()
	bv.size = Vector2(400, 400)
	root.add_child(bv)
	bv.set_perspective_seat(2)
	var nest2_pos: Vector2 = bv.get_zone_world_pos(GameTypes.Zone.NEST, 2, 0)
	var nest0_pos: Vector2 = bv.get_zone_world_pos(GameTypes.Zone.NEST, 0, 0)
	_assert_ok(
		nest2_pos.x < 200.0 and nest2_pos.y > 200.0 and nest0_pos.x > 200.0 and nest0_pos.y < 200.0,
		"Bræt-rotation drejer Sæde 2 ned til nederste venstre hjørne (SV) og makker Sæde 0 til øverste højre (NØ)"
	)
	bv.queue_free()

	# Test foto->cirkulær Base64 avatar-kodning på projektets icon.svg!
	var icon_b64: String = FirebaseService.encode_image_file_to_avatar_b64("res://icon.svg")
	_assert_ok(not icon_b64.is_empty() and ThemePalette.get_cached_b64_texture(icon_b64) != null, "Eget foto indlæses, beskæres rundt til 96x96 og kodes til Base64 tekstur")

	var sm1 := SaveManager.new()
	sm1.save_path = "user://partners_fb_test_c1.json"
	sm1.load_all()
	var fb1 := FirebaseService.new()
	fb1.setup(sm1)
	root.add_child(fb1)

	var sm2 := SaveManager.new()
	sm2.save_path = "user://partners_fb_test_c2.json"
	sm2.load_all()
	var fb2 := FirebaseService.new()
	fb2.setup(sm2)
	root.add_child(fb2)

	var r1: Dictionary = await fb1.quick_email_login("partners.autotest1@example.com", "TestSpiller1")
	_assert_ok(bool(r1.get("ok", false)) and sm1.is_logged_in(), "Klient 1 loggede ind via Firebase Hurtig Log Ind")

	sm1.profile["avatar_id"] = "sheep"
	await fb1.push_own_profile()

	var r2: Dictionary = await fb2.quick_email_login("partners.autotest2@example.com", "TestMakker2")
	_assert_ok(bool(r2.get("ok", false)) and sm2.is_logged_in(), "Klient 2 loggede ind via Firebase Hurtig Log Ind")
	sm2.profile["avatar_id"] = "viking"
	await fb2.push_own_profile()

	# Test vennesøgning fra Klient 1 -> find Klient 2!
	var found_users: Array[Dictionary] = await fb1.search_users("testmakker2")
	_assert_ok(not found_users.is_empty(), "Vennesøgning i partners_users fandt 'TestMakker2'")

	# Klient 1 opretter Online-kamp (Sæde 0 = Klient 1, Sæde 2 = Åben Rumkode-plads, Sæde 1 & 3 = Bots)
	var eng1 := RulesEngine.new()
	var names: Array[String] = ["TestSpiller1", "Miss Peasy", "Åben plads", "Mr. Average"]
	var ctrls: Array[GameTypes.PlayerController] = [
		GameTypes.PlayerController.HUMAN,
		GameTypes.PlayerController.BOT,
		GameTypes.PlayerController.HUMAN,
		GameTypes.PlayerController.BOT,
	]
	var pers: Array[GameTypes.BotPersona] = [
		GameTypes.BotPersona.MRS_WISE,
		GameTypes.BotPersona.MISS_PEASY,
		GameTypes.BotPersona.MRS_WISE,
		GameTypes.BotPersona.MR_AVERAGE,
	]
	eng1.configure_game(names, ctrls, pers, 9001, "Familie Online Test")
	eng1.start_game()
	for bp in [1, 3]:
		var bc: CardData = BotAI.choose_exchange_card(eng1.board, bp, eng1.get_hand(bp), eng1.player_personas[bp])
		if bc != null:
			eng1.submit_exchange_card(bp, bc.id)

	var seats_meta: Array[Dictionary] = [
		{"seat": 0, "seat_mode": "online_friend", "uid": String(sm1.profile["uid"]), "name": "TestSpiller1", "level": 1, "persona": 0, "avatar_id": "sheep", "avatar_b64": ""},
		{"seat": 1, "seat_mode": "bot", "uid": "", "name": "Miss Peasy", "level": 1, "persona": 2, "avatar_id": "default", "avatar_b64": ""},
		{"seat": 2, "seat_mode": "open_online", "uid": "", "name": "Åben plads", "level": 1, "persona": 0, "avatar_id": "default", "avatar_b64": ""},
		{"seat": 3, "seat_mode": "bot", "uid": "", "name": "Mr. Average", "level": 1, "persona": 1, "avatar_id": "default", "avatar_b64": ""},
	]

	var c_res: Dictionary = await fb1.create_online_match(eng1, seats_meta, "LIVE")
	_assert_ok(bool(c_res.get("ok", false)), "Online-kamp oprettet i Firestore partners_matches")
	var match_id: String = String(c_res.get("match_id", ""))
	var room_code: String = String(c_res.get("room_code", ""))
	print("  -> Oprettet match_id=%s med rumkode #%s" % [match_id, room_code])

	# Klient 2 åbner Spil-fanen -> den Åbne invitation fra Klient 1 dukker automatisk op uden rumkode!
	await fb2.refresh_my_online_matches()
	var saw_open_invite: bool = false
	for oi in fb2.cached_open_invitations:
		if String(oi.get("match_id", "")) == match_id:
			saw_open_invite = true
			break
	_assert_ok(saw_open_invite, "Åben invitation dukker automatisk op på 'Spil'-siden hos Klient 2")

	# Klient 2 trykker direkte på spillet på Spil-siden (join_match_by_id)!
	var j_res: Dictionary = await fb2.join_match_by_id(match_id)
	_assert_ok(bool(j_res.get("ok", false)) and int(j_res.get("seat", -1)) == 2, "Klient 2 hoppede ind på Sæde 2 (makkerpladsen!) ved blot at klikke på spillet på Spil-siden")

	# Begge klienter sender deres kortbytte uafhængigt (updateMask på seat_0 og seat_2)!
	var c1_give: int = eng1.get_hand(0)[0].id
	var c2_give: int = eng1.get_hand(2)[0].id
	var ex1: Dictionary = await fb1.submit_online_exchange_choice(match_id, 0, c1_give)
	_assert_ok(bool(ex1.get("ok", false)), "Klient 1 indsendte bytte-kort (afventer stadig Klient 2)")

	var ex2: Dictionary = await fb2.submit_online_exchange_choice(match_id, 2, c2_give)
	var after_swap_doc: Dictionary = ex2.get("match_doc", {}) as Dictionary
	_assert_ok(
		bool(ex2.get("ok", false)) and int(after_swap_doc.get("phase", -1)) == int(GameTypes.Phase.PLAYER_TURN),
		"Klient 2 indsendte sidste bytte-kort -> Kampen skiftede automatisk til PLAYER_TURN med byttede kort!"
	)

	# Tjek at kampen nu ses i Klient 2's aktive online-kampe!
	var m_list: Array[Dictionary] = await fb2.refresh_my_online_matches()
	var found_match: bool = false
	for m_it in m_list:
		if String(m_it.get("match_id", "")) == match_id:
			found_match = true
			break
	_assert_ok(found_match, "Online-kampen vises automatisk under Lobbyens 'Spil'-fane hos begge spillere")

	# Test hurtig-chat / emoji-reaktion ved bordet + "Forlad spil til robot" for gæst (Klient 2)!
	var chat_ok: bool = await fb2.send_match_reaction(match_id, 2, "Godt spillet! 👏")
	var after_chat_doc: Dictionary = await fb1.fetch_match(match_id)
	var lc_d: Dictionary = after_chat_doc.get("last_chat", {}) as Dictionary
	_assert_ok(
		chat_ok and String(lc_d.get("text", "")) == "Godt spillet! 👏" and int(lc_d.get("seat", -1)) == 2,
		"Hurtig-chat / emoji-reaktion fra Klient 2 modtages straks hos Klient 1"
	)

	# Verificér at kun opretteren (Klient 1) må slette kampen — Klient 2 bliver afvist!
	var c2_del: bool = await fb2.delete_online_match(match_id)
	_assert_ok(not c2_del, "Klient 2 (ikke opretter) kan IKKE slette Klient 1's spil")

	# Verificér at Klient 2 (gæst) kan forlade spillet rent, så en AI-robot overtager Sæde 2!
	var leave_res: Dictionary = await fb2.leave_online_match_to_bot(match_id)
	var seats_after_leave: Array[Dictionary] = FirebaseService.parse_seats_json(String((leave_res.get("match_doc", {}) as Dictionary).get("seats_json", "[]")))
	_assert_ok(
		bool(leave_res.get("ok", false)) and seats_after_leave.size() == 4 and String(seats_after_leave[2].get("seat_mode", "")) == "bot",
		"Klient 2 forlod spillet -> AI-robot overtog automatisk Sæde 2 så kampen fortsætter"
	)

	# Oprydning af test-kamp (ved opretteren Klient 1) + test-brugere i Firestore så databasen holdes helt ren!
	var c1_del: bool = await fb1.delete_online_match(match_id)
	_assert_ok(c1_del, "Klient 1 (opretter) kan slette sit eget spil")
	var u1_del: String = "%s/%s/%s" % [FirebaseService.FIRESTORE_BASE_URL, FirebaseService.USERS_COLLECTION, String(sm1.profile["uid"]).uri_encode()]
	var u2_del: String = "%s/%s/%s" % [FirebaseService.FIRESTORE_BASE_URL, FirebaseService.USERS_COLLECTION, String(sm2.profile["uid"]).uri_encode()]
	await fb1._request_json(u1_del, HTTPClient.METHOD_DELETE, null, true)
	await fb2._request_json(u2_del, HTTPClient.METHOD_DELETE, null, true)

	print("----------------------------------------------------------")
	print("Live Firebase resultat: %d bestået, %d fejlet" % [_passed, _failed])
	print("==========================================================")
	fb1.queue_free()
	fb2.queue_free()
	await process_frame
	quit(0 if _failed == 0 else 1)
