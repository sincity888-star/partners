class_name LobbyScreen
extends Control
## 1:1 kopi af Splash-skærmen og Hovedmenuen (Lobby) fra Partners-appen:
## - Topbar med ⚙ Indstillinger, 8-skivers PARTNERS-logo og 💬/Regler
## - 3 faner: "Spil" | "Venner" | "Mig"
## - "Spil"-fanen viser både Online Firebase-kampe og Offline-kampe (opdelt i "Det er din tur" og "Venter på medspillere") + Deltag via rumkode!
## - "Venner"-fanen viser taleboblen + den krølhårede guide + "FIND NYE VENNER" (jf. Billede 6) samt online vennesøgning i Firebase!
## - "Mig"-fanen matcher Billede 2 100%: stor rund avatar/foto, person+blyant ✎ redigeringsikon oppe th.,
##   Level/XP, gule tal ud for "Vundne spil" & "Spil i alt", rund ?-knap samt rød "LOG UD" / grøn "LOG IND"!

signal open_settings_requested()
signal open_rules_requested()
signal open_new_game_requested()
signal open_auth_modal_requested()
signal open_edit_profile_requested()
signal logout_requested()
signal resume_saved_game_requested(game_dict: Dictionary)
signal delete_saved_game_requested(game_id: String)
signal open_online_match_requested(match_doc: Dictionary)
signal join_open_match_requested(match_doc: Dictionary)
signal delete_online_match_requested(match_id: String)
signal leave_online_match_requested(match_id: String)
signal join_room_code_requested(room_code: String)
signal profile_name_changed(new_name: String)
signal splash_finished()

var save_mgr_ref: SaveManager = null
var firebase_ref: FirebaseService = null

var _active_tab: int = 0
var _tab_buttons: Array[Button] = []
var _tab_underlines: Array[ColorRect] = []
var _tab_pages: Array[Control] = []

## "Spil"-fane UI
var _room_code_bar: HBoxContainer = null
var _room_code_edit: LineEdit = null
var _room_status_lbl: Label = null
var _open_invites_hdr: HBoxContainer = null
var _open_invites_badge: Label = null
var _open_invites_flow: HFlowContainer = null
var _your_turn_hdr: HBoxContainer = null
var _turn_count_badge: Label = null
var _games_flow: HFlowContainer = null
var _waiting_hdr: HBoxContainer = null
var _waiting_count_badge: Label = null
var _waiting_flow: HFlowContainer = null

## "Venner"-fane UI
var _venner_empty_view: VBoxContainer = null
var _venner_search_view: VBoxContainer = null
var _venner_search_edit: LineEdit = null
var _venner_results_vbox: VBoxContainer = null
var _venner_search_mode: bool = false

## "Mig"-fane UI (1:1 med Billede 2!)
var _big_avatar_ctrl: Control = null
var _profile_name_lbl: Label = null
var _profile_lvl_lbl: Label = null
var _profile_xp_lbl: Label = null
var _won_val_lbl: Label = null
var _played_val_lbl: Label = null
var _auth_bottom_btn: Button = null

var _splash_overlay: Control = null
var _leave_confirm_overlay: ColorRect = null
var _pending_leave_match_id: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_lobby_ui()
	_build_leave_confirm_dialog()
	_build_splash_overlay()


func _draw() -> void:
	ThemePalette.draw_royal_backdrop(self, Rect2(Vector2.ZERO, size))


func bind_services(p_save_mgr: SaveManager, p_firebase: FirebaseService) -> void:
	save_mgr_ref = p_save_mgr
	firebase_ref = p_firebase
	if firebase_ref != null:
		if not firebase_ref.online_matches_updated.is_connected(_on_online_matches_updated):
			firebase_ref.online_matches_updated.connect(_on_online_matches_updated)
		if not firebase_ref.friends_profiles_updated.is_connected(_on_friends_updated):
			firebase_ref.friends_profiles_updated.connect(_on_friends_updated)


func set_room_status_message(msg: String) -> void:
	if _room_status_lbl != null:
		_room_status_lbl.text = msg


func refresh_from_save(save_mgr: SaveManager) -> void:
	save_mgr_ref = save_mgr
	_refresh_spil_page()
	_refresh_venner_page()
	_refresh_mig_page()


func _on_online_matches_updated(_m: Array[Dictionary]) -> void:
	_refresh_spil_page()


func _on_friends_updated(_f: Array[Dictionary]) -> void:
	_refresh_venner_page()


func _build_lobby_ui() -> void:
	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 0)
	add_child(root_vbox)

	# 1. Topbar (mørkeblå bjælke med ⚙, PARTNERS-logo og 💬)
	var top_bar := PanelContainer.new()
	top_bar.custom_minimum_size = Vector2(0, 68)
	var top_sb := StyleBoxFlat.new()
	top_sb.bg_color = ThemePalette.TOPBAR_NAVY
	top_sb.border_color = Color(0, 0, 0, 0.35)
	top_sb.border_width_bottom = 2
	top_bar.add_theme_stylebox_override("panel", top_sb)
	root_vbox.add_child(top_bar)

	var top_m := MarginContainer.new()
	top_m.add_theme_constant_override("margin_left", 14)
	top_m.add_theme_constant_override("margin_right", 14)
	top_bar.add_child(top_m)

	var top_row := HBoxContainer.new()
	top_m.add_child(top_row)

	var gear_btn := Button.new()
	gear_btn.custom_minimum_size = Vector2(44, 44)
	gear_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemePalette.style_circle_icon_button(gear_btn, ThemePalette.CYAN_LINE, Color("#66CEFF"), 22)
	ThemePalette.set_button_vector_icon(gear_btn, "gear", Color.WHITE, 0.36, ThemePalette.CYAN_LINE)
	gear_btn.pressed.connect(func() -> void: open_settings_requested.emit())
	top_row.add_child(gear_btn)

	var logo_ctrl := Control.new()
	logo_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo_ctrl.custom_minimum_size = Vector2(200, 56)
	logo_ctrl.draw.connect(func() -> void:
		var r: float = clampf(logo_ctrl.size.x / 17.5, 11.0, 17.0)
		ThemePalette.draw_partners_logo(logo_ctrl, logo_ctrl.size * 0.5, r, false)
	)
	top_row.add_child(logo_ctrl)

	var help_btn := Button.new()
	help_btn.custom_minimum_size = Vector2(44, 44)
	help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemePalette.style_circle_icon_button(help_btn, ThemePalette.CYAN_LINE, Color("#66CEFF"), 22)
	ThemePalette.set_button_vector_icon(help_btn, "chat", Color.WHITE, 0.36, ThemePalette.CYAN_LINE)
	help_btn.pressed.connect(func() -> void: open_rules_requested.emit())
	top_row.add_child(help_btn)

	# 2. Fanerække: Spil | Venner | Mig
	var tabs_margin := MarginContainer.new()
	tabs_margin.add_theme_constant_override("margin_left", 22)
	tabs_margin.add_theme_constant_override("margin_right", 22)
	tabs_margin.add_theme_constant_override("margin_top", 16)
	root_vbox.add_child(tabs_margin)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 0)
	tabs_margin.add_child(tabs_row)

	var tab_names: Array[String] = ["Spil", "Venner", "Mig"]
	for i in range(3):
		var captured_i: int = i
		var col_vb := VBoxContainer.new()
		col_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_vb.add_theme_constant_override("separation", 6)
		tabs_row.add_child(col_vb)

		var b := Button.new()
		b.text = tab_names[i]
		b.flat = true
		b.custom_minimum_size = Vector2(0, 38)
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(func() -> void: _switch_tab(captured_i))
		col_vb.add_child(b)
		_tab_buttons.append(b)

		var uline := ColorRect.new()
		uline.custom_minimum_size = Vector2(0, 3)
		col_vb.add_child(uline)
		_tab_underlines.append(uline)

	# 3. Indholdsområde for de 3 faner
	var pages_holder := MarginContainer.new()
	pages_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages_holder.add_theme_constant_override("margin_left", 20)
	pages_holder.add_theme_constant_override("margin_right", 20)
	pages_holder.add_theme_constant_override("margin_top", 16)
	pages_holder.add_theme_constant_override("margin_bottom", 18)
	root_vbox.add_child(pages_holder)

	var page_spil: Control = _build_spil_page()
	var page_venner: Control = _build_venner_page()
	var page_mig: Control = _build_mig_page()
	pages_holder.add_child(page_spil)
	pages_holder.add_child(page_venner)
	pages_holder.add_child(page_mig)
	_tab_pages = [page_spil, page_venner, page_mig]

	_switch_tab(0)


