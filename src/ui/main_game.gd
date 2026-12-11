class_name MainGame
extends Control
## Hovedapplikation for 1:1-kopien af Partners-appen:
## Styrer skift mellem Splash/Lobby (Spil | Venner | Mig), Nyt Spil-modal, Indstillinger-modal
## og selve Spilleskærmen med:
## - Topbar (🏠 Hjem, PARTNERS-logo, ⚙ Indstillinger)
## - 4 hjørne-spillerpaneler (portræt, navn, grøn prik og 4 små [1]-kortindikatorer)
## - Det 64-felts cirkulære spillehjul med midter-afkastkort
## - De 3 nøjagtige bundtilstande fra skærmbillederne:
##   1) Gult kortbytte-felt ("Giv et kort til din partner")
##   2) Mørkeblåt tur-felt ("Vælg et kort") + ⟲ ("Vis seneste træk")
##   3) Forhåndsvisning ("Godkend eller fortryd") med runde ✕ og ✓ knapper!

var save_mgr: SaveManager = SaveManager.new()
var engine: RulesEngine = RulesEngine.new()
var firebase: FirebaseService = null
var sfx: SoundFX = null

var _lobby_screen: LobbyScreen = null
var _game_screen: Control = null
var _new_game_modal: NewGameModal = null
var _settings_modal: SettingsModal = null
var _auth_modal: AuthModal = null
var _profile_avatar_modal: ProfileAvatarModal = null
var _pass_overlay: PassOverlay = null
var _win_modal: WinModal = null

## Spilleskærmens UI-elementer
var _board_view: BoardView = null
var _corner_widgets: Array[Control] = [null, null, null, null]
var _bottom_tray_bg: PanelContainer = null
var _status_pill_lbl: Label = null
var _left_circle_btn: Button = null  ## ⟲ Seneste træk ELLER ✕ Fortryd
var _right_circle_btn: Button = null ## ✓ Godkend
var _sub_choice_row: HBoxContainer = null ## Til hurtigvalg ved 1/14 eller ♥/8 & ♥/13
var _cards_hbox: HBoxContainer = null

## Interaktions- og preview-tilstand
var _last_revealed_human: int = -1
var _exchange_active_human: int = -1
var _selected_card_id: int = -1
var _focused_piece_id: int = -1

## Preview af valgt træk før tryk på ✓ ("Godkend eller fortryd" — Skærmbillede 9!)
var _has_pending_preview: bool = false
var _preview_action: MoveAction = null
var _preview_exchange_card_id: int = -1

## 7×1 trinvis opbygning
var _seven_active: bool = false
var _seven_remaining: int = 7
var _seven_preview_board: BoardState = null
var _seven_used_pieces: Dictionary = {}
var _seven_undo_stack: Array[Dictionary] = []

## Filtrering når brugeren vælger én side af et dobbeltkort (fx +1 vs +14, eller ♥ Start vs +8/+13):
## -2 = ingen filter endnu, -1 = kun SPAWN (♥ Start), >0 = kun dette antal skridt frem (1, 8, 13, 14)
var _dual_mode_filter: int = -2
var _dual_choice_bar: PanelContainer = null
var _dual_choice_hbox: HFlowContainer = null

var _session_gen: int = 0
var _bot_thinking: bool = false

## Avatar pr. sæde (0..3) til både lokale og online kampe
var _seat_avatar_ids: Array[String] = ["default", "default", "default", "default"]
var _seat_avatar_b64s: Array[String] = ["", "", "", ""]

## Online Firebase multiplayer-tilstand
var _is_online_match: bool = false
var _online_match_id: String = ""
var _online_room_code: String = ""
var _online_my_seat: int = 0
var _online_version: int = 0
var _online_seats_meta: Array[Dictionary] = []
var _online_sync_in_flight: bool = false
var _online_can_drive_bots: bool = false
var _online_game_over_handled: bool = false
var _pending_join_match_id: String = ""
var _online_time_control: String = "LIVE"
var _online_turn_started_at: int = 0
var _was_my_online_action: bool = false
var _last_seen_chat_id: String = ""
var _online_poll_timer: Timer = null
var _lobby_poll_timer: Timer = null
var _turn_clock_timer: Timer = null

## Hurtig-chat / Emoji-bobler pr. logisk sæde (0..3) + Tur-ur UI
var _active_chat_texts: Array[String] = ["", "", "", ""]
var _active_chat_until_ms: Array[int] = [0, 0, 0, 0]
var _chat_popup_overlay: ColorRect = null
var _chat_leave_guest_btn: Button = null
var _turn_clock_pill: PanelContainer = null
var _turn_clock_lbl: Label = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	save_mgr.load_all()

	firebase = FirebaseService.new()
	firebase.setup(save_mgr)
	add_child(firebase)

	sfx = SoundFX.new()
	sfx.muted = not bool(save_mgr.settings.get("sound", true))
	add_child(sfx)

	_online_poll_timer = Timer.new()
	_online_poll_timer.wait_time = 1.8
	_online_poll_timer.timeout.connect(_on_online_match_poll_tick)
	add_child(_online_poll_timer)

	_lobby_poll_timer = Timer.new()
	_lobby_poll_timer.wait_time = 3.0
	_lobby_poll_timer.timeout.connect(_on_lobby_poll_tick)
	add_child(_lobby_poll_timer)

	_turn_clock_timer = Timer.new()
	_turn_clock_timer.wait_time = 1.0
	_turn_clock_timer.timeout.connect(_on_turn_clock_tick)
	add_child(_turn_clock_timer)

	_build_game_screen()

	_lobby_screen = LobbyScreen.new()
	_lobby_screen.z_index = 80
	_lobby_screen.bind_services(save_mgr, firebase)
	add_child(_lobby_screen)

	_pass_overlay = PassOverlay.new()
	_pass_overlay.z_index = 100
	add_child(_pass_overlay)

	_win_modal = WinModal.new()
	_win_modal.z_index = 105
	_win_modal.closed_to_lobby.connect(_on_return_to_lobby)
	add_child(_win_modal)

	_new_game_modal = NewGameModal.new()
	_new_game_modal.z_index = 110
	add_child(_new_game_modal)

	_settings_modal = SettingsModal.new()
	_settings_modal.z_index = 120
	_settings_modal.apply_settings_dict(save_mgr.settings)
	add_child(_settings_modal)

	_profile_avatar_modal = ProfileAvatarModal.new()
	_profile_avatar_modal.z_index = 125
	add_child(_profile_avatar_modal)

	_auth_modal = AuthModal.new()
	_auth_modal.z_index = 130
	add_child(_auth_modal)

	_connect_all_signals()
	_sync_local_seat_avatars()

	_game_screen.visible = false
	_lobby_screen.visible = true
	_lobby_screen.refresh_from_save(save_mgr)
	_lobby_poll_timer.start()

	if save_mgr.is_logged_in():
		firebase.restore_session_on_startup()
	else:
		firebase.refresh_my_online_matches()


# ---------------------------------------------------------------------------
# Opbygning af Spilleskærmen (1:1 med Skærmbillede 8, 9 og 10)
# ---------------------------------------------------------------------------

func _build_game_screen() -> void:
	_game_screen = Control.new()
	_game_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_screen.draw.connect(func() -> void:
		ThemePalette.draw_royal_backdrop(_game_screen, Rect2(Vector2.ZERO, _game_screen.size))
	)
	add_child(_game_screen)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_vbox.add_theme_constant_override("separation", 2)
	_game_screen.add_child(root_vbox)

	# 1. Topbar (🏠 venstre, PARTNERS-logo midt, ⚙ højre)
	var top_bar := PanelContainer.new()
	top_bar.z_index = 20
	top_bar.custom_minimum_size = Vector2(0, 62)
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

	var home_btn := Button.new()
	home_btn.custom_minimum_size = Vector2(44, 44)
	home_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemePalette.style_circle_icon_button(home_btn, ThemePalette.CYAN_LINE, Color("#66CEFF"), 22)
	ThemePalette.set_button_vector_icon(home_btn, "home", Color.WHITE, 0.36, ThemePalette.CYAN_LINE)
	home_btn.pressed.connect(_on_return_to_lobby)
	top_row.add_child(home_btn)

	var logo_ctrl := Control.new()
	logo_ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo_ctrl.custom_minimum_size = Vector2(180, 52)
	logo_ctrl.draw.connect(func() -> void:
		var r: float = clampf(logo_ctrl.size.x / 17.5, 11.0, 16.5)
		ThemePalette.draw_partners_logo(logo_ctrl, logo_ctrl.size * 0.5, r, false)
	)
	top_row.add_child(logo_ctrl)

	var chat_btn := Button.new()
	chat_btn.tooltip_text = "Hurtig-chat & Reaktioner"
	chat_btn.custom_minimum_size = Vector2(44, 44)
	chat_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemePalette.style_circle_icon_button(chat_btn, ThemePalette.CYAN_LINE, Color("#66CEFF"), 22)
	ThemePalette.set_button_vector_icon(chat_btn, "chat", Color.WHITE, 0.36, ThemePalette.CYAN_LINE)
	chat_btn.pressed.connect(_open_quick_chat_popup)
	top_row.add_child(chat_btn)

	var gear_btn := Button.new()
	gear_btn.custom_minimum_size = Vector2(44, 44)
	gear_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemePalette.style_circle_icon_button(gear_btn, ThemePalette.CYAN_LINE, Color("#66CEFF"), 22)
	ThemePalette.set_button_vector_icon(gear_btn, "gear", Color.WHITE, 0.36, ThemePalette.CYAN_LINE)
	gear_btn.pressed.connect(func() -> void: _settings_modal.open_modal())
	top_row.add_child(gear_btn)

	# 2. Øverste spiller-række: Spiller 1 (Gul, NV) venstre & Spiller 2 (Grøn, NØ) højre
	var upper_players_m := MarginContainer.new()
	upper_players_m.z_index = 20
	upper_players_m.add_theme_constant_override("margin_left", 12)
	upper_players_m.add_theme_constant_override("margin_right", 12)
	upper_players_m.add_theme_constant_override("margin_top", 4)
	root_vbox.add_child(upper_players_m)

	var upper_row := HBoxContainer.new()
	upper_players_m.add_child(upper_row)

	var p1_widget: Control = _create_corner_player_hud(1, false)
	p1_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upper_row.add_child(p1_widget)
	_corner_widgets[1] = p1_widget

	var p2_widget: Control = _create_corner_player_hud(2, true)
	p2_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upper_row.add_child(p2_widget)
	_corner_widgets[2] = p2_widget

	# 3. Det cirkulære 64-felts spillehjul i midten
	_board_view = BoardView.new()
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_board_view)

	# 4. Nederste spiller-række: Spiller 0 (Rød, SV / Mig) venstre & Spiller 3 (Blå, SØ) højre
	var lower_players_m := MarginContainer.new()
	lower_players_m.z_index = 20
	lower_players_m.add_theme_constant_override("margin_left", 12)
	lower_players_m.add_theme_constant_override("margin_right", 12)
	lower_players_m.add_theme_constant_override("margin_bottom", 2)
	root_vbox.add_child(lower_players_m)

	var lower_row := HBoxContainer.new()
	lower_players_m.add_child(lower_row)

	var p0_widget: Control = _create_corner_player_hud(0, false)
	p0_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower_row.add_child(p0_widget)
	_corner_widgets[0] = p0_widget

	var p3_widget: Control = _create_corner_player_hud(3, true)
	p3_widget.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower_row.add_child(p3_widget)
	_corner_widgets[3] = p3_widget

	# 5. Kontrolbjælke over kortene: [⟲ / ✕]  ---  ("Vælg et kort" / "Godkend eller fortryd")  ---  [✓]
	var ctrl_bar_m := MarginContainer.new()
	ctrl_bar_m.z_index = 20
	ctrl_bar_m.add_theme_constant_override("margin_left", 14)
	ctrl_bar_m.add_theme_constant_override("margin_right", 14)
	root_vbox.add_child(ctrl_bar_m)

	var ctrl_bar := HBoxContainer.new()
	ctrl_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	ctrl_bar.custom_minimum_size = Vector2(0, 44)
	ctrl_bar_m.add_child(ctrl_bar)

	_left_circle_btn = Button.new()
	_left_circle_btn.custom_minimum_size = Vector2(42, 42)
	ThemePalette.style_circle_icon_button(_left_circle_btn, Color("#031B3B"), ThemePalette.CYAN_LINE, 21)
	ThemePalette.set_button_vector_icon(_left_circle_btn, "replay", Color.WHITE, 0.35)
	_left_circle_btn.pressed.connect(_on_left_circle_pressed)
	ctrl_bar.add_child(_left_circle_btn)

	var center_pill_holder := VBoxContainer.new()
	center_pill_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_pill_holder.alignment = BoxContainer.ALIGNMENT_CENTER
	center_pill_holder.add_theme_constant_override("separation", 4)
	ctrl_bar.add_child(center_pill_holder)

	var pill_center := CenterContainer.new()
	center_pill_holder.add_child(pill_center)

	var pill_panel := PanelContainer.new()
	pill_panel.add_theme_stylebox_override("panel", ThemePalette.make_pill_style())
	pill_center.add_child(pill_panel)

	var pill_hbox := HBoxContainer.new()
	pill_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pill_hbox.add_theme_constant_override("separation", 8)
	pill_panel.add_child(pill_hbox)

	_status_pill_lbl = Label.new()
	_status_pill_lbl.text = "Vælg et kort"
	_status_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_pill_lbl.add_theme_font_size_override("font_size", 14)
	_status_pill_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	pill_hbox.add_child(_status_pill_lbl)

	_turn_clock_pill = PanelContainer.new()
	_turn_clock_pill.visible = false
	_turn_clock_pill.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(Color("#032248"), Color("#29A8FF"), 6, 1, 3)
	)
	var clk_hb := HBoxContainer.new()
	clk_hb.add_theme_constant_override("separation", 4)
	_turn_clock_pill.add_child(clk_hb)
	var clk_ico := Control.new()
	clk_ico.custom_minimum_size = Vector2(15, 16)
	clk_ico.draw.connect(func() -> void:
		ThemePalette.draw_vector_icon(clk_ico, clk_ico.size * 0.5, 6.2, "clock", ThemePalette.CYAN_GLOW)
	)
	clk_hb.add_child(clk_ico)
	_turn_clock_lbl = Label.new()
	_turn_clock_lbl.text = "01:15"
	_turn_clock_lbl.add_theme_font_size_override("font_size", 12)
	_turn_clock_lbl.add_theme_color_override("font_color", ThemePalette.CYAN_GLOW)
	clk_hb.add_child(_turn_clock_lbl)
	pill_hbox.add_child(_turn_clock_pill)

	_sub_choice_row = HBoxContainer.new()
	_sub_choice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_sub_choice_row.add_theme_constant_override("separation", 8)
	_sub_choice_row.visible = false
	center_pill_holder.add_child(_sub_choice_row)

	_right_circle_btn = Button.new()
	_right_circle_btn.custom_minimum_size = Vector2(42, 42)
	ThemePalette.style_circle_icon_button(_right_circle_btn, ThemePalette.GREEN_CTA, Color("#9EF074"), 21)
	ThemePalette.set_button_vector_icon(_right_circle_btn, "check", Color.WHITE, 0.36)
	_right_circle_btn.pressed.connect(_on_right_circle_pressed)
	ctrl_bar.add_child(_right_circle_btn)

	# Valg-bjælke lige over kortbakken til dobbeltkort (1/14, ♥/8, ♥/13), så knapperne er store og tydelige!
	_dual_choice_bar = PanelContainer.new()
	_dual_choice_bar.z_index = 20
	_dual_choice_bar.visible = false
	_dual_choice_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dual_choice_bar.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(Color("#042652"), ThemePalette.CYAN_GLOW, 10, 2, 6)
	)
	var d_margin := MarginContainer.new()
	d_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_margin.add_theme_constant_override("margin_left", 10)
	d_margin.add_theme_constant_override("margin_right", 10)
	d_margin.add_theme_constant_override("margin_top", 6)
	d_margin.add_theme_constant_override("margin_bottom", 6)
	_dual_choice_bar.add_child(d_margin)
	_dual_choice_hbox = HFlowContainer.new()
	_dual_choice_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dual_choice_hbox.alignment = FlowContainer.ALIGNMENT_CENTER
	_dual_choice_hbox.add_theme_constant_override("h_separation", 8)
	_dual_choice_hbox.add_theme_constant_override("v_separation", 6)
	d_margin.add_child(_dual_choice_hbox)
	root_vbox.add_child(_dual_choice_bar)

	# 6. Nederste kortbakke (Skifter til gul #F5C414 i byttefasen, mørkeblå i turfasen!)
	_bottom_tray_bg = PanelContainer.new()
	_bottom_tray_bg.z_index = 20
	_bottom_tray_bg.custom_minimum_size = Vector2(0, 178)
	_set_bottom_tray_yellow(false)
	root_vbox.add_child(_bottom_tray_bg)

	var tray_m := MarginContainer.new()
	tray_m.add_theme_constant_override("margin_left", 10)
	tray_m.add_theme_constant_override("margin_right", 10)
	tray_m.add_theme_constant_override("margin_top", 8)
	tray_m.add_theme_constant_override("margin_bottom", 12)
	_bottom_tray_bg.add_child(tray_m)

	_cards_hbox = HBoxContainer.new()
	_cards_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_hbox.add_theme_constant_override("separation", 10)
	tray_m.add_child(_cards_hbox)

	_build_quick_chat_popup()


