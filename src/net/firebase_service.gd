class_name FirebaseService
extends Node
## Single-threaded HTTPS REST-klient til Firebase Authentication & Cloud Firestore i Godot 4.
## Forbinder til brugerens eksisterende Firebase-projekt (gen-lang-client-0913151128) og isolerer
## al data under samlingerne `partners_users` og `partners_matches`.
## Virker 100% ens på Windows PC, Android APK og HTML5 Web uden eksterne plugins.

signal auth_state_changed(is_logged_in: bool, profile_dict: Dictionary)
signal online_matches_updated(matches: Array[Dictionary])
signal friends_profiles_updated(friends: Array[Dictionary])

const API_KEY: String = "AIzaSyAUP4EmdtP8pzsUEFfXdr7K5r45dB649W4"
const PROJECT_ID: String = "gen-lang-client-0913151128"
const AUTH_BASE_URL: String = "https://identitytoolkit.googleapis.com/v1"
const TOKEN_REFRESH_URL: String = "https://securetoken.googleapis.com/v1/token"
const FIRESTORE_BASE_URL: String = "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents" % PROJECT_ID

const USERS_COLLECTION: String = "partners_users"
const MATCHES_COLLECTION: String = "partners_matches"

var save_mgr: SaveManager = null
var cached_online_matches: Array[Dictionary] = []
var cached_open_invitations: Array[Dictionary] = []
var cached_friends: Array[Dictionary] = []


func setup(p_save_mgr: SaveManager) -> void:
	save_mgr = p_save_mgr


# ---------------------------------------------------------------------------
# Lavniveau async HTTP-hjælper (opretter en engangs-HTTPRequest pr. kald,
# så samtidige forespørgsler aldrig blokerer hinanden, og nul tråde kræves!)
# ---------------------------------------------------------------------------

func _request_json(
	url: String,
	method: HTTPClient.Method,
	body_dict: Variant = null,
	with_auth_header: bool = false
) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 12.0
	add_child(req)

	var headers := PackedStringArray(["Content-Type: application/json"])
	if with_auth_header and save_mgr != null:
		var tok: String = String(save_mgr.profile.get("id_token", ""))
		if not tok.is_empty():
			headers.append("Authorization: Bearer %s" % tok)

	var payload_str: String = ""
	if body_dict != null:
		payload_str = JSON.stringify(body_dict)

	var err: Error = req.request(url, headers, method, payload_str)
	if err != OK:
		req.queue_free()
		return {"ok": false, "status": 0, "error": "Kunne ikke starte netværkskald (%d)" % int(err), "data": {}}

	var res: Array = await req.request_completed
	req.queue_free()

	var result_code: int = int(res[0])
	var response_code: int = int(res[1])
	var body_bytes: PackedByteArray = res[3] as PackedByteArray
	var raw_txt: String = body_bytes.get_string_from_utf8()

	if result_code != HTTPRequest.RESULT_SUCCESS:
		return {"ok": false, "status": response_code, "error": "Ingen internetforbindelse til Firebase.", "data": {}}

	var parsed: Variant = JSON.parse_string(raw_txt) if not raw_txt.strip_edges().is_empty() else {}
	var data_dict: Dictionary = (parsed as Dictionary) if (parsed is Dictionary) else {}

	if response_code >= 200 and response_code < 300:
		return {"ok": true, "status": response_code, "error": "", "data": data_dict}

	var fb_msg: String = ""
	if data_dict.has("error") and data_dict["error"] is Dictionary:
		fb_msg = String((data_dict["error"] as Dictionary).get("message", ""))
	return {
		"ok": false,
		"status": response_code,
		"error": _translate_firebase_error(fb_msg if not fb_msg.is_empty() else ("HTTP %d" % response_code)),
		"raw_code": fb_msg,
		"data": data_dict,
	}


static func _translate_firebase_error(code: String) -> String:
	if code.begins_with("EMAIL_EXISTS"):
		return "Denne e-mail er allerede oprettet. Brug 'Log ind' i stedet."
	if code.begins_with("INVALID_EMAIL"):
		return "Ugyldig e-mailadresse."
	if code.begins_with("WEAK_PASSWORD"):
		return "Adgangskoden skal være på mindst 6 tegn."
	if code.begins_with("EMAIL_NOT_FOUND") or code.begins_with("INVALID_LOGIN_CREDENTIALS") or code.begins_with("INVALID_PASSWORD"):
		return "Forkert e-mail/brugernavn eller adgangskode."
	if code.begins_with("USER_DISABLED"):
		return "Denne brugerkonto er deaktiveret."
	if code.begins_with("TOO_MANY_ATTEMPTS"):
		return "For mange forsøg — vent et øjeblik og prøv igen."
	return code


# ---------------------------------------------------------------------------
# Firebase Authentication (Opret bruger, Log ind, Hurtig log ind, Auto-refresh)
# ---------------------------------------------------------------------------

func restore_session_on_startup() -> bool:
	if save_mgr == null or not save_mgr.is_logged_in():
		return false

	var refresh_tok: String = String(save_mgr.profile.get("refresh_token", ""))
	var now_unix: int = int(Time.get_unix_time_from_system())
	var exp_unix: int = int(save_mgr.profile.get("token_expires_unix", 0))

	if not refresh_tok.is_empty() and now_unix >= exp_unix - 120:
		var r_url: String = "%s?key=%s" % [TOKEN_REFRESH_URL, API_KEY]
		var r_res: Dictionary = await _request_json(
			r_url,
			HTTPClient.METHOD_POST,
			{"grant_type": "refresh_token", "refresh_token": refresh_tok}
		)
		if bool(r_res.get("ok", false)):
			var d: Dictionary = r_res["data"] as Dictionary
			save_mgr.profile["id_token"] = String(d.get("id_token", ""))
			save_mgr.profile["refresh_token"] = String(d.get("refresh_token", refresh_tok))
			save_mgr.profile["token_expires_unix"] = now_unix + int(String(d.get("expires_in", "3600")))
			save_mgr.save_all()

	await pull_own_profile()
	await refresh_friends_list()
	await refresh_my_online_matches()
	auth_state_changed.emit(true, save_mgr.profile)
	return true


func register_user(username: String, email: String, password: String) -> Dictionary:
	var clean_name: String = username.strip_edges()
	var clean_email: String = email.strip_edges().to_lower()
	if clean_name.length() < 2:
		return {"ok": false, "error": "Vælg et brugernavn på mindst 2 tegn."}
	if not clean_email.contains("@") or not clean_email.contains("."):
		return {"ok": false, "error": "Indtast en gyldig e-mailadresse."}
	if password.length() < 6:
		return {"ok": false, "error": "Adgangskoden skal være på mindst 6 tegn."}

	# Tjek om brugernavnet allerede er optaget af en anden i Partners
	var existing_by_name: Dictionary = await find_user_by_username(clean_name)
	if not existing_by_name.is_empty() and String(existing_by_name.get("email_lower", "")) != clean_email:
		return {"ok": false, "error": "Brugernavnet '%s' er allerede taget." % clean_name}

	var url: String = "%s/accounts:signUp?key=%s" % [AUTH_BASE_URL, API_KEY]
	var res: Dictionary = await _request_json(
		url,
		HTTPClient.METHOD_POST,
		{"email": clean_email, "password": password, "returnSecureToken": true}
	)
	if not bool(res.get("ok", false)):
		return res

	var d: Dictionary = res["data"] as Dictionary
	var uid: String = String(d.get("localId", ""))
	_store_auth_tokens(uid, clean_email, d)
	save_mgr.profile["name"] = clean_name
	save_mgr.profile["guest_acknowledged"] = true
	save_mgr.save_all()

	await push_own_profile()
	auth_state_changed.emit(true, save_mgr.profile)
	return {"ok": true, "error": ""}