# ---------------------------------------------------------------------------
# Fane 0: "Spil" (Online-kampe + Offline-kampe + Rumkode-deltagelse)
# ---------------------------------------------------------------------------

func _build_spil_page() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)

	# Hurtig "Deltag med rumkode" + opdater-knap når man er logget ind
	_room_code_bar = HBoxContainer.new()
	_room_code_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_room_code_bar.add_theme_constant_override("separation", 8)
	vb.add_child(_room_code_bar)

	_room_code_edit = LineEdit.new()
	_room_code_edit.placeholder_text = "Rumkode (f.eks. 4821)"
	_room_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_code_edit.custom_minimum_size = Vector2(0, 38)
	_room_code_edit.max_length = 8
	var r_sb := StyleBoxFlat.new()
	r_sb.bg_color = Color("#032248")
	r_sb.border_color = ThemePalette.CYAN_LINE
	r_sb.set_border_width_all(1)
	r_sb.set_corner_radius_all(6)
	r_sb.content_margin_left = 12
	r_sb.content_margin_right = 12
	_room_code_edit.add_theme_stylebox_override("normal", r_sb)
	_room_code_edit.add_theme_color_override("font_color", Color.WHITE)
	_room_code_edit.add_theme_color_override("font_placeholder_color", Color("#8AB4D8"))
	_room_code_bar.add_child(_room_code_edit)

	var join_btn := Button.new()
	join_btn.text = "Deltag"
	join_btn.custom_minimum_size = Vector2(84, 38)
	join_btn.add_theme_font_size_override("font_size", 14)
	ThemePalette.style_outline_button(join_btn, ThemePalette.CYAN_GLOW, Color("#05336B"))
	join_btn.pressed.connect(func() -> void:
		var code: String = _room_code_edit.text.strip_edges()
		if not code.is_empty():
			_room_code_edit.text = ""
			join_room_code_requested.emit(code)
	)
	_room_code_bar.add_child(join_btn)

	var sync_btn := Button.new()
	sync_btn.custom_minimum_size = Vector2(38, 38)
	ThemePalette.style_circle_icon_button(sync_btn, Color("#042B5C"), ThemePalette.CYAN_LINE, 19)
	ThemePalette.set_button_vector_icon(sync_btn, "refresh", ThemePalette.CYAN_GLOW, 0.35)
	sync_btn.pressed.connect(func() -> void:
		if firebase_ref != null and save_mgr_ref != null and save_mgr_ref.is_logged_in():
			_room_status_lbl.text = "Opdaterer online-spil..."
			await firebase_ref.refresh_my_online_matches()
			_room_status_lbl.text = ""
	)
	_room_code_bar.add_child(sync_btn)

	_room_status_lbl = Label.new()
	_room_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_status_lbl.add_theme_font_size_override("font_size", 13)
	_room_status_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	vb.add_child(_room_status_lbl)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)

	var scroll_vb := VBoxContainer.new()
	scroll_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_vb.add_theme_constant_override("separation", 14)
	sc.add_child(scroll_vb)

	# Sektion 0: Åbne invitationer (spil oprettet af andre — tryk direkte på kortet for at hoppe ind!)
	_open_invites_hdr = HBoxContainer.new()
	_open_invites_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	_open_invites_hdr.add_theme_constant_override("separation", 10)
	_open_invites_hdr.visible = false
	scroll_vb.add_child(_open_invites_hdr)

	var open_lbl := Label.new()
	open_lbl.text = "Åbne invitationer"
	open_lbl.add_theme_font_size_override("font_size", 18)
	open_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	_open_invites_hdr.add_child(open_lbl)

	var o_badge_panel := PanelContainer.new()
	o_badge_panel.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(Color("#032248"), ThemePalette.CYAN_GLOW, 5, 1, 0)
	)
	_open_invites_hdr.add_child(o_badge_panel)

	_open_invites_badge = Label.new()
	_open_invites_badge.text = " 0 "
	_open_invites_badge.add_theme_font_size_override("font_size", 15)
	_open_invites_badge.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	o_badge_panel.add_child(_open_invites_badge)

	_open_invites_flow = HFlowContainer.new()
	_open_invites_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_open_invites_flow.add_theme_constant_override("h_separation", 16)
	_open_invites_flow.add_theme_constant_override("v_separation", 16)
	_open_invites_flow.visible = false
	scroll_vb.add_child(_open_invites_flow)

	# Sektion 1: Det er din tur
	_your_turn_hdr = HBoxContainer.new()
	_your_turn_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	_your_turn_hdr.add_theme_constant_override("separation", 10)
	scroll_vb.add_child(_your_turn_hdr)

	var turn_lbl := Label.new()
	turn_lbl.text = "Det er din tur"
	turn_lbl.add_theme_font_size_override("font_size", 18)
	turn_lbl.add_theme_color_override("font_color", Color.WHITE)
	_your_turn_hdr.add_child(turn_lbl)

	var badge_panel := PanelContainer.new()
	badge_panel.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(Color("#032248"), Color("#0B4B88"), 5, 1, 0)
	)
	_your_turn_hdr.add_child(badge_panel)

	_turn_count_badge = Label.new()
	_turn_count_badge.text = " 1 "
	_turn_count_badge.add_theme_font_size_override("font_size", 16)
	_turn_count_badge.add_theme_color_override("font_color", ThemePalette.CYAN_GLOW)
	badge_panel.add_child(_turn_count_badge)

	_games_flow = HFlowContainer.new()
	_games_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_games_flow.add_theme_constant_override("h_separation", 16)
	_games_flow.add_theme_constant_override("v_separation", 16)
	scroll_vb.add_child(_games_flow)

	# Sektion 2: Venter på medspillere (kun synlig når der er online-kampe hvor vi venter!)
	_waiting_hdr = HBoxContainer.new()
	_waiting_hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	_waiting_hdr.add_theme_constant_override("separation", 10)
	_waiting_hdr.visible = false
	scroll_vb.add_child(_waiting_hdr)

	var wait_lbl := Label.new()
	wait_lbl.text = "Venter på medspillere"
	wait_lbl.add_theme_font_size_override("font_size", 17)
	wait_lbl.add_theme_color_override("font_color", Color("#CFE4F8"))
	_waiting_hdr.add_child(wait_lbl)

	var w_badge_panel := PanelContainer.new()
	w_badge_panel.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(Color("#032248"), Color("#0B4B88"), 5, 1, 0)
	)
	_waiting_hdr.add_child(w_badge_panel)

	_waiting_count_badge = Label.new()
	_waiting_count_badge.text = " 0 "
	_waiting_count_badge.add_theme_font_size_override("font_size", 15)
	_waiting_count_badge.add_theme_color_override("font_color", ThemePalette.CYAN_GLOW)
	w_badge_panel.add_child(_waiting_count_badge)

	_waiting_flow = HFlowContainer.new()
	_waiting_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_waiting_flow.add_theme_constant_override("h_separation", 16)
	_waiting_flow.add_theme_constant_override("v_separation", 16)
	_waiting_flow.visible = false
	scroll_vb.add_child(_waiting_flow)

	var new_btn := Button.new()
	new_btn.text = "NYT SPIL"
	new_btn.custom_minimum_size = Vector2(0, 56)
	new_btn.add_theme_font_size_override("font_size", 20)
	ThemePalette.style_green_cta(new_btn)
	new_btn.pressed.connect(func() -> void: open_new_game_requested.emit())
	vb.add_child(new_btn)

	return vb