## Returnerer hvilket logisk sæde (0..3) der vises i skærmhjørne `visual_slot` (0=SV, 1=NV, 2=NØ, 3=SØ),
## så du i Online-spil ALTID selv sidder nederst til venstre (0=SV) og din makker øverst til højre (2=NØ)!
func _seat_for_visual_corner(visual_slot: int) -> int:
	var persp: int = _online_my_seat if _is_online_match else 0
	return posmod(persp + visual_slot, GameTypes.PLAYER_COUNT)


## Custom-tegnet spiller-hjørnepanel (avatar + navn + grøn statusprik + de 4 små [1]-kortikoner + hurtig-chat taleboble!)
func _create_corner_player_hud(visual_slot: int, align_right: bool) -> Control:
	var ctrl := Control.new()
	ctrl.custom_minimum_size = Vector2(150, 56)
	ctrl.draw.connect(func() -> void:
		var seat_id: int = _seat_for_visual_corner(visual_slot)
		var font: Font = ThemeDB.fallback_font
		var w: float = ctrl.size.x
		var av_r: float = 23.0
		var av_center: Vector2 = Vector2(w - av_r - 2.0, 27.0) if align_right else Vector2(av_r + 2.0, 27.0)
		var ring_col: Color = ThemePalette.primary(seat_id)
		var is_hum: bool = (engine.player_controllers[seat_id] == GameTypes.PlayerController.HUMAN)
		var aid: String = _seat_avatar_ids[seat_id] if seat_id < _seat_avatar_ids.size() else "default"
		var ab64: String = _seat_avatar_b64s[seat_id] if seat_id < _seat_avatar_b64s.size() else ""
		var is_open_seat: bool = false
		if _is_online_match and seat_id < _online_seats_meta.size():
			var sm_c: Dictionary = _online_seats_meta[seat_id]
			var smode_c: String = String(sm_c.get("seat_mode", ""))
			if smode_c == "open_online" or (smode_c == "online_friend" and String(sm_c.get("uid", "")).strip_edges().is_empty()):
				is_open_seat = true

		if is_open_seat:
			ctrl.draw_circle(av_center, av_r, ring_col)
			ctrl.draw_circle(av_center, av_r * 0.86, Color("#041E42"))
			ctrl.draw_line(av_center + Vector2(-av_r * 0.34, 0), av_center + Vector2(av_r * 0.34, 0), ThemePalette.CYAN_GLOW, 2.5, true)
			ctrl.draw_line(av_center + Vector2(0, -av_r * 0.34), av_center + Vector2(0, av_r * 0.34), ThemePalette.CYAN_GLOW, 2.5, true)
		else:
			ThemePalette.draw_avatar(ctrl, av_center, av_r, ring_col, is_hum, engine.player_personas[seat_id], aid, ab64)

		var is_turn: bool = (
			(engine.phase == GameTypes.Phase.PLAYER_TURN and engine.current_player == seat_id)
			or (engine.phase == GameTypes.Phase.EXCHANGE_PHASE and _exchange_active_human == seat_id)
		)
		var name_col: Color = ThemePalette.YELLOW_TEXT if is_turn else Color.WHITE
		var p_name: String = engine.player_names[seat_id]

		var text_x: float = 4.0 if align_right else (av_r * 2.0 + 10.0)
		var text_w: float = w - av_r * 2.0 - 14.0
		ctrl.draw_string(
			font,
			Vector2(text_x, 20.0),
			p_name,
			HORIZONTAL_ALIGNMENT_RIGHT if align_right else HORIZONTAL_ALIGNMENT_LEFT,
			text_w,
			15,
			name_col
		)

		# 4 små [1]-kortikoner (og tomme mørke felter når kort er brugt!)
		var cards_left: int = engine.hands[seat_id].size()
		var mw: float = 14.0
		var mh: float = 20.0
		var gap: float = 3.0
		var total_cards_w: float = 4.0 * mw + 3.0 * gap
		var start_cx: float = (w - av_r * 2.0 - 10.0 - total_cards_w) if align_right else (av_r * 2.0 + 10.0)

		# 3D-farvekugle ved aktiv spillers kortikoner (nøjagtig som i videoen 00:15, 00:19 og 00:22!)
		if is_turn:
			var dot_pos := Vector2((start_cx - 10.0) if align_right else (start_cx + total_cards_w + 10.0), 37.0)
			ctrl.draw_circle(dot_pos + Vector2(0, 1.2), 5.4, Color(0, 0, 0, 0.35))
			ctrl.draw_circle(dot_pos, 5.2, ring_col)
			ctrl.draw_circle(dot_pos + Vector2(-1.5, -1.6), 1.8, Color(1, 1, 1, 0.80))

		for ci in range(4):
			var crect := Rect2(Vector2(start_cx + float(ci) * (mw + gap), 27.0), Vector2(mw, mh))
			if ci < cards_left:
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color.WHITE
				sb.set_corner_radius_all(2)
				ctrl.draw_style_box(sb, crect)
				ctrl.draw_circle(crect.get_center(), mw * 0.34, ThemePalette.CARD_CHARCOAL)
				ctrl.draw_string(font, crect.get_center() + Vector2(-mw * 0.5, 3.5), "1", HORIZONTAL_ALIGNMENT_CENTER, mw, 9, Color.WHITE)
			else:
				ctrl.draw_rect(crect, Color(0.01, 0.08, 0.18, 0.55))

		# Tegn aktiv hurtig-chat / vektor-smiley taleboble ved spillerens portræt!
		if seat_id < _active_chat_texts.size() and not _active_chat_texts[seat_id].is_empty():
			if Time.get_ticks_msec() < _active_chat_until_ms[seat_id]:
				var cmsg: String = _active_chat_texts[seat_id]
				var is_vec_emo: bool = (cmsg.begins_with("[emo_") and cmsg.ends_with("]"))
				var max_bw: float = maxf(62.0, w - av_r * 2.0 - 16.0)
				var tw_est: float = 54.0 if is_vec_emo else clampf(float(cmsg.length()) * 8.2 + 22.0, 62.0, max_bw)
				var bx: float = (w - av_r * 2.0 - 8.0 - tw_est) if align_right else (av_r * 2.0 + 8.0)
				var by: float = 11.0
				var brect := Rect2(Vector2(bx, by), Vector2(tw_est, 32.0))
				var bsb := StyleBoxFlat.new()
				bsb.bg_color = Color("#FFFFFF")
				bsb.border_color = ring_col
				bsb.set_border_width_all(2)
				bsb.set_corner_radius_all(14)
				ctrl.draw_style_box(bsb, brect)
				if is_vec_emo:
					var emo_kind: String = cmsg.substr(1, cmsg.length() - 2)
					ThemePalette.draw_vector_icon(ctrl, brect.get_center(), 12.5, emo_kind)
				else:
					ctrl.draw_string(
						font,
						Vector2(bx + 6.0, by + 21.0),
						cmsg,
						HORIZONTAL_ALIGNMENT_CENTER,
						tw_est - 12.0,
						14,
						Color("#08203E")
					)
			else:
				_active_chat_texts[seat_id] = ""
	)
	return ctrl


func _set_bottom_tray_yellow(yellow_mode: bool) -> void:
	var sb := StyleBoxFlat.new()
	if yellow_mode:
		sb.bg_color = ThemePalette.YELLOW_TRAY
		sb.border_color = Color("#DFA904")
	else:
		sb.bg_color = Color(0.01, 0.10, 0.24, 0.75)
		sb.border_color = Color(ThemePalette.CYAN_LINE, 0.38)
	sb.border_width_top = 2
	_bottom_tray_bg.add_theme_stylebox_override("panel", sb)


