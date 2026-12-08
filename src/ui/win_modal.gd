class_name WinModal
extends ColorRect
## 1:1 kopi af den ikoniske Sejrsskærm fra Partners-videoen (00:27 - 00:30):
## - Faldende farverig konfetti over hele skærmen!
## - Mørkeblåt "PARTNERS"-sejrspodie med gylden pokal øverst
## - De 2 vinder-brikker på podiet med glade øjne og smilende mund (• ◡ •)!
## - De 2 taber-brikker stående nede ved siden af podiet
## - "Vinderne" med begge vinderes portrætter og navne + "Taberne" nedenunder!

signal closed_to_lobby()

var _winning_team: int = 0
var _names: Array[String] = ["Mig", "Miss Peasy", "Mrs. Wise", "Mr. Average"]
var _controllers: Array[GameTypes.PlayerController] = [
	GameTypes.PlayerController.HUMAN,
	GameTypes.PlayerController.BOT,
	GameTypes.PlayerController.BOT,
	GameTypes.PlayerController.BOT,
]
var _personas: Array[GameTypes.BotPersona] = [
	GameTypes.BotPersona.MRS_WISE,
	GameTypes.BotPersona.MISS_PEASY,
	GameTypes.BotPersona.MRS_WISE,
	GameTypes.BotPersona.MR_AVERAGE,
]
var _avatar_ids: Array[String] = ["default", "default", "default", "default"]
var _avatar_b64s: Array[String] = ["", "", "", ""]

var _stage_canvas: Control = null
var _confetti: Array[Dictionary] = []


func _ready() -> void:
	color = Color(0.0, 0.04, 0.11, 0.86)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	_init_confetti()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(ThemePalette.MODAL_NAVY, ThemePalette.CYAN_LINE, 8, 2, 18)
	)
	margin.add_child(panel)

	_stage_canvas = Control.new()
	_stage_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_canvas.draw.connect(_draw_podium_and_results)
	panel.add_child(_stage_canvas)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(42, 42)
	close_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	close_btn.offset_left = -56
	close_btn.offset_right = -14
	close_btn.offset_top = 14
	close_btn.offset_bottom = 56
	close_btn.add_theme_font_size_override("font_size", 20)
	ThemePalette.style_circle_icon_button(close_btn, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 21)
	close_btn.pressed.connect(func() -> void:
		visible = false
		set_process(false)
		closed_to_lobby.emit()
	)
	_stage_canvas.add_child(close_btn)


func show_victory(
	engine: RulesEngine,
	winner_team: int,
	avatar_ids: Array[String] = [],
	avatar_b64s: Array[String] = []
) -> void:
	_winning_team = winner_team
	_names = engine.player_names.duplicate()
	_controllers = engine.player_controllers.duplicate()
	_personas = engine.player_personas.duplicate()
	if avatar_ids.size() == 4:
		_avatar_ids = avatar_ids.duplicate()
	if avatar_b64s.size() == 4:
		_avatar_b64s = avatar_b64s.duplicate()
	_init_confetti()
	visible = true
	set_process(true)
	_stage_canvas.queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	var h: float = maxf(600.0, _stage_canvas.size.y)
	var w: float = maxf(340.0, _stage_canvas.size.x)
	for c in _confetti:
		c["y"] = float(c["y"]) + float(c["vy"]) * delta
		c["x"] = float(c["x"]) + sin(float(c["y"]) * 0.025 + float(c["phase"])) * 24.0 * delta
		c["rot"] = float(c["rot"]) + float(c["vrot"]) * delta
		if float(c["y"]) > h * 0.65:
			c["y"] = randf_range(-60.0, -10.0)
			c["x"] = randf_range(20.0, w - 20.0)
	_stage_canvas.queue_redraw()