func _refresh_spil_page() -> void:
	if _games_flow == null or save_mgr_ref == null:
		return

	_room_code_bar.visible = save_mgr_ref.is_logged_in()

	for ch0 in _open_invites_flow.get_children():
		ch0.queue_free()
	for ch in _games_flow.get_children():
		ch.queue_free()
	for ch2 in _waiting_flow.get_children():
		ch2.queue_free()

	var open_inv_cnt: int = 0
	var my_turn_cnt: int = 0
	var waiting_cnt: int = 0
	var my_uid: String = String(save_mgr_ref.profile.get("uid", ""))

	# 0) Åbne invitationer fra andre spillere — vises øverst på Spil-siden, så man bare klikker og er med!
	if firebase_ref != null:
		for odoc in firebase_ref.cached_open_invitations:
			var o_seats: Array[Dictionary] = FirebaseService.parse_seats_json(String(odoc.get("seats_json", "[]")))
			var open_n: int = FirebaseService.count_open_seats(o_seats)
			var sub_o: String = "Tryk & deltag! (%d ledig%s)" % [open_n, "e" if open_n != 1 else ""]
			_open_invites_flow.add_child(_create_online_match_tile(odoc, sub_o, true))
			open_inv_cnt += 1

	# 1) Egne Online Firebase-kampe!
	if firebase_ref != null and save_mgr_ref.is_logged_in():
		for mdoc in firebase_ref.cached_online_matches:
			var is_my_action: bool = _is_my_turn_in_online_match(mdoc, my_uid)
			var sub_txt: String = "Det er din tur!" if is_my_action else _describe_waiting_on(mdoc)
			var tile_ctrl: VBoxContainer = _create_online_match_tile(mdoc, sub_txt, false)
			if is_my_action:
				_games_flow.add_child(tile_ctrl)
				my_turn_cnt += 1
			else:
				_waiting_flow.add_child(tile_ctrl)
				waiting_cnt += 1

	# 2) Lokale offline-spil
	for g_dict in save_mgr_ref.active_games:
		_games_flow.add_child(_create_saved_game_tile(g_dict))
		my_turn_cnt += 1

	_open_invites_badge.text = " %d " % open_inv_cnt
	_open_invites_hdr.visible = (open_inv_cnt > 0)
	_open_invites_flow.visible = (open_inv_cnt > 0)
	_turn_count_badge.text = " %d " % my_turn_cnt
	_waiting_count_badge.text = " %d " % waiting_cnt
	_waiting_hdr.visible = (waiting_cnt > 0)
	_waiting_flow.visible = (waiting_cnt > 0)


func _is_my_turn_in_online_match(mdoc: Dictionary, my_uid: String) -> bool:
	var seats: Array[Dictionary] = FirebaseService.parse_seats_json(String(mdoc.get("seats_json", "[]")))
	var my_seat: int = -1
	for i in range(seats.size()):
		if String(seats[i].get("uid", "")) == my_uid:
			my_seat = i
			break
	if my_seat == -1:
		return false

	var ph: int = int(mdoc.get("phase", int(GameTypes.Phase.EXCHANGE_PHASE)))
	if ph == int(GameTypes.Phase.EXCHANGE_PHASE):
		var ex: Dictionary = mdoc.get("exchange_choices", {}) as Dictionary
		return int(ex.get("seat_%d" % my_seat, -1)) == -1
	if ph == int(GameTypes.Phase.PLAYER_TURN):
		return int(mdoc.get("current_player", 0)) == my_seat
	return false


func _describe_waiting_on(mdoc: Dictionary) -> String:
	var code: String = String(mdoc.get("room_code", ""))
	var seats: Array[Dictionary] = FirebaseService.parse_seats_json(String(mdoc.get("seats_json", "[]")))
	var open_n: int = FirebaseService.count_open_seats(seats)
	if open_n > 0:
		return "Venter på %d spiller%s (#%s)" % [open_n, "e" if open_n != 1 else "", code]
	var ph: int = int(mdoc.get("phase", int(GameTypes.Phase.EXCHANGE_PHASE)))
	if ph == int(GameTypes.Phase.EXCHANGE_PHASE):
		return "Venter på kortbytte (#%s)" % code
	var cp: int = clampi(int(mdoc.get("current_player", 0)), 0, 3)
	if cp < seats.size():
		return "Tur: %s (#%s)" % [String(seats[cp].get("name", "Spiller")), code]
	return "Online (#%s)" % code