func _connect_all_signals() -> void:
	_lobby_screen.open_settings_requested.connect(func() -> void: _settings_modal.open_modal())
	_lobby_screen.open_rules_requested.connect(func() -> void: _settings_modal.show_rules_popup())
	_lobby_screen.open_new_game_requested.connect(func() -> void:
		_new_game_modal.open_modal(
			String(save_mgr.profile.get("name", "Mig")),
			int(save_mgr.profile.get("level", 0)),
			save_mgr,
			firebase
		)
	)
	_lobby_screen.open_auth_modal_requested.connect(func() -> void:
		_auth_modal.open_modal(firebase)
	)
	_lobby_screen.open_edit_profile_requested.connect(func() -> void:
		_profile_avatar_modal.open_modal(save_mgr, firebase)
	)
	_lobby_screen.logout_requested.connect(func() -> void:
		firebase.logout()
		_sync_local_seat_avatars()
		_lobby_screen.refresh_from_save(save_mgr)
	)
	_lobby_screen.splash_finished.connect(func() -> void:
		if _lobby_screen.visible and not save_mgr.is_logged_in() and not bool(save_mgr.profile.get("guest_acknowledged", false)):
			_auth_modal.open_modal(firebase)
	)
	_lobby_screen.resume_saved_game_requested.connect(_on_resume_saved_game)
	_lobby_screen.delete_saved_game_requested.connect(func(gid: String) -> void:
		save_mgr.remove_active_game(gid)
		_lobby_screen.refresh_from_save(save_mgr)
	)
	_lobby_screen.open_online_match_requested.connect(_on_open_online_match)
	_lobby_screen.join_open_match_requested.connect(_on_join_open_match_from_lobby)
	_lobby_screen.delete_online_match_requested.connect(func(mid: String) -> void:
		await firebase.delete_online_match(mid)
		_lobby_screen.refresh_from_save(save_mgr)
	)
	_lobby_screen.leave_online_match_requested.connect(func(mid: String) -> void:
		await firebase.leave_online_match_to_bot(mid)
		_lobby_screen.refresh_from_save(save_mgr)
	)
	_lobby_screen.join_room_code_requested.connect(_on_join_room_by_code)
	_lobby_screen.profile_name_changed.connect(func(nm: String) -> void:
		save_mgr.profile["name"] = nm
		save_mgr.save_all()
		if save_mgr.is_logged_in():
			firebase.push_own_profile()
		_lobby_screen.refresh_from_save(save_mgr)
	)

	firebase.auth_state_changed.connect(func(_logged: bool, _p: Dictionary) -> void:
		_sync_local_seat_avatars()
		_lobby_screen.refresh_from_save(save_mgr)
	)
	_auth_modal.auth_succeeded.connect(func() -> void:
		_sync_local_seat_avatars()
		_lobby_screen.refresh_from_save(save_mgr)
		if not _pending_join_match_id.is_empty() and save_mgr.is_logged_in():
			var pid: String = _pending_join_match_id
			_pending_join_match_id = ""
			_join_open_match_by_id(pid)
	)
	_profile_avatar_modal.profile_saved.connect(func() -> void:
		_sync_local_seat_avatars()
		_lobby_screen.refresh_from_save(save_mgr)
		_redraw_all_corners()
	)

	_new_game_modal.start_match_requested.connect(_on_start_new_match)
	_new_game_modal.start_online_match_requested.connect(_on_start_new_online_match)
	_new_game_modal.require_login_requested.connect(func() -> void: _auth_modal.open_modal(firebase))
	_settings_modal.settings_changed.connect(_on_settings_changed)
	_pass_overlay.ready_pressed.connect(_on_pass_curtain_dismissed)

	_board_view.piece_tapped.connect(_on_board_piece_tapped)
	_board_view.destination_tapped.connect(_on_board_destination_tapped)

	engine.cards_dealt.connect(_on_engine_cards_dealt)
	engine.exchange_completed.connect(_on_engine_exchange_completed)
	engine.move_resolving.connect(_on_engine_move_resolving)
	engine.round_ended.connect(_on_engine_round_ended)
	engine.game_over.connect(_on_engine_game_over)


# ---------------------------------------------------------------------------
# Lobby <-> Spilleskærm Navigation & Indstillinger
# ---------------------------------------------------------------------------

func _on_settings_changed(new_s: Dictionary) -> void:
	for k in new_s.keys():
		save_mgr.settings[k] = new_s[k]
	save_mgr.save_all()
	sfx.muted = not bool(save_mgr.settings.get("sound", true))
	_update_control_buttons()


func _sync_local_seat_avatars() -> void:
	_seat_avatar_ids = [
		String(save_mgr.profile.get("avatar_id", "default")),
		"default",
		"default",
		"default",
	]
	_seat_avatar_b64s = [
		String(save_mgr.profile.get("avatar_b64", "")),
		"",
		"",
		"",
	]


func _sync_online_seat_avatars(seats_meta: Array[Dictionary]) -> void:
	_seat_avatar_ids = ["default", "default", "default", "default"]
	_seat_avatar_b64s = ["", "", "", ""]
	for i in range(mini(4, seats_meta.size())):
		var sm: Dictionary = seats_meta[i]
		_seat_avatar_ids[i] = String(sm.get("avatar_id", "default"))
		_seat_avatar_b64s[i] = String(sm.get("avatar_b64", ""))


func _on_lobby_poll_tick() -> void:
	if _lobby_screen != null and _lobby_screen.visible and not _online_sync_in_flight:
		firebase.refresh_my_online_matches()


func _on_start_new_match(
	names: Array[String],
	controllers: Array[GameTypes.PlayerController],
	personas: Array[GameTypes.BotPersona],
	match_title: String
) -> void:
	_session_gen += 1
	_is_online_match = false
	_online_match_id = ""
	_online_room_code = ""
	_online_poll_timer.stop()
	_turn_clock_timer.stop()
	if _turn_clock_pill != null:
		_turn_clock_pill.visible = false
	_bot_thinking = false
	_sync_local_seat_avatars()
	_board_view.set_perspective_seat(0)
	_board_view.reset_animation_state()
	_lobby_screen.visible = false
	_win_modal.visible = false
	_pass_overlay.visible = false
	_game_screen.visible = true

	_last_revealed_human = -1
	_clear_selection_and_preview()

	engine.configure_game(names, controllers, personas, 0, match_title)
	_board_view.set_center_card(null)
	_board_view.sync_board_instant(engine.board)
	engine.start_game()
	save_mgr.upsert_active_game(engine)
	_process_exchange_step()


func _on_start_new_online_match(
	names: Array[String],
	controllers: Array[GameTypes.PlayerController],
	personas: Array[GameTypes.BotPersona],
	seats_meta: Array[Dictionary],
	time_control: String,
	match_title: String
) -> void:
	if not save_mgr.is_logged_in():
		_auth_modal.open_modal(firebase)
		return

	_session_gen += 1
	_bot_thinking = false
	_online_game_over_handled = false
	_board_view.reset_animation_state()

	engine.configure_game(names, controllers, personas, 0, match_title)
	engine.start_game()
	# Lad AI-bots vælge deres kortbytte med det samme før oprettelse i Firestore!
	for p in range(GameTypes.PLAYER_COUNT):
		if engine.player_controllers[p] == GameTypes.PlayerController.BOT and not engine.has_player_locked_exchange(p):
			var bc: CardData = BotAI.choose_exchange_card(engine.board, p, engine.get_hand(p), engine.player_personas[p])
			if bc != null:
				engine.submit_exchange_card(p, bc.id)

	_lobby_screen.set_room_status_message("Opretter online-rum i Firebase...")
	var created: Dictionary = await firebase.create_online_match(engine, seats_meta, time_control)
	_lobby_screen.set_room_status_message("")
	if not bool(created.get("ok", false)):
		_lobby_screen.set_room_status_message(String(created.get("error", "Kunne ikke oprette online-kamp.")))
		return

	var doc_d: Dictionary = created["doc"] as Dictionary
	await firebase.refresh_my_online_matches()
	_enter_online_match_from_doc(doc_d, true)


func _on_join_room_by_code(room_code: String) -> void:
	if not save_mgr.is_logged_in():
		_auth_modal.open_modal(firebase)
		return
	_lobby_screen.set_room_status_message("Søger efter rum #%s..." % room_code)
	var res: Dictionary = await firebase.join_match_by_code(room_code)
	if not bool(res.get("ok", false)):
		_lobby_screen.set_room_status_message(String(res.get("error", "Kunne ikke deltage i rum.")))
		return
	_lobby_screen.set_room_status_message("")
	_enter_online_match_from_doc(res["match_doc"] as Dictionary, false)


func _on_join_open_match_from_lobby(match_doc: Dictionary) -> void:
	var mid: String = String(match_doc.get("match_id", ""))
	if mid.is_empty():
		return
	if not save_mgr.is_logged_in():
		_pending_join_match_id = mid
		_auth_modal.open_modal(firebase)
		return
	await _join_open_match_by_id(mid)


func _join_open_match_by_id(mid: String) -> void:
	_lobby_screen.set_room_status_message("Deltager i åbent spil...")
	var res: Dictionary = await firebase.join_match_by_id(mid)
	if not bool(res.get("ok", false)):
		_lobby_screen.set_room_status_message(String(res.get("error", "Kunne ikke deltage i spillet.")))
		await firebase.refresh_my_online_matches()
		return
	_lobby_screen.set_room_status_message("")
	_enter_online_match_from_doc(res["match_doc"] as Dictionary, false)


func _on_open_online_match(match_doc: Dictionary) -> void:
	var mid: String = String(match_doc.get("match_id", ""))
	var fresh: Dictionary = await firebase.fetch_match(mid)
	_enter_online_match_from_doc(fresh if not fresh.is_empty() else match_doc, false)


func _enter_online_match_from_doc(mdoc: Dictionary, just_created: bool) -> void:
	_session_gen += 1
	_bot_thinking = false
	_online_sync_in_flight = false
	_online_game_over_handled = false
	_board_view.reset_animation_state()

	_is_online_match = true
	_online_match_id = String(mdoc.get("match_id", ""))
	_online_room_code = String(mdoc.get("room_code", ""))
	_online_version = int(mdoc.get("version", 1))
	_online_time_control = String(mdoc.get("time_control", "LIVE"))
	_online_turn_started_at = int(mdoc.get("turn_started_at", int(Time.get_unix_time_from_system())))
	if _online_turn_started_at <= 0:
		_online_turn_started_at = int(Time.get_unix_time_from_system())
	if mdoc.has("last_chat") and mdoc["last_chat"] is Dictionary:
		_last_seen_chat_id = String((mdoc["last_chat"] as Dictionary).get("id", ""))
	else:
		_last_seen_chat_id = ""
	_online_seats_meta = FirebaseService.parse_seats_json(String(mdoc.get("seats_json", "[]")))
	_sync_online_seat_avatars(_online_seats_meta)

	var my_uid: String = String(save_mgr.profile.get("uid", ""))
	_online_my_seat = 0
	for i in range(_online_seats_meta.size()):
		if String(_online_seats_meta[i].get("uid", "")) == my_uid:
			_online_my_seat = i
			break

	# Drej hele spillepladen og de 4 hjørner, så DU altid sidder nederst til venstre lige over dine egne kort!
	_board_view.set_perspective_seat(_online_my_seat)
	_was_my_online_action = just_created
	_online_can_drive_bots = (_online_my_seat == 0 or just_created)

	var raw_eng: Variant = JSON.parse_string(String(mdoc.get("engine_json", "{}")))
	if raw_eng is Dictionary:
		engine.load_from_dict(raw_eng as Dictionary)
	_apply_online_exchange_choices_to_engine(mdoc)

	_lobby_screen.visible = false
	_win_modal.visible = false
	_pass_overlay.visible = false
	_game_screen.visible = true

	_last_revealed_human = _online_my_seat
	_clear_selection_and_preview()
	_board_view.set_center_card(engine.center_discard_card, false)
	_board_view.sync_board_instant(engine.board)
	_redraw_all_corners()

	_online_poll_timer.start()
	_turn_clock_timer.start()
	_update_turn_clock_ui()
	_refresh_online_screen_state()


func _apply_online_exchange_choices_to_engine(mdoc: Dictionary) -> void:
	if engine.phase != GameTypes.Phase.EXCHANGE_PHASE:
		return
	var ex_map: Variant = mdoc.get("exchange_choices", null)
	if ex_map is Dictionary:
		for s in range(GameTypes.PLAYER_COUNT):
			var cid: int = int((ex_map as Dictionary).get("seat_%d" % s, -1))
			if cid != -1:
				engine.exchange_selected_card_id[s] = cid


