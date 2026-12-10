class_name ProfileAvatarModal
extends ColorRect
## Profil- og Avatar/Billedvælger (åbnes fra person+blyant-ikonet ✎ på "Mig"-siden, jf. Billede 2!):
## - Skift brugernavn
## - Vælg mellem 10 indbyggede avatarer (inkl. Fåret fra Billede 2, Konge, Viking, Kat, Hund, Ræv, Panda, Ugle, Guldbrik)
## - Upload dit eget billede/foto fra PC eller mobil (beskæres automatisk til et skarpt rundt portræt og gemmes i skyen!).

signal profile_saved()

var save_mgr_ref: SaveManager = null
var firebase_ref: FirebaseService = null

var _preview_ctrl: Control = null
var _name_edit: LineEdit = null
var _status_lbl: Label = null
var _preset_buttons: Array[Control] = []
var _fallback_file_dialog: FileDialog = null

var _draft_avatar_id: String = "default"
var _draft_avatar_b64: String = ""
var _saving: bool = false


func _ready() -> void:
	color = Color(0.0, 0.04, 0.10, 0.80)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 28)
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
	inner.add_theme_constant_override("margin_left", 20)
	inner.add_theme_constant_override("margin_right", 20)
	inner.add_theme_constant_override("margin_top", 16)
	inner.add_theme_constant_override("margin_bottom", 18)
	frame.add_child(inner)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	inner.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var sp_l := Control.new()
	sp_l.custom_minimum_size = Vector2(42, 42)
	hdr.add_child(sp_l)

	var title := Label.new()
	title.text = "Rediger profil & billede"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color.WHITE)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(42, 42)
	ThemePalette.style_circle_icon_button(close_btn, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 21)
	ThemePalette.set_button_vector_icon(close_btn, "close", Color.WHITE, 0.34)
	close_btn.pressed.connect(func() -> void:
		if not _saving:
			visible = false
	)
	hdr.add_child(close_btn)

	# Stor cirkulær forhåndsvisning
	var prev_center := CenterContainer.new()
	vbox.add_child(prev_center)
	_preview_ctrl = Control.new()
	_preview_ctrl.custom_minimum_size = Vector2(124, 124)
	_preview_ctrl.draw.connect(func() -> void:
		ThemePalette.draw_avatar(
			_preview_ctrl,
			Vector2(62, 62),
			58.0,
			ThemePalette.CYAN_LINE,
			true,
			GameTypes.BotPersona.MRS_WISE,
			_draft_avatar_id,
			_draft_avatar_b64
		)
	)
	prev_center.add_child(_preview_ctrl)

	# Knap til at uploade eget billede fra PC / Mobil
	var upload_btn := Button.new()
	upload_btn.text = "    Vælg dit eget billede / foto"
	upload_btn.custom_minimum_size = Vector2(0, 44)
	upload_btn.add_theme_font_size_override("font_size", 16)
	ThemePalette.style_outline_button(upload_btn, ThemePalette.CYAN_GLOW, Color("#05336B"))
	upload_btn.draw.connect(func() -> void:
		ThemePalette.draw_vector_icon(upload_btn, Vector2(34.0, upload_btn.size.y * 0.5), 11.0, "camera", ThemePalette.CYAN_GLOW, Color("#05336B"))
	)
	upload_btn.pressed.connect(_on_pick_custom_image_pressed)
	vbox.add_child(upload_btn)

	# Brugernavn
	var nm_lbl := Label.new()
	nm_lbl.text = "Brugernavn:"
	nm_lbl.add_theme_font_size_override("font_size", 14)
	nm_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	vbox.add_child(nm_lbl)

	_name_edit = AuthModal._create_styled_input("Dit navn i spillet...")
	vbox.add_child(_name_edit)

	# Avatar-galleri
	var gal_lbl := Label.new()
	gal_lbl.text = "Eller vælg en indbygget avatar:"
	gal_lbl.add_theme_font_size_override("font_size", 14)
	gal_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	vbox.add_child(gal_lbl)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(sc)

	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 10)
	sc.add_child(flow)

	for preset in ThemePalette.AVATAR_PRESETS:
		var pid: String = String(preset["id"])
		var plabel: String = String(preset["label"])
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 3)

		var icon_ctrl := Control.new()
		icon_ctrl.custom_minimum_size = Vector2(72, 72)
		icon_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
		icon_ctrl.draw.connect(func() -> void:
			var is_sel: bool = (_draft_avatar_b64.is_empty() and _draft_avatar_id == pid)
			var r_col: Color = ThemePalette.YELLOW_TRAY if is_sel else ThemePalette.CYAN_LINE
			ThemePalette.draw_avatar(
				icon_ctrl,
				Vector2(36, 36),
				32.0,
				r_col,
				true,
				GameTypes.BotPersona.MRS_WISE,
				pid,
				""
			)
		)
		icon_ctrl.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (ev as InputEventMouseButton).pressed:
				_draft_avatar_id = pid
				_draft_avatar_b64 = ""
				_refresh_gallery()
		)
		cell.add_child(icon_ctrl)
		_preset_buttons.append(icon_ctrl)

		var clbl := Label.new()
		clbl.text = plabel
		clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		clbl.add_theme_font_size_override("font_size", 12)
		clbl.add_theme_color_override("font_color", Color.WHITE)
		cell.add_child(clbl)
		flow.add_child(cell)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	vbox.add_child(_status_lbl)

	var save_btn := Button.new()
	save_btn.text = "GEM PROFIL"
	save_btn.custom_minimum_size = Vector2(0, 52)
	save_btn.add_theme_font_size_override("font_size", 19)
	ThemePalette.style_green_cta(save_btn)
	save_btn.pressed.connect(_on_save_pressed)
	vbox.add_child(save_btn)

	_fallback_file_dialog = FileDialog.new()
	_fallback_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_fallback_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_fallback_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Billedfiler"])
	_fallback_file_dialog.file_selected.connect(_on_image_file_chosen)
	add_child(_fallback_file_dialog)