func _create_online_match_tile(mdoc: Dictionary, status_line: String, is_joinable_invite: bool = false) -> VBoxContainer:
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)

	var tile := Control.new()
	tile.custom_minimum_size = Vector2(182, 182)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP

	var g_title: String = String(mdoc.get("game_title", "Online-spil"))
	var host_nm: String = String(mdoc.get("host_name", "")).strip_edges()
	var room_code: String = String(mdoc.get("room_code", ""))
	var m_id: String = String(mdoc.get("match_id", ""))
	var seats: Array[Dictionary] = FirebaseService.parse_seats_json(String(mdoc.get("seats_json", "[]")))
	if host_nm.is_empty() and not seats.is_empty():
		host_nm = String(seats[0].get("name", "Spiller"))

	var banner_txt: String = "%s\n#%s" % [g_title, room_code]
	if is_joinable_invite:
		banner_txt = "%s's spil\nTryk & deltag" % host_nm

	tile.draw.connect(func() -> void:
		_draw_mini_board_card_bg(tile, banner_txt, seats, [], [])
	)

	tile.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed:
			if is_joinable_invite:
				join_open_match_requested.emit(mdoc)
			else:
				open_online_match_requested.emit(mdoc)
	)

	var my_uid: String = String(save_mgr_ref.profile.get("uid", "")).strip_edges() if save_mgr_ref != null else ""
	var host_uid: String = String(mdoc.get("host_uid", "")).strip_edges()
	if host_uid.is_empty() and not seats.is_empty():
		host_uid = String(seats[0].get("uid", "")).strip_edges()
	var is_creator: bool = (not is_joinable_invite) and (not my_uid.is_empty()) and (host_uid == my_uid)

	if is_creator:
		var del_btn := Button.new()
		del_btn.tooltip_text = "Slet spil (kun opretter)"
		del_btn.custom_minimum_size = Vector2(26, 26)
		del_btn.position = Vector2(152, 4)
		ThemePalette.style_circle_icon_button(del_btn, Color(0, 0, 0, 0.62), Color.TRANSPARENT, 13)
		ThemePalette.set_button_vector_icon(del_btn, "close", Color.WHITE, 0.32)
		del_btn.pressed.connect(func() -> void: delete_online_match_requested.emit(m_id))
		tile.add_child(del_btn)
	elif not is_joinable_invite and not my_uid.is_empty():
		var leave_btn := Button.new()
		leave_btn.tooltip_text = "Forlad spil (lad robot overtage din plads)"
		leave_btn.custom_minimum_size = Vector2(26, 26)
		leave_btn.position = Vector2(152, 4)
		ThemePalette.style_circle_icon_button(leave_btn, Color(0.02, 0.14, 0.30, 0.85), ThemePalette.CYAN_LINE, 13)
		ThemePalette.set_button_vector_icon(leave_btn, "leave", ThemePalette.CYAN_GLOW, 0.34)
		leave_btn.pressed.connect(func() -> void: _open_leave_confirm(m_id))
		tile.add_child(leave_btn)

	outer.add_child(tile)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 6)
	outer.add_child(sub_row)

	var dot := Control.new()
	dot.custom_minimum_size = Vector2(22, 22)
	var badge_av_id: String = String(save_mgr_ref.profile.get("avatar_id", "default")) if save_mgr_ref != null else "default"
	var badge_av_b64: String = String(save_mgr_ref.profile.get("avatar_b64", "")) if save_mgr_ref != null else ""
	var ring_c: Color = ThemePalette.CYAN_GLOW
	if is_joinable_invite and not seats.is_empty():
		badge_av_id = String(seats[0].get("avatar_id", "default"))
		badge_av_b64 = String(seats[0].get("avatar_b64", ""))
		ring_c = ThemePalette.GREEN_CTA
	dot.draw.connect(func() -> void:
		ThemePalette.draw_avatar(dot, Vector2(11, 11), 10.0, ring_c, true, GameTypes.BotPersona.MRS_WISE, badge_av_id, badge_av_b64)
	)
	sub_row.add_child(dot)

	var turn_txt := Label.new()
	turn_txt.text = status_line
	turn_txt.add_theme_font_size_override("font_size", 12)
	turn_txt.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT if is_joinable_invite else Color.WHITE)
	sub_row.add_child(turn_txt)

	return outer


## Bygger miniature-spillekortet til lokale spil (præcis som "Intro-spil" på skærmbillede 4!)
func _create_saved_game_tile(game_dict: Dictionary) -> VBoxContainer:
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)

	var tile := Control.new()
	tile.custom_minimum_size = Vector2(182, 182)
	tile.mouse_filter = Control.MOUSE_FILTER_STOP

	var g_title: String = String(game_dict.get("game_title", "Spil"))
	var g_id: String = String(game_dict.get("game_id", ""))
	var raw_ctrls: Array = game_dict.get("player_controllers", [0, 1, 1, 1])
	var raw_pers: Array = game_dict.get("player_personas", [0, 2, 0, 1])

	tile.draw.connect(func() -> void:
		_draw_mini_board_card_bg(tile, g_title, [], raw_ctrls, raw_pers)
	)

	tile.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				resume_saved_game_requested.emit(game_dict)
	)

	var del_btn := Button.new()
	del_btn.custom_minimum_size = Vector2(26, 26)
	del_btn.position = Vector2(152, 4)
	ThemePalette.style_circle_icon_button(del_btn, Color(0, 0, 0, 0.62), Color.TRANSPARENT, 13)
	ThemePalette.set_button_vector_icon(del_btn, "close", Color.WHITE, 0.32)
	del_btn.pressed.connect(func() -> void: delete_saved_game_requested.emit(g_id))
	tile.add_child(del_btn)

	outer.add_child(tile)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 6)
	outer.add_child(sub_row)

	var dot_av := Control.new()
	dot_av.custom_minimum_size = Vector2(24, 24)
	dot_av.draw.connect(func() -> void:
		var aid: String = String(save_mgr_ref.profile.get("avatar_id", "default")) if save_mgr_ref != null else "default"
		var ab64: String = String(save_mgr_ref.profile.get("avatar_b64", "")) if save_mgr_ref != null else ""
		ThemePalette.draw_avatar(dot_av, Vector2(12, 12), 11.0, ThemePalette.primary(0), true, GameTypes.BotPersona.MRS_WISE, aid, ab64)
	)
	sub_row.add_child(dot_av)

	var turn_txt := Label.new()
	turn_txt.text = "Det er din tur!"
	turn_txt.add_theme_font_size_override("font_size", 13)
	turn_txt.add_theme_color_override("font_color", Color.WHITE)
	sub_row.add_child(turn_txt)

	return outer