func _on_resume_saved_game(game_dict: Dictionary) -> void:
	_session_gen += 1
	_is_online_match = false
	_online_match_id = ""
	_online_room_code = ""
	_online_poll_timer.stop()
	_turn_clock_timer.stop()
	if _turn_clock_pill != null:
		_turn_clock_pill.visible = false
	_bot_thinking = false
	_sync_local_seat_avatars()
	_board_view.set_perspective_seat(0)
	_board_view.reset_animation_state()
	_lobby_screen.visible = false
	_win_modal.visible = false
	_pass_overlay.visible = false
	_game_screen.visible = true

	_last_revealed_human = -1
	_clear_selection_and_preview()

	engine.load_from_dict(game_dict)
	_board_view.set_center_card(engine.center_discard_card, false)
	_board_view.sync_board_instant(engine.board)
	_redraw_all_corners()

	if engine.phase == GameTypes.Phase.EXCHANGE_PHASE:
		_process_exchange_step()
	elif engine.phase == GameTypes.Phase.PLAYER_TURN:
		_present_current_turn()
	elif engine.phase == GameTypes.Phase.ROUND_END:
		engine.start_next_round()
		_process_exchange_step()


func _on_return_to_lobby() -> void:
	_session_gen += 1
	_bot_thinking = false
	_online_poll_timer.stop()
	_turn_clock_timer.stop()
	if _turn_clock_pill != null:
		_turn_clock_pill.visible = false
	if _chat_popup_overlay != null:
		_chat_popup_overlay.visible = false
	_board_view.reset_animation_state()
	if not _is_online_match and engine.phase != GameTypes.Phase.SETUP and engine.phase != GameTypes.Phase.GAME_OVER:
		save_mgr.upsert_active_game(engine)
	_is_online_match = false
	_game_screen.visible = false
	_pass_overlay.visible = false
	_lobby_screen.visible = true
	if save_mgr.is_logged_in():
		firebase.refresh_my_online_matches()
	_lobby_screen.refresh_from_save(save_mgr)


# ---------------------------------------------------------------------------
# Byttefasen ("Giv et kort til din partner" med gult bundfelt!)
# ---------------------------------------------------------------------------

func _on_engine_cards_dealt(_r: int) -> void:
	_clear_selection_and_preview()
	_redraw_all_corners()


func _process_exchange_step() -> void:
	if engine.phase != GameTypes.Phase.EXCHANGE_PHASE:
		return

	if _is_online_match:
		_refresh_online_screen_state()
		return

	# Lad alle AI-bots låse deres bytte-kort med det samme
	for p in range(GameTypes.PLAYER_COUNT):
		if engine.player_controllers[p] == GameTypes.PlayerController.BOT and not engine.has_player_locked_exchange(p):
			var bc: CardData = BotAI.choose_exchange_card(
				engine.board,
				p,
				engine.get_hand(p),
				engine.player_personas[p]
			)
			if bc != null:
				engine.submit_exchange_card(p, bc.id)

	if engine.phase != GameTypes.Phase.EXCHANGE_PHASE:
		return

	_exchange_active_human = -1
	for offset in range(GameTypes.PLAYER_COUNT):
		var p: int = (engine.round_starter + offset) % GameTypes.PLAYER_COUNT
		if engine.player_controllers[p] == GameTypes.PlayerController.HUMAN and not engine.has_player_locked_exchange(p):
			_exchange_active_human = p
			break

	if _exchange_active_human == -1:
		return

	_clear_selection_and_preview()
	_set_bottom_tray_yellow(true)
	_redraw_all_corners()

	var multi_human: bool = (engine.count_human_players() > 1)
	if multi_human and _last_revealed_human != _exchange_active_human:
		_render_hand_cards(engine.get_hand(_exchange_active_human), {}, -1, false)
		var partner_nm: String = engine.player_names[GameTypes.get_partner_id(_exchange_active_human)]
		_pass_overlay.show_for_player(
			_exchange_active_human,
			engine.player_names[_exchange_active_human],
			"Giv et kort til din partner (%s)." % partner_nm,
			"Vis mine kort"
		)
	else:
		_last_revealed_human = _exchange_active_human
		_render_exchange_ui(_exchange_active_human)


func _render_exchange_ui(player_id: int) -> void:
	_set_bottom_tray_yellow(true)
	var hand: Array[CardData] = engine.get_hand(player_id)
	var all_ok: Dictionary = {}
	for c in hand:
		all_ok[c.id] = true

	var code_tag: String = (" (Rum #%s)" % _online_room_code) if _is_online_match else ""
	if _preview_exchange_card_id != -1:
		_status_pill_lbl.text = "Godkend eller fortryd"
	else:
		_status_pill_lbl.text = "Giv et kort til din partner%s" % code_tag

	_cards_hbox.modulate = Color.WHITE
	_render_hand_cards(hand, all_ok, _preview_exchange_card_id, true)
	_update_control_buttons()


func _on_engine_exchange_completed(_records: Array[Dictionary]) -> void:
	_exchange_active_human = -1
	_set_bottom_tray_yellow(false)
	if not _is_online_match:
		save_mgr.upsert_active_game(engine)
		_present_current_turn()


# ---------------------------------------------------------------------------
# Spiller-tur ("Vælg et kort" -> "Godkend eller fortryd")
# ---------------------------------------------------------------------------

func _present_current_turn() -> void:
	if engine.phase != GameTypes.Phase.PLAYER_TURN:
		return

	if _is_online_match:
		_refresh_online_screen_state()
		return

	_clear_selection_and_preview()
	_set_bottom_tray_yellow(false)
	_board_view.set_center_card(engine.center_discard_card, false)
	_board_view.sync_board_instant(engine.board)
	_board_view.clear_highlights()
	_redraw_all_corners()

	var p: int = engine.current_player
	if engine.player_controllers[p] == GameTypes.PlayerController.BOT:
		_status_pill_lbl.text = "Venter på %s" % engine.player_names[p]
		_cards_hbox.modulate = Color(0.45, 0.50, 0.58, 1.0)
		if engine.count_human_players() == 1:
			_render_hand_cards(engine.get_hand(0), {}, -1, true)
		else:
			_render_hand_cards(engine.get_hand(p), {}, -1, false)
		_update_control_buttons()
		_schedule_bot_turn(p)
		return

	_cards_hbox.modulate = Color.WHITE

	var multi_human: bool = (engine.count_human_players() > 1)
	if multi_human and _last_revealed_human != p:
		_render_hand_cards(engine.get_hand(p), {}, -1, false)
		_pass_overlay.show_for_player(p, engine.player_names[p], "Det er din tur!", "Vis mine kort")
	else:
		_last_revealed_human = p
		_render_human_turn_ui(p)


func _refresh_online_screen_state() -> void:
	if not _is_online_match:
		return

	_board_view.set_center_card(engine.center_discard_card, false)
	_board_view.sync_board_instant(engine.board)
	_board_view.clear_highlights()
	_redraw_all_corners()

	if engine.phase == GameTypes.Phase.GAME_OVER:
		_turn_clock_timer.stop()
		if _turn_clock_pill != null:
			_turn_clock_pill.visible = false
		if not _online_game_over_handled:
			_online_game_over_handled = true
			_on_engine_game_over(engine.winning_team)
		return

	var is_now_my_action: bool = false
	if engine.phase == GameTypes.Phase.EXCHANGE_PHASE and not engine.has_player_locked_exchange(_online_my_seat):
		is_now_my_action = true
	elif engine.phase == GameTypes.Phase.PLAYER_TURN and engine.current_player == _online_my_seat:
		is_now_my_action = true

	if is_now_my_action and not _was_my_online_action:
		sfx.play_your_turn()
		_pulse_your_turn_indicator()
	_was_my_online_action = is_now_my_action
	_update_turn_clock_ui()

	if engine.phase == GameTypes.Phase.EXCHANGE_PHASE:
		var open_n: int = FirebaseService.count_open_seats(_online_seats_meta)
		_clear_sub_choice_buttons()
		if not engine.has_player_locked_exchange(_online_my_seat):
			_exchange_active_human = _online_my_seat
			_render_exchange_ui(_online_my_seat)
			if open_n > 0 and _preview_exchange_card_id == -1:
				_status_pill_lbl.text = "Giv et kort (Venter på %d spiller%s)" % [open_n, "e" if open_n != 1 else ""]
		else:
			_exchange_active_human = -1
			_set_bottom_tray_yellow(false)
			if open_n > 0:
				_status_pill_lbl.text = "Venter på %d spiller%s på Spil-siden (#%s)" % [open_n, "e" if open_n != 1 else "", _online_room_code]
			else:
				_status_pill_lbl.text = "Venter på kortbytte (Rum #%s)" % _online_room_code
			_cards_hbox.modulate = Color(0.45, 0.50, 0.58, 1.0)
			_render_hand_cards(engine.get_hand(_online_my_seat), {}, -1, true)
			_update_control_buttons()

		# Hvis værten (Sæde 0) ikke vil vente på flere mennesker, kan resterende '+'-pladser fyldes med robotter med 1 klik!
		if open_n > 0 and _online_my_seat == 0 and not _online_sync_in_flight:
			var fill_btn := Button.new()
			fill_btn.text = "Start nu (fyld %d åb%s plads%s med robotter)" % [
				open_n,
				"ne" if open_n != 1 else "en",
				"er" if open_n != 1 else "",
			]
			fill_btn.custom_minimum_size = Vector2(260, 38)
			fill_btn.add_theme_font_size_override("font_size", 13)
			ThemePalette.style_outline_button(fill_btn, ThemePalette.CYAN_GLOW, Color("#05336B"))
			fill_btn.pressed.connect(_on_fill_open_seats_with_bots_pressed)
			_dual_choice_hbox.add_child(fill_btn)
			_dual_choice_bar.visible = true
		return

	if engine.phase == GameTypes.Phase.PLAYER_TURN:
		var cp: int = engine.current_player
		if cp == _online_my_seat:
			_clear_selection_and_preview()
			_set_bottom_tray_yellow(false)
			_cards_hbox.modulate = Color.WHITE
			_render_human_turn_ui(_online_my_seat)
		else:
			_clear_selection_and_preview()
			_set_bottom_tray_yellow(false)
			_status_pill_lbl.text = "Venter på %s (Rum #%s)" % [engine.player_names[cp], _online_room_code]
			_cards_hbox.modulate = Color(0.45, 0.50, 0.58, 1.0)
			_render_hand_cards(engine.get_hand(_online_my_seat), {}, -1, true)
			_update_control_buttons()
			if engine.player_controllers[cp] == GameTypes.PlayerController.BOT and _online_can_drive_bots:
				_schedule_bot_turn(cp)


func _on_fill_open_seats_with_bots_pressed() -> void:
	if not _is_online_match or _online_sync_in_flight:
		return
	_online_sync_in_flight = true
	_status_pill_lbl.text = "Indsætter robotter på ledige pladser..."
	var res: Dictionary = await firebase.fill_open_seats_with_bots(_online_match_id)
	_online_sync_in_flight = false
	if bool(res.get("ok", false)) and res.has("match_doc"):
		var mdoc: Dictionary = res["match_doc"] as Dictionary
		_online_version = int(mdoc.get("version", _online_version))
		_online_seats_meta = FirebaseService.parse_seats_json(String(mdoc.get("seats_json", "[]")))
		_sync_online_seat_avatars(_online_seats_meta)
		var raw_e: Variant = JSON.parse_string(String(mdoc.get("engine_json", "{}")))
		if raw_e is Dictionary:
			engine.load_from_dict(raw_e as Dictionary)
		_apply_online_exchange_choices_to_engine(mdoc)
		_online_can_drive_bots = true
	_refresh_online_screen_state()


func _on_pass_curtain_dismissed() -> void:
	if engine.phase == GameTypes.Phase.EXCHANGE_PHASE and _exchange_active_human != -1:
		_last_revealed_human = _exchange_active_human
		_render_exchange_ui(_exchange_active_human)
	elif engine.phase == GameTypes.Phase.PLAYER_TURN:
		_last_revealed_human = engine.current_player
		_render_human_turn_ui(engine.current_player)