func login_user(identifier: String, password: String) -> Dictionary:
	var clean_id: String = identifier.strip_edges()
	if clean_id.is_empty() or password.is_empty():
		return {"ok": false, "error": "Indtast både e-mail/brugernavn og adgangskode."}

	var resolved_email: String = clean_id.to_lower()
	if not resolved_id_is_email(clean_id):
		var user_doc: Dictionary = await find_user_by_username(clean_id)
		if user_doc.is_empty() or String(user_doc.get("email", "")).is_empty():
			return {"ok": false, "error": "Fandt ingen bruger med navnet '%s'." % clean_id}
		resolved_email = String(user_doc["email"]).to_lower()

	var url: String = "%s/accounts:signInWithPassword?key=%s" % [AUTH_BASE_URL, API_KEY]
	var res: Dictionary = await _request_json(
		url,
		HTTPClient.METHOD_POST,
		{"email": resolved_email, "password": password, "returnSecureToken": true}
	)
	if not bool(res.get("ok", false)):
		return res

	var d: Dictionary = res["data"] as Dictionary
	var uid: String = String(d.get("localId", ""))
	_store_auth_tokens(uid, resolved_email, d)
	await pull_own_profile()
	if save_mgr.profile.get("name", "Mig") == "Mig" and not resolved_id_is_email(clean_id):
		save_mgr.profile["name"] = clean_id
	await push_own_profile()
	await refresh_friends_list()
	await refresh_my_online_matches()
	auth_state_changed.emit(true, save_mgr.profile)
	return {"ok": true, "error": ""}


## "Hurtig log ind (Log ind kun med e-mail)" fra Skærmbillede 1:
## Logger ind (eller opretter automatisk en hurtig-konto) alene med e-mailadresse!
func quick_email_login(email: String, fallback_display_name: String = "") -> Dictionary:
	var clean_email: String = email.strip_edges().to_lower()
	if not clean_email.contains("@") or not clean_email.contains("."):
		return {"ok": false, "error": "Indtast en gyldig e-mailadresse."}

	var quick_secret: String = "PartnersQuick#" + clean_email.sha256_text().substr(0, 16)
	var sign_in_url: String = "%s/accounts:signInWithPassword?key=%s" % [AUTH_BASE_URL, API_KEY]
	var res_in: Dictionary = await _request_json(
		sign_in_url,
		HTTPClient.METHOD_POST,
		{"email": clean_email, "password": quick_secret, "returnSecureToken": true}
	)

	var default_nm: String = fallback_display_name.strip_edges()
	if default_nm.is_empty():
		default_nm = clean_email.split("@")[0]

	if bool(res_in.get("ok", false)):
		var d_in: Dictionary = res_in["data"] as Dictionary
		_store_auth_tokens(String(d_in.get("localId", "")), clean_email, d_in)
		var pulled: bool = await pull_own_profile()
		var cur_nm: String = String(save_mgr.profile.get("name", "Mig")).strip_edges()
		if not pulled or cur_nm.is_empty() or cur_nm == "Mig":
			save_mgr.profile["name"] = default_nm
			await push_own_profile()
		await refresh_friends_list()
		await refresh_my_online_matches()
		auth_state_changed.emit(true, save_mgr.profile)
		return {"ok": true, "error": ""}

	# Hvis e-mailen ikke findes endnu, oprettes hurtig-brugeren automatisk med det samme!

	var sign_up_url: String = "%s/accounts:signUp?key=%s" % [AUTH_BASE_URL, API_KEY]
	var res_up: Dictionary = await _request_json(
		sign_up_url,
		HTTPClient.METHOD_POST,
		{"email": clean_email, "password": quick_secret, "returnSecureToken": true}
	)
	if bool(res_up.get("ok", false)):
		var d_up: Dictionary = res_up["data"] as Dictionary
		_store_auth_tokens(String(d_up.get("localId", "")), clean_email, d_up)
		save_mgr.profile["name"] = default_nm
		await push_own_profile()
		auth_state_changed.emit(true, save_mgr.profile)
		return {"ok": true, "error": ""}

	# Hvis kontoen allerede blev oprettet med personlig adgangskode, tilbyd nulstillingsmail eller almindelig Log ind
	var raw_c: String = String(res_up.get("raw_code", ""))
	if raw_c.begins_with("EMAIL_EXISTS"):
		return {
			"ok": false,
			"error": "Denne e-mail har en personlig adgangskode. Brug 'Log ind' med din kode.",
		}
	return res_up


func logout() -> void:
	if save_mgr != null:
		save_mgr.clear_auth_session()
	cached_online_matches.clear()
	cached_open_invitations.clear()
	cached_friends.clear()
	auth_state_changed.emit(false, save_mgr.profile if save_mgr != null else {})


static func resolved_id_is_email(txt: String) -> bool:
	return txt.contains("@")


func _store_auth_tokens(uid: String, email: String, auth_resp: Dictionary) -> void:
	var now_u: int = int(Time.get_unix_time_from_system())
	save_mgr.profile["uid"] = uid
	save_mgr.profile["email"] = email
	save_mgr.profile["id_token"] = String(auth_resp.get("idToken", ""))
	save_mgr.profile["refresh_token"] = String(auth_resp.get("refreshToken", ""))
	save_mgr.profile["token_expires_unix"] = now_u + int(String(auth_resp.get("expiresIn", "3600")))
	save_mgr.profile["guest_acknowledged"] = true
	save_mgr.save_all()


# ---------------------------------------------------------------------------
# Brugerprofiler & Vennesøgning i `partners_users`
# ---------------------------------------------------------------------------

func push_own_profile() -> bool:
	if save_mgr == null or not save_mgr.is_logged_in():
		return false
	var uid: String = String(save_mgr.profile.get("uid", ""))
	var uname: String = String(save_mgr.profile.get("name", "Mig")).strip_edges()
	var email: String = String(save_mgr.profile.get("email", "")).strip_edges().to_lower()
	var friends_arr: Array = save_mgr.profile.get("friends", [])

	var doc_payload: Dictionary = {
		"uid": uid,
		"username": uname,
		"username_lower": uname.to_lower(),
		"email": email,
		"email_lower": email,
		"avatar_id": String(save_mgr.profile.get("avatar_id", "default")),
		"avatar_b64": String(save_mgr.profile.get("avatar_b64", "")),
		"level": int(save_mgr.profile.get("level", 0)),
		"xp": int(save_mgr.profile.get("xp", 0)),
		"xp_next": max(10, int(save_mgr.profile.get("xp_next", 10))),
		"games_won": int(save_mgr.profile.get("games_won", 0)),
		"games_played": int(save_mgr.profile.get("games_played", 0)),
		"friends": friends_arr,
		"updated_at": int(Time.get_unix_time_from_system()),
	}

	var url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, USERS_COLLECTION, uid.uri_encode()]
	var res: Dictionary = await _request_json(
		url,
		HTTPClient.METHOD_PATCH,
		{"fields": _to_firestore_fields(doc_payload)},
		true
	)
	return bool(res.get("ok", false))


