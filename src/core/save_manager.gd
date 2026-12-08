class_name SaveManager
extends RefCounted
## Lokal lagring af spillerprofil, indstillinger og igangværende spil i user://partners_save.json.
## Opretter automatisk et klar-til-start "Intro-spil" første gang (nøjagtig som på Lobby-skærmbilledet).

const DEFAULT_SAVE_PATH: String = "user://partners_save.json"
var save_path: String = DEFAULT_SAVE_PATH

var profile: Dictionary = {
	"name": "Mig",
	"uid": "",
	"email": "",
	"id_token": "",
	"refresh_token": "",
	"token_expires_unix": 0,
	"guest_acknowledged": false,
	"avatar_id": "default",
	"avatar_b64": "",
	"level": 0,
	"xp": 0,
	"xp_next": 10,
	"games_won": 0,
	"games_played": 0,
	"friends": [],
}

var settings: Dictionary = {
	"sound": true,
	"show_last_move": true,
	"fast_speed": false,
	"intro_title": "SINCITY",
	"language": "Dansk",
}

## Lokale familiemedlemmer (vises under fanen "Spillere" i "Vælg spiller", jf. videoen 00:11!)
var family_players: Array[Dictionary] = [
	{"name": "Mor", "level": 1, "won": 0, "played": 0},
	{"name": "Far", "level": 1, "won": 0, "played": 0},
	{"name": "Spiller 2", "level": 1, "won": 0, "played": 0},
	{"name": "Spiller 3", "level": 1, "won": 0, "played": 0},
]

## Liste af gemte RulesEngine-dictionaries (aktive spil i Lobbyens "Spil"-fane)
var active_games: Array[Dictionary] = []


func load_all() -> void:
	if not FileAccess.file_exists(save_path):
		_create_default_intro_game()
		save_all()
		return

	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		_create_default_intro_game()
		return

	var raw_text: String = file.get_as_text()
	file.close()

	if raw_text.strip_edges().is_empty():
		_create_default_intro_game()
		save_all()
		return

	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		_create_default_intro_game()
		return

	var data: Dictionary = parsed as Dictionary
	if data.has("profile") and data["profile"] is Dictionary:
		var p: Dictionary = data["profile"]
		for k in p.keys():
			profile[k] = p[k]
	if data.has("settings") and data["settings"] is Dictionary:
		var s: Dictionary = data["settings"]
		for k in s.keys():
			settings[k] = s[k]

	if data.has("family_players") and data["family_players"] is Array:
		family_players.clear()
		for fp in data["family_players"]:
			if fp is Dictionary:
				family_players.append(fp as Dictionary)

	active_games.clear()
	var cleaned_any: bool = false
	if data.has("active_games") and data["active_games"] is Array:
		for g_item in data["active_games"]:
			if g_item is Dictionary:
				var gd: Dictionary = g_item as Dictionary
				if _is_synthetic_test_game(gd):
					cleaned_any = true
					continue
				if _heal_saved_game_dict(gd):
					cleaned_any = true
				active_games.append(gd)

	if active_games.is_empty():
		_create_default_intro_game()
		cleaned_any = true

	if cleaned_any:
		save_all()


func save_all() -> void:
	var payload: Dictionary = {
		"profile": profile,
		"settings": settings,
		"family_players": family_players,
		"active_games": active_games,
	}
	var json_txt: String = JSON.stringify(payload, "\t")
	var tmp_path: String = save_path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file != null:
		file.store_string(json_txt)
		file.close()
		var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
		var abs_dst: String = ProjectSettings.globalize_path(save_path)
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(abs_dst)
		if DirAccess.rename_absolute(abs_tmp, abs_dst) == OK:
			return
	var direct: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if direct != null:
		direct.store_string(json_txt)
		direct.close()


func _is_synthetic_test_game(gd: Dictionary) -> bool:
	var deck_d: Variant = gd.get("deck", null)
	if deck_d is Dictionary:
		for pile_key in ["discard_pile", "draw_pile"]:
			var arr: Variant = (deck_d as Dictionary).get(pile_key, [])
			if arr is Array:
				for c in arr:
					if c is Dictionary and int((c as Dictionary).get("id", 0)) >= 7000:
						return true
	var hands_v: Variant = gd.get("hands", [])
	if hands_v is Array:
		for h in hands_v:
			if h is Array:
				for c2 in h:
					if c2 is Dictionary and int((c2 as Dictionary).get("id", 0)) >= 7000:
						return true
	return false


func _heal_saved_game_dict(gd: Dictionary) -> bool:
	var ph: int = int(gd.get("phase", 2))
	if ph == int(GameTypes.Phase.EXCHANGE_PHASE):
		var ex: Variant = gd.get("exchange_selected_card_id", [-1, -1, -1, -1])
		if ex is Array and (ex as Array).size() == 4:
			var all_locked: bool = true
			for v in (ex as Array):
				if int(v) == -1:
					all_locked = false
					break
			if all_locked:
				gd["phase"] = int(GameTypes.Phase.PLAYER_TURN)
				return true
	elif ph == int(GameTypes.Phase.RESOLVE_MOVE):
		gd["phase"] = int(GameTypes.Phase.PLAYER_TURN)
		return true
	return false


