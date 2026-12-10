class_name NewGameModal
extends ColorRect
## 1:1 kopi af "Nyt spil" + "Vælg spiller" (Skærmbillede 5 + Video 00:09 - 00:14):
## - PAR 1 (Rød & Grøn) og PAR 2 (Blå & Gul) med rigtige profilbilleder/avatarer og "Level X"
## - TRÆKTID-vælger: LIVE | 12 | 24 | 48 + Hurtigvalg (3 Bots | 2 Bots | 1 Bot | 4 Familie)
## - "Vælg spiller" med Robotter | Spillere:
##   Under "Spillere" kan du vælge både Online-venner fra Firebase, en "Åben online-plads (Rumkode)"
##   eller lokale Pass & Play familiemedlemmer på samme skærm!

signal start_match_requested(
	names: Array[String],
	controllers: Array[GameTypes.PlayerController],
	personas: Array[GameTypes.BotPersona],
	match_title: String
)
signal start_online_match_requested(
	names: Array[String],
	controllers: Array[GameTypes.PlayerController],
	personas: Array[GameTypes.BotPersona],
	seats_meta: Array[Dictionary],
	time_control: String,
	match_title: String
)
signal require_login_requested()

var save_mgr_ref: SaveManager = null
var firebase_ref: FirebaseService = null

var _seat_filled: Array[bool] = [true, false, false, false]
var _seat_names: Array[String] = ["Mig", "Miss Peasy", "Mrs. Wise", "Mr. Average"]
var _seat_levels: Array[int] = [1, 1, 1, 1]
var _seat_controllers: Array[GameTypes.PlayerController] = [
	GameTypes.PlayerController.HUMAN,
	GameTypes.PlayerController.BOT,
	GameTypes.PlayerController.BOT,
	GameTypes.PlayerController.BOT,
]
var _seat_personas: Array[GameTypes.BotPersona] = [
	GameTypes.BotPersona.MRS_WISE,
	GameTypes.BotPersona.MISS_PEASY,
	GameTypes.BotPersona.MRS_WISE,
	GameTypes.BotPersona.MR_AVERAGE,
]
## Pr. sæde: "local_human" | "online_friend" | "open_online" | "bot"
var _seat_modes: Array[String] = ["local_human", "bot", "bot", "bot"]
var _seat_uids: Array[String] = ["", "", "", ""]
var _seat_avatar_ids: Array[String] = ["default", "default", "default", "default"]
var _seat_avatar_b64s: Array[String] = ["", "", "", ""]

var _time_options: Array[String] = ["LIVE", "12", "24", "48"]
var _selected_time_idx: int = 0
var _time_btns: Array[Button] = []
var _time_lines: Array[ColorRect] = []

var _selected_mode_idx: int = -1
var _seat_controls: Array[Control] = [null, null, null, null]
var _seat_labels: Array[Label] = [null, null, null, null]
var _seat_level_labels: Array[Label] = [null, null, null, null]
var _mode_btns: Array[Button] = []

## "Vælg spiller"-underskærmen (Robotter | Spillere)
var _choose_player_view: PanelContainer = null
var _editing_seat: int = 2
var _picker_tab: int = 0
var _tab_robot_btn: Button = null
var _tab_human_btn: Button = null
var _tab_robot_line: ColorRect = null
var _tab_human_line: ColorRect = null
var _robots_page: VBoxContainer = null
var _humans_page: VBoxContainer = null
var _family_list_vbox: VBoxContainer = null
var _new_family_edit: LineEdit = null
var _open_invite_overlay: ColorRect = null