func pull_own_profile() -> bool:
	if save_mgr == null or not save_mgr.is_logged_in():
		return false
	var uid: String = String(save_mgr.profile.get("uid", ""))
	var url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, USERS_COLLECTION, uid.uri_encode()]
	var res: Dictionary = await _request_json(url, HTTPClient.METHOD_GET, null, true)
	if not bool(res.get("ok", false)):
		return false
	var decoded: Dictionary = _from_firestore_doc(res["data"] as Dictionary)
	if not decoded.is_empty():
		save_mgr.apply_cloud_user_doc(decoded)
	return true


func get_user_by_uid(uid: String) -> Dictionary:
	if uid.strip_edges().is_empty():
		return {}
	var url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, USERS_COLLECTION, uid.strip_edges().uri_encode()]
	var res: Dictionary = await _request_json(url, HTTPClient.METHOD_GET, null, true)
	if not bool(res.get("ok", false)):
		return {}
	return _from_firestore_doc(res["data"] as Dictionary)


func find_user_by_username(username: String) -> Dictionary:
	var results: Array[Dictionary] = await _run_simple_equality_query(
		USERS_COLLECTION,
		"username_lower",
		username.strip_edges().to_lower(),
		1
	)
	return results[0] if not results.is_empty() else {}


func search_users(query_text: String) -> Array[Dictionary]:
	var q: String = query_text.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	if q.is_empty():
		# Hent de seneste registrerede spillere i familien, så det er ekstra nemt at tilføje hinanden!
		var list_url: String = "%s/%s?pageSize=25" % [FIRESTORE_BASE_URL, USERS_COLLECTION]
		var res_l: Dictionary = await _request_json(list_url, HTTPClient.METHOD_GET, null, true)
		if bool(res_l.get("ok", false)):
			var docs: Variant = (res_l["data"] as Dictionary).get("documents", [])
			if docs is Array:
				for item in (docs as Array):
					if item is Dictionary:
						var u: Dictionary = _from_firestore_doc(item as Dictionary)
						if not u.is_empty() and String(u.get("uid", "")) != String(save_mgr.profile.get("uid", "")):
							out.append(u)
		return out

	# Hent alle partners_users (typisk familie + venner) og lav fleksibel delstreng-søgning på både navn og e-mail!
	var all_url: String = "%s/%s?pageSize=50" % [FIRESTORE_BASE_URL, USERS_COLLECTION]
	var res: Dictionary = await _request_json(all_url, HTTPClient.METHOD_GET, null, true)
	if bool(res.get("ok", false)):
		var docs2: Variant = (res["data"] as Dictionary).get("documents", [])
		if docs2 is Array:
			var my_uid: String = String(save_mgr.profile.get("uid", "")) if save_mgr != null else ""
			for item2 in (docs2 as Array):
				if item2 is Dictionary:
					var u2: Dictionary = _from_firestore_doc(item2 as Dictionary)
					var uid2: String = String(u2.get("uid", ""))
					if uid2.is_empty() or uid2 == my_uid:
						continue
					var un_l: String = String(u2.get("username_lower", ""))
					var em_l: String = String(u2.get("email_lower", ""))
					if un_l.contains(q) or em_l.contains(q):
						out.append(u2)
	return out


func add_friend(friend_uid: String) -> bool:
	if save_mgr == null or not save_mgr.is_logged_in():
		return false
	var clean_f: String = friend_uid.strip_edges()
	if clean_f.is_empty() or clean_f == String(save_mgr.profile.get("uid", "")):
		return false
	var cur_friends: Array = save_mgr.profile.get("friends", [])
	if not cur_friends.has(clean_f):
		cur_friends.append(clean_f)
		save_mgr.profile["friends"] = cur_friends
		save_mgr.save_all()
		await push_own_profile()
	await refresh_friends_list()
	return true


func remove_friend(friend_uid: String) -> void:
	if save_mgr == null:
		return
	var cur_friends: Array = save_mgr.profile.get("friends", [])
	cur_friends.erase(friend_uid)
	save_mgr.profile["friends"] = cur_friends
	save_mgr.save_all()
	if save_mgr.is_logged_in():
		await push_own_profile()
	await refresh_friends_list()


func refresh_friends_list() -> Array[Dictionary]:
	cached_friends.clear()
	if save_mgr == null or not save_mgr.is_logged_in():
		friends_profiles_updated.emit(cached_friends)
		return cached_friends

	var friend_uids: Array = save_mgr.profile.get("friends", [])
	for f_uid_v in friend_uids:
		var f_uid: String = String(f_uid_v).strip_edges()
		if not f_uid.is_empty():
			var f_doc: Dictionary = await get_user_by_uid(f_uid)
			if not f_doc.is_empty():
				cached_friends.append(f_doc)

	friends_profiles_updated.emit(cached_friends)
	return cached_friends


# ---------------------------------------------------------------------------
# Online Partners-kampe i `partners_matches` (Opret, Rumkode, Træk & Kortbytte)
# ---------------------------------------------------------------------------

## Opretter en ny online-kamp i Firestore med et 4-cifret rumnummer + deltagerliste.
func create_online_match(
	engine: RulesEngine,
	seats_meta: Array[Dictionary],
	time_control: String = "LIVE"
) -> Dictionary:
	if save_mgr == null or not save_mgr.is_logged_in():
		return {"ok": false, "error": "Du skal være logget ind for at starte et online-spil."}

	var my_uid: String = String(save_mgr.profile.get("uid", ""))
	var room_code: String = "%04d" % (1000 + (randi() % 9000))
	var match_id: String = "pm_%d_%s" % [int(Time.get_unix_time_from_system()), room_code]
	engine.game_id = match_id

	var part_uids: Array[String] = []
	for sm in seats_meta:
		var suid: String = String(sm.get("uid", "")).strip_edges()
		if not suid.is_empty() and not part_uids.has(suid):
			part_uids.append(suid)
	if not part_uids.has(my_uid):
		part_uids.append(my_uid)

	var ex_map: Dictionary = {
		"seat_0": engine.exchange_selected_card_id[0],
		"seat_1": engine.exchange_selected_card_id[1],
		"seat_2": engine.exchange_selected_card_id[2],
		"seat_3": engine.exchange_selected_card_id[3],
	}
	var open_cnt: int = count_open_seats(seats_meta)

	var doc_payload: Dictionary = {
		"match_id": match_id,
		"room_code": room_code,
		"game_title": engine.game_title,
		"host_uid": my_uid,
		"host_name": String(save_mgr.profile.get("name", "Spiller")),
		"has_open_seats": (open_cnt > 0),
		"open_seats_count": open_cnt,
		"time_control": time_control,
		"status": "active",
		"version": 1,
		"phase": int(engine.phase),
		"round_number": engine.round_number,
		"current_player": engine.current_player,
		"winning_team": engine.winning_team,
		"participant_uids": part_uids,
		"seats_json": JSON.stringify(seats_meta),
		"exchange_choices": ex_map,
		"engine_json": JSON.stringify(engine.to_dict()),
		"last_actor_uid": my_uid,
		"turn_started_at": int(Time.get_unix_time_from_system()),
		"updated_at": int(Time.get_unix_time_from_system()),
	}

	var url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, MATCHES_COLLECTION, match_id.uri_encode()]
	var res: Dictionary = await _request_json(
		url,
		HTTPClient.METHOD_PATCH,
		{"fields": _to_firestore_fields(doc_payload)},
		true
	)
	if not bool(res.get("ok", false)):
		return res
	return {"ok": true, "match_id": match_id, "room_code": room_code, "doc": doc_payload}