func _draw_mini_board_card_bg(
	tile: Control,
	label_txt: String,
	seats_meta: Array[Dictionary],
	raw_ctrls: Array,
	raw_pers: Array
) -> void:
	var r_box := Rect2(Vector2.ZERO, tile.size)
	tile.draw_style_box(
		ThemePalette.make_panel_style(Color("#031B3A"), Color("#0B407A"), 8, 1, 6),
		r_box
	)
	var center: Vector2 = r_box.get_center()
	var wheel_r: float = 64.0
	var in_r: float = 44.0
	var cols: Array[Color] = [
		ThemePalette.board_color(0),
		ThemePalette.board_color(3),
		ThemePalette.board_color(2),
		ThemePalette.board_color(1),
	]
	for i in range(28):
		var a0: float = (TAU * float(i)) / 28.0
		var a1: float = (TAU * float(i + 1)) / 28.0
		var poly := PackedVector2Array([
			center + Vector2(cos(a0), sin(a0)) * in_r,
			center + Vector2(cos(a0), sin(a0)) * wheel_r,
			center + Vector2(cos(a1), sin(a1)) * wheel_r,
			center + Vector2(cos(a1), sin(a1)) * in_r,
		])
		tile.draw_colored_polygon(poly, cols[i % 4])
	tile.draw_circle(center, in_r, Color("#041F45"))

	var corner_offsets: Array[Vector2] = [
		Vector2(-48, 48),  # 0: Rød (SV)
		Vector2(-48, -48), # 1: Gul (NV)
		Vector2(48, -48),  # 2: Grøn (NØ)
		Vector2(48, 48),   # 3: Blå (SØ)
	]
	for p in range(4):
		tile.draw_line(center, center + corner_offsets[p] * 0.85, ThemePalette.board_color(p), 5.0, true)

	for p in range(4):
		var av_pos: Vector2 = center + corner_offsets[p]
		if p < seats_meta.size():
			var sm: Dictionary = seats_meta[p]
			var smode: String = String(sm.get("seat_mode", "bot"))
			if smode == "open_online" or (smode == "online_friend" and String(sm.get("uid", "")).strip_edges().is_empty()):
				tile.draw_circle(av_pos, 22.0, ThemePalette.primary(p))
				tile.draw_circle(av_pos, 19.0, Color("#041E42"))
				tile.draw_line(av_pos + Vector2(-7, 0), av_pos + Vector2(7, 0), ThemePalette.CYAN_GLOW, 2.5, true)
				tile.draw_line(av_pos + Vector2(0, -7), av_pos + Vector2(0, 7), ThemePalette.CYAN_GLOW, 2.5, true)
			else:
				var is_h: bool = (smode != "bot")
				var per := int(sm.get("persona", 0)) as GameTypes.BotPersona
				var aid: String = String(sm.get("avatar_id", "default"))
				var ab64: String = String(sm.get("avatar_b64", ""))
				ThemePalette.draw_avatar(tile, av_pos, 22.0, ThemePalette.primary(p), is_h, per, aid, ab64)
		else:
			var is_h2: bool = (p < raw_ctrls.size() and int(raw_ctrls[p]) == int(GameTypes.PlayerController.HUMAN))
			var per2 := (int(raw_pers[p]) if p < raw_pers.size() else 0) as GameTypes.BotPersona
			var own_aid: String = String(save_mgr_ref.profile.get("avatar_id", "default")) if (p == 0 and save_mgr_ref != null) else "default"
			var own_b64: String = String(save_mgr_ref.profile.get("avatar_b64", "")) if (p == 0 and save_mgr_ref != null) else ""
			ThemePalette.draw_avatar(tile, av_pos, 22.0, ThemePalette.primary(p), is_h2, per2, own_aid, own_b64)

	var lines: PackedStringArray = label_txt.split("\n")
	var band_h: float = 42.0 if lines.size() > 1 else 36.0
	var band := Rect2(0, center.y - band_h * 0.5, tile.size.x, band_h)
	tile.draw_rect(band, Color(0.01, 0.08, 0.18, 0.84))
	tile.draw_line(band.position, Vector2(band.end.x, band.position.y), Color(1, 1, 1, 0.22), 1.0)
	tile.draw_line(Vector2(0, band.end.y), band.end, Color(1, 1, 1, 0.22), 1.0)
	if lines.size() == 1:
		tile.draw_string(ThemeDB.fallback_font, Vector2(0, center.y + 6), lines[0], HORIZONTAL_ALIGNMENT_CENTER, tile.size.x, 15, Color.WHITE)
	else:
		tile.draw_string(ThemeDB.fallback_font, Vector2(0, center.y - 2), lines[0], HORIZONTAL_ALIGNMENT_CENTER, tile.size.x, 14, Color.WHITE)
		tile.draw_string(ThemeDB.fallback_font, Vector2(0, center.y + 15), lines[1], HORIZONTAL_ALIGNMENT_CENTER, tile.size.x, 12, ThemePalette.YELLOW_TEXT)


# ---------------------------------------------------------------------------
# Fane 1: "Venner" (1:1 Taleboble + Guide som Billede 6, plus Online Vennesøgning!)
# ---------------------------------------------------------------------------

func _build_venner_page() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)

	# A) Tom tilstand med taleboble + krølhåret guide + grøn "FIND NYE VENNER" (1:1 med Billede 6!)
	_venner_empty_view = VBoxContainer.new()
	_venner_empty_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_venner_empty_view.add_theme_constant_override("separation", 0)
	vb.add_child(_venner_empty_view)

	var top_sp := Control.new()
	top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_venner_empty_view.add_child(top_sp)

	var bubble := PanelContainer.new()
	bubble.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(Color("#033870"), ThemePalette.CYAN_LINE, 10, 1, 6)
	)
	_venner_empty_view.add_child(bubble)

	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 20)
	bm.add_theme_constant_override("margin_right", 20)
	bm.add_theme_constant_override("margin_top", 18)
	bm.add_theme_constant_override("margin_bottom", 18)
	bubble.add_child(bm)

	var b_lbl := Label.new()
	b_lbl.text = "Du har ikke tilføjet nogen venner endnu. Tryk på FIND NYE VENNER for at komme i gang."
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_size_override("font_size", 18)
	b_lbl.add_theme_color_override("font_color", Color.WHITE)
	bm.add_child(b_lbl)

	# Den krølhårede guide-figur fra Skærmbillede 6!
	var guide_art := Control.new()
	guide_art.custom_minimum_size = Vector2(0, 152)
	guide_art.draw.connect(func() -> void:
		var cx: float = guide_art.size.x * 0.5
		# Lille taleboble-trekant øverst
		guide_art.draw_colored_polygon(PackedVector2Array([
			Vector2(cx + 18, 0),
			Vector2(cx + 38, 0),
			Vector2(cx + 16, 18),
		]), Color("#033870"))
		# Blå bluse/skuldre
		var sh := PackedVector2Array([
			Vector2(cx - 42, 146),
			Vector2(cx - 32, 118),
			Vector2(cx + 32, 118),
			Vector2(cx + 42, 146),
		])
		guide_art.draw_colored_polygon(sh, Color("#0A69B8"))
		guide_art.draw_rect(Rect2(cx - 8, 98, 16, 22), Color("#EDBE9C"))
		# Krøllet lysebrunt hår
		var hair_c := Color("#BA8C56")
		for off in [
			Vector2(-38, 56), Vector2(-42, 76), Vector2(-34, 94),
			Vector2(38, 56), Vector2(42, 76), Vector2(34, 94),
			Vector2(-24, 38), Vector2(0, 32), Vector2(24, 38),
		]:
			guide_art.draw_circle(Vector2(cx, 0) + off, 21.0, hair_c)
		# Ansigt
		guide_art.draw_circle(Vector2(cx, 74), 31.0, Color("#F6CFB2"))
		# Pandehår-krøller
		guide_art.draw_circle(Vector2(cx - 18, 44), 14.0, hair_c)
		guide_art.draw_circle(Vector2(cx + 4, 42), 13.0, hair_c)
		guide_art.draw_circle(Vector2(cx + 22, 46), 14.0, hair_c)
		# Venlige øjne & smil
		guide_art.draw_circle(Vector2(cx - 11, 72), 2.5, Color("#2A221E"))
		guide_art.draw_circle(Vector2(cx + 11, 72), 2.5, Color("#2A221E"))
		guide_art.draw_arc(Vector2(cx, 82), 8.0, PI * 0.18, PI * 0.82, 10, Color("#B46B52"), 1.8, true)
	)
	_venner_empty_view.add_child(guide_art)

	var find_cta := Button.new()
	find_cta.text = "FIND NYE VENNER"
	find_cta.custom_minimum_size = Vector2(0, 56)
	find_cta.add_theme_font_size_override("font_size", 19)
	ThemePalette.style_green_cta(find_cta)
	find_cta.pressed.connect(_on_find_friends_pressed)
	_venner_empty_view.add_child(find_cta)

	# B) Vennesøgning & venneliste når man er logget ind / søger
	_venner_search_view = VBoxContainer.new()
	_venner_search_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_venner_search_view.add_theme_constant_override("separation", 10)
	_venner_search_view.visible = false
	vb.add_child(_venner_search_view)

	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 8)
	_venner_search_view.add_child(s_row)

	_venner_search_edit = AuthModal._create_styled_input("Søg efter brugernavn eller e-mail...")
	_venner_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_row.add_child(_venner_search_edit)

	var s_btn := Button.new()
	s_btn.text = "Søg"
	s_btn.custom_minimum_size = Vector2(78, 46)
	ThemePalette.style_green_cta(s_btn)
	s_btn.pressed.connect(_execute_friend_search)
	s_row.add_child(s_btn)

	var v_sc := ScrollContainer.new()
	v_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_venner_search_view.add_child(v_sc)

	_venner_results_vbox = VBoxContainer.new()
	_venner_results_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_venner_results_vbox.add_theme_constant_override("separation", 8)
	v_sc.add_child(_venner_results_vbox)

	var new_from_friends_btn := Button.new()
	new_from_friends_btn.text = "START SPIL MED VENNER"
	new_from_friends_btn.custom_minimum_size = Vector2(0, 54)
	new_from_friends_btn.add_theme_font_size_override("font_size", 18)
	ThemePalette.style_green_cta(new_from_friends_btn)
	new_from_friends_btn.pressed.connect(func() -> void: open_new_game_requested.emit())
	_venner_search_view.add_child(new_from_friends_btn)

	return vb