func _render_human_turn_ui(player_id: int) -> void:
	var hand: Array[CardData] = engine.get_hand(player_id)
	var playable_map: Dictionary = {}
	var any_legal: bool = false

	for c in hand:
		var ok: bool = MoveValidator.has_legal_move_for_card(engine.board, player_id, c.kind)
		playable_map[c.id] = ok
		if ok:
			any_legal = true

	_render_hand_cards(hand, playable_map, _selected_card_id, true)

	if not any_legal:
		_status_pill_lbl.text = "Ingen træk — kast kort og pas tur"
		_clear_sub_choice_buttons()
		var fold_btn := Button.new()
		fold_btn.text = "Ingen mulige træk — Kast kort og pas tur    "
		fold_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fold_btn.custom_minimum_size = Vector2(280, 42)
		fold_btn.add_theme_font_size_override("font_size", 15)
		ThemePalette.style_green_cta(fold_btn)
		fold_btn.draw.connect(func() -> void:
			ThemePalette.draw_vector_icon(fold_btn, Vector2(fold_btn.size.x - 24.0, fold_btn.size.y * 0.5), 8.5, "check", Color.WHITE)
		)
		fold_btn.pressed.connect(func() -> void: _on_right_circle_pressed())
		_dual_choice_hbox.add_child(fold_btn)
		_dual_choice_bar.visible = true
	elif _has_pending_preview:
		_status_pill_lbl.text = "Godkend eller fortryd"
	elif _seven_active:
		_status_pill_lbl.text = "Fordel 7 (%d tilbage)" % _seven_remaining
	elif _selected_card_id != -1:
		var sel_c: CardData = engine.find_card_in_hand(player_id, _selected_card_id)
		if sel_c != null and sel_c.kind == GameTypes.CardKind.SWAP:
			if _focused_piece_id != -1:
				_status_pill_lbl.text = "Vælg brik at bytte med"
			else:
				_status_pill_lbl.text = "Vælg først din egen brik"
		else:
			_status_pill_lbl.text = "Vælg træk på pladen"
	else:
		_status_pill_lbl.text = "Vælg et kort"

	_update_control_buttons()


func _render_hand_cards(
	cards: Array[CardData],
	playable_map: Dictionary,
	selected_id: int,
	face_up: bool
) -> void:
	for child in _cards_hbox.get_children():
		child.queue_free()

	var avail_w: float = maxf(320.0, size.x - 36.0)
	var cw: float = clampf((avail_w - 30.0) / 4.0, 74.0, 118.0)
	var ch: float = cw * 1.44

	for c in cards:
		var w := CardWidget.new()
		w.custom_minimum_size = Vector2(cw, ch)
		var can_play: bool = playable_map.get(c.id, true)
		w.setup_card(c, face_up, can_play, c.id == selected_id)
		w.card_pressed.connect(_on_card_widget_pressed)
		_cards_hbox.add_child(w)


func _schedule_bot_turn(bot_player: int) -> void:
	if _bot_thinking:
		return
	_bot_thinking = true
	var captured_gen: int = _session_gen
	var speed_mult: float = 2.4 if bool(save_mgr.settings.get("fast_speed", false)) else 1.0
	var wait_s: float = 0.42 / speed_mult
	get_tree().create_timer(wait_s).timeout.connect(func() -> void:
		if captured_gen != _session_gen:
			return
		_bot_thinking = false
		if engine.phase != GameTypes.Phase.PLAYER_TURN or engine.current_player != bot_player:
			return
		var choice: Dictionary = BotAI.choose_best_turn_move(
			engine.board,
			bot_player,
			engine.get_hand(bot_player),
			engine.player_personas[bot_player]
		)
		if choice.is_empty():
			engine.fold_hand(bot_player)
		else:
			var c: CardData = choice["card"] as CardData
			var act: MoveAction = choice["action"] as MoveAction
			if not engine.play_move(bot_player, c.id, act):
				# Sikkerhedsnet så spillet aldrig kan låse på en bot-tur
				var fallback_played: bool = false
				for hc in engine.get_hand(bot_player):
					var f_moves: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(engine.board, bot_player, hc.kind)
					if not f_moves.is_empty() and engine.play_move(bot_player, hc.id, f_moves[0]):
						fallback_played = true
						break
				if not fallback_played:
					engine.fold_hand(bot_player)
	)


# ---------------------------------------------------------------------------
# Kortvalg, Preview ("Godkend eller fortryd") og Knapperne ⟲ / ✕ / ✓
# ---------------------------------------------------------------------------

func _on_card_widget_pressed(card_id: int) -> void:
	if _board_view.is_animating() or _pass_overlay.visible or _online_sync_in_flight:
		return

	# Byttefase: vælg kort til makker -> tryk ✓ for at godkende (konsistent med resten af spillet!)
	if engine.phase == GameTypes.Phase.EXCHANGE_PHASE and _exchange_active_human != -1:
		if _is_online_match and _exchange_active_human != _online_my_seat:
			return
		sfx.play_card()
		if _preview_exchange_card_id == card_id:
			_preview_exchange_card_id = -1
		else:
			_preview_exchange_card_id = card_id
		_render_exchange_ui(_exchange_active_human)
		return

	if engine.phase != GameTypes.Phase.PLAYER_TURN:
		return

	var p: int = engine.current_player
	if _is_online_match and p != _online_my_seat:
		return
	if engine.player_controllers[p] != GameTypes.PlayerController.HUMAN:
		return

	var card: CardData = engine.find_card_in_hand(p, card_id)
	if card == null or not MoveValidator.has_legal_move_for_card(engine.board, p, card.kind):
		return

	sfx.play_card()
	if _selected_card_id == card_id and not _has_pending_preview:
		_clear_selection_and_preview()
		_board_view.set_center_card(engine.center_discard_card, false)
		_board_view.sync_board_instant(engine.board)
		_render_human_turn_ui(p)
		return

	_clear_selection_and_preview()
	_selected_card_id = card_id
	_board_view.set_center_card(card, true)
	_board_view.sync_board_instant(engine.board)

	if card.is_seven_split():
		var all_seven: Array[MoveAction] = MoveValidator.enumerate_seven_moves(engine.board, p, 4)
		if all_seven.size() == 1:
			# Kun 1 brik/mulighed for alle 7 skridt -> direkte i "Godkend eller fortryd"!
			_enter_action_preview(p, card, all_seven[0])
			return
		_start_seven_builder(p)
		_render_human_turn_ui(p)
		return

	var legal_moves: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(engine.board, p, card.kind)

	# Hvis alle lovlige træk er ren Hjem-udrykning til samme ♥-startfelt (som på skærmbillede 9!),
	# går vi straks i visuel Preview ("Godkend eller fortryd")!
	var all_same_spawn: bool = not legal_moves.is_empty()
	for m in legal_moves:
		if m.move_type != GameTypes.MoveType.SPAWN:
			all_same_spawn = false
			break

	if legal_moves.size() == 1 or all_same_spawn:
		_enter_action_preview(p, card, legal_moves[0])
		return

	_populate_dual_card_bar_if_needed(p, card, legal_moves)
	_show_card_move_targets(p, card, legal_moves)
	_render_human_turn_ui(p)


func _enter_action_preview(player_id: int, card: CardData, action: MoveAction) -> void:
	_has_pending_preview = true
	_preview_action = action
	_clear_sub_choice_buttons()

	var preview_b: BoardState = engine.board.clone()
	preview_b.apply_move(action)
	_board_view.set_center_card(card, true)
	_board_view.clear_highlights()
	var second_pid: int = action.target_piece_id if action.move_type == GameTypes.MoveType.SWAP else -1
	_board_view.sync_board_instant(preview_b, action.piece_id, second_pid)
	_render_human_turn_ui(player_id)


## Viser store, tydelige valgknapper ved dobbeltkort (1/14, ♥/8, ♥/13), når begge funktioner er lovlige!
func _populate_dual_card_bar_if_needed(
	player_id: int,
	card: CardData,
	all_moves: Array[MoveAction]
) -> void:
	_clear_sub_choice_buttons()
	if not (card.kind in [
		GameTypes.CardKind.ONE_OR_FOURTEEN,
		GameTypes.CardKind.HEART_OR_EIGHT,
		GameTypes.CardKind.HEART_OR_THIRTEEN,
	]):
		return

	var has_spawn: bool = false
	var step_buckets: Dictionary = {}
	for m in all_moves:
		if m.move_type == GameTypes.MoveType.SPAWN:
			has_spawn = true
		else:
			step_buckets[m.steps_used] = true

	var option_count: int = (1 if has_spawn else 0) + step_buckets.size()
	if option_count < 2:
		return

	if has_spawn:
		_add_dual_mode_button(player_id, card, -1, "    Start brik ud")

	var sorted_steps: Array = step_buckets.keys()
	sorted_steps.sort()
	for st_val in sorted_steps:
		var st_int: int = int(st_val)
		_add_dual_mode_button(player_id, card, st_int, "Ryk %d %s" % [st_int, "felt" if st_int == 1 else "felter"])

	_dual_choice_bar.visible = true


func _add_dual_mode_button(
	player_id: int,
	card: CardData,
	mode_val: int,
	label_txt: String
) -> void:
	var btn := Button.new()
	btn.text = label_txt
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(130, 42)
	btn.add_theme_font_size_override("font_size", 16)
	var is_active: bool = (_dual_mode_filter == mode_val)
	if is_active:
		ThemePalette.style_green_cta(btn)
	else:
		ThemePalette.style_outline_button(btn, ThemePalette.CYAN_GLOW, Color("#05326B"))
	if mode_val == -1:
		btn.draw.connect(func() -> void:
			ThemePalette.draw_vector_icon(btn, Vector2(24.0, btn.size.y * 0.5), 9.0, "heart", Color.WHITE)
		)
	btn.pressed.connect(func() -> void:
		sfx.play_card()
		_dual_mode_filter = mode_val
		var filtered: Array[MoveAction] = _get_filtered_moves(player_id, card)
		var all_sp: bool = not filtered.is_empty()
		for fm in filtered:
			if fm.move_type != GameTypes.MoveType.SPAWN:
				all_sp = false
				break
		if filtered.size() == 1 or all_sp:
			_enter_action_preview(player_id, card, filtered[0])
			return
		_populate_dual_card_bar_if_needed(player_id, card, MoveValidator.get_legal_moves_for_card(engine.board, player_id, card.kind))
		_show_card_move_targets(player_id, card, filtered)
		_render_human_turn_ui(player_id)
	)
	_dual_choice_hbox.add_child(btn)


func _get_filtered_moves(player_id: int, card: CardData) -> Array[MoveAction]:
	var raw: Array[MoveAction] = MoveValidator.get_legal_moves_for_card(engine.board, player_id, card.kind)
	if _dual_mode_filter == -2:
		return raw
	var out: Array[MoveAction] = []
	for m in raw:
		if _dual_mode_filter == -1 and m.move_type == GameTypes.MoveType.SPAWN:
			out.append(m)
		elif _dual_mode_filter > 0 and m.move_type != GameTypes.MoveType.SPAWN and m.steps_used == _dual_mode_filter:
			out.append(m)
	return out