func _ready() -> void:
	color = Color(0.0, 0.04, 0.10, 0.78)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(ThemePalette.MODAL_NAVY, ThemePalette.CYAN_LINE, 8, 2, 16)
	)
	margin.add_child(frame)

	var inner := MarginContainer.new()
	inner.add_theme_constant_override("margin_left", 18)
	inner.add_theme_constant_override("margin_right", 18)
	inner.add_theme_constant_override("margin_top", 14)
	inner.add_theme_constant_override("margin_bottom", 16)
	frame.add_child(inner)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	inner.add_child(vbox)

	# Header
	var hdr_row := HBoxContainer.new()
	vbox.add_child(hdr_row)
	var spacer_l := Control.new()
	spacer_l.custom_minimum_size = Vector2(42, 42)
	hdr_row.add_child(spacer_l)

	var title := Label.new()
	title.text = "Nyt spil"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color.WHITE)
	hdr_row.add_child(title)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(42, 42)
	ThemePalette.style_circle_icon_button(close_btn, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 21)
	ThemePalette.set_button_vector_icon(close_btn, "close", Color.WHITE, 0.34)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr_row.add_child(close_btn)

	# PAR 1 (0 Rød & 2 Grøn) og PAR 2 (3 Blå & 1 Gul)
	_add_pill_divider(vbox, "PAR 1")
	vbox.add_child(_build_pair_row(0, 2))

	_add_pill_divider(vbox, "PAR 2")
	vbox.add_child(_build_pair_row(3, 1))

	# TRÆKTID (LIVE | 12 | 24 | 48 som på Skærmbillede 5!)
	_add_pill_divider(vbox, "TRÆKTID")
	var time_desc := Label.new()
	time_desc.text = "Antal timer hver spiller har til at foretage sit træk.\nLIVE er hurtige spil med direkte opdatering."
	time_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	time_desc.add_theme_font_size_override("font_size", 12)
	time_desc.add_theme_color_override("font_color", Color("#DCE8F5"))
	vbox.add_child(time_desc)

	var time_row := HBoxContainer.new()
	time_row.alignment = BoxContainer.ALIGNMENT_CENTER
	time_row.add_theme_constant_override("separation", 22)
	vbox.add_child(time_row)

	for ti in range(_time_options.size()):
		var cap_ti: int = ti
		var t_vb := VBoxContainer.new()
		t_vb.add_theme_constant_override("separation", 2)
		time_row.add_child(t_vb)

		var tb := Button.new()
		tb.text = _time_options[ti]
		tb.flat = true
		tb.custom_minimum_size = Vector2(54, 32)
		tb.add_theme_font_size_override("font_size", 18)
		tb.pressed.connect(func() -> void:
			_selected_time_idx = cap_ti
			_refresh_ui()
		)
		t_vb.add_child(tb)
		_time_btns.append(tb)

		var tline := ColorRect.new()
		tline.custom_minimum_size = Vector2(54, 3)
		t_vb.add_child(tline)
		_time_lines.append(tline)

	# Hurtigvalg af Bots & Familie på samme skærm
	_add_pill_divider(vbox, "HURTIGVALG")
	var preset_row := HBoxContainer.new()
	preset_row.alignment = BoxContainer.ALIGNMENT_CENTER
	preset_row.add_theme_constant_override("separation", 8)
	vbox.add_child(preset_row)

	var preset_titles: Array[String] = ["3 Bots", "2 Bots", "1 Bot", "4 Familie"]
	for idx in range(preset_titles.size()):
		var captured_idx: int = idx
		var mb := Button.new()
		mb.text = preset_titles[idx]
		mb.flat = true
		mb.custom_minimum_size = Vector2(68, 32)
		mb.add_theme_font_size_override("font_size", 15)
		mb.pressed.connect(func() -> void: _apply_bot_count_preset(captured_idx))
		preset_row.add_child(mb)
		_mode_btns.append(mb)

	var flex_spacer := Control.new()
	flex_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(flex_spacer)

	var note_lbl := Label.new()
	note_lbl.text = "Hvis du ikke udfylder alle pladser, oprettes en\nåben invitation."
	note_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_lbl.add_theme_font_size_override("font_size", 13)
	note_lbl.add_theme_color_override("font_color", Color("#DCE8F5"))
	vbox.add_child(note_lbl)

	var start_btn := Button.new()
	start_btn.text = "START"
	start_btn.custom_minimum_size = Vector2(0, 54)
	start_btn.add_theme_font_size_override("font_size", 20)
	ThemePalette.style_green_cta(start_btn)
	start_btn.pressed.connect(_on_start_clicked)
	vbox.add_child(start_btn)

	_build_choose_player_screen(margin)
	_build_open_invite_dialog()
	_refresh_ui()


func open_modal(
	profile_name: String,
	level: int,
	p_save_mgr: SaveManager = null,
	p_firebase: FirebaseService = null
) -> void:
	save_mgr_ref = p_save_mgr
	firebase_ref = p_firebase
	_seat_names[0] = profile_name
	_seat_levels = [max(0, level), 1, 1, 1]
	_seat_filled = [true, false, false, false]
	_seat_controllers = [
		GameTypes.PlayerController.HUMAN,
		GameTypes.PlayerController.BOT,
		GameTypes.PlayerController.BOT,
		GameTypes.PlayerController.BOT,
	]
	var my_uid: String = String(save_mgr_ref.profile.get("uid", "")) if save_mgr_ref != null else ""
	var my_aid: String = String(save_mgr_ref.profile.get("avatar_id", "default")) if save_mgr_ref != null else "default"
	var my_b64: String = String(save_mgr_ref.profile.get("avatar_b64", "")) if save_mgr_ref != null else ""
	_seat_modes = ["local_human", "bot", "bot", "bot"]
	_seat_uids = [my_uid, "", "", ""]
	_seat_avatar_ids = [my_aid, "default", "default", "default"]
	_seat_avatar_b64s = [my_b64, "", "", ""]
	_selected_mode_idx = -1
	_choose_player_view.visible = false
	if _open_invite_overlay != null:
		_open_invite_overlay.visible = false
	_refresh_ui()
	visible = true