func fetch_match(match_id: String) -> Dictionary:
	if match_id.strip_edges().is_empty():
		return {}
	var url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, MATCHES_COLLECTION, match_id.strip_edges().uri_encode()]
	var res: Dictionary = await _request_json(url, HTTPClient.METHOD_GET, null, true)
	if not bool(res.get("ok", false)):
		return {}
	return _from_firestore_doc(res["data"] as Dictionary)


## Join et åbent online-spil direkte ved tryk på spillet på Spil-siden!
func join_match_by_id(match_id: String) -> Dictionary:
	if save_mgr == null or not save_mgr.is_logged_in():
		return {"ok": false, "error": "Log ind først for at deltage i et online-spil."}
	var mdoc: Dictionary = await fetch_match(match_id)
	if mdoc.is_empty():
		return {"ok": false, "error": "Spillet findes ikke længere."}
	return await _claim_seat_in_match_doc(mdoc)


## Join et online-spil via 4-cifret rumkode (overtager første åbne online-gæsteplads eller matchende uid).
func join_match_by_code(room_code: String) -> Dictionary:
	if save_mgr == null or not save_mgr.is_logged_in():
		return {"ok": false, "error": "Log ind først for at deltage i et online-spil."}

	var clean_code: String = room_code.strip_edges()
	var found: Array[Dictionary] = await _run_simple_equality_query(MATCHES_COLLECTION, "room_code", clean_code, 5)
	if found.is_empty():
		return {"ok": false, "error": "Fandt intet aktivt spil med rumkode '%s'." % clean_code}

	return await _claim_seat_in_match_doc(found[0])


func _claim_seat_in_match_doc(mdoc: Dictionary) -> Dictionary:
	var my_uid: String = String(save_mgr.profile.get("uid", ""))
	var seats_arr: Array = parse_seats_json(String(mdoc.get("seats_json", "[]")))
	var claimed_seat: int = -1

	# 1) Tjek om vi allerede sidder ved bordet
	for i in range(seats_arr.size()):
		var sd: Dictionary = seats_arr[i] as Dictionary
		if String(sd.get("uid", "")) == my_uid:
			claimed_seat = i
			break

	# 2) Ellers overtag en åben online-plads (prioritér Sæde 2 = værtens makker først, derefter Sæde 3 og 1!)
	if claimed_seat == -1:
		var seat_priority: Array[int] = [2, 3, 1, 0]
		for p_idx in seat_priority:
			if p_idx >= seats_arr.size():
				continue
			var sd2: Dictionary = seats_arr[p_idx] as Dictionary
			var stype: String = String(sd2.get("seat_mode", ""))
			if stype == "open_online" or (stype == "online_friend" and String(sd2.get("uid", "")).is_empty()):
				sd2["uid"] = my_uid
				sd2["name"] = String(save_mgr.profile.get("name", "Spiller"))
				sd2["avatar_id"] = String(save_mgr.profile.get("avatar_id", "default"))
				sd2["avatar_b64"] = String(save_mgr.profile.get("avatar_b64", ""))
				sd2["level"] = int(save_mgr.profile.get("level", 1))
				sd2["seat_mode"] = "online_friend"
				seats_arr[p_idx] = sd2
				claimed_seat = p_idx
				break

	if claimed_seat == -1:
		return {"ok": false, "error": "Alle pladser i spillet er allerede optaget."}

	# Opdater også spillernavnet i engine_json, så navnet vises på spillepladen hos alle!
	var eng := RulesEngine.new()
	var raw_eng: Variant = JSON.parse_string(String(mdoc.get("engine_json", "{}")))
	if raw_eng is Dictionary:
		eng.load_from_dict(raw_eng as Dictionary)
		eng.player_names[claimed_seat] = String(save_mgr.profile.get("name", "Spiller"))
		eng.player_controllers[claimed_seat] = GameTypes.PlayerController.HUMAN
		mdoc["engine_json"] = JSON.stringify(eng.to_dict())

	var p_uids: Array = mdoc.get("participant_uids", [])
	if not p_uids.has(my_uid):
		p_uids.append(my_uid)

	var rem_open: int = count_open_seats(seats_arr)
	mdoc["has_open_seats"] = (rem_open > 0)
	mdoc["open_seats_count"] = rem_open
	mdoc["participant_uids"] = p_uids
	mdoc["seats_json"] = JSON.stringify(seats_arr)
	mdoc["version"] = int(mdoc.get("version", 1)) + 1
	mdoc["turn_started_at"] = int(Time.get_unix_time_from_system())
	mdoc["updated_at"] = int(Time.get_unix_time_from_system())

	var match_id: String = String(mdoc.get("match_id", ""))
	var url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, MATCHES_COLLECTION, match_id.uri_encode()]
	var res: Dictionary = await _request_json(
		url,
		HTTPClient.METHOD_PATCH,
		{"fields": _to_firestore_fields(mdoc)},
		true
	)
	if not bool(res.get("ok", false)):
		return res
	await refresh_my_online_matches()
	return {"ok": true, "match_doc": mdoc, "seat": claimed_seat}