func _init_confetti() -> void:
	_confetti.clear()
	var cols: Array[Color] = [
		ThemePalette.primary(0),
		ThemePalette.primary(1),
		ThemePalette.primary(2),
		ThemePalette.primary(3),
	]
	for i in range(42):
		_confetti.append({
			"x": randf_range(20.0, 420.0),
			"y": randf_range(-240.0, 260.0),
			"vy": randf_range(55.0, 125.0),
			"rot": randf_range(0.0, TAU),
			"vrot": randf_range(-3.2, 3.2),
			"col": cols[i % 4],
			"phase": randf_range(0.0, TAU),
		})


func _draw_podium_and_results() -> void:
	var c: Control = _stage_canvas
	var font: Font = ThemeDB.fallback_font
	var w: float = c.size.x
	var h: float = c.size.y

	var win_a: int = 0 if _winning_team == 0 else 1
	var win_b: int = 2 if _winning_team == 0 else 3
	var lose_a: int = 1 if _winning_team == 0 else 0
	var lose_b: int = 3 if _winning_team == 0 else 2

	# 1. Podie + Guldpokal + 2 glade vinder-brikker + 2 taber-brikker (jf. 00:27!)
	var podium_y: float = h * 0.36
	var podium_w: float = minf(220.0, w * 0.56)
	var podium_h: float = 42.0
	var podium_rect := Rect2((w - podium_w) * 0.5, podium_y, podium_w, podium_h)

	# Guldpokal bagest midt på podiet
	_draw_gold_trophy(c, Vector2(w * 0.5, podium_y - 78.0), 68.0)

	# De 2 smilende vinder-brikker på podiet!
	_draw_smiling_pawn(c, Vector2(w * 0.5 - podium_w * 0.23, podium_y + 4.0), 92.0, ThemePalette.primary(win_a), true)
	_draw_smiling_pawn(c, Vector2(w * 0.5 + podium_w * 0.23, podium_y + 4.0), 92.0, ThemePalette.primary(win_b), true)

	# Selve podie-klodsen med "PARTNERS"
	var pod_sb := StyleBoxFlat.new()
	pod_sb.bg_color = Color("#031936")
	pod_sb.border_color = Color("#0E4680")
	pod_sb.set_border_width_all(2)
	pod_sb.set_corner_radius_all(4)
	c.draw_style_box(pod_sb, podium_rect)
	c.draw_string(font, Vector2(podium_rect.position.x, podium_y + 28.0), "P A R T N E R S", HORIZONTAL_ALIGNMENT_CENTER, podium_w, 17, Color.WHITE)

	# De 2 taber-brikker nede på gulvet til venstre og højre for podiet
	var floor_y: float = podium_y + podium_h + 6.0
	_draw_smiling_pawn(c, Vector2(podium_rect.position.x - 32.0, floor_y), 58.0, ThemePalette.primary(lose_a), false)
	_draw_smiling_pawn(c, Vector2(podium_rect.end.x + 32.0, floor_y), 58.0, ThemePalette.primary(lose_b), false)

	# Vandret linje under podiet
	var line1_y: float = floor_y + 16.0
	c.draw_line(Vector2(28, line1_y), Vector2(w - 28, line1_y), Color(ThemePalette.CYAN_LINE, 0.55), 1.5)

	# 2. "Vinderne" sektion
	var v_hdr_y: float = line1_y + 38.0
	c.draw_string(font, Vector2(0, v_hdr_y), "Vinderne", HORIZONTAL_ALIGNMENT_CENTER, w, 24, Color.WHITE)
	_draw_pair_avatars(c, font, win_a, win_b, v_hdr_y + 48.0, w)

	# Vandret linje før "Taberne"
	var line2_y: float = v_hdr_y + 112.0
	c.draw_line(Vector2(28, line2_y), Vector2(w - 28, line2_y), Color(ThemePalette.CYAN_LINE, 0.45), 1.5)

	# 3. "Taberne" sektion
	var l_hdr_y: float = line2_y + 36.0
	c.draw_string(font, Vector2(0, l_hdr_y), "Taberne", HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color.WHITE)
	_draw_pair_avatars(c, font, lose_a, lose_b, l_hdr_y + 46.0, w)

	# 4. Tegn faldende konfetti øverst!
	for cf in _confetti:
		var pos := Vector2(float(cf["x"]) / 440.0 * w, float(cf["y"]))
		c.draw_set_transform(pos, float(cf["rot"]), Vector2.ONE)
		c.draw_rect(Rect2(-6, -4, 12, 8), cf["col"] as Color)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_pair_avatars(c: Control, font: Font, p_left: int, p_right: int, center_y: float, w: float) -> void:
	var seats: Array[int] = [p_left, p_right]
	var xs: Array[float] = [w * 0.30, w * 0.70]
	for i in range(2):
		var s: int = seats[i]
		var pos := Vector2(xs[i], center_y)
		var is_h: bool = (_controllers[s] == GameTypes.PlayerController.HUMAN)
		var aid: String = _avatar_ids[s] if s < _avatar_ids.size() else "default"
		var ab64: String = _avatar_b64s[s] if s < _avatar_b64s.size() else ""
		ThemePalette.draw_avatar(c, pos, 25.0, ThemePalette.primary(s), is_h, _personas[s], aid, ab64)
		c.draw_string(font, Vector2(xs[i] - 85.0, center_y + 44.0), _names[s], HORIZONTAL_ALIGNMENT_CENTER, 170.0, 14, Color.WHITE)