func _build_pair_row(left_seat: int, right_seat: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)

	var left_lvl := Label.new()
	left_lvl.custom_minimum_size = Vector2(54, 0)
	left_lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	left_lvl.add_theme_font_size_override("font_size", 13)
	left_lvl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	row.add_child(left_lvl)
	_seat_level_labels[left_seat] = left_lvl

	row.add_child(_create_seat_widget(left_seat))

	var amp := Label.new()
	amp.text = "&"
	amp.add_theme_font_size_override("font_size", 22)
	amp.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(amp)

	row.add_child(_create_seat_widget(right_seat))

	var right_lvl := Label.new()
	right_lvl.custom_minimum_size = Vector2(54, 0)
	right_lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	right_lvl.add_theme_font_size_override("font_size", 13)
	right_lvl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	row.add_child(right_lvl)
	_seat_level_labels[right_seat] = right_lvl

	return row


func _create_seat_widget(seat_idx: int) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)

	var circle := Control.new()
	circle.custom_minimum_size = Vector2(72, 72)
	circle.mouse_filter = Control.MOUSE_FILTER_STOP
	circle.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and seat_idx != 0:
				_open_choose_player_screen(seat_idx)
	)
	circle.draw.connect(func() -> void:
		var c: Vector2 = circle.size * 0.5
		var r: float = 31.0
		var ring_col: Color = ThemePalette.primary(seat_idx)
		if _seat_filled[seat_idx]:
			if _seat_modes[seat_idx] == "open_online":
				circle.draw_circle(c, r, Color("#05336B"))
				circle.draw_arc(c, r, 0.0, TAU, 36, ring_col, 3.2, true)
				ThemePalette.draw_vector_icon(circle, c, 15.0, "globe", ThemePalette.CYAN_GLOW)
			else:
				var is_hum: bool = (_seat_controllers[seat_idx] == GameTypes.PlayerController.HUMAN)
				ThemePalette.draw_avatar(
					circle,
					c,
					r,
					ring_col,
					is_hum,
					_seat_personas[seat_idx],
					_seat_avatar_ids[seat_idx],
					_seat_avatar_b64s[seat_idx]
				)
		else:
			circle.draw_circle(c, r, Color("#031936"))
			circle.draw_arc(c, r, 0.0, TAU, 36, ring_col, 3.2, true)
			circle.draw_line(c + Vector2(-12, 0), c + Vector2(12, 0), ThemePalette.CYAN_LINE, 3.0)
			circle.draw_line(c + Vector2(0, -12), c + Vector2(0, 12), ThemePalette.CYAN_LINE, 3.0)
	)
	vb.add_child(circle)
	_seat_controls[seat_idx] = circle

	var name_lbl := Label.new()
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.custom_minimum_size = Vector2(92, 0)
	name_lbl.clip_text = true
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(name_lbl)
	_seat_labels[seat_idx] = name_lbl

	return vb


