class_name SettingsModal
extends ColorRect
## 1:1 kopi af "Indstillinger"-modalen fra Partners-appen (Skærmbillede 1 & 2):
## - Lyd til/fra
## - Vis seneste træk til/fra
## - Hastighed: Normal / Hurtig
## - Sprogvalg
## - Regler-knap med de 4 3D-spillebrikker og komplet regelgennemgang.

signal settings_changed(new_settings: Dictionary)

var _settings: Dictionary = {
	"sound": true,
	"show_last_move": true,
	"fast_speed": false,
	"intro_title": "SINCITY",
	"language": "Dansk",
}

var _sound_btn: Button = null
var _last_move_btn: Button = null
var _speed_normal_btn: Button = null
var _speed_fast_btn: Button = null
var _intro_sincity_btn: Button = null
var _intro_partners_btn: Button = null
var _lang_buttons: Dictionary = {}
var _rules_popup: ColorRect = null


func _ready() -> void:
	color = Color(0.0, 0.04, 0.10, 0.72)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 28)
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
	inner.add_theme_constant_override("margin_left", 22)
	inner.add_theme_constant_override("margin_right", 22)
	inner.add_theme_constant_override("margin_top", 16)
	inner.add_theme_constant_override("margin_bottom", 14)
	frame.add_child(inner)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	inner.add_child(vbox)

	# Titelrække med rund grøn luk-knap (✕)
	var header_row := HBoxContainer.new()
	vbox.add_child(header_row)

	var left_dummy := Control.new()
	left_dummy.custom_minimum_size = Vector2(42, 42)
	header_row.add_child(left_dummy)

	var title := Label.new()
	title.text = "Indstillinger"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color.WHITE)
	header_row.add_child(title)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(42, 42)
	ThemePalette.style_circle_icon_button(close_btn, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 21)
	ThemePalette.set_button_vector_icon(close_btn, "close", Color.WHITE, 0.34)
	close_btn.pressed.connect(func() -> void: visible = false)
	header_row.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)

	# Sektion: Lyd
	_add_pill_divider(content, "Lyd")
	_sound_btn = _create_circle_toggle("Lyd", func() -> void:
		_settings["sound"] = not bool(_settings.get("sound", true))
		_refresh_toggles()
		settings_changed.emit(_settings)
	)
	content.add_child(_sound_btn)

	# Sektion: Seneste træk
	_add_pill_divider(content, "Seneste træk")
	_last_move_btn = _create_circle_toggle("Vis seneste træk", func() -> void:
		_settings["show_last_move"] = not bool(_settings.get("show_last_move", true))
		_refresh_toggles()
		settings_changed.emit(_settings)
	)
	content.add_child(_last_move_btn)

	# Sektion: Hastighed
	_add_pill_divider(content, "Hastighed")
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 24)
	content.add_child(speed_row)

	_speed_normal_btn = _create_circle_toggle("Normal", func() -> void:
		_settings["fast_speed"] = false
		_refresh_toggles()
		settings_changed.emit(_settings)
	)
	_speed_normal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_row.add_child(_speed_normal_btn)

	_speed_fast_btn = _create_circle_toggle("Hurtig", func() -> void:
		_settings["fast_speed"] = true
		_refresh_toggles()
		settings_changed.emit(_settings)
	)
	_speed_fast_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_row.add_child(_speed_fast_btn)

	# Sektion: Intro-skærm (SINCITY / PARTNERS så man nemt kan skifte frem og tilbage!)
	_add_pill_divider(content, "Intro-skærm")
	var intro_row := HBoxContainer.new()
	intro_row.add_theme_constant_override("separation", 24)
	content.add_child(intro_row)

	_intro_sincity_btn = _create_circle_toggle("SINCITY", func() -> void:
		_settings["intro_title"] = "SINCITY"
		_refresh_toggles()
		settings_changed.emit(_settings)
	)
	_intro_sincity_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_row.add_child(_intro_sincity_btn)

	_intro_partners_btn = _create_circle_toggle("PARTNERS", func() -> void:
		_settings["intro_title"] = "PARTNERS"
		_refresh_toggles()
		settings_changed.emit(_settings)
	)
	_intro_partners_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_row.add_child(_intro_partners_btn)

	# Sektion: Sprog
	_add_pill_divider(content, "Sprog")
	var lang_grid := GridContainer.new()
	lang_grid.columns = 2
	lang_grid.add_theme_constant_override("h_separation", 16)
	lang_grid.add_theme_constant_override("v_separation", 8)
	content.add_child(lang_grid)

	var langs: Array[String] = [
		"Dansk", "Engelsk",
		"Tysk", "Norsk",
		"Svensk", "Finsk",
		"Spansk", "Italiensk",
		"Fransk",
	]
	for lang_name in langs:
		var captured_lang: String = lang_name
		var lb: Button = _create_circle_toggle(captured_lang, func() -> void:
			_settings["language"] = captured_lang
			_refresh_toggles()
			settings_changed.emit(_settings)
		)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lang_grid.add_child(lb)
		_lang_buttons[captured_lang] = lb

	# Bund: Regler-knap + Version 2.0.4
	var rules_btn := Button.new()
	rules_btn.text = "Regler"
	rules_btn.custom_minimum_size = Vector2(0, 46)
	rules_btn.add_theme_font_size_override("font_size", 18)
	ThemePalette.style_outline_button(rules_btn, ThemePalette.CYAN_LINE, ThemePalette.MODAL_DARK_ROW)
	rules_btn.pressed.connect(func() -> void: show_rules_popup())
	vbox.add_child(rules_btn)

	var footer := HBoxContainer.new()
	vbox.add_child(footer)
	var ver_lbl := Label.new()
	ver_lbl.text = "Version 2.0.4"
	ver_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver_lbl.add_theme_font_size_override("font_size", 13)
	ver_lbl.add_theme_color_override("font_color", Color("#C5D6E8"))
	footer.add_child(ver_lbl)

	var terms_lbl := Label.new()
	terms_lbl.text = "Privat Familieudgave"
	terms_lbl.add_theme_font_size_override("font_size", 13)
	terms_lbl.add_theme_color_override("font_color", Color("#C5D6E8"))
	footer.add_child(terms_lbl)

	_build_rules_popup()
	_refresh_toggles()