func _show_card_move_targets(
	player_id: int,
	card: CardData,
	moves: Array[MoveAction]
) -> void:
	var selectable_ids: Array[int] = []
	var seen_p: Dictionary = {}
	for m in moves:
		if not seen_p.has(m.piece_id):
			seen_p[m.piece_id] = true
			selectable_ids.append(m.piece_id)

	if selectable_ids.size() == 1:
		_focused_piece_id = selectable_ids[0]

	if card.kind == GameTypes.CardKind.SWAP:
		_clear_sub_choice_buttons()
		if _focused_piece_id != -1:
			var swap_targets: Array[int] = []
			var tiles_sw: Array[Dictionary] = []
			var target_owner_counts: Dictionary = {}
			for m_cnt in moves:
				if m_cnt.piece_id == _focused_piece_id:
					var op_c: PieceState = engine.board.get_piece(m_cnt.target_piece_id)
					target_owner_counts[op_c.owner] = int(target_owner_counts.get(op_c.owner, 0)) + 1

			# Hvis spilleren har 2+ egne brikker ude, vis lille "Skift brik"-knap
			if selectable_ids.size() > 1:
				var chg_btn := Button.new()
				chg_btn.text = "    Anden egen brik"
				chg_btn.custom_minimum_size = Vector2(126, 38)
				chg_btn.add_theme_font_size_override("font_size", 13)
				ThemePalette.style_outline_button(chg_btn, ThemePalette.CYAN_LINE, Color("#042248"))
				chg_btn.draw.connect(func() -> void:
					ThemePalette.draw_vector_icon(chg_btn, Vector2(16.0, chg_btn.size.y * 0.5), 7.5, "replay", ThemePalette.CYAN_GLOW)
				)
				chg_btn.pressed.connect(func() -> void:
					sfx.play_card()
					_focused_piece_id = -1
					_show_card_move_targets(player_id, card, moves)
					_render_human_turn_ui(player_id)
				)
				_dual_choice_hbox.add_child(chg_btn)

			for m in moves:
				var other_id: int = -1
				if m.piece_id == _focused_piece_id:
					other_id = m.target_piece_id
				elif m.target_piece_id == _focused_piece_id:
					other_id = m.piece_id
				if other_id != -1 and not swap_targets.has(other_id):
					swap_targets.append(other_id)
					var op: PieceState = engine.board.get_piece(other_id)
					tiles_sw.append({
						"zone": int(GameTypes.Zone.TRACK),
						"owner": op.owner,
						"index": op.index,
						"step_tag": 0,
						"badge": "SWAP",
					})
					var captured_swap_m: MoveAction = m
					var sbtn := Button.new()
					var col_nm: String = GameTypes.PLAYER_COLOR_NAMES[op.owner]
					if int(target_owner_counts.get(op.owner, 0)) > 1:
						sbtn.text = "    %s (%s)" % [col_nm, _describe_track_wedge(op.index)]
					else:
						sbtn.text = "    Byt med %s" % col_nm
					sbtn.custom_minimum_size = Vector2(124, 38)
					sbtn.add_theme_font_size_override("font_size", 13)
					ThemePalette.style_outline_button(sbtn, ThemePalette.primary(op.owner), Color("#05326B"))
					var sw_col: Color = ThemePalette.primary(op.owner)
					sbtn.draw.connect(func() -> void:
						ThemePalette.draw_vector_icon(sbtn, Vector2(17.0, sbtn.size.y * 0.5), 8.0, "swap", sw_col)
					)
					sbtn.pressed.connect(func() -> void:
						sfx.play_card()
						_enter_action_preview(player_id, card, captured_swap_m)
					)
					_dual_choice_hbox.add_child(sbtn)
			if _dual_choice_hbox.get_child_count() > 0:
				_dual_choice_bar.visible = true
			_board_view.set_highlights(selectable_ids, _focused_piece_id, tiles_sw, swap_targets)
		else:
			# Flere af spillerens egne brikker er ude -> vælg først hvilken af dine egne brikker der skal byttes
			for own_idx in range(selectable_ids.size()):
				var own_pid: int = selectable_ids[own_idx]
				var own_p: PieceState = engine.board.get_piece(own_pid)
				var obtn := Button.new()
				obtn.text = "Din %s brik (%s)" % [GameTypes.PLAYER_COLOR_NAMES[own_p.owner], _describe_track_wedge(own_p.index)]
				obtn.custom_minimum_size = Vector2(140, 38)
				obtn.add_theme_font_size_override("font_size", 13)
				ThemePalette.style_outline_button(obtn, ThemePalette.primary(own_p.owner), Color("#05326B"))
				obtn.pressed.connect(func() -> void:
					sfx.play_card()
					_focused_piece_id = own_pid
					_show_card_move_targets(player_id, card, moves)
					_render_human_turn_ui(player_id)
				)
				_dual_choice_hbox.add_child(obtn)
			if _dual_choice_hbox.get_child_count() > 0:
				_dual_choice_bar.visible = true
			_board_view.set_highlights(selectable_ids, -1, [])
		return

	var controlled_owner: int = engine.board.get_controlled_owner(player_id)
	var tiles: Array[Dictionary] = []
	var seen_t: Dictionary = {}

	for m in moves:
		if _focused_piece_id != -1 and m.piece_id != _focused_piece_id:
			continue
		var tk: String = "%d:%d:%d" % [int(m.dest_zone), m.dest_index, m.steps_used]
		if seen_t.has(tk):
			continue
		seen_t[tk] = true
		var b_txt: String = ""
		if m.move_type == GameTypes.MoveType.SPAWN:
			b_txt = "♥"
		elif card.kind in [
			GameTypes.CardKind.ONE_OR_FOURTEEN,
			GameTypes.CardKind.HEART_OR_EIGHT,
			GameTypes.CardKind.HEART_OR_THIRTEEN,
		]:
			b_txt = "+%d" % m.steps_used
		tiles.append({
			"zone": int(m.dest_zone),
			"owner": controlled_owner,
			"index": m.dest_index,
			"step_tag": m.steps_used,
			"badge": b_txt,
		})

	_board_view.set_highlights(selectable_ids, _focused_piece_id, tiles)


func _on_board_piece_tapped(piece_id: int) -> void:
	if engine.phase != GameTypes.Phase.PLAYER_TURN or _selected_card_id == -1 or _has_pending_preview:
		return

	var p: int = engine.current_player
	var card: CardData = engine.find_card_in_hand(p, _selected_card_id)
	if card == null:
		return

	if _seven_active:
		_focused_piece_id = piece_id
		_refresh_seven_ui(p)
		return

	var moves: Array[MoveAction] = _get_filtered_moves(p, card)

	if card.kind == GameTypes.CardKind.SWAP:
		if _focused_piece_id != -1 and _focused_piece_id != piece_id:
			for m in moves:
				if (m.piece_id == _focused_piece_id and m.target_piece_id == piece_id) or (m.target_piece_id == _focused_piece_id and m.piece_id == piece_id):
					_enter_action_preview(p, card, m)
					return
		var can_focus_own: bool = false
		for m_own in moves:
			if m_own.piece_id == piece_id:
				can_focus_own = true
				break
		if can_focus_own:
			_focused_piece_id = piece_id
			_show_card_move_targets(p, card, moves)
			_render_human_turn_ui(p)
		return

	var p_moves: Array[MoveAction] = []
	for m in moves:
		if m.piece_id == piece_id:
			p_moves.append(m)

	if p_moves.size() == 1:
		_enter_action_preview(p, card, p_moves[0])
	elif p_moves.size() > 1:
		_focused_piece_id = piece_id
		_show_card_move_targets(p, card, moves)
		_status_pill_lbl.text = "Vælg %d eller %d herunder (eller tryk på feltet)" % [p_moves[0].steps_used, p_moves[1].steps_used]


func _on_board_destination_tapped(
	zone: GameTypes.Zone,
	_owner_id: int,
	index: int,
	step_tag: int
) -> void:
	if engine.phase != GameTypes.Phase.PLAYER_TURN or _selected_card_id == -1 or _has_pending_preview:
		return

	var p: int = engine.current_player
	var card: CardData = engine.find_card_in_hand(p, _selected_card_id)
	if card == null:
		return

	if _seven_active:
		_apply_seven_submove(p, zone, index, step_tag)
		return

	var moves: Array[MoveAction] = _get_filtered_moves(p, card)

	if card.kind == GameTypes.CardKind.SWAP and _focused_piece_id != -1:
		for m in moves:
			var other_id: int = m.target_piece_id if m.piece_id == _focused_piece_id else (m.piece_id if m.target_piece_id == _focused_piece_id else -1)
			if other_id != -1 and engine.board.get_piece(other_id).index == index:
				_enter_action_preview(p, card, m)
				return
		return

	for m in moves:
		if _focused_piece_id != -1 and m.piece_id != _focused_piece_id:
			continue
		if m.dest_zone == zone and m.dest_index == index and (step_tag == 0 or m.steps_used == step_tag):
			_enter_action_preview(p, card, m)
			return


# ---------------------------------------------------------------------------
# 7×1 interaktiv opbygning med fortryd (✕) og godkend (✓)
# ---------------------------------------------------------------------------

func _start_seven_builder(player_id: int) -> void:
	_seven_active = true
	_seven_remaining = 7
	_seven_preview_board = engine.board.clone()
	_seven_used_pieces.clear()
	_seven_undo_stack.clear()
	_focused_piece_id = -1
	_board_view.sync_board_instant(_seven_preview_board)
	_refresh_seven_ui(player_id)


func _refresh_seven_ui(player_id: int) -> void:
	var team_won_early: bool = _seven_preview_board.is_team_winner(GameTypes.get_team_id(player_id))
	if _seven_remaining == 0 or team_won_early:
		var compiled: Array[Dictionary] = []
		for entry in _seven_undo_stack:
			compiled.append((entry["sub_move"] as Dictionary).duplicate(true))
		_has_pending_preview = true
		_preview_action = MoveAction.create_seven(compiled)
		_board_view.clear_highlights()
		_render_human_turn_ui(player_id)
		return

	var subs: Array[Dictionary] = MoveValidator.get_valid_seven_submoves(
		_seven_preview_board,
		player_id,
		_seven_remaining,
		_seven_used_pieces
	)

	var sel_ids: Array[int] = []
	var seen_p: Dictionary = {}
	for s in subs:
		var pid: int = int(s["piece_id"])
		if not seen_p.has(pid):
			seen_p[pid] = true
			sel_ids.append(pid)

	if _focused_piece_id != -1 and not seen_p.has(_focused_piece_id):
		_focused_piece_id = -1
	if sel_ids.size() == 1:
		_focused_piece_id = sel_ids[0]

	var tiles: Array[Dictionary] = []
	var ctrl_owner: int = _seven_preview_board.get_controlled_owner(player_id)
	if _focused_piece_id != -1:
		for s in subs:
			if int(s["piece_id"]) != _focused_piece_id:
				continue
			tiles.append({
				"zone": int(s["dest_zone"]),
				"owner": ctrl_owner,
				"index": int(s["dest_index"]),
				"step_tag": int(s["steps"]),
				"badge": "+%d" % int(s["steps"]),
			})

	_board_view.set_highlights(sel_ids, _focused_piece_id, tiles)
	_render_human_turn_ui(player_id)


func _apply_seven_submove(player_id: int, zone: GameTypes.Zone, index: int, step_tag: int) -> void:
	if _focused_piece_id == -1:
		return
	var subs: Array[Dictionary] = MoveValidator.get_valid_seven_submoves(
		_seven_preview_board,
		player_id,
		_seven_remaining,
		_seven_used_pieces
	)
	for s in subs:
		if (
			int(s["piece_id"]) == _focused_piece_id
			and int(s["dest_zone"]) == int(zone)
			and int(s["dest_index"]) == index
			and (step_tag == 0 or int(s["steps"]) == step_tag)
		):
			sfx.play_step()
			var clean_sub: Dictionary = {
				"piece_id": int(s["piece_id"]),
				"steps": int(s["steps"]),
				"dest_zone": int(s["dest_zone"]),
				"dest_index": int(s["dest_index"]),
				"step_path": (s["step_path"] as Array[Dictionary]).duplicate(true),
			}
			_seven_undo_stack.append({
				"sub_move": clean_sub,
				"board_before": _seven_preview_board.clone(),
				"used_before": _seven_used_pieces.duplicate(),
			})
			_seven_preview_board = (s["resulting_board"] as BoardState).clone()
			_seven_used_pieces[_focused_piece_id] = true
			_seven_remaining -= int(s["steps"])
			_focused_piece_id = -1
			_board_view.sync_board_instant(_seven_preview_board, int(clean_sub["piece_id"]))
			_refresh_seven_ui(player_id)
			return


# ---------------------------------------------------------------------------
# Venstre (⟲ / ✕) og Højre (✓) Cirkulære Knapper
# ---------------------------------------------------------------------------

func _update_control_buttons() -> void:
	if engine.phase == GameTypes.Phase.EXCHANGE_PHASE and _exchange_active_human != -1:
		var has_ex: bool = (_preview_exchange_card_id != -1)
		_left_circle_btn.visible = has_ex
		ThemePalette.style_circle_icon_button(_left_circle_btn, Color("#B93524"), Color("#FF9A8B"), 21)
		ThemePalette.set_button_vector_icon(_left_circle_btn, "close", Color.WHITE, 0.34)
		_right_circle_btn.visible = has_ex
		return

	if engine.phase != GameTypes.Phase.PLAYER_TURN:
		_left_circle_btn.visible = false
		_right_circle_btn.visible = false
		return

	var p: int = engine.current_player
	if _is_online_match and p != _online_my_seat:
		_left_circle_btn.visible = false
		_right_circle_btn.visible = false
		return
	var is_hum: bool = (engine.player_controllers[p] == GameTypes.PlayerController.HUMAN)
	if not is_hum:
		_left_circle_btn.visible = false
		_right_circle_btn.visible = false
		return

	var has_legal: bool = engine.current_player_has_legal_move()
	if not has_legal:
		_left_circle_btn.visible = false
		_right_circle_btn.visible = true
		return

	if _has_pending_preview or _seven_active or _selected_card_id != -1:
		_left_circle_btn.visible = true
		ThemePalette.style_circle_icon_button(_left_circle_btn, Color("#B93524"), Color("#FF9A8B"), 21)
		ThemePalette.set_button_vector_icon(_left_circle_btn, "close", Color.WHITE, 0.34)
		_right_circle_btn.visible = _has_pending_preview
	else:
		var can_replay: bool = (
			bool(save_mgr.settings.get("show_last_move", true))
			and not engine.last_move_replay.is_empty()
		)
		_left_circle_btn.visible = can_replay
		ThemePalette.style_circle_icon_button(_left_circle_btn, Color("#031B3B"), ThemePalette.CYAN_LINE, 21)
		ThemePalette.set_button_vector_icon(_left_circle_btn, "replay", Color.WHITE, 0.35)
		_right_circle_btn.visible = false