## Bygger "Vælg spiller"-skærmen med Robotter | Spillere (Online-venner + Rumkode-plads + Lokale spillere)
func _build_choose_player_screen(parent_margin: MarginContainer) -> void:
	_choose_player_view = PanelContainer.new()
	_choose_player_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choose_player_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_choose_player_view.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(ThemePalette.MODAL_NAVY, ThemePalette.CYAN_LINE, 8, 2, 16)
	)
	_choose_player_view.visible = false
	parent_margin.add_child(_choose_player_view)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 20)
	m.add_theme_constant_override("margin_right", 20)
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_bottom", 18)
	_choose_player_view.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	m.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	var back_btn := Button.new()
	back_btn.custom_minimum_size = Vector2(42, 42)
	ThemePalette.style_circle_icon_button(back_btn, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 21)
	ThemePalette.set_button_vector_icon(back_btn, "back", Color.WHITE, 0.34)
	back_btn.pressed.connect(func() -> void: _choose_player_view.visible = false)
	hdr.add_child(back_btn)

	var title := Label.new()
	title.text = "Vælg spiller"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color.WHITE)
	hdr.add_child(title)

	var clear_seat_btn := Button.new()
	clear_seat_btn.text = "Ryd"
	clear_seat_btn.custom_minimum_size = Vector2(56, 36)
	clear_seat_btn.add_theme_font_size_override("font_size", 13)
	ThemePalette.style_outline_button(clear_seat_btn, ThemePalette.CYAN_LINE, Color("#031936"))
	clear_seat_btn.pressed.connect(func() -> void:
		_seat_filled[_editing_seat] = false
		_seat_modes[_editing_seat] = "bot"
		_seat_uids[_editing_seat] = ""
		_choose_player_view.visible = false
		_refresh_ui()
	)
	hdr.add_child(clear_seat_btn)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 0)
	vb.add_child(tabs_row)

	var r_col := VBoxContainer.new()
	r_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_row.add_child(r_col)
	_tab_robot_btn = Button.new()
	_tab_robot_btn.text = "Robotter"
	_tab_robot_btn.flat = true
	_tab_robot_btn.custom_minimum_size = Vector2(0, 38)
	_tab_robot_btn.add_theme_font_size_override("font_size", 18)
	_tab_robot_btn.pressed.connect(func() -> void: _set_picker_tab(0))
	r_col.add_child(_tab_robot_btn)
	_tab_robot_line = ColorRect.new()
	_tab_robot_line.custom_minimum_size = Vector2(0, 3)
	r_col.add_child(_tab_robot_line)

	var h_col := VBoxContainer.new()
	h_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_row.add_child(h_col)
	_tab_human_btn = Button.new()
	_tab_human_btn.text = "Spillere"
	_tab_human_btn.flat = true
	_tab_human_btn.custom_minimum_size = Vector2(0, 38)
	_tab_human_btn.add_theme_font_size_override("font_size", 18)
	_tab_human_btn.pressed.connect(func() -> void: _set_picker_tab(1))
	h_col.add_child(_tab_human_btn)
	_tab_human_line = ColorRect.new()
	_tab_human_line.custom_minimum_size = Vector2(0, 3)
	h_col.add_child(_tab_human_line)

	# Fane 0: Robotter
	_robots_page = VBoxContainer.new()
	_robots_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_robots_page.add_theme_constant_override("separation", 8)
	vb.add_child(_robots_page)

	var robot_order: Array[GameTypes.BotPersona] = [
		GameTypes.BotPersona.MR_CRAZY,
		GameTypes.BotPersona.MISS_PEASY,
		GameTypes.BotPersona.MR_AVERAGE,
		GameTypes.BotPersona.MRS_WISE,
	]
	for per in robot_order:
		_robots_page.add_child(_create_robot_row(per))

	# Fane 1: Spillere (Online + Lokale)
	_humans_page = VBoxContainer.new()
	_humans_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_humans_page.add_theme_constant_override("separation", 10)
	vb.add_child(_humans_page)

	var add_bar := HBoxContainer.new()
	add_bar.add_theme_constant_override("separation", 8)
	_humans_page.add_child(add_bar)

	_new_family_edit = LineEdit.new()
	_new_family_edit.placeholder_text = "Søg efter venner eller tilføj lokalt navn..."
	_new_family_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_family_edit.custom_minimum_size = Vector2(0, 42)
	var white_pill := StyleBoxFlat.new()
	white_pill.bg_color = Color.WHITE
	white_pill.set_corner_radius_all(20)
	white_pill.content_margin_left = 16
	white_pill.content_margin_right = 16
	_new_family_edit.add_theme_stylebox_override("normal", white_pill)
	_new_family_edit.add_theme_color_override("font_color", Color("#1C2836"))
	_new_family_edit.add_theme_color_override("font_placeholder_color", Color("#6C7A89"))
	add_bar.add_child(_new_family_edit)

	var add_btn := Button.new()
	add_btn.text = "+ Tilføj"
	add_btn.custom_minimum_size = Vector2(86, 42)
	ThemePalette.style_green_cta(add_btn)
	add_btn.pressed.connect(_on_add_family_player_pressed)
	add_bar.add_child(add_btn)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_humans_page.add_child(sc)

	_family_list_vbox = VBoxContainer.new()
	_family_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_family_list_vbox.add_theme_constant_override("separation", 8)
	sc.add_child(_family_list_vbox)

	_set_picker_tab(0)


func _create_robot_row(persona: GameTypes.BotPersona) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 66)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(Color("#031936"), Color("#0B3B6E"), 4, 1, 0)
	)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	card.add_child(hb)

	var sp_l := Control.new()
	sp_l.custom_minimum_size = Vector2(8, 0)
	hb.add_child(sp_l)

	var av := Control.new()
	av.custom_minimum_size = Vector2(52, 52)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	av.draw.connect(func() -> void:
		ThemePalette.draw_avatar(av, Vector2(26, 26), 24.0, ThemePalette.CYAN_LINE, false, persona)
	)
	hb.add_child(av)

	var nl := Label.new()
	nl.text = GameTypes.persona_name(persona)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.add_theme_font_size_override("font_size", 17)
	nl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	hb.add_child(nl)

	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed:
			_seat_filled[_editing_seat] = true
			_seat_controllers[_editing_seat] = GameTypes.PlayerController.BOT
			_seat_personas[_editing_seat] = persona
			_seat_names[_editing_seat] = GameTypes.persona_name(persona)
			_seat_levels[_editing_seat] = 1
			_seat_modes[_editing_seat] = "bot"
			_seat_uids[_editing_seat] = ""
			_seat_avatar_ids[_editing_seat] = "default"
			_seat_avatar_b64s[_editing_seat] = ""
			_choose_player_view.visible = false
			_refresh_ui()
	)
	return card