func apply_settings_dict(s: Dictionary) -> void:
	for k in s.keys():
		_settings[k] = s[k]
	_refresh_toggles()


func open_modal() -> void:
	_refresh_toggles()
	visible = true


func show_rules_popup() -> void:
	visible = true
	if _rules_popup != null:
		_rules_popup.visible = true


func _add_pill_divider(parent: VBoxContainer, label_txt: String) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var line_l := ColorRect.new()
	line_l.custom_minimum_size = Vector2(0, 1)
	line_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line_l.color = Color(ThemePalette.CYAN_LINE, 0.45)
	row.add_child(line_l)

	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", ThemePalette.make_pill_style())
	row.add_child(pill)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	pill.add_child(lbl)

	var line_r := ColorRect.new()
	line_r.custom_minimum_size = Vector2(0, 1)
	line_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line_r.color = Color(ThemePalette.CYAN_LINE, 0.45)
	row.add_child(line_r)


func _create_circle_toggle(text_str: String, on_click: Callable) -> Button:
	var btn := Button.new()
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(130, 38)
	btn.add_theme_font_size_override("font_size", 17)
	btn.flat = true
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", ThemePalette.CYAN_GLOW)
	btn.set_meta("raw_label", text_str)
	btn.set_meta("is_checked", false)
	btn.draw.connect(func() -> void:
		var chk: bool = bool(btn.get_meta("is_checked", false))
		var rc := Vector2(13.0, btn.size.y * 0.5)
		btn.draw_arc(rc, 8.5, 0.0, TAU, 24, ThemePalette.CYAN_GLOW if chk else Color("#88A8C8"), 2.0, true)
		if chk:
			btn.draw_circle(rc, 4.6, ThemePalette.CYAN_GLOW)
	)
	btn.pressed.connect(on_click)
	return btn


func _set_toggle_visual(btn: Button, checked: bool) -> void:
	if btn == null:
		return
	var raw: String = String(btn.get_meta("raw_label", ""))
	btn.set_meta("is_checked", checked)
	btn.text = "      " + raw
	btn.add_theme_color_override("font_color", Color.WHITE if checked else Color("#B8CCE0"))
	btn.queue_redraw()