func _on_left_circle_pressed() -> void:
	if _board_view.is_animating():
		return

	if engine.phase == GameTypes.Phase.EXCHANGE_PHASE:
		_preview_exchange_card_id = -1
		_render_exchange_ui(_exchange_active_human)
		return

	if _seven_active and not _seven_undo_stack.is_empty():
		# Fortryd seneste del-træk af 7'eren!
		sfx.play_card()
		_has_pending_preview = false
		_preview_action = null
		var last: Dictionary = _seven_undo_stack.pop_back()
		var sm: Dictionary = last["sub_move"] as Dictionary
		_seven_preview_board = (last["board_before"] as BoardState).clone()
		_seven_used_pieces = (last["used_before"] as Dictionary).duplicate()
		_seven_remaining += int(sm["steps"])
		_focused_piece_id = int(sm["piece_id"])
		_board_view.sync_board_instant(_seven_preview_board)
		_refresh_seven_ui(engine.current_player)
		return

	if _has_pending_preview or _selected_card_id != -1:
		sfx.play_card()
		_clear_selection_and_preview()
		_board_view.set_center_card(engine.center_discard_card, false)
		_board_view.sync_board_instant(engine.board)
		_board_view.clear_highlights()
		_render_human_turn_ui(engine.current_player)
		return

	# "⟲ Vis seneste træk": Genafspil det seneste træk på brættet!
	if not engine.last_move_replay.is_empty():
		var captured_gen: int = _session_gen
		var before_b: BoardState = BoardState.from_dict(engine.last_move_replay["board_before"] as Dictionary)
		var after_b: BoardState = BoardState.from_dict(engine.last_move_replay["board_after"] as Dictionary)
		var rep: Dictionary = engine.last_move_replay["board_report"] as Dictionary
		_board_view.sync_board_instant(before_b)
		var spd: float = 2.2 if bool(save_mgr.settings.get("fast_speed", false)) else 1.0
		_board_view.animate_move_resolution(after_b, rep, sfx, spd, func() -> void:
			if captured_gen != _session_gen:
				return
			_board_view.sync_board_instant(engine.board)
			_render_human_turn_ui(engine.current_player)
		)


func _describe_track_wedge(track_idx: int) -> String:
	var n: int = GameTypes.get_wedge_number(track_idx)
	if n > 0:
		return "felt %d" % n
	if GameTypes.get_start_tile_owner(track_idx) != -1:
		return "startfelt"
	return "målpil"


func _on_right_circle_pressed() -> void:
	if _board_view.is_animating():
		return
	_confirm_pending_action()


func _confirm_pending_action() -> void:
	if _online_sync_in_flight:
		return

	if engine.phase == GameTypes.Phase.EXCHANGE_PHASE and _exchange_active_human != -1 and _preview_exchange_card_id != -1:
		sfx.play_card()
		var p_ex: int = _exchange_active_human
		var cid_ex: int = _preview_exchange_card_id
		_preview_exchange_card_id = -1

		if _is_online_match:
			_online_sync_in_flight = true
			_exchange_active_human = -1
			engine.exchange_selected_card_id[p_ex] = cid_ex
			_status_pill_lbl.text = "Sender kort til partner..."
			_update_control_buttons()
			var ex_res: Dictionary = await firebase.submit_online_exchange_choice(_online_match_id, p_ex, cid_ex)
			_online_sync_in_flight = false
			if bool(ex_res.get("ok", false)) and ex_res.has("match_doc"):
				var mdoc: Dictionary = ex_res["match_doc"] as Dictionary
				_online_version = int(mdoc.get("version", _online_version))
				var raw_e: Variant = JSON.parse_string(String(mdoc.get("engine_json", "{}")))
				if raw_e is Dictionary:
					engine.load_from_dict(raw_e as Dictionary)
				_apply_online_exchange_choices_to_engine(mdoc)
				if engine.phase == GameTypes.Phase.PLAYER_TURN:
					_online_can_drive_bots = true
			_refresh_online_screen_state()
			return

		engine.submit_exchange_card(p_ex, cid_ex)
		if engine.phase == GameTypes.Phase.EXCHANGE_PHASE:
			_process_exchange_step()
		return

	if engine.phase != GameTypes.Phase.PLAYER_TURN:
		return

	var p: int = engine.current_player
	if _is_online_match and p != _online_my_seat:
		return
	if not engine.current_player_has_legal_move():
		sfx.play_card()
		if _is_online_match:
			_online_can_drive_bots = true
		engine.fold_hand(p)
		return

	if _has_pending_preview and _preview_action != null and _selected_card_id != -1:
		var cid: int = _selected_card_id
		var act: MoveAction = _preview_action
		# Gendan brættet før trækket, så Tween-animationen hopper synligt felt for felt!
		_board_view.sync_board_instant(engine.board)
		_clear_selection_and_preview()
		if _is_online_match:
			_online_can_drive_bots = true
		engine.play_move(p, cid, act)


func _clear_selection_and_preview() -> void:
	_selected_card_id = -1
	_focused_piece_id = -1
	_dual_mode_filter = -2
	_has_pending_preview = false
	_preview_action = null
	_preview_exchange_card_id = -1
	_seven_active = false
	_seven_remaining = 7
	_seven_preview_board = null
	_seven_used_pieces.clear()
	_seven_undo_stack.clear()
	_clear_sub_choice_buttons()


func _clear_sub_choice_buttons() -> void:
	if _sub_choice_row != null:
		for ch in _sub_choice_row.get_children():
			ch.queue_free()
		_sub_choice_row.visible = false
	if _dual_choice_hbox != null:
		for ch2 in _dual_choice_hbox.get_children():
			ch2.queue_free()
	if _dual_choice_bar != null:
		_dual_choice_bar.visible = false


# ---------------------------------------------------------------------------
# Afvikling af træk, rundeskift og sejr
# ---------------------------------------------------------------------------

func _on_engine_move_resolving(resolution: Dictionary) -> void:
	_clear_selection_and_preview()
	_redraw_all_corners()
	_update_control_buttons()

	var res_type: String = String(resolution.get("type", "move"))
	var p_id: int = int(resolution.get("player_id", 0))
	var spd: float = 2.4 if bool(save_mgr.settings.get("fast_speed", false)) else 1.0

	var captured_gen: int = _session_gen
	if res_type == "fold":
		_board_view.set_center_card(engine.center_discard_card, false)
		_status_pill_lbl.text = "%s kaster kortene" % engine.player_names[p_id]
		get_tree().create_timer(0.45 / spd).timeout.connect(func() -> void:
			if captured_gen != _session_gen:
				return
			_finalize_resolved_turn_step()
		)
		return

	var card: CardData = resolution["card"] as CardData
	var report: Dictionary = resolution["board_report"] as Dictionary
	_status_pill_lbl.text = "Udfører træk..."
	_cards_hbox.modulate = Color(0.45, 0.50, 0.58, 1.0)
	_board_view.set_center_card(card, false)

	_board_view.animate_move_resolution(
		engine.board,
		report,
		sfx,
		spd,
		func() -> void:
			if captured_gen != _session_gen:
				return
			_finalize_resolved_turn_step()
	)


func _finalize_resolved_turn_step() -> void:
	engine.complete_resolve()

	if _is_online_match:
		# Hvis runden netop sluttede i et online-spil, starter vi straks næste runde (og låser bots' kortbytte)
		# i samme atomare Firestore-opdatering, så ingen klienter nogensinde hænger i ROUND_END!
		if engine.phase == GameTypes.Phase.ROUND_END:
			engine.start_next_round()
			for bp in range(GameTypes.PLAYER_COUNT):
				if engine.player_controllers[bp] == GameTypes.PlayerController.BOT and not engine.has_player_locked_exchange(bp):
					var bc: CardData = BotAI.choose_exchange_card(engine.board, bp, engine.get_hand(bp), engine.player_personas[bp])
					if bc != null:
						engine.submit_exchange_card(bp, bc.id)

		# Stop bot-kørsel på denne klient så snart turen når frem til et andet online menneske!
		if engine.phase == GameTypes.Phase.PLAYER_TURN and engine.player_controllers[engine.current_player] == GameTypes.PlayerController.HUMAN and engine.current_player != _online_my_seat:
			_online_can_drive_bots = false

		_online_version += 1
		_online_sync_in_flight = true
		var pushed: Dictionary = await firebase.push_match_engine_state(_online_match_id, engine, _online_version)
		_online_sync_in_flight = false
		if bool(pushed.get("ok", false)) and pushed.has("match_doc"):
			var md: Dictionary = pushed["match_doc"] as Dictionary
			_online_version = maxi(_online_version, int(md.get("version", _online_version)))
			_online_turn_started_at = int(md.get("turn_started_at", int(Time.get_unix_time_from_system())))
		else:
			_online_turn_started_at = int(Time.get_unix_time_from_system())
		_refresh_online_screen_state()
		return

	save_mgr.upsert_active_game(engine)
	if engine.phase == GameTypes.Phase.PLAYER_TURN:
		_present_current_turn()


func _on_online_match_poll_tick() -> void:
	if not _is_online_match or not _game_screen.visible or _online_sync_in_flight or _board_view.is_animating() or _bot_thinking:
		return

	var captured_gen: int = _session_gen
	var mdoc: Dictionary = await firebase.fetch_match(_online_match_id)
	if captured_gen != _session_gen or mdoc.is_empty() or _online_sync_in_flight or _board_view.is_animating():
		return

	# Tjek hurtig-chat / emoji-reaktioner fra medspillere ved bordet (uanset om version ændrede sig!)
	if mdoc.has("last_chat") and mdoc["last_chat"] is Dictionary:
		var lc: Dictionary = mdoc["last_chat"] as Dictionary
		var cid_str: String = String(lc.get("id", ""))
		if not cid_str.is_empty() and cid_str != _last_seen_chat_id:
			_last_seen_chat_id = cid_str
			var c_seat: int = clampi(int(lc.get("seat", 0)), 0, 3)
			var c_txt: String = String(lc.get("text", "")).strip_edges()
			if not c_txt.is_empty() and c_seat != _online_my_seat:
				_show_seat_chat_bubble(c_seat, c_txt, true)

	if mdoc.has("turn_started_at"):
		var r_ts: int = int(mdoc.get("turn_started_at", 0))
		if r_ts > 0:
			_online_turn_started_at = r_ts
	if mdoc.has("time_control"):
		_online_time_control = String(mdoc.get("time_control", _online_time_control))

	var remote_ver: int = int(mdoc.get("version", 0))
	var remote_seats: Array[Dictionary] = FirebaseService.parse_seats_json(String(mdoc.get("seats_json", "[]")))
	if not remote_seats.is_empty():
		_online_seats_meta = remote_seats
		_sync_online_seat_avatars(_online_seats_meta)

	if remote_ver <= _online_version:
		# Tjek dog om en anden spiller har låst sit kortbytte uden versions-hop
		if engine.phase == GameTypes.Phase.EXCHANGE_PHASE:
			_apply_online_exchange_choices_to_engine(mdoc)
			_redraw_all_corners()
		return

	var prev_replay: Dictionary = engine.last_move_replay.duplicate(true)
	_online_version = remote_ver
	var raw_eng: Variant = JSON.parse_string(String(mdoc.get("engine_json", "{}")))
	if not (raw_eng is Dictionary):
		return

	engine.load_from_dict(raw_eng as Dictionary)
	_apply_online_exchange_choices_to_engine(mdoc)
	_redraw_all_corners()

	var my_uid: String = String(save_mgr.profile.get("uid", ""))
	var last_actor: String = String(mdoc.get("last_actor_uid", ""))

	# Afspil modstanderens/makkerens seneste træk levende på brættet før vi skifter tur!
	if (
		last_actor != my_uid
		and not engine.last_move_replay.is_empty()
		and JSON.stringify(engine.last_move_replay) != JSON.stringify(prev_replay)
		and engine.last_move_replay.has("board_before")
		and engine.last_move_replay.has("board_after")
		and engine.last_move_replay.has("board_report")
	):
		var before_b: BoardState = BoardState.from_dict(engine.last_move_replay["board_before"] as Dictionary)
		var after_b: BoardState = BoardState.from_dict(engine.last_move_replay["board_after"] as Dictionary)
		var rep: Dictionary = engine.last_move_replay["board_report"] as Dictionary
		if engine.last_move_replay.has("card") and engine.last_move_replay["card"] is Dictionary:
			_board_view.set_center_card(CardData.from_dict(engine.last_move_replay["card"] as Dictionary), false)
		_board_view.sync_board_instant(before_b)
		var spd: float = 2.0 if bool(save_mgr.settings.get("fast_speed", false)) else 1.0
		_board_view.animate_move_resolution(after_b, rep, sfx, spd, func() -> void:
			if captured_gen != _session_gen:
				return
			_refresh_online_screen_state()
		)
		return

	_refresh_online_screen_state()