func _rebuild_family_rows() -> void:
	for ch in _family_list_vbox.get_children():
		ch.queue_free()

	var logged_in: bool = (save_mgr_ref != null and save_mgr_ref.is_logged_in())

	# 1) Mulighed for at reservere en "Åben online-plads (Deltag via rumkode)"!
	var open_card := PanelContainer.new()
	open_card.custom_minimum_size = Vector2(0, 62)
	open_card.mouse_filter = Control.MOUSE_FILTER_STOP
	open_card.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(Color("#053166"), ThemePalette.CYAN_GLOW, 6, 1, 0)
	)
	var oc_hb := HBoxContainer.new()
	oc_hb.add_theme_constant_override("separation", 12)
	open_card.add_child(oc_hb)
	var oc_sp := Control.new()
	oc_sp.custom_minimum_size = Vector2(36, 42)
	oc_sp.draw.connect(func() -> void:
		ThemePalette.draw_vector_icon(oc_sp, Vector2(20, oc_sp.size.y * 0.5), 13.0, "globe", ThemePalette.CYAN_GLOW)
	)
	oc_hb.add_child(oc_sp)
	var oc_lbl := Label.new()
	oc_lbl.text = (
		"Åben online-plads (Deltag med rumkode)\nEn anden telefon/PC kan hoppe ind på denne plads"
		if logged_in
		else "Log ind for at invitere venner online på andre telefoner"
	)
	oc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	oc_lbl.add_theme_font_size_override("font_size", 13)
	oc_lbl.add_theme_color_override("font_color", Color.WHITE)
	oc_hb.add_child(oc_lbl)
	open_card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed:
			if not logged_in:
				visible = false
				require_login_requested.emit()
				return
			_seat_filled[_editing_seat] = true
			_seat_controllers[_editing_seat] = GameTypes.PlayerController.HUMAN
			_seat_names[_editing_seat] = "Åben plads"
			_seat_levels[_editing_seat] = 1
			_seat_modes[_editing_seat] = "open_online"
			_seat_uids[_editing_seat] = ""
			_seat_avatar_ids[_editing_seat] = "default"
			_seat_avatar_b64s[_editing_seat] = ""
			_choose_player_view.visible = false
			_refresh_ui()
	)
	_family_list_vbox.add_child(open_card)

	# 2) Online-venner fra Firebase (når logget ind!)
	if logged_in and firebase_ref != null and not firebase_ref.cached_friends.is_empty():
		var f_hdr := Label.new()
		f_hdr.text = "Online-venner (spiller på egen telefon/PC):"
		f_hdr.add_theme_font_size_override("font_size", 13)
		f_hdr.add_theme_color_override("font_color", ThemePalette.CYAN_GLOW)
		_family_list_vbox.add_child(f_hdr)

		for fr in firebase_ref.cached_friends:
			_family_list_vbox.add_child(_create_human_row(fr, true))

	# 3) Lokale Pass & Play-spillere på denne enhed
	var loc_hdr := Label.new()
	loc_hdr.text = "Lokale spillere (Pass & Play på denne skærm):"
	loc_hdr.add_theme_font_size_override("font_size", 13)
	loc_hdr.add_theme_color_override("font_color", Color("#AFC9E4"))
	_family_list_vbox.add_child(loc_hdr)

	var list: Array[Dictionary] = [
		{"name": "Mor", "level": 1, "won": 0, "played": 0},
		{"name": "Far", "level": 1, "won": 0, "played": 0},
		{"name": "Spiller 2", "level": 1, "won": 0, "played": 0},
	]
	if save_mgr_ref != null:
		list = save_mgr_ref.family_players

	for fp in list:
		_family_list_vbox.add_child(_create_human_row(fp, false))


func _create_human_row(p_dict: Dictionary, is_online_friend: bool) -> PanelContainer:
	var nm: String = String(p_dict.get("username" if is_online_friend else "name", "Spiller"))
	var uid: String = String(p_dict.get("uid", "")) if is_online_friend else ""
	var lvl: int = int(p_dict.get("level", 1))
	var won: int = int(p_dict.get("games_won" if is_online_friend else "won", 0))
	var played: int = int(p_dict.get("games_played" if is_online_friend else "played", 0))
	var aid: String = String(p_dict.get("avatar_id", "default"))
	var ab64: String = String(p_dict.get("avatar_b64", ""))

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 68)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(
			Color("#04244E") if is_online_friend else Color("#031936"),
			ThemePalette.CYAN_LINE if is_online_friend else Color("#0B3B6E"),
			4,
			1,
			0
		)
	)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	card.add_child(hb)

	var sp_l := Control.new()
	sp_l.custom_minimum_size = Vector2(8, 0)
	hb.add_child(sp_l)

	var av := Control.new()
	av.custom_minimum_size = Vector2(50, 50)
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	av.draw.connect(func() -> void:
		ThemePalette.draw_avatar(av, Vector2(25, 25), 23.0, ThemePalette.CYAN_LINE, true, GameTypes.BotPersona.MRS_WISE, aid, ab64)
	)
	hb.add_child(av)

	var left_v := VBoxContainer.new()
	left_v.alignment = BoxContainer.ALIGNMENT_CENTER
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(left_v)

	var nl := Label.new()
	nl.text = ("%s  • ONLINE" % nm) if is_online_friend else nm
	nl.add_theme_font_size_override("font_size", 16)
	nl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	left_v.add_child(nl)

	var ll := Label.new()
	ll.text = "Level %d" % lvl
	ll.add_theme_font_size_override("font_size", 13)
	ll.add_theme_color_override("font_color", Color.WHITE)
	left_v.add_child(ll)

	var right_stats := Label.new()
	right_stats.text = "Vundne spil: %d\nSpil i alt: %d   " % [won, played]
	right_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_stats.add_theme_font_size_override("font_size", 13)
	right_stats.add_theme_color_override("font_color", Color("#DCE8F5"))
	hb.add_child(right_stats)

	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed:
			_seat_filled[_editing_seat] = true
			_seat_controllers[_editing_seat] = GameTypes.PlayerController.HUMAN
			_seat_names[_editing_seat] = nm
			_seat_levels[_editing_seat] = lvl
			_seat_modes[_editing_seat] = "online_friend" if is_online_friend else "local_human"
			_seat_uids[_editing_seat] = uid
			_seat_avatar_ids[_editing_seat] = aid
			_seat_avatar_b64s[_editing_seat] = ab64
			_choose_player_view.visible = false
			_refresh_ui()
	)
	return card