## Giver værten mulighed for at udfylde resterende åbne '+'-pladser med AI-robotter og starte straks!
func fill_open_seats_with_bots(match_id: String) -> Dictionary:
	var mdoc: Dictionary = await fetch_match(match_id)
	if mdoc.is_empty():
		return {"ok": false, "error": "Kunne ikke hente kampen."}

	var seats_arr: Array = parse_seats_json(String(mdoc.get("seats_json", "[]")))
	var eng := RulesEngine.new()
	var raw_eng: Variant = JSON.parse_string(String(mdoc.get("engine_json", "{}")))
	if not (raw_eng is Dictionary):
		return {"ok": false, "error": "Ugyldig kampdata."}
	eng.load_from_dict(raw_eng as Dictionary)

	var ex_map: Dictionary = {}
	if mdoc.has("exchange_choices") and mdoc["exchange_choices"] is Dictionary:
		ex_map = (mdoc["exchange_choices"] as Dictionary).duplicate()
		for s0 in range(GameTypes.PLAYER_COUNT):
			var c0: int = int(ex_map.get("seat_%d" % s0, -1))
			if c0 != -1:
				eng.exchange_selected_card_id[s0] = c0

	var fallback_personas: Array[GameTypes.BotPersona] = [
		GameTypes.BotPersona.MRS_WISE,
		GameTypes.BotPersona.MISS_PEASY,
		GameTypes.BotPersona.MRS_WISE,
		GameTypes.BotPersona.MR_AVERAGE,
	]

	for s in range(seats_arr.size()):
		var sd: Dictionary = seats_arr[s] as Dictionary
		var stype: String = String(sd.get("seat_mode", ""))
		if stype == "open_online" or (stype == "online_friend" and String(sd.get("uid", "")).is_empty()):
			var per: GameTypes.BotPersona = fallback_personas[s % fallback_personas.size()]
			var bname: String = GameTypes.persona_name(per)
			sd["seat_mode"] = "bot"
			sd["uid"] = ""
			sd["name"] = bname
			sd["persona"] = int(per)
			sd["avatar_id"] = "default"
			sd["avatar_b64"] = ""
			seats_arr[s] = sd
			eng.player_names[s] = bname
			eng.player_controllers[s] = GameTypes.PlayerController.BOT
			eng.player_personas[s] = per
			if eng.phase == GameTypes.Phase.EXCHANGE_PHASE and not eng.has_player_locked_exchange(s):
				var bc: CardData = BotAI.choose_exchange_card(eng.board, s, eng.get_hand(s), per)
				if bc != null:
					eng.submit_exchange_card(s, bc.id)
					ex_map["seat_%d" % s] = bc.id

	# Hvis alle 4 sæder nu har valgt kort, udfør selve kortbyttet automatisk!
	if eng.phase == GameTypes.Phase.EXCHANGE_PHASE:
		var all_locked: bool = true
		for s2 in range(GameTypes.PLAYER_COUNT):
			if int(ex_map.get("seat_%d" % s2, -1)) == -1:
				all_locked = false
				break
		if all_locked:
			eng.exchange_selected_card_id = [-1, -1, -1, -1]
			for s3 in range(GameTypes.PLAYER_COUNT):
				eng.submit_exchange_card(s3, int(ex_map.get("seat_%d" % s3, -1)))

	mdoc["has_open_seats"] = false
	mdoc["open_seats_count"] = 0
	mdoc["seats_json"] = JSON.stringify(seats_arr)
	mdoc["exchange_choices"] = ex_map
	mdoc["phase"] = int(eng.phase)
	mdoc["current_player"] = eng.current_player
	mdoc["engine_json"] = JSON.stringify(eng.to_dict())
	mdoc["version"] = int(mdoc.get("version", 1)) + 1
	mdoc["turn_started_at"] = int(Time.get_unix_time_from_system())
	mdoc["updated_at"] = int(Time.get_unix_time_from_system())

	var url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, MATCHES_COLLECTION, match_id.uri_encode()]
	var res: Dictionary = await _request_json(
		url,
		HTTPClient.METHOD_PATCH,
		{"fields": _to_firestore_fields(mdoc)},
		true
	)
	if not bool(res.get("ok", false)):
		return res
	await refresh_my_online_matches()
	return {"ok": true, "match_doc": mdoc}


## Konfliktfri indsendelse af bytte-kort for ét specifikt sæde (updateMask på netop seat_X!),
## efterfulgt af automatisk gennemførelse af kortbyttet hvis alle 4 sæder nu har valgt!
func submit_online_exchange_choice(match_id: String, seat_idx: int, card_id: int) -> Dictionary:
	var field_path: String = "exchange_choices.seat_%d" % seat_idx
	var url: String = "%s/%s/%s?updateMask.fieldPaths=%s&updateMask.fieldPaths=updated_at" % [
		FIRESTORE_BASE_URL,
		MATCHES_COLLECTION,
		match_id.uri_encode(),
		field_path,
	]
	var patch_fields: Dictionary = {
		"exchange_choices": {"seat_%d" % seat_idx: card_id},
		"updated_at": int(Time.get_unix_time_from_system()),
	}
	var res: Dictionary = await _request_json(
		url,
		HTTPClient.METHOD_PATCH,
		{"fields": _to_firestore_fields(patch_fields)},
		true
	)
	if not bool(res.get("ok", false)):
		return res

	# Hent det friske dokument for at se om alle 4 spillere nu har låst deres bytte-kort!
	var fresh_doc: Dictionary = await fetch_match(match_id)
	if fresh_doc.is_empty():
		return {"ok": false, "error": "Kunne ikke genlæse online-kampen."}

	var ex_choices: Dictionary = fresh_doc.get("exchange_choices", {}) as Dictionary
	var raw_eng: Variant = JSON.parse_string(String(fresh_doc.get("engine_json", "{}")))
	if not (raw_eng is Dictionary):
		return {"ok": true, "match_doc": fresh_doc}

	var eng := RulesEngine.new()
	eng.load_from_dict(raw_eng as Dictionary)
	if eng.phase != GameTypes.Phase.EXCHANGE_PHASE:
		return {"ok": true, "match_doc": fresh_doc}

	var all_four_ready: bool = true
	for s in range(GameTypes.PLAYER_COUNT):
		var cid: int = int(ex_choices.get("seat_%d" % s, -1))
		if cid == -1 and eng.player_controllers[s] == GameTypes.PlayerController.BOT:
			var bc: CardData = BotAI.choose_exchange_card(eng.board, s, eng.get_hand(s), eng.player_personas[s])
			if bc != null:
				cid = bc.id
				ex_choices["seat_%d" % s] = cid
		if cid == -1:
			all_four_ready = false

	if all_four_ready:
		# Udfør selve kortbyttet i en frisk kopi af motoren og gem ny tilstand (PLAYER_TURN)!
		for s2 in range(GameTypes.PLAYER_COUNT):
			if not eng.has_player_locked_exchange(s2):
				eng.submit_exchange_card(s2, int(ex_choices.get("seat_%d" % s2, -1)))
		var pushed: Dictionary = await push_match_engine_state(match_id, eng, int(fresh_doc.get("version", 1)) + 1)
		if bool(pushed.get("ok", false)):
			return {"ok": true, "match_doc": pushed.get("match_doc", fresh_doc)}

	return {"ok": true, "match_doc": fresh_doc}


func push_match_engine_state(match_id: String, engine: RulesEngine, next_version: int) -> Dictionary:
	var my_uid: String = String(save_mgr.profile.get("uid", "")) if save_mgr != null else ""
	var ex_map: Dictionary = {
		"seat_0": engine.exchange_selected_card_id[0],
		"seat_1": engine.exchange_selected_card_id[1],
		"seat_2": engine.exchange_selected_card_id[2],
		"seat_3": engine.exchange_selected_card_id[3],
	}
	var status_str: String = "finished" if engine.phase == GameTypes.Phase.GAME_OVER else "active"
	var fields_update: Dictionary = {
		"status": status_str,
		"version": next_version,
		"phase": int(engine.phase),
		"round_number": engine.round_number,
		"current_player": engine.current_player,
		"winning_team": engine.winning_team,
		"exchange_choices": ex_map,
		"engine_json": JSON.stringify(engine.to_dict()),
		"last_actor_uid": my_uid,
		"turn_started_at": int(Time.get_unix_time_from_system()),
		"updated_at": int(Time.get_unix_time_from_system()),
	}

	var masks := PackedStringArray([
		"updateMask.fieldPaths=status",
		"updateMask.fieldPaths=version",
		"updateMask.fieldPaths=phase",
		"updateMask.fieldPaths=round_number",
		"updateMask.fieldPaths=current_player",
		"updateMask.fieldPaths=winning_team",
		"updateMask.fieldPaths=exchange_choices",
		"updateMask.fieldPaths=engine_json",
		"updateMask.fieldPaths=last_actor_uid",
		"updateMask.fieldPaths=turn_started_at",
		"updateMask.fieldPaths=updated_at",
	])
	var url: String = "%s/%s/%s?%s" % [
		FIRESTORE_BASE_URL,
		MATCHES_COLLECTION,
		match_id.uri_encode(),
		"&".join(masks),
	]
	var res: Dictionary = await _request_json(
		url,
		HTTPClient.METHOD_PATCH,
		{"fields": _to_firestore_fields(fields_update)},
		true
	)
	if not bool(res.get("ok", false)):
		return res
	var decoded: Dictionary = _from_firestore_doc(res["data"] as Dictionary)
	return {"ok": true, "match_doc": decoded}