func _refresh_venner_page() -> void:
	if _venner_empty_view == null or save_mgr_ref == null:
		return
	var logged_in: bool = save_mgr_ref.is_logged_in()
	var friend_list: Array = save_mgr_ref.profile.get("friends", [])
	var show_list: bool = logged_in and (_venner_search_mode or not friend_list.is_empty())
	_venner_empty_view.visible = not show_list
	_venner_search_view.visible = show_list
	if show_list and firebase_ref != null:
		_render_friends_and_results(firebase_ref.cached_friends, false)


func _on_find_friends_pressed() -> void:
	if save_mgr_ref == null or not save_mgr_ref.is_logged_in():
		open_auth_modal_requested.emit()
		return
	_venner_search_mode = true
	_refresh_venner_page()
	_execute_friend_search()


func _execute_friend_search() -> void:
	if firebase_ref == null or save_mgr_ref == null or not save_mgr_ref.is_logged_in():
		open_auth_modal_requested.emit()
		return
	var q: String = _venner_search_edit.text.strip_edges()
	var found: Array[Dictionary] = await firebase_ref.search_users(q)
	_render_friends_and_results(found, true)


func _render_friends_and_results(users: Array[Dictionary], is_search_result: bool) -> void:
	for ch in _venner_results_vbox.get_children():
		ch.queue_free()

	var my_friends: Array = save_mgr_ref.profile.get("friends", []) if save_mgr_ref != null else []

	if not is_search_result and not my_friends.is_empty():
		var hdr := Label.new()
		hdr.text = "Dine venner (%d)" % users.size()
		hdr.add_theme_font_size_override("font_size", 15)
		hdr.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
		_venner_results_vbox.add_child(hdr)

	if users.is_empty():
		var empty_l := Label.new()
		empty_l.text = "Ingen brugere fundet endnu. Bed din familie om at oprette en bruger under 'Mig'!"
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_l.add_theme_font_size_override("font_size", 14)
		empty_l.add_theme_color_override("font_color", Color("#CFE4F8"))
		_venner_results_vbox.add_child(empty_l)
		return

	for u in users:
		var uid: String = String(u.get("uid", ""))
		var uname: String = String(u.get("username", "Spiller"))
		var lvl: int = int(u.get("level", 0))
		var won: int = int(u.get("games_won", 0))
		var played: int = int(u.get("games_played", 0))
		var aid: String = String(u.get("avatar_id", "default"))
		var ab64: String = String(u.get("avatar_b64", ""))
		var already_friend: bool = my_friends.has(uid)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override(
			"panel",
			ThemePalette.make_panel_style(Color("#032248"), Color(ThemePalette.CYAN_LINE, 0.5), 8, 1, 2)
		)
		_venner_results_vbox.add_child(card)

		var cm := MarginContainer.new()
		cm.add_theme_constant_override("margin_left", 12)
		cm.add_theme_constant_override("margin_right", 12)
		cm.add_theme_constant_override("margin_top", 8)
		cm.add_theme_constant_override("margin_bottom", 8)
		card.add_child(cm)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		cm.add_child(hb)

		var av := Control.new()
		av.custom_minimum_size = Vector2(52, 52)
		av.draw.connect(func() -> void:
			ThemePalette.draw_avatar(av, Vector2(26, 26), 24.0, ThemePalette.CYAN_LINE, true, GameTypes.BotPersona.MRS_WISE, aid, ab64)
		)
		hb.add_child(av)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(tv)

		var nl := Label.new()
		nl.text = "%s  (Level %d)" % [uname, lvl]
		nl.add_theme_font_size_override("font_size", 16)
		nl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
		tv.add_child(nl)

		var sl := Label.new()
		sl.text = "Vundne spil: %d  •  Spil i alt: %d" % [won, played]
		sl.add_theme_font_size_override("font_size", 13)
		sl.add_theme_color_override("font_color", Color("#D2E4F6"))
		tv.add_child(sl)

		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(86, 38)
		act_btn.add_theme_font_size_override("font_size", 13)
		if already_friend:
			act_btn.text = "    Ven"
			ThemePalette.style_outline_button(act_btn, ThemePalette.CYAN_LINE, Color("#042248"))
			act_btn.draw.connect(func() -> void:
				ThemePalette.draw_vector_icon(act_btn, Vector2(20.0, act_btn.size.y * 0.5), 7.5, "check", ThemePalette.GREEN_CTA)
			)
			act_btn.pressed.connect(func() -> void:
				await firebase_ref.remove_friend(uid)
				_refresh_venner_page()
			)
		else:
			act_btn.text = "+ Tilføj"
			ThemePalette.style_green_cta(act_btn)
			act_btn.pressed.connect(func() -> void:
				await firebase_ref.add_friend(uid)
				_venner_search_mode = false
				_refresh_venner_page()
			)
		hb.add_child(act_btn)


# ---------------------------------------------------------------------------
# Fane 2: "Mig" (1:1 med Billede 2: Avatar/Foto + ✎ ikon + Gul statistik + LOG UD / LOG IND!)
# ---------------------------------------------------------------------------