func _on_add_family_player_pressed() -> void:
	var nm: String = _new_family_edit.text.strip_edges()
	if nm.is_empty():
		return

	# Hvis vi er logget ind, tjek først om navnet matcher en rigtig online-bruger i Firebase!
	if firebase_ref != null and save_mgr_ref != null and save_mgr_ref.is_logged_in():
		var online_u: Dictionary = await firebase_ref.find_user_by_username(nm)
		if not online_u.is_empty() and String(online_u.get("uid", "")) != String(save_mgr_ref.profile.get("uid", "")):
			_new_family_edit.text = ""
			await firebase_ref.add_friend(String(online_u.get("uid", "")))
			_seat_filled[_editing_seat] = true
			_seat_controllers[_editing_seat] = GameTypes.PlayerController.HUMAN
			_seat_names[_editing_seat] = String(online_u.get("username", nm))
			_seat_levels[_editing_seat] = int(online_u.get("level", 1))
			_seat_modes[_editing_seat] = "online_friend"
			_seat_uids[_editing_seat] = String(online_u.get("uid", ""))
			_seat_avatar_ids[_editing_seat] = String(online_u.get("avatar_id", "default"))
			_seat_avatar_b64s[_editing_seat] = String(online_u.get("avatar_b64", ""))
			_choose_player_view.visible = false
			_refresh_ui()
			return

	var entry: Dictionary = {"name": nm, "level": 1, "won": 0, "played": 0}
	if save_mgr_ref != null:
		entry = save_mgr_ref.add_or_get_family_player(nm)
	_new_family_edit.text = ""
	_seat_filled[_editing_seat] = true
	_seat_controllers[_editing_seat] = GameTypes.PlayerController.HUMAN
	_seat_names[_editing_seat] = String(entry.get("name", nm))
	_seat_levels[_editing_seat] = int(entry.get("level", 1))
	_seat_modes[_editing_seat] = "local_human"
	_seat_uids[_editing_seat] = ""
	_seat_avatar_ids[_editing_seat] = "default"
	_seat_avatar_b64s[_editing_seat] = ""
	_choose_player_view.visible = false
	_refresh_ui()


func _open_choose_player_screen(seat_idx: int) -> void:
	_editing_seat = seat_idx
	_rebuild_family_rows()
	_choose_player_view.visible = true


func _set_picker_tab(idx: int) -> void:
	_picker_tab = idx
	_tab_robot_btn.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT if idx == 0 else Color.WHITE)
	_tab_human_btn.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT if idx == 1 else Color.WHITE)
	_tab_robot_line.color = ThemePalette.CYAN_GLOW if idx == 0 else Color(0.02, 0.14, 0.28, 0.8)
	_tab_human_line.color = ThemePalette.CYAN_GLOW if idx == 1 else Color(0.02, 0.14, 0.28, 0.8)
	_robots_page.visible = (idx == 0)
	_humans_page.visible = (idx == 1)