## Sender en hurtig-chat / emoji-reaktion til spillebordet (updateMask kun på `last_chat`, nul konflikt med træk!)
func send_match_reaction(match_id: String, seat_idx: int, reaction_text: String) -> bool:
	if match_id.strip_edges().is_empty() or reaction_text.strip_edges().is_empty():
		return false
	var chat_id: String = "%d_%d_%d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_msec(), seat_idx]
	var url: String = "%s/%s/%s?updateMask.fieldPaths=last_chat" % [
		FIRESTORE_BASE_URL,
		MATCHES_COLLECTION,
		match_id.strip_edges().uri_encode(),
	]
	var payload: Dictionary = {
		"last_chat": {
			"id": chat_id,
			"seat": seat_idx,
			"text": reaction_text.strip_edges(),
		}
	}
	var res: Dictionary = await _request_json(url, HTTPClient.METHOD_PATCH, {"fields": _to_firestore_fields(payload)}, true)
	return bool(res.get("ok", false))


## Gør det muligt for en medspiller (gæst) at forlade et online-spil, så en AI-robot straks overtager pladsen!
func leave_online_match_to_bot(match_id: String) -> Dictionary:
	if match_id.strip_edges().is_empty() or save_mgr == null or not save_mgr.is_logged_in():
		return {"ok": false, "error": "Ikke logget ind."}
	var my_uid: String = String(save_mgr.profile.get("uid", "")).strip_edges()
	var mdoc: Dictionary = await fetch_match(match_id)
	if mdoc.is_empty():
		return {"ok": false, "error": "Kunne ikke finde kampen."}

	var seats_arr: Array = parse_seats_json(String(mdoc.get("seats_json", "[]")))
	var eng := RulesEngine.new()
	var raw_eng: Variant = JSON.parse_string(String(mdoc.get("engine_json", "{}")))
	if not (raw_eng is Dictionary):
		return {"ok": false, "error": "Ugyldig kampdata."}
	eng.load_from_dict(raw_eng as Dictionary)

	var ex_map: Dictionary = {}
	if mdoc.has("exchange_choices") and mdoc["exchange_choices"] is Dictionary:
		ex_map = (mdoc["exchange_choices"] as Dictionary).duplicate()
		for s0 in range(GameTypes.PLAYER_COUNT):
			var c0: int = int(ex_map.get("seat_%d" % s0, -1))
			if c0 != -1:
				eng.exchange_selected_card_id[s0] = c0

	var fallback_personas: Array[GameTypes.BotPersona] = [
		GameTypes.BotPersona.MRS_WISE,
		GameTypes.BotPersona.MISS_PEASY,
		GameTypes.BotPersona.MRS_WISE,
		GameTypes.BotPersona.MR_AVERAGE,
	]

	var left_seat: int = -1
	for s in range(seats_arr.size()):
		var sd: Dictionary = seats_arr[s] as Dictionary
		if String(sd.get("uid", "")).strip_edges() == my_uid:
			left_seat = s
			var per: GameTypes.BotPersona = fallback_personas[s % fallback_personas.size()]
			var bname: String = GameTypes.persona_name(per)
			sd["seat_mode"] = "bot"
			sd["uid"] = ""
			sd["name"] = bname
			sd["persona"] = int(per)
			sd["avatar_id"] = "default"
			sd["avatar_b64"] = ""
			seats_arr[s] = sd
			eng.player_names[s] = bname
			eng.player_controllers[s] = GameTypes.PlayerController.BOT
			eng.player_personas[s] = per
			if eng.phase == GameTypes.Phase.EXCHANGE_PHASE and not eng.has_player_locked_exchange(s):
				var bc: CardData = BotAI.choose_exchange_card(eng.board, s, eng.get_hand(s), per)
				if bc != null:
					eng.submit_exchange_card(s, bc.id)
					ex_map["seat_%d" % s] = bc.id

	if left_seat == -1:
		return {"ok": false, "error": "Du sidder ikke i denne kamp."}

	# Hvis alle 4 sæder nu har valgt bytte-kort, udfør kortbyttet med det samme!
	if eng.phase == GameTypes.Phase.EXCHANGE_PHASE:
		var all_locked: bool = true
		for s2 in range(GameTypes.PLAYER_COUNT):
			if int(ex_map.get("seat_%d" % s2, -1)) == -1:
				all_locked = false
				break
		if all_locked:
			eng.exchange_selected_card_id = [-1, -1, -1, -1]
			for s3 in range(GameTypes.PLAYER_COUNT):
				eng.submit_exchange_card(s3, int(ex_map.get("seat_%d" % s3, -1)))

	var p_uids: Array = []
	for uid_v in (mdoc.get("participant_uids", []) as Array):
		var u_s: String = String(uid_v).strip_edges()
		if not u_s.is_empty() and u_s != my_uid:
			p_uids.append(u_s)

	# Hvis der slet ingen mennesker er tilbage i kampen, slet den helt
	if p_uids.is_empty():
		var del_url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, MATCHES_COLLECTION, match_id.strip_edges().uri_encode()]
		await _request_json(del_url, HTTPClient.METHOD_DELETE, null, true)
		await refresh_my_online_matches()
		return {"ok": true}

	mdoc["participant_uids"] = p_uids
	mdoc["seats_json"] = JSON.stringify(seats_arr)
	mdoc["exchange_choices"] = ex_map
	mdoc["phase"] = int(eng.phase)
	mdoc["current_player"] = eng.current_player
	mdoc["engine_json"] = JSON.stringify(eng.to_dict())
	mdoc["version"] = int(mdoc.get("version", 1)) + 1
	mdoc["turn_started_at"] = int(Time.get_unix_time_from_system())
	mdoc["updated_at"] = int(Time.get_unix_time_from_system())

	var url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, MATCHES_COLLECTION, match_id.strip_edges().uri_encode()]
	var res: Dictionary = await _request_json(url, HTTPClient.METHOD_PATCH, {"fields": _to_firestore_fields(mdoc)}, true)
	await refresh_my_online_matches()
	return {"ok": bool(res.get("ok", false)), "match_doc": mdoc}