func _on_engine_round_ended(_round_num: int) -> void:
	if _is_online_match:
		return
	var captured_gen: int = _session_gen
	_status_pill_lbl.text = "Deler nye kort ud..."
	var spd: float = 2.4 if bool(save_mgr.settings.get("fast_speed", false)) else 1.0
	get_tree().create_timer(0.55 / spd).timeout.connect(func() -> void:
		if captured_gen != _session_gen:
			return
		if engine.phase == GameTypes.Phase.ROUND_END:
			engine.start_next_round()
			save_mgr.upsert_active_game(engine)
			_process_exchange_step()
	)


func _on_engine_game_over(winner_team: int) -> void:
	sfx.play_win()
	var my_seat: int = _online_my_seat if _is_online_match else 0
	var my_won: bool = (GameTypes.get_team_id(my_seat) == winner_team)

	if _is_online_match:
		_online_game_over_handled = true
		_online_poll_timer.stop()
		save_mgr.record_completed_game(my_won)
		if save_mgr.is_logged_in():
			firebase.push_own_profile()
	else:
		save_mgr.remove_active_game(engine.game_id)
		save_mgr.record_completed_game(my_won)
		for s in range(GameTypes.PLAYER_COUNT):
			if s != 0 and engine.player_controllers[s] == GameTypes.PlayerController.HUMAN:
				save_mgr.record_participant_result(engine.player_names[s], GameTypes.get_team_id(s) == winner_team)

	_redraw_all_corners()
	_status_pill_lbl.text = "Spillet er slut"
	_left_circle_btn.visible = false
	_right_circle_btn.visible = false

	# Kort pause med "Spillet er slut" som i videoen (00:26 -> 00:27), før podie & konfetti vises!
	get_tree().create_timer(0.65).timeout.connect(func() -> void:
		_win_modal.show_victory(engine, winner_team, _seat_avatar_ids, _seat_avatar_b64s)
	)


func _redraw_all_corners() -> void:
	for w in _corner_widgets:
		if w != null:
			w.queue_redraw()


# ---------------------------------------------------------------------------
# Hurtig-chat / Emojis (💬), Synligt Tur-ur (⏱), "Din tur!"-puls & Gæst Forlad
# ---------------------------------------------------------------------------

func _build_quick_chat_popup() -> void:
	_chat_popup_overlay = ColorRect.new()
	_chat_popup_overlay.z_index = 90
	_chat_popup_overlay.color = Color(0.0, 0.03, 0.09, 0.60)
	_chat_popup_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_chat_popup_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chat_popup_overlay.visible = false
	_chat_popup_overlay.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_chat_popup_overlay.visible = false
	)
	_game_screen.add_child(_chat_popup_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_popup_overlay.add_child(center)

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(332, 0)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(ThemePalette.MODAL_NAVY, ThemePalette.CYAN_LINE, 10, 2, 16)
	)
	center.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	box.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var ttl := Label.new()
	ttl.text = "Hurtig-chat & Smileys"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 18)
	ttl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	hdr.add_child(ttl)

	var close_b := Button.new()
	close_b.custom_minimum_size = Vector2(34, 34)
	ThemePalette.style_circle_icon_button(close_b, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 17)
	ThemePalette.set_button_vector_icon(close_b, "close", Color.WHITE, 0.34)
	close_b.pressed.connect(func() -> void: _chat_popup_overlay.visible = false)
	hdr.add_child(close_b)

	var emoji_row := HBoxContainer.new()
	emoji_row.alignment = BoxContainer.ALIGNMENT_CENTER
	emoji_row.add_theme_constant_override("separation", 8)
	vb.add_child(emoji_row)

	var emo_kinds: Array[String] = ["emo_smile", "emo_laugh", "emo_heart", "emo_wow", "emo_sweat", "emo_wink"]
	for ek in emo_kinds:
		var cap_ek: String = ek
		var eb := Button.new()
		eb.custom_minimum_size = Vector2(46, 46)
		ThemePalette.style_outline_button(eb, ThemePalette.CYAN_LINE, Color("#042652"))
		ThemePalette.set_button_vector_icon(eb, cap_ek, Color.WHITE, 0.38)
		eb.pressed.connect(func() -> void: _send_quick_chat_reaction("[%s]" % cap_ek))
		emoji_row.add_child(eb)

	var phrase_grid := GridContainer.new()
	phrase_grid.columns = 2
	phrase_grid.add_theme_constant_override("h_separation", 8)
	phrase_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(phrase_grid)

	var phrases: Array[String] = [
		"Godt spillet!",
		"Tak makker!",
		"Ups!",
		"Av for den!",
		"Kom så!",
		"Held og lykke!",
	]
	for ph in phrases:
		var cap_ph: String = ph
		var pb := Button.new()
		pb.text = cap_ph
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(142, 38)
		pb.add_theme_font_size_override("font_size", 13)
		ThemePalette.style_outline_button(pb, ThemePalette.CYAN_GLOW, Color("#05336B"))
		pb.pressed.connect(func() -> void: _send_quick_chat_reaction(cap_ph))
		phrase_grid.add_child(pb)

	_chat_leave_guest_btn = Button.new()
	_chat_leave_guest_btn.text = "    Forlad spil (lad robot overtage min plads)"
	_chat_leave_guest_btn.custom_minimum_size = Vector2(0, 40)
	_chat_leave_guest_btn.add_theme_font_size_override("font_size", 13)
	AuthModal._style_solid_colored_button(_chat_leave_guest_btn, Color("#C63B22"))
	_chat_leave_guest_btn.draw.connect(func() -> void:
		ThemePalette.draw_vector_icon(_chat_leave_guest_btn, Vector2(22.0, _chat_leave_guest_btn.size.y * 0.5), 8.5, "leave", Color.WHITE)
	)
	_chat_leave_guest_btn.pressed.connect(_on_leave_online_match_from_board)
	_chat_leave_guest_btn.visible = false
	vb.add_child(_chat_leave_guest_btn)


func _open_quick_chat_popup() -> void:
	if _chat_popup_overlay == null:
		return
	if _chat_leave_guest_btn != null:
		# Vis "Forlad spil til robot" for gæster i et online-spil (værten har ✕ i lobbyen)
		_chat_leave_guest_btn.visible = (_is_online_match and _online_my_seat != 0 and engine.phase != GameTypes.Phase.GAME_OVER)
	_chat_popup_overlay.visible = true


func _send_quick_chat_reaction(msg: String) -> void:
	if _chat_popup_overlay != null:
		_chat_popup_overlay.visible = false
	var my_seat: int = _online_my_seat if _is_online_match else 0
	_show_seat_chat_bubble(my_seat, msg, true)

	if _is_online_match and not _online_match_id.is_empty():
		firebase.send_match_reaction(_online_match_id, my_seat, msg)
	else:
		# Hyggelig bot-respons i offline-spil!
		var partner_s: int = GameTypes.get_partner_id(0)
		if engine.player_controllers[partner_s] == GameTypes.PlayerController.BOT:
			var captured_gen: int = _session_gen
			get_tree().create_timer(0.95).timeout.connect(func() -> void:
				if captured_gen != _session_gen or _is_online_match or not _game_screen.visible:
					return
				var replies: Array[String] = ["[emo_smile]", "[emo_heart]", "Tak makker!", "Kom så!"]
				_show_seat_chat_bubble(partner_s, replies[randi() % replies.size()], true)
			)


func _show_seat_chat_bubble(seat_id: int, msg: String, play_sound: bool = true) -> void:
	var s: int = posmod(seat_id, GameTypes.PLAYER_COUNT)
	_active_chat_texts[s] = msg
	_active_chat_until_ms[s] = Time.get_ticks_msec() + 4200
	if play_sound:
		sfx.play_chat()
	_redraw_all_corners()
	var captured_gen: int = _session_gen
	get_tree().create_timer(4.3).timeout.connect(func() -> void:
		if captured_gen != _session_gen:
			return
		_redraw_all_corners()
	)


func _on_leave_online_match_from_board() -> void:
	if _chat_popup_overlay != null:
		_chat_popup_overlay.visible = false
	if not _is_online_match or _online_match_id.is_empty():
		return
	var mid: String = _online_match_id
	_on_return_to_lobby()
	await firebase.leave_online_match_to_bot(mid)
	_lobby_screen.refresh_from_save(save_mgr)


func _pulse_your_turn_indicator() -> void:
	if _status_pill_lbl == null:
		return
	_status_pill_lbl.pivot_offset = _status_pill_lbl.size * 0.5
	var tw: Tween = create_tween()
	tw.tween_property(_status_pill_lbl, "scale", Vector2(1.14, 1.14), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_status_pill_lbl, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _get_turn_limit_seconds() -> int:
	match _online_time_control.strip_edges().to_upper():
		"12":
			return 12 * 3600
		"24":
			return 24 * 3600
		"48":
			return 48 * 3600
		_:
			return 75 # LIVE = 75 sekunder pr. træk / kortbytte


func _update_turn_clock_ui() -> void:
	if _turn_clock_pill == null or _turn_clock_lbl == null:
		return
	if not _is_online_match or not _game_screen.visible or engine.phase == GameTypes.Phase.GAME_OVER:
		_turn_clock_pill.visible = false
		return
	var open_n: int = FirebaseService.count_open_seats(_online_seats_meta)
	if open_n > 0:
		_turn_clock_pill.visible = false
		return

	_turn_clock_pill.visible = true
	var now_u: int = int(Time.get_unix_time_from_system())
	var limit_s: int = _get_turn_limit_seconds()
	var elapsed: int = maxi(0, now_u - _online_turn_started_at)
	var rem: int = maxi(0, limit_s - elapsed)

	if limit_s <= 300:
		var mm: int = int(rem / 60)
		var ss: int = rem % 60
		_turn_clock_lbl.text = "%02d:%02d" % [mm, ss]
		if rem <= 10:
			_turn_clock_lbl.add_theme_color_override("font_color", Color("#FF6E59"))
		elif rem <= 25:
			_turn_clock_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
		else:
			_turn_clock_lbl.add_theme_color_override("font_color", ThemePalette.CYAN_GLOW)
	else:
		var hrs: int = int(rem / 3600)
		var mins: int = int((rem % 3600) / 60)
		if hrs > 0:
			_turn_clock_lbl.text = "%dt %02dm" % [hrs, mins]
		else:
			_turn_clock_lbl.text = "%dm" % mins
		_turn_clock_lbl.add_theme_color_override("font_color", ThemePalette.CYAN_GLOW)


func _on_turn_clock_tick() -> void:
	if not _is_online_match or not _game_screen.visible or engine.phase == GameTypes.Phase.GAME_OVER:
		return
	_update_turn_clock_ui()

	# Hvis uret løber ud (00:00) på MIN tur i et aktivt online-spil (uden åbne pladser), udfør automatisk et gyldigt træk, så spillet aldrig går i stå!
	if _online_sync_in_flight or _board_view.is_animating() or _bot_thinking:
		return
	if FirebaseService.count_open_seats(_online_seats_meta) > 0:
		return
	var now_u: int = int(Time.get_unix_time_from_system())
	var rem: int = _get_turn_limit_seconds() - maxi(0, now_u - _online_turn_started_at)
	if rem > 0:
		return

	if engine.phase == GameTypes.Phase.EXCHANGE_PHASE and not engine.has_player_locked_exchange(_online_my_seat):
		var auto_c: CardData = BotAI.choose_exchange_card(engine.board, _online_my_seat, engine.get_hand(_online_my_seat), GameTypes.BotPersona.MRS_WISE)
		if auto_c != null:
			_exchange_active_human = _online_my_seat
			_preview_exchange_card_id = auto_c.id
			_online_turn_started_at = now_u
			_on_right_circle_pressed()
	elif engine.phase == GameTypes.Phase.PLAYER_TURN and engine.current_player == _online_my_seat:
		_online_turn_started_at = now_u
		_clear_selection_and_preview()
		_online_can_drive_bots = true
		var best: Dictionary = BotAI.choose_best_turn_move(engine.board, _online_my_seat, engine.get_hand(_online_my_seat), GameTypes.BotPersona.MRS_WISE)
		if best.is_empty():
			engine.fold_hand(_online_my_seat)
		else:
			engine.play_move(_online_my_seat, (best["card"] as CardData).id, best["action"] as MoveAction)