func _apply_bot_count_preset(preset_idx: int) -> void:
	_selected_mode_idx = preset_idx
	for s_i in [1, 2, 3]:
		_seat_uids[s_i] = ""
		_seat_avatar_ids[s_i] = "default"
		_seat_avatar_b64s[s_i] = ""

	match preset_idx:
		0: # 3 Bots
			_seat_filled = [true, true, true, true]
			_seat_controllers = [
				GameTypes.PlayerController.HUMAN,
				GameTypes.PlayerController.BOT,
				GameTypes.PlayerController.BOT,
				GameTypes.PlayerController.BOT,
			]
			_seat_modes = ["local_human", "bot", "bot", "bot"]
			_seat_personas = [
				GameTypes.BotPersona.MRS_WISE,
				GameTypes.BotPersona.MISS_PEASY,
				GameTypes.BotPersona.MRS_WISE,
				GameTypes.BotPersona.MR_AVERAGE,
			]
			_seat_names[1] = "Miss Peasy"
			_seat_names[2] = "Mrs. Wise"
			_seat_names[3] = "Mr. Average"
		1: # 2 Bots + 2 Familie
			_seat_filled = [true, true, true, true]
			_seat_controllers = [
				GameTypes.PlayerController.HUMAN,
				GameTypes.PlayerController.BOT,
				GameTypes.PlayerController.HUMAN,
				GameTypes.PlayerController.BOT,
			]
			_seat_modes = ["local_human", "bot", "local_human", "bot"]
			_seat_personas[1] = GameTypes.BotPersona.MISS_PEASY
			_seat_personas[3] = GameTypes.BotPersona.MR_AVERAGE
			_seat_names[2] = "Mor"
			_seat_names[1] = "Miss Peasy"
			_seat_names[3] = "Mr. Average"
		2: # 1 Bot + 3 Familie
			_seat_filled = [true, true, true, true]
			_seat_controllers = [
				GameTypes.PlayerController.HUMAN,
				GameTypes.PlayerController.BOT,
				GameTypes.PlayerController.HUMAN,
				GameTypes.PlayerController.HUMAN,
			]
			_seat_modes = ["local_human", "bot", "local_human", "local_human"]
			_seat_personas[1] = GameTypes.BotPersona.MRS_WISE
			_seat_names[2] = "Mor"
			_seat_names[3] = "Far"
			_seat_names[1] = "Mrs. Wise"
		3: # 0 Bots (4 Familie)
			_seat_filled = [true, true, true, true]
			_seat_controllers = [
				GameTypes.PlayerController.HUMAN,
				GameTypes.PlayerController.HUMAN,
				GameTypes.PlayerController.HUMAN,
				GameTypes.PlayerController.HUMAN,
			]
			_seat_modes = ["local_human", "local_human", "local_human", "local_human"]
			_seat_names[2] = "Mor"
			_seat_names[3] = "Far"
			_seat_names[1] = "Spiller 4"
	_refresh_ui()


func _refresh_ui() -> void:
	for s in range(GameTypes.PLAYER_COUNT):
		if _seat_controls[s] != null:
			_seat_controls[s].queue_redraw()
		if _seat_labels[s] != null:
			_seat_labels[s].text = _seat_names[s] if _seat_filled[s] else ""
		if _seat_level_labels[s] != null:
			_seat_level_labels[s].text = ("Level %d" % _seat_levels[s]) if _seat_filled[s] else ""

	for ti in range(_time_btns.size()):
		var is_t: bool = (ti == _selected_time_idx)
		_time_btns[ti].add_theme_color_override("font_color", Color.WHITE if is_t else Color("#B8D2EC"))
		_time_lines[ti].color = ThemePalette.CYAN_GLOW if is_t else Color.TRANSPARENT

	for i in range(_mode_btns.size()):
		var b: Button = _mode_btns[i]
		b.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT if i == _selected_mode_idx else Color.WHITE)


func _add_pill_divider(parent: VBoxContainer, txt: String) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var l1 := ColorRect.new()
	l1.custom_minimum_size = Vector2(0, 1)
	l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l1.color = Color(ThemePalette.CYAN_LINE, 0.45)
	row.add_child(l1)

	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", ThemePalette.make_pill_style())
	row.add_child(pill)

	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	pill.add_child(lbl)

	var l2 := ColorRect.new()
	l2.custom_minimum_size = Vector2(0, 1)
	l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l2.color = Color(ThemePalette.CYAN_LINE, 0.45)
	row.add_child(l2)


