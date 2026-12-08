class_name PassOverlay
extends ColorRect
## Pass & Play-skærm i Partners-appens mørkeblå & cyan stil, når 2+ familiemedlemmer deler skærmen.

signal ready_pressed()

var _card_panel: PanelContainer = null
var _badge_label: Label = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _ready_btn: Button = null


func _ready() -> void:
	color = Color(0.01, 0.06, 0.15, 0.94)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card_panel = PanelContainer.new()
	_card_panel.custom_minimum_size = Vector2(340, 250)
	_card_panel.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(ThemePalette.MODAL_NAVY, ThemePalette.CYAN_LINE, 14, 2, 18)
	)
	center.add_child(_card_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	_card_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_badge_label = Label.new()
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_badge_label)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.add_theme_font_size_override("font_size", 24)
	_title_label.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.custom_minimum_size = Vector2(290, 0)
	_subtitle_label.add_theme_font_size_override("font_size", 15)
	_subtitle_label.add_theme_color_override("font_color", Color("#CDE0F2"))
	vbox.add_child(_subtitle_label)

	_ready_btn = Button.new()
	_ready_btn.custom_minimum_size = Vector2(260, 52)
	_ready_btn.add_theme_font_size_override("font_size", 19)
	ThemePalette.style_green_cta(_ready_btn)
	_ready_btn.pressed.connect(func() -> void:
		visible = false
		ready_pressed.emit()
	)
	vbox.add_child(_ready_btn)

	visible = false


func show_for_player(
	player_id: int,
	player_name: String,
	subtitle: String,
	button_label: String = "Vis mine kort"
) -> void:
	var p_col: Color = ThemePalette.primary(player_id)
	_badge_label.text = ThemePalette.team_label(GameTypes.get_team_id(player_id)).to_upper()
	_badge_label.add_theme_color_override("font_color", p_col)
	_title_label.text = "Giv skærmen til %s" % player_name
	_subtitle_label.text = subtitle
	_ready_btn.text = button_label
	_card_panel.add_theme_stylebox_override(
		"panel",
		ThemePalette.make_panel_style(ThemePalette.MODAL_NAVY, p_col, 14, 3, 18)
	)
	visible = true