## Slet en online-kamp — kun tilladt for spilleren, der har oprettet spillet (host_uid)!
func delete_online_match(match_id: String) -> bool:
	if match_id.strip_edges().is_empty() or save_mgr == null or not save_mgr.is_logged_in():
		return false
	var my_uid: String = String(save_mgr.profile.get("uid", "")).strip_edges()
	var mdoc: Dictionary = await fetch_match(match_id)
	if not mdoc.is_empty():
		var host_uid: String = String(mdoc.get("host_uid", "")).strip_edges()
		if host_uid.is_empty():
			var s_arr: Array[Dictionary] = parse_seats_json(String(mdoc.get("seats_json", "[]")))
			if not s_arr.is_empty():
				host_uid = String(s_arr[0].get("uid", "")).strip_edges()
		if not host_uid.is_empty() and host_uid != my_uid:
			return false
	var url: String = "%s/%s/%s" % [FIRESTORE_BASE_URL, MATCHES_COLLECTION, match_id.strip_edges().uri_encode()]
	await _request_json(url, HTTPClient.METHOD_DELETE, null, true)
	await refresh_my_online_matches()
	return true


## Opdaterer brugerens nye avatar/foto og navn i allerede igangværende online-kampe!
func sync_avatar_into_my_active_matches() -> void:
	if save_mgr == null or not save_mgr.is_logged_in():
		return
	var my_uid: String = String(save_mgr.profile.get("uid", "")).strip_edges()
	var my_nm: String = String(save_mgr.profile.get("name", "Spiller")).strip_edges()
	var my_aid: String = String(save_mgr.profile.get("avatar_id", "default"))
	var my_b64: String = String(save_mgr.profile.get("avatar_b64", ""))
	for mdoc in cached_online_matches:
		var mid: String = String(mdoc.get("match_id", ""))
		if mid.is_empty():
			continue
		var seats_arr: Array[Dictionary] = parse_seats_json(String(mdoc.get("seats_json", "[]")))
		var changed: bool = false
		for i in range(seats_arr.size()):
			if String(seats_arr[i].get("uid", "")) == my_uid:
				seats_arr[i]["name"] = my_nm
				seats_arr[i]["avatar_id"] = my_aid
				seats_arr[i]["avatar_b64"] = my_b64
				changed = true
		if changed:
			var patch_url: String = "%s/%s/%s?updateMask.fieldPaths=seats_json&updateMask.fieldPaths=updated_at" % [
				FIRESTORE_BASE_URL,
				MATCHES_COLLECTION,
				mid.uri_encode(),
			]
			var patch_d: Dictionary = {
				"seats_json": JSON.stringify(seats_arr),
				"updated_at": int(Time.get_unix_time_from_system()),
			}
			await _request_json(patch_url, HTTPClient.METHOD_PATCH, {"fields": _to_firestore_fields(patch_d)}, true)
	await refresh_my_online_matches()


func refresh_my_online_matches() -> Array[Dictionary]:
	cached_online_matches.clear()
	cached_open_invitations.clear()
	if save_mgr == null:
		online_matches_updated.emit(cached_online_matches)
		return cached_online_matches

	var is_logged: bool = save_mgr.is_logged_in()
	var my_uid: String = String(save_mgr.profile.get("uid", "")) if is_logged else ""
	var query_url: String = "%s:runQuery" % FIRESTORE_BASE_URL
	var headers := PackedStringArray(["Content-Type: application/json"])
	var tok: String = String(save_mgr.profile.get("id_token", "")) if is_logged else ""
	if not tok.is_empty():
		headers.append("Authorization: Bearer %s" % tok)

	# 1) Hent egne aktive kampe (hvor vi allerede er deltager)
	if is_logged and not my_uid.is_empty():
		var query_body: Dictionary = {
			"structuredQuery": {
				"from": [{"collectionId": MATCHES_COLLECTION}],
				"where": {
					"fieldFilter": {
						"field": {"fieldPath": "participant_uids"},
						"op": "ARRAY_CONTAINS",
						"value": {"stringValue": my_uid},
					}
				},
				"limit": 30,
			}
		}
		var req := HTTPRequest.new()
		req.timeout = 10.0
		add_child(req)
		if req.request(query_url, headers, HTTPClient.METHOD_POST, JSON.stringify(query_body)) == OK:
			var res: Array = await req.request_completed
			if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) >= 200 and int(res[1]) < 300:
				var raw: String = (res[3] as PackedByteArray).get_string_from_utf8()
				var parsed: Variant = JSON.parse_string(raw)
				if parsed is Array:
					for row in (parsed as Array):
						if row is Dictionary and (row as Dictionary).has("document"):
							var doc_d: Dictionary = _from_firestore_doc((row as Dictionary)["document"] as Dictionary)
							if not doc_d.is_empty() and String(doc_d.get("status", "active")) != "finished":
								cached_online_matches.append(doc_d)
		req.queue_free()

	# 2) Hent alle Åbne invitationer (has_open_seats == true), så andre spillere bare kan klikke på dem på Spil-siden!
	var open_body: Dictionary = {
		"structuredQuery": {
			"from": [{"collectionId": MATCHES_COLLECTION}],
			"where": {
				"fieldFilter": {
					"field": {"fieldPath": "has_open_seats"},
					"op": "EQUAL",
					"value": {"booleanValue": true},
				}
			},
			"limit": 30,
		}
	}
	var req_open := HTTPRequest.new()
	req_open.timeout = 10.0
	add_child(req_open)
	if req_open.request(query_url, headers, HTTPClient.METHOD_POST, JSON.stringify(open_body)) == OK:
		var res_o: Array = await req_open.request_completed
		if int(res_o[0]) == HTTPRequest.RESULT_SUCCESS and int(res_o[1]) >= 200 and int(res_o[1]) < 300:
			var raw_o: String = (res_o[3] as PackedByteArray).get_string_from_utf8()
			var parsed_o: Variant = JSON.parse_string(raw_o)
			if parsed_o is Array:
				for row_o in (parsed_o as Array):
					if row_o is Dictionary and (row_o as Dictionary).has("document"):
						var doc_o: Dictionary = _from_firestore_doc((row_o as Dictionary)["document"] as Dictionary)
						if doc_o.is_empty() or String(doc_o.get("status", "active")) == "finished":
							continue
						var p_list: Array = doc_o.get("participant_uids", [])
						if not my_uid.is_empty() and p_list.has(my_uid):
							continue
						var seats_o: Array[Dictionary] = parse_seats_json(String(doc_o.get("seats_json", "[]")))
						if count_open_seats(seats_o) > 0:
							cached_open_invitations.append(doc_o)
	req_open.queue_free()

	cached_online_matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("updated_at", 0)) > int(b.get("updated_at", 0))
	)
	cached_open_invitations.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("updated_at", 0)) > int(b.get("updated_at", 0))
	)
	online_matches_updated.emit(cached_online_matches)
	return cached_online_matches


static func count_open_seats(seats_arr: Array) -> int:
	var cnt: int = 0
	for item in seats_arr:
		if item is Dictionary:
			var sm: Dictionary = item as Dictionary
			var stype: String = String(sm.get("seat_mode", ""))
			if stype == "open_online" or (stype == "online_friend" and String(sm.get("uid", "")).strip_edges().is_empty()):
				cnt += 1
	return cnt