func _build_open_invite_dialog() -> void:
	_open_invite_overlay = ColorRect.new()
	_open_invite_overlay.color = Color(0.0, 0.03, 0.09, 0.72)
	_open_invite_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_open_invite_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_open_invite_overlay.visible = false
	add_child(_open_invite_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_open_invite_overlay.add_child(center)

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
	ttl.text = "Åben invitation"
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_size_override("font_size", 20)
	ttl.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(ttl)

	var body := Label.new()
	body.text = "Vil du oprette en åben\ninvitation, hvor pladserne\nudfyldes, når der er spillere til\ndet?"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 15)
	body.add_theme_color_override("font_color", Color.WHITE)
	vb.add_child(body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vb.add_child(btn_row)

	var no_btn := Button.new()
	no_btn.text = "NEJ"
	no_btn.custom_minimum_size = Vector2(124, 42)
	no_btn.add_theme_font_size_override("font_size", 15)
	ThemePalette.style_outline_button(no_btn, Color("#1E84E6"), Color("#031936"))
	no_btn.pressed.connect(func() -> void:
		_open_invite_overlay.visible = false
	)
	btn_row.add_child(no_btn)

	var yes_btn := Button.new()
	yes_btn.text = "JA"
	yes_btn.custom_minimum_size = Vector2(124, 42)
	yes_btn.add_theme_font_size_override("font_size", 15)
	var yes_sb := StyleBoxFlat.new()
	yes_sb.bg_color = Color("#1F98FF")
	yes_sb.set_corner_radius_all(6)
	yes_btn.add_theme_stylebox_override("normal", yes_sb)
	var yes_hv := yes_sb.duplicate() as StyleBoxFlat
	yes_hv.bg_color = Color("#3EA8FF")
	yes_btn.add_theme_stylebox_override("hover", yes_hv)
	var yes_pr := yes_sb.duplicate() as StyleBoxFlat
	yes_pr.bg_color = Color("#1278D4")
	yes_btn.add_theme_stylebox_override("pressed", yes_pr)
	yes_btn.add_theme_color_override("font_color", Color.WHITE)
	yes_btn.pressed.connect(_on_confirm_open_invitation)
	btn_row.add_child(yes_btn)


func _on_confirm_open_invitation() -> void:
	_open_invite_overlay.visible = false
	if save_mgr_ref == null or not save_mgr_ref.is_logged_in():
		visible = false
		require_login_requested.emit()
		return

	# Alle ikke-udfyldte '+'-pladser gøres til åbne online-pladser, som vises på Spil-siden hos andre!
	for s in range(1, GameTypes.PLAYER_COUNT):
		if not _seat_filled[s]:
			_seat_filled[s] = true
			_seat_controllers[s] = GameTypes.PlayerController.HUMAN
			_seat_modes[s] = "open_online"
			_seat_uids[s] = ""
			_seat_names[s] = "Åben plads"
			_seat_levels[s] = 1
			_seat_avatar_ids[s] = "default"
			_seat_avatar_b64s[s] = ""

	_launch_configured_match("Åben invitation")


func _on_start_clicked() -> void:
	var has_unfilled: bool = false
	for s in range(1, GameTypes.PLAYER_COUNT):
		if not _seat_filled[s]:
			has_unfilled = true
			break

	if has_unfilled:
		_open_invite_overlay.visible = true
		return

	_launch_configured_match("")


func _launch_configured_match(forced_online_title: String = "") -> void:
	var fallback_personas: Array[GameTypes.BotPersona] = [
		GameTypes.BotPersona.MRS_WISE,
		GameTypes.BotPersona.MISS_PEASY,
		GameTypes.BotPersona.MRS_WISE,
		GameTypes.BotPersona.MR_AVERAGE,
	]

	var final_names: Array[String] = []
	var final_ctrls: Array[GameTypes.PlayerController] = []
	var final_personas: Array[GameTypes.BotPersona] = []
	var seats_meta: Array[Dictionary] = []
	var bot_cnt: int = 0
	var has_online_seat: bool = false
	var has_open_invite: bool = false

	for s in range(GameTypes.PLAYER_COUNT):
		if _seat_filled[s]:
			final_names.append(_seat_names[s])
			final_ctrls.append(_seat_controllers[s])
			final_personas.append(_seat_personas[s])
			var smode: String = _seat_modes[s]
			if smode in ["online_friend", "open_online"]:
				has_online_seat = true
			if smode == "open_online":
				has_open_invite = true
			seats_meta.append({
				"seat": s,
				"seat_mode": smode,
				"uid": _seat_uids[s],
				"name": _seat_names[s],
				"level": _seat_levels[s],
				"persona": int(_seat_personas[s]),
				"avatar_id": _seat_avatar_ids[s],
				"avatar_b64": _seat_avatar_b64s[s],
			})
		else:
			final_ctrls.append(GameTypes.PlayerController.BOT)
			final_personas.append(fallback_personas[s])
			var bname: String = GameTypes.persona_name(fallback_personas[s])
			final_names.append(bname)
			seats_meta.append({
				"seat": s,
				"seat_mode": "bot",
				"uid": "",
				"name": bname,
				"level": 1,
				"persona": int(fallback_personas[s]),
				"avatar_id": "default",
				"avatar_b64": "",
			})
		if final_ctrls[s] == GameTypes.PlayerController.BOT:
			bot_cnt += 1

	visible = false
	if has_online_seat:
		# Sæde 0 er altid den indloggede vært på online-kampe
		if save_mgr_ref != null:
			seats_meta[0]["seat_mode"] = "online_friend"
			seats_meta[0]["uid"] = String(save_mgr_ref.profile.get("uid", ""))
			seats_meta[0]["avatar_id"] = String(save_mgr_ref.profile.get("avatar_id", "default"))
			seats_meta[0]["avatar_b64"] = String(save_mgr_ref.profile.get("avatar_b64", ""))
		var tc: String = _time_options[clampi(_selected_time_idx, 0, _time_options.size() - 1)]
		var o_title: String = forced_online_title if not forced_online_title.is_empty() else ("Åben invitation" if has_open_invite else "Online-spil")
		start_online_match_requested.emit(
			final_names,
			final_ctrls,
			final_personas,
			seats_meta,
			tc,
			o_title
		)
	else:
		var title_str: String = "Familie-spil" if bot_cnt < 3 else "Solo-spil"
		start_match_requested.emit(final_names, final_ctrls, final_personas, title_str)