func _build_mig_page() -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)

	# Øverste højre redigeringsikon (person i cirkel + lille blyant ✎ nøjagtig som på Billede 2!)
	var edit_row := HBoxContainer.new()
	vb.add_child(edit_row)
	var sp_l := Control.new()
	sp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_row.add_child(sp_l)

	var edit_icon := Control.new()
	edit_icon.custom_minimum_size = Vector2(48, 48)
	edit_icon.mouse_filter = Control.MOUSE_FILTER_STOP
	edit_icon.draw.connect(func() -> void:
		var c := Vector2(22, 24)
		var r: float = 19.5
		edit_icon.draw_arc(c, r, 0.25, TAU - 0.15, 32, Color.WHITE, 2.2, true)
		# Hoved + skuldre i hvid streg
		edit_icon.draw_arc(c + Vector2(0, -4.5), 5.6, 0.0, TAU, 20, Color.WHITE, 2.0, true)
		edit_icon.draw_arc(c + Vector2(0, 14.0), 12.0, PI * 1.15, PI * 1.85, 16, Color.WHITE, 2.0, true)
		# Lille skrå blyant ✎ nederst til højre på cirklen!
		var p1 := c + Vector2(8.0, 13.0)
		var p2 := c + Vector2(18.5, 2.5)
		edit_icon.draw_line(p1, p2, Color("#043E7A"), 6.5)
		edit_icon.draw_line(p1, p2, Color.WHITE, 2.8)
		edit_icon.draw_circle(p1 + Vector2(-1.5, 1.5), 1.6, Color.WHITE)
	)
	edit_icon.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed:
			open_edit_profile_requested.emit()
	)
	edit_row.add_child(edit_icon)

	# Stor 158×158 rund profilcirkel (også klikbar for at skifte billede/avatar!)
	var av_center := CenterContainer.new()
	vb.add_child(av_center)

	_big_avatar_ctrl = Control.new()
	_big_avatar_ctrl.custom_minimum_size = Vector2(162, 162)
	_big_avatar_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	_big_avatar_ctrl.draw.connect(func() -> void:
		var aid: String = String(save_mgr_ref.profile.get("avatar_id", "default")) if save_mgr_ref != null else "default"
		var ab64: String = String(save_mgr_ref.profile.get("avatar_b64", "")) if save_mgr_ref != null else ""
		ThemePalette.draw_avatar(
			_big_avatar_ctrl,
			Vector2(81, 81),
			75.0,
			ThemePalette.CYAN_LINE,
			true,
			GameTypes.BotPersona.MRS_WISE,
			aid,
			ab64
		)
	)
	_big_avatar_ctrl.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed:
			open_edit_profile_requested.emit()
	)
	av_center.add_child(_big_avatar_ctrl)

	var gap1 := Control.new()
	gap1.custom_minimum_size = Vector2(0, 6)
	vb.add_child(gap1)

	# Brugernavn (gul), Level X (hvid), XP X / Y (hvid)
	_profile_name_lbl = Label.new()
	_profile_name_lbl.text = "Mig"
	_profile_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_name_lbl.add_theme_font_size_override("font_size", 22)
	_profile_name_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	vb.add_child(_profile_name_lbl)

	_profile_lvl_lbl = Label.new()
	_profile_lvl_lbl.text = "Level 0"
	_profile_lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_lvl_lbl.add_theme_font_size_override("font_size", 20)
	_profile_lvl_lbl.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(_profile_lvl_lbl)

	_profile_xp_lbl = Label.new()
	_profile_xp_lbl.text = "XP 0 / 10"
	_profile_xp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_profile_xp_lbl.add_theme_font_size_override("font_size", 20)
	_profile_xp_lbl.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(_profile_xp_lbl)

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 16)
	vb.add_child(gap2)

	# "Vundne spil: 6" og "Spil i alt: 13" med HVID etiket og GULT tal (1:1 med Billede 2!)
	var won_row := HBoxContainer.new()
	won_row.alignment = BoxContainer.ALIGNMENT_CENTER
	won_row.add_theme_constant_override("separation", 6)
	vb.add_child(won_row)
	var won_txt := Label.new()
	won_txt.text = "Vundne spil:"
	won_txt.add_theme_font_size_override("font_size", 20)
	won_txt.add_theme_color_override("font_color", Color.WHITE)
	won_row.add_child(won_txt)
	_won_val_lbl = Label.new()
	_won_val_lbl.text = "0"
	_won_val_lbl.add_theme_font_size_override("font_size", 20)
	_won_val_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	won_row.add_child(_won_val_lbl)

	var played_row := HBoxContainer.new()
	played_row.alignment = BoxContainer.ALIGNMENT_CENTER
	played_row.add_theme_constant_override("separation", 6)
	vb.add_child(played_row)
	var played_txt := Label.new()
	played_txt.text = "Spil i alt:"
	played_txt.add_theme_font_size_override("font_size", 20)
	played_txt.add_theme_color_override("font_color", Color.WHITE)
	played_row.add_child(played_txt)
	_played_val_lbl = Label.new()
	_played_val_lbl.text = "0"
	_played_val_lbl.add_theme_font_size_override("font_size", 20)
	_played_val_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	played_row.add_child(_played_val_lbl)

	var flex_top_q := Control.new()
	flex_top_q.size_flags_vertical = Control.SIZE_EXPAND_FILL
	flex_top_q.size_flags_stretch_ratio = 0.5
	vb.add_child(flex_top_q)

	# Rund hvid-indrammet ?-knap i midten
	var q_center := CenterContainer.new()
	vb.add_child(q_center)
	var q_btn := Button.new()
	q_btn.text = "?"
	q_btn.custom_minimum_size = Vector2(48, 48)
	q_btn.add_theme_font_size_override("font_size", 22)
	ThemePalette.style_circle_icon_button(q_btn, Color("#044C8C"), Color.WHITE, 24)
	q_btn.pressed.connect(func() -> void: open_rules_requested.emit())
	q_center.add_child(q_btn)

	var flex_bot := Control.new()
	flex_bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(flex_bot)

	# Nederste knap: Grøn "LOG IND" (offline) ELLER Rød-orange "LOG UD" (logget ind, jf. Billede 2!)
	_auth_bottom_btn = Button.new()
	_auth_bottom_btn.text = "LOG IND"
	_auth_bottom_btn.custom_minimum_size = Vector2(0, 56)
	_auth_bottom_btn.add_theme_font_size_override("font_size", 20)
	ThemePalette.style_green_cta(_auth_bottom_btn)
	_auth_bottom_btn.pressed.connect(func() -> void:
		if save_mgr_ref != null and save_mgr_ref.is_logged_in():
			logout_requested.emit()
		else:
			open_auth_modal_requested.emit()
	)
	vb.add_child(_auth_bottom_btn)

	return vb


func _refresh_mig_page() -> void:
	if _profile_name_lbl == null or save_mgr_ref == null:
		return
	var p: Dictionary = save_mgr_ref.profile
	_profile_name_lbl.text = String(p.get("name", "Mig"))
	var lvl: int = int(p.get("level", 0))
	var xp: int = int(p.get("xp", 0))
	var xp_next: int = max(10, int(p.get("xp_next", 10)))
	_profile_lvl_lbl.text = "Level %d" % lvl
	_profile_xp_lbl.text = "XP %d / %d" % [xp, xp_next]
	_won_val_lbl.text = str(int(p.get("games_won", 0)))
	_played_val_lbl.text = str(int(p.get("games_played", 0)))
	if _big_avatar_ctrl != null:
		_big_avatar_ctrl.queue_redraw()

	if save_mgr_ref.is_logged_in():
		_auth_bottom_btn.text = "LOG UD"
		AuthModal._style_solid_colored_button(_auth_bottom_btn, Color("#DF4426"))
	else:
		_auth_bottom_btn.text = "LOG IND"
		ThemePalette.style_green_cta(_auth_bottom_btn)


func _switch_tab(idx: int) -> void:
	_active_tab = idx
	for i in range(_tab_buttons.size()):
		var is_sel: bool = (i == idx)
		_tab_buttons[i].add_theme_color_override(
			"font_color",
			ThemePalette.YELLOW_TEXT if is_sel else Color.WHITE
		)
		_tab_underlines[i].color = ThemePalette.CYAN_GLOW if is_sel else Color(0.02, 0.14, 0.28, 0.85)
		_tab_pages[i].visible = is_sel
	if idx == 1 and firebase_ref != null and save_mgr_ref != null and save_mgr_ref.is_logged_in():
		firebase_ref.refresh_friends_list()