static func parse_seats_json(raw_json: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var p: Variant = JSON.parse_string(raw_json)
	if p is Array:
		for item in (p as Array):
			if item is Dictionary:
				out.append(item as Dictionary)
	return out


# ---------------------------------------------------------------------------
# Firestore strukturerede forespørgsler & JSON <-> Firestore Value konvertering
# ---------------------------------------------------------------------------

func _run_simple_equality_query(
	collection_id: String,
	field_name: String,
	str_val: String,
	max_count: int = 10
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var query_url: String = "%s:runQuery" % FIRESTORE_BASE_URL
	var body: Dictionary = {
		"structuredQuery": {
			"from": [{"collectionId": collection_id}],
			"where": {
				"fieldFilter": {
					"field": {"fieldPath": field_name},
					"op": "EQUAL",
					"value": {"stringValue": str_val},
				}
			},
			"limit": max_count,
		}
	}
	var req := HTTPRequest.new()
	req.timeout = 10.0
	add_child(req)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if save_mgr != null:
		var tok: String = String(save_mgr.profile.get("id_token", ""))
		if not tok.is_empty():
			headers.append("Authorization: Bearer %s" % tok)

	if req.request(query_url, headers, HTTPClient.METHOD_POST, JSON.stringify(body)) == OK:
		var res: Array = await req.request_completed
		if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) >= 200 and int(res[1]) < 300:
			var parsed: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
			if parsed is Array:
				for row in (parsed as Array):
					if row is Dictionary and (row as Dictionary).has("document"):
						var doc_d: Dictionary = _from_firestore_doc((row as Dictionary)["document"] as Dictionary)
						if not doc_d.is_empty():
							out.append(doc_d)
	req.queue_free()
	return out


static func _to_firestore_fields(dict_val: Dictionary) -> Dictionary:
	var fields: Dictionary = {}
	for k in dict_val.keys():
		fields[String(k)] = _to_firestore_value(dict_val[k])
	return fields


static func _to_firestore_value(val: Variant) -> Dictionary:
	match typeof(val):
		TYPE_NIL:
			return {"nullValue": null}
		TYPE_BOOL:
			return {"booleanValue": bool(val)}
		TYPE_INT:
			return {"integerValue": str(int(val))}
		TYPE_FLOAT:
			var f: float = float(val)
			if is_equal_approx(f, roundf(f)):
				return {"integerValue": str(int(roundf(f)))}
			return {"doubleValue": f}
		TYPE_STRING:
			return {"stringValue": String(val)}
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY:
			var vals: Array[Dictionary] = []
			for item in val:
				vals.append(_to_firestore_value(item))
			return {"arrayValue": {"values": vals}}
		TYPE_DICTIONARY:
			return {"mapValue": {"fields": _to_firestore_fields(val as Dictionary)}}
	return {"stringValue": str(val)}


static func _from_firestore_doc(doc_envelope: Dictionary) -> Dictionary:
	if not doc_envelope.has("fields") or not (doc_envelope["fields"] is Dictionary):
		return {}
	var out: Dictionary = _from_firestore_fields(doc_envelope["fields"] as Dictionary)
	if doc_envelope.has("name"):
		var parts: PackedStringArray = String(doc_envelope["name"]).split("/")
		if not parts.is_empty() and not out.has("_doc_id"):
			out["_doc_id"] = parts[parts.size() - 1]
	return out


static func _from_firestore_fields(fields_dict: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k in fields_dict.keys():
		if fields_dict[k] is Dictionary:
			out[String(k)] = _from_firestore_value(fields_dict[k] as Dictionary)
	return out


static func _from_firestore_value(v_dict: Dictionary) -> Variant:
	if v_dict.has("stringValue"):
		return String(v_dict["stringValue"])
	if v_dict.has("integerValue"):
		return int(String(v_dict["integerValue"]))
	if v_dict.has("doubleValue"):
		return float(v_dict["doubleValue"])
	if v_dict.has("booleanValue"):
		return bool(v_dict["booleanValue"])
	if v_dict.has("nullValue"):
		return null
	if v_dict.has("mapValue"):
		var mv: Dictionary = v_dict["mapValue"] as Dictionary
		if mv.has("fields") and mv["fields"] is Dictionary:
			return _from_firestore_fields(mv["fields"] as Dictionary)
		return {}
	if v_dict.has("arrayValue"):
		var av: Dictionary = v_dict["arrayValue"] as Dictionary
		var res_arr: Array = []
		if av.has("values") and av["values"] is Array:
			for item in (av["values"] as Array):
				if item is Dictionary:
					res_arr.append(_from_firestore_value(item as Dictionary))
		return res_arr
	return null


## Indlæser et valgt billede fra PC eller Android-fotogalleri (inkl. content:// URI uden filendelse!),
## beskærer det kvadratisk til 96×96 med rund maske og koder det som kompakt Base64 PNG!
static func encode_image_file_to_avatar_b64(file_path: String) -> String:
	var img: Image = null
	# 1) Prøv først rå bytes via FileAccess (virker også på Android content:// URI'er fra mobilens fotogalleri!)
	var raw_bytes: PackedByteArray = FileAccess.get_file_as_bytes(file_path)
	if raw_bytes.size() >= 4:
		var probe := Image.new()
		var ok_err: Error = ERR_FILE_UNRECOGNIZED
		if raw_bytes[0] == 0xFF and raw_bytes[1] == 0xD8:
			ok_err = probe.load_jpg_from_buffer(raw_bytes)
		elif raw_bytes[0] == 0x89 and raw_bytes[1] == 0x50:
			ok_err = probe.load_png_from_buffer(raw_bytes)
		elif raw_bytes[0] == 0x52 and raw_bytes[1] == 0x49:
			ok_err = probe.load_webp_from_buffer(raw_bytes)
		elif raw_bytes[0] == 0x42 and raw_bytes[1] == 0x4D:
			ok_err = probe.load_bmp_from_buffer(raw_bytes)
		else:
			ok_err = probe.load_svg_from_buffer(raw_bytes)
		if ok_err == OK:
			img = probe

	# 2) Fallback til direkte filindlæsning på PC / res:// / user://
	if img == null or img.is_empty():
		var real_path: String = file_path
		if real_path.begins_with("res://") or real_path.begins_with("user://"):
			real_path = ProjectSettings.globalize_path(real_path)
		img = Image.load_from_file(real_path)

	if img == null or img.is_empty():
		return ""
	img.decompress()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var side: int = mini(w, h)
	if side <= 0:
		return ""
	var crop_rect := Rect2i(int((w - side) / 2), int((h - side) / 2), side, side)
	var square: Image = img.get_region(crop_rect)
	square.resize(96, 96, Image.INTERPOLATE_LANCZOS)
	square.convert(Image.FORMAT_RGBA8)

	# Anvend blød cirkulær alfa-maske, så brugerens eget foto altid tegnes som en perfekt cirkel!
	var center := Vector2(47.5, 47.5)
	var max_r: float = 46.5
	for yy in range(96):
		for xx in range(96):
			var d: float = Vector2(float(xx), float(yy)).distance_to(center)
			if d > max_r:
				square.set_pixel(xx, yy, Color(0, 0, 0, 0))
			elif d > max_r - 1.5:
				var c: Color = square.get_pixel(xx, yy)
				c.a *= clampf((max_r - d) / 1.5, 0.0, 1.0)
				square.set_pixel(xx, yy, c)

	var png_bytes: PackedByteArray = square.save_png_to_buffer()
	return Marshalls.raw_to_base64(png_bytes)