func _refresh_toggles() -> void:
	_set_toggle_visual(_sound_btn, bool(_settings.get("sound", true)))
	_set_toggle_visual(_last_move_btn, bool(_settings.get("show_last_move", true)))
	var fast: bool = bool(_settings.get("fast_speed", false))
	_set_toggle_visual(_speed_normal_btn, not fast)
	_set_toggle_visual(_speed_fast_btn, fast)
	var is_sincity: bool = (String(_settings.get("intro_title", "SINCITY")).to_upper() != "PARTNERS")
	_set_toggle_visual(_intro_sincity_btn, is_sincity)
	_set_toggle_visual(_intro_partners_btn, not is_sincity)
	var cur_lang: String = String(_settings.get("language", "Dansk"))
	for k in _lang_buttons.keys():
		_set_toggle_visual(_lang_buttons[k] as Button, String(k) == cur_lang)


func _build_rules_popup() -> void:
	_rules_popup = ColorRect.new()
	_rules_popup.color = Color(0.0, 0.03, 0.09, 0.90)
	_rules_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rules_popup.visible = false
	add_child(_rules_popup)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 30)
	_rules_popup.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(ThemePalette.MODAL_NAVY, ThemePalette.CYAN_LINE, 8, 2, 16)
	)
	margin.add_child(panel)

	var in_m := MarginContainer.new()
	in_m.add_theme_constant_override("margin_left", 20)
	in_m.add_theme_constant_override("margin_right", 20)
	in_m.add_theme_constant_override("margin_top", 16)
	in_m.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(in_m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	in_m.add_child(vb)

	var top_r := HBoxContainer.new()
	vb.add_child(top_r)
	var hdr := Label.new()
	hdr.text = "Partners — Officielle Regler"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", Color.WHITE)
	top_r.add_child(hdr)

	var x_btn := Button.new()
	x_btn.custom_minimum_size = Vector2(40, 40)
	ThemePalette.style_circle_icon_button(x_btn, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 20)
	ThemePalette.set_button_vector_icon(x_btn, "close", Color.WHITE, 0.34)
	x_btn.pressed.connect(func() -> void: _rules_popup.visible = false)
	top_r.add_child(x_btn)

	# Tegn de 4 3D-brikker på række (som Skærmbillede 2!)
	var pawns_strip := Control.new()
	pawns_strip.custom_minimum_size = Vector2(0, 96)
	pawns_strip.draw.connect(func() -> void:
		var w: float = pawns_strip.size.x
		var cols: Array[Color] = [
			ThemePalette.primary(0),
			ThemePalette.primary(1),
			ThemePalette.primary(2),
			ThemePalette.primary(3),
		]
		for i in range(4):
			var cx: float = w * (0.20 + float(i) * 0.20)
			ThemePalette.draw_standing_pawn(pawns_strip, Vector2(cx, 88), 78.0, cols[i])
	)
	vb.add_child(pawns_strip)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)

	var txt := Label.new()
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_theme_font_size_override("font_size", 15)
	txt.add_theme_color_override("font_color", Color("#E6F0FA"))
	txt.text = (
		"• FORMÅL & MAKKERPAR:\n"
		+ "Par 1 (Rød & Grøn) spiller mod Par 2 (Gul & Blå) på et hjul med 64 felter. Første par med alle 8 brikker låst i målcirklerne vinder! Når dine 4 egne brikker er i mål, spiller du videre for din makker.\n\n"
		+ "• KORTBYTTE HVER RUNDE:\n"
		+ "Alle får 4 kort fra bunken med 56 specialkort. Før første træk giver hver spiller 1 kort skjult til sin makker.\n\n"
		+ "• KORTENE:\n"
		+ "  Hjerte-kort (Hjerte, Hjerte/8, Hjerte/13): Ryk 1 brik ud på dit Hjerte-startfelt (eller ryk 8 / 13 frem).\n"
		+ "  1 / 14: Ryk 1 felt ELLER 14 felter frem.\n"
		+ "  -4: Ryk 4 felter baglæns på hovedsporet (smart genvej bag om din mål-pil!).\n"
		+ "  7×1: Fordel 7 enkelte skridt mellem dine brikker — alle brikker du passerer undervejs slås hjem!\n"
		+ "  Byt plads: Byt to ufredede brikker på hovedsporet.\n\n"
		+ "• MÅLCIRKLER & OVERSKYDENDE SKRIDT:\n"
		+ "Målcirklerne fyldes op indefra og ud, og egne brikker i mål må ikke hoppes over. Er kortværdien for høj, studser brikken de overskydende felter tilbage igen!\n\n"
		+ "• SPÆRRING & DOBBELTBLOKERING:\n"
		+ "En brik på eget Hjerte-startfelt — eller 2 ens brikker på samme felt — er fredet og spærrer for alle."
	)
	sc.add_child(txt)