## Splash-skærm med den nøjagtige zoom + drej + bogstav-udfoldelse fra videoen (00:00 - 00:04)!
var _splash_wheel_scale: float = 0.04
var _splash_wheel_rot: float = -1.6
var _splash_letters_spread: float = 0.0


func _build_splash_overlay() -> void:
	_splash_overlay = Control.new()
	_splash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splash_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_splash_overlay)

	_splash_overlay.draw.connect(_draw_animated_splash)

	_splash_overlay.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_dismiss_splash()
	)

	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void:
		_splash_wheel_scale = v
		_splash_overlay.queue_redraw()
	, 0.04, 1.0, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(ang: float) -> void:
		_splash_wheel_rot = ang
		_splash_overlay.queue_redraw()
	, -1.8, 0.0, 0.78).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(sp: float) -> void:
		_splash_letters_spread = sp
		_splash_overlay.queue_redraw()
	, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.55)
	tw.tween_callback(_dismiss_splash)


func _draw_animated_splash() -> void:
	ThemePalette.draw_royal_backdrop(_splash_overlay, Rect2(Vector2.ZERO, _splash_overlay.size))
	var center: Vector2 = _splash_overlay.size * 0.5
	var r: float = clampf(_splash_overlay.size.x / 18.0, 14.0, 26.0)

	_splash_overlay.draw_set_transform(center, _splash_wheel_rot, Vector2(_splash_wheel_scale, _splash_wheel_scale))
	var wheel_r: float = r * 5.2
	var inner_r: float = r * 2.1
	var cols: Array[Color] = [
		ThemePalette.board_color(0),
		ThemePalette.board_color(3),
		ThemePalette.board_color(2),
		ThemePalette.board_color(1),
	]
	for i in range(24):
		var a0: float = (TAU * float(i)) / 24.0 - PI * 0.5
		var a1: float = (TAU * float(i + 1)) / 24.0 - PI * 0.5
		var pts := PackedVector2Array([Vector2(cos(a0), sin(a0)) * inner_r])
		for s in range(8):
			var st: float = float(s) / 7.0
			var ang: float = lerpf(a0, a1, st)
			var bulge: float = sin(st * PI) * (r * 0.34)
			pts.append(Vector2(cos(ang), sin(ang)) * (wheel_r + bulge))
		pts.append(Vector2(cos(a1), sin(a1)) * inner_r)
		_splash_overlay.draw_colored_polygon(pts, cols[i % 4])
		var pb := pts.duplicate()
		pb.append(pts[0])
		_splash_overlay.draw_polyline(pb, ThemePalette.BG_DARK_NAVY, 2.0, true)
	_splash_overlay.draw_circle(Vector2.ZERO, inner_r, Color("#0677BD"))
	_splash_overlay.draw_arc(Vector2.ZERO, inner_r, 0.0, TAU, 48, ThemePalette.BG_DARK_NAVY, 2.5, true)
	_splash_overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var font: Font = ThemeDB.fallback_font
	var disc_r: float = r * _splash_wheel_scale
	if disc_r < 2.0:
		return

	var intro_word: String = "SINCITY"
	if save_mgr_ref != null:
		var custom_w: String = String(save_mgr_ref.settings.get("intro_title", "SINCITY")).strip_edges().to_upper()
		if not custom_w.is_empty():
			intro_word = custom_w

	if _splash_letters_spread <= 0.02:
		_draw_single_logo_disc(_splash_overlay, font, center, disc_r, intro_word.substr(0, 1))
	else:
		var step_x: float = disc_r * 1.88 * _splash_letters_spread
		var half_span: float = float(intro_word.length() - 1) * 0.5
		var start_x: float = center.x - step_x * half_span
		for i in range(intro_word.length()):
			var pos := Vector2(start_x + float(i) * step_x, center.y)
			_draw_single_logo_disc(_splash_overlay, font, pos, disc_r, intro_word.substr(i, 1))


func _draw_single_logo_disc(c: CanvasItem, font: Font, pos: Vector2, disc_r: float, ch: String) -> void:
	c.draw_circle(pos + Vector2(0, disc_r * 0.14), disc_r * 1.04, Color(0, 0, 0, 0.45))
	c.draw_circle(pos, disc_r, Color("#021633"))
	c.draw_arc(pos, disc_r * 0.88, 0.0, TAU, 24, Color("#1565A8"), maxf(1.6, disc_r * 0.12), true)
	c.draw_circle(pos, disc_r * 0.78, Color("#062A59"))
	c.draw_arc(pos, disc_r * 0.72, PI * 1.12, PI * 1.88, 16, Color(1, 1, 1, 0.25), maxf(1.5, disc_r * 0.10), true)
	var fs: int = max(9, int(disc_r * 1.18))
	c.draw_string(font, pos + Vector2(-disc_r, float(fs) * 0.36), ch, HORIZONTAL_ALIGNMENT_CENTER, disc_r * 2.0, fs, Color.WHITE)


func _build_leave_confirm_dialog() -> void:
	_leave_confirm_overlay = ColorRect.new()
	_leave_confirm_overlay.color = Color(0.0, 0.03, 0.09, 0.75)
	_leave_confirm_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_leave_confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_leave_confirm_overlay.visible = false
	add_child(_leave_confirm_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_leave_confirm_overlay.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(316, 0)
	box.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(Color("#04234C"), Color("#1E84E6"), 6, 2, 18)
	)
	center.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	box.add_child(vb)

	var ttl := Label.new()
	ttl.text = "Forlad spil"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 20)
	ttl.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(ttl)

	var body := Label.new()
	body.text = "Vil du forlade spillet?\nEn AI-robot overtager din plads,\nså de andre kan spille videre."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 15)
	body.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	vb.add_child(row)

	var no_b := Button.new()
	no_b.text = "NEJ"
	no_b.custom_minimum_size = Vector2(120, 42)
	ThemePalette.style_outline_button(no_b, Color("#1E84E6"), Color("#031936"))
	no_b.pressed.connect(func() -> void: _leave_confirm_overlay.visible = false)
	row.add_child(no_b)

	var yes_b := Button.new()
	yes_b.text = "JA"
	yes_b.custom_minimum_size = Vector2(120, 42)
	AuthModal._style_solid_colored_button(yes_b, Color("#1F98FF"))
	yes_b.pressed.connect(func() -> void:
		_leave_confirm_overlay.visible = false
		if not _pending_leave_match_id.is_empty():
			leave_online_match_requested.emit(_pending_leave_match_id)
			_pending_leave_match_id = ""
	)
	row.add_child(yes_b)


func _open_leave_confirm(match_id: String) -> void:
	_pending_leave_match_id = match_id
	if _leave_confirm_overlay != null:
		_leave_confirm_overlay.visible = true


func _dismiss_splash() -> void:
	if _splash_overlay == null or not _splash_overlay.visible:
		return
	var tw: Tween = create_tween()
	tw.tween_property(_splash_overlay, "modulate:a", 0.0, 0.28)
	tw.tween_callback(func() -> void:
		if _splash_overlay != null and _splash_overlay.visible:
			_splash_overlay.visible = false
			splash_finished.emit()
	)