func _draw_gold_trophy(c: CanvasItem, top_center: Vector2, sz: float) -> void:
	var gold := Color("#E5B522")
	var gold_dark := Color("#A87E0B")
	var gold_hi := Color("#FCE373")
	# Hanke
	c.draw_arc(top_center + Vector2(-sz * 0.34, sz * 0.24), sz * 0.16, PI * 0.5, PI * 1.5, 12, gold, 4.0, true)
	c.draw_arc(top_center + Vector2(sz * 0.34, sz * 0.24), sz * 0.16, -PI * 0.5, PI * 0.5, 12, gold, 4.0, true)
	# Bæger
	var cup := PackedVector2Array([
		top_center + Vector2(-sz * 0.38, 0),
		top_center + Vector2(sz * 0.38, 0),
		top_center + Vector2(sz * 0.24, sz * 0.52),
		top_center + Vector2(-sz * 0.24, sz * 0.52),
	])
	c.draw_colored_polygon(cup, gold)
	c.draw_rect(Rect2(top_center.x - sz * 0.10, top_center.y + sz * 0.06, sz * 0.10, sz * 0.38), gold_hi)
	#Stilk + fod
	c.draw_rect(Rect2(top_center.x - sz * 0.08, top_center.y + sz * 0.52, sz * 0.16, sz * 0.24), gold_dark)
	c.draw_rect(Rect2(top_center.x - sz * 0.26, top_center.y + sz * 0.74, sz * 0.52, sz * 0.12), gold)


func _draw_smiling_pawn(c: CanvasItem, base_center: Vector2, height: float, col: Color, with_smile: bool) -> void:
	ThemePalette.draw_standing_pawn(c, base_center, height, col)
	if with_smile:
		var head_center := Vector2(base_center.x, base_center.y - height * 0.76)
		var hr: float = height * 0.22
		c.draw_circle(head_center + Vector2(-hr * 0.28, -hr * 0.05), maxf(1.8, hr * 0.11), Color("#1A1A1A"))
		c.draw_circle(head_center + Vector2(hr * 0.28, -hr * 0.05), maxf(1.8, hr * 0.11), Color("#1A1A1A"))
		c.draw_arc(head_center + Vector2(0, hr * 0.06), hr * 0.34, PI * 0.15, PI * 0.85, 12, Color("#1A1A1A"), 2.2, true)