func open_modal(p_save_mgr: SaveManager, p_firebase: FirebaseService) -> void:
	save_mgr_ref = p_save_mgr
	firebase_ref = p_firebase
	_saving = false
	_status_lbl.text = ""
	if save_mgr_ref != null:
		_name_edit.text = String(save_mgr_ref.profile.get("name", "Mig"))
		_draft_avatar_id = String(save_mgr_ref.profile.get("avatar_id", "default"))
		_draft_avatar_b64 = String(save_mgr_ref.profile.get("avatar_b64", ""))
	_refresh_gallery()
	visible = true


func _refresh_gallery() -> void:
	if _preview_ctrl != null:
		_preview_ctrl.queue_redraw()
	for btn in _preset_buttons:
		btn.queue_redraw()


func _on_pick_custom_image_pressed() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		DisplayServer.file_dialog_show(
			"Vælg profilbillede",
			"",
			"",
			false,
			DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Billeder;image/png,image/jpeg,image/webp"]),
			func(status: bool, selected_paths: PackedStringArray, _filter_idx: int) -> void:
				if status and not selected_paths.is_empty():
					_on_image_file_chosen(selected_paths[0])
		)
	else:
		_fallback_file_dialog.popup_centered_ratio(0.88)


func _on_image_file_chosen(path: String) -> void:
	var encoded: String = FirebaseService.encode_image_file_to_avatar_b64(path)
	if encoded.is_empty():
		_status_lbl.text = "Kunne ikke indlæse billedfilen."
		return
	_draft_avatar_id = "custom"
	_draft_avatar_b64 = encoded
	_status_lbl.text = "Eget billede valgt!"
	_refresh_gallery()


func _on_save_pressed() -> void:
	if _saving or save_mgr_ref == null:
		return
	var clean_nm: String = _name_edit.text.strip_edges()
	if not clean_nm.is_empty():
		save_mgr_ref.profile["name"] = clean_nm
	save_mgr_ref.profile["avatar_id"] = _draft_avatar_id
	save_mgr_ref.profile["avatar_b64"] = _draft_avatar_b64
	save_mgr_ref.save_all()

	if firebase_ref != null and save_mgr_ref.is_logged_in():
		_saving = true
		_status_lbl.text = "Gemmer profil i skyen..."
		await firebase_ref.push_own_profile()
		await firebase_ref.sync_avatar_into_my_active_matches()
		_saving = false

	visible = false
	profile_saved.emit()