func upsert_active_game(engine: RulesEngine) -> void:
	if engine.phase == GameTypes.Phase.GAME_OVER:
		remove_active_game(engine.game_id)
		return

	var serialized: Dictionary = engine.to_dict()
	for i in range(active_games.size()):
		if String(active_games[i].get("game_id", "")) == engine.game_id:
			active_games[i] = serialized
			save_all()
			return
	active_games.push_front(serialized)
	save_all()


func remove_active_game(game_id: String) -> void:
	for i in range(active_games.size() - 1, -1, -1):
		if String(active_games[i].get("game_id", "")) == game_id:
			active_games.remove_at(i)
	save_all()


func add_or_get_family_player(p_name: String) -> Dictionary:
	var clean: String = p_name.strip_edges()
	for fp in family_players:
		if String(fp.get("name", "")).to_lower() == clean.to_lower():
			return fp
	var entry: Dictionary = {"name": clean, "level": 1, "won": 0, "played": 0}
	family_players.push_front(entry)
	save_all()
	return entry


func record_participant_result(p_name: String, won: bool) -> void:
	for fp in family_players:
		if String(fp.get("name", "")) == p_name:
			fp["played"] = int(fp.get("played", 0)) + 1
			if won:
				fp["won"] = int(fp.get("won", 0)) + 1
				fp["level"] = 1 + int(int(fp["won"]) / 3)
			save_all()
			return


func is_logged_in() -> bool:
	return not String(profile.get("uid", "")).strip_edges().is_empty()


func clear_auth_session() -> void:
	profile["uid"] = ""
	profile["email"] = ""
	profile["id_token"] = ""
	profile["refresh_token"] = ""
	profile["token_expires_unix"] = 0
	profile["guest_acknowledged"] = true
	save_all()


func apply_cloud_user_doc(doc_data: Dictionary) -> void:
	if doc_data.has("username") and not String(doc_data["username"]).strip_edges().is_empty():
		profile["name"] = String(doc_data["username"]).strip_edges()
	if doc_data.has("email"):
		profile["email"] = String(doc_data["email"])
	if doc_data.has("avatar_id"):
		profile["avatar_id"] = String(doc_data["avatar_id"])
	if doc_data.has("avatar_b64"):
		profile["avatar_b64"] = String(doc_data["avatar_b64"])
	if doc_data.has("level"):
		profile["level"] = int(doc_data["level"])
	if doc_data.has("xp"):
		profile["xp"] = int(doc_data["xp"])
	if doc_data.has("xp_next"):
		profile["xp_next"] = max(10, int(doc_data["xp_next"]))
	if doc_data.has("games_won"):
		profile["games_won"] = int(doc_data["games_won"])
	if doc_data.has("games_played"):
		profile["games_played"] = int(doc_data["games_played"])
	if doc_data.has("friends") and doc_data["friends"] is Array:
		var clean_f: Array[String] = []
		for f in (doc_data["friends"] as Array):
			var fs: String = String(f).strip_edges()
			if not fs.is_empty() and not clean_f.has(fs):
				clean_f.append(fs)
		profile["friends"] = clean_f
	save_all()


func record_completed_game(human_won: bool) -> void:
	profile["games_played"] = int(profile.get("games_played", 0)) + 1
	var gained_xp: int = 1
	if human_won:
		profile["games_won"] = int(profile.get("games_won", 0)) + 1
		gained_xp = 3
	var lvl: int = int(profile.get("level", 0))
	var next_xp: int = xp_needed_for_level(lvl)
	var cur_xp: int = int(profile.get("xp", 0)) + gained_xp
	while cur_xp >= next_xp:
		cur_xp -= next_xp
		lvl += 1
		next_xp = xp_needed_for_level(lvl)
	profile["xp"] = cur_xp
	profile["xp_next"] = next_xp
	profile["level"] = lvl
	save_all()


static func xp_needed_for_level(lvl: int) -> int:
	if lvl <= 1:
		return 10
	return 10 + (lvl - 1) * 5


func _create_default_intro_game() -> void:
	active_games.clear()
	var intro := RulesEngine.new()
	intro.configure_game(
		["Mig", "Miss Peasy", "Mr. Crazy", "Mr. Average"],
		[
			GameTypes.PlayerController.HUMAN,
			GameTypes.PlayerController.BOT,
			GameTypes.PlayerController.BOT,
			GameTypes.PlayerController.BOT,
		],
		[
			GameTypes.BotPersona.MRS_WISE,
			GameTypes.BotPersona.MISS_PEASY,
			GameTypes.BotPersona.MR_CRAZY,
			GameTypes.BotPersona.MR_AVERAGE,
		],
		0,
		"Intro-spil"
	)
	intro.game_id = "intro_game_default"
	intro.start_game()
	# Lad de 3 bots låse deres kortbytte på forhånd, så det straks er "Det er din tur!"
	for p in [1, 2, 3]:
		var bot_c: CardData = BotAI.choose_exchange_card(intro.board, p, intro.get_hand(p), intro.player_personas[p])
		if bot_c != null:
			intro.submit_exchange_card(p, bot_c.id)
	active_games.append(intro.to_dict())
