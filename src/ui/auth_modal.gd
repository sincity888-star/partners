class_name AuthModal
extends ColorRect
## 1:1 kopi af bruger-/velkomst-vinduet fra Partners-appen (Brugerens Billede 1):
## - 4 opretstående lakerede 3D-spillebrikker (Rød, Gul, Grøn, Blå)
## - Præcis de originale danske tekster om online-spil vs. offline-spil uden bruger
## - De 4 knapper i nøjagtig farve og rækkefølge:
##   1) "Fortsæt uden bruger" (mørkeblå med cyan ramme)
##   2) "Opret bruger" (gul)
##   3) "Log ind" (grøn)
##   4) "Hurtig log ind / Log ind kun med e-mail" (lyseblå)
##   samt "Brugerbetingelser" nederst!

signal continued_without_user()
signal auth_succeeded()

var firebase_ref: FirebaseService = null

var _home_view: VBoxContainer = null
var _form_view: VBoxContainer = null
var _form_title_lbl: Label = null
var _form_subtitle_lbl: Label = null
var _username_box: VBoxContainer = null
var _username_edit: LineEdit = null
var _email_box: VBoxContainer = null
var _email_lbl: Label = null
var _email_edit: LineEdit = null
var _password_box: VBoxContainer = null
var _password_edit: LineEdit = null
var _terms_text_lbl: Label = null
var _error_lbl: Label = null
var _submit_btn: Button = null

## "signup" | "login" | "quick" | "terms"
var _current_mode: String = "signup"
var _busy: bool = false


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
		ThemePalette.make_panel_style(Color("#032148"), ThemePalette.CYAN_LINE, 6, 2, 16)
	)
	margin.add_child(frame)

	var inner := MarginContainer.new()
	inner.add_theme_constant_override("margin_left", 22)
	inner.add_theme_constant_override("margin_right", 22)
	inner.add_theme_constant_override("margin_top", 16)
	inner.add_theme_constant_override("margin_bottom", 18)
	frame.add_child(inner)

	var stack := Control.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(stack)

	_build_home_view(stack)
	_build_form_view(stack)


func open_modal(p_firebase: FirebaseService) -> void:
	firebase_ref = p_firebase
	_busy = false
	_show_home()
	visible = true


func _show_home() -> void:
	_home_view.visible = true
	_form_view.visible = false
	_error_lbl.text = ""


func _build_home_view(parent: Control) -> void:
	_home_view = VBoxContainer.new()
	_home_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home_view.add_theme_constant_override("separation", 12)
	parent.add_child(_home_view)

	# Øverste række med grøn rund ✕ lukkeknap til højre (jf. Billede 1!)
	var top_r := HBoxContainer.new()
	_home_view.add_child(top_r)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(sp)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(44, 44)
	close_btn.add_theme_font_size_override("font_size", 21)
	ThemePalette.style_circle_icon_button(close_btn, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 22)
	close_btn.pressed.connect(_on_continue_guest)
	top_r.add_child(close_btn)

	var top_flex := Control.new()
	top_flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_flex.size_flags_stretch_ratio = 0.55
	_home_view.add_child(top_flex)

	# De 4 opretstående lakerede 3D-spillebrikker: Rød, Gul, Grøn, Blå!
	var pawns_art := Control.new()
	pawns_art.custom_minimum_size = Vector2(0, 138)
	pawns_art.draw.connect(func() -> void:
		var w: float = pawns_art.size.x
		var pawn_h: float = clampf(w * 0.27, 92.0, 126.0)
		var base_y: float = pawns_art.size.y - 8.0
		var pawn_cols: Array[Color] = [
			Color("#EE3B24"), # Rød
			Color("#EDD214"), # Gul
			Color("#57C92C"), # Grøn
			Color("#1B9DF0"), # Blå
		]
		var total_span: float = minf(w * 0.80, 340.0)
		var start_x: float = (w - total_span) * 0.5
		var step_x: float = total_span / 3.0
		for i in range(4):
			ThemePalette.draw_standing_pawn(
				pawns_art,
				Vector2(start_x + float(i) * step_x, base_y),
				pawn_h,
				pawn_cols[i]
			)
	)
	_home_view.add_child(pawns_art)

	# De to tekstafsnit fra Billede 1
	var txt1 := Label.new()
	txt1.text = "Vil du spille mod venner og andre online?\nFor at udfordre venner og andre online skal du logge ind eller oprette en bruger."
	txt1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt1.add_theme_font_size_override("font_size", 16)
	txt1.add_theme_color_override("font_color", Color.WHITE)
	_home_view.add_child(txt1)

	var txt2 := Label.new()
	txt2.text = "Vil du kun spille offline, behøver du ikke oprette noget – du kan bare gå i gang uden en bruger."
	txt2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	txt2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt2.add_theme_font_size_override("font_size", 15)
	txt2.add_theme_color_override("font_color", Color("#EDF4FC"))
	_home_view.add_child(txt2)

	var mid_flex := Control.new()
	mid_flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_flex.size_flags_stretch_ratio = 0.35
	_home_view.add_child(mid_flex)

	_add_thin_divider(_home_view)

	# Knap 1: Fortsæt uden bruger (mørkeblå med cyan kant)
	var btn_guest := Button.new()
	btn_guest.text = "Fortsæt uden bruger"
	btn_guest.custom_minimum_size = Vector2(0, 56)
	btn_guest.add_theme_font_size_override("font_size", 18)
	ThemePalette.style_outline_button(btn_guest, ThemePalette.CYAN_LINE, Color("#021A3C"))
	btn_guest.pressed.connect(_on_continue_guest)
	_home_view.add_child(btn_guest)

	_add_thin_divider(_home_view)

	# Knap 2: Opret bruger (gul #F2CE18)
	var btn_signup := Button.new()
	btn_signup.text = "Opret bruger"
	btn_signup.custom_minimum_size = Vector2(0, 56)
	btn_signup.add_theme_font_size_override("font_size", 18)
	_style_solid_colored_button(btn_signup, Color("#F2CE18"))
	btn_signup.pressed.connect(func() -> void: _open_subform("signup"))
	_home_view.add_child(btn_signup)

	_add_thin_divider(_home_view)

	# Knap 3: Log ind (grøn #77BF43)
	var btn_login := Button.new()
	btn_login.text = "Log ind"
	btn_login.custom_minimum_size = Vector2(0, 56)
	btn_login.add_theme_font_size_override("font_size", 18)
	_style_solid_colored_button(btn_login, Color("#77BF43"))
	btn_login.pressed.connect(func() -> void: _open_subform("login"))
	_home_view.add_child(btn_login)

	# Knap 4: Hurtig log ind / Log ind kun med e-mail (lyseblå #1DA1E2)
	var btn_quick := Button.new()
	btn_quick.text = "Hurtig log ind\nLog ind kun med e-mail"
	btn_quick.custom_minimum_size = Vector2(0, 62)
	btn_quick.add_theme_font_size_override("font_size", 16)
	_style_solid_colored_button(btn_quick, Color("#1DA1E2"))
	btn_quick.pressed.connect(func() -> void: _open_subform("quick"))
	_home_view.add_child(btn_quick)

	# Bundlink: Brugerbetingelser
	var terms_btn := Button.new()
	terms_btn.text = "Brugerbetingelser"
	terms_btn.flat = true
	terms_btn.custom_minimum_size = Vector2(0, 28)
	terms_btn.add_theme_font_size_override("font_size", 14)
	terms_btn.add_theme_color_override("font_color", Color.WHITE)
	terms_btn.pressed.connect(func() -> void: _open_subform("terms"))
	_home_view.add_child(terms_btn)


func _build_form_view(parent: Control) -> void:
	_form_view = VBoxContainer.new()
	_form_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_form_view.add_theme_constant_override("separation", 14)
	_form_view.visible = false
	parent.add_child(_form_view)

	var hdr := HBoxContainer.new()
	_form_view.add_child(hdr)

	var back_btn := Button.new()
	back_btn.text = "←"
	back_btn.custom_minimum_size = Vector2(42, 42)
	back_btn.add_theme_font_size_override("font_size", 21)
	ThemePalette.style_circle_icon_button(back_btn, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 21)
	back_btn.pressed.connect(func() -> void:
		if not _busy:
			_show_home()
	)
	hdr.add_child(back_btn)

	_form_title_lbl = Label.new()
	_form_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_form_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_form_title_lbl.add_theme_font_size_override("font_size", 23)
	_form_title_lbl.add_theme_color_override("font_color", Color.WHITE)
	hdr.add_child(_form_title_lbl)

	var close_btn2 := Button.new()
	close_btn2.text = "✕"
	close_btn2.custom_minimum_size = Vector2(42, 42)
	close_btn2.add_theme_font_size_override("font_size", 20)
	ThemePalette.style_circle_icon_button(close_btn2, ThemePalette.GREEN_CLOSE, Color.TRANSPARENT, 21)
	close_btn2.pressed.connect(func() -> void:
		if not _busy:
			visible = false
	)
	hdr.add_child(close_btn2)

	_form_subtitle_lbl = Label.new()
	_form_subtitle_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_form_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_form_subtitle_lbl.add_theme_font_size_override("font_size", 15)
	_form_subtitle_lbl.add_theme_color_override("font_color", Color("#D8E8F8"))
	_form_view.add_child(_form_subtitle_lbl)

	# Brugernavn
	_username_box = VBoxContainer.new()
	_username_box.add_theme_constant_override("separation", 4)
	_form_view.add_child(_username_box)
	var u_lbl := Label.new()
	u_lbl.text = "Brugernavn (vises i spillet)"
	u_lbl.add_theme_font_size_override("font_size", 14)
	u_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	_username_box.add_child(u_lbl)
	_username_edit = _create_styled_input("F.eks. sincity, Mor, Emil...")
	_username_box.add_child(_username_edit)

	# E-mail / Brugernavn
	_email_box = VBoxContainer.new()
	_email_box.add_theme_constant_override("separation", 4)
	_form_view.add_child(_email_box)
	_email_lbl = Label.new()
	_email_lbl.text = "E-mail"
	_email_lbl.add_theme_font_size_override("font_size", 14)
	_email_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	_email_box.add_child(_email_lbl)
	_email_edit = _create_styled_input("din@email.dk")
	_email_box.add_child(_email_edit)

	# Adgangskode
	_password_box = VBoxContainer.new()
	_password_box.add_theme_constant_override("separation", 4)
	_form_view.add_child(_password_box)
	var p_lbl := Label.new()
	p_lbl.text = "Adgangskode (mindst 6 tegn)"
	p_lbl.add_theme_font_size_override("font_size", 14)
	p_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	_password_box.add_child(p_lbl)
	_password_edit = _create_styled_input("••••••")
	_password_edit.secret = true
	_password_box.add_child(_password_edit)

	# Brugerbetingelser-tekst
	_terms_text_lbl = Label.new()
	_terms_text_lbl.text = (
		"Privat Familie-udgave af Partners:\n\n"
		+ "• Din brugerkonto gemmer kun dit valgte brugernavn, din avatar/profilbillede, din XP/statistik og dine igangværende online-spil.\n"
		+ "• Alle data ligger privat i dit eget Firebase-projekt (partners_users & partners_matches).\n"
		+ "• Du kan til enhver tid spille helt offline via 'Fortsæt uden bruger' eller logge ud under fanen 'Mig'."
	)
	_terms_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_terms_text_lbl.add_theme_font_size_override("font_size", 15)
	_terms_text_lbl.add_theme_color_override("font_color", Color.WHITE)
	_form_view.add_child(_terms_text_lbl)

	_error_lbl = Label.new()
	_error_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_lbl.add_theme_font_size_override("font_size", 14)
	_error_lbl.add_theme_color_override("font_color", Color("#FF8A75"))
	_form_view.add_child(_error_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_form_view.add_child(spacer)

	_submit_btn = Button.new()
	_submit_btn.text = "FORTSÆT"
	_submit_btn.custom_minimum_size = Vector2(0, 56)
	_submit_btn.add_theme_font_size_override("font_size", 19)
	ThemePalette.style_green_cta(_submit_btn)
	_submit_btn.pressed.connect(_on_submit_pressed)
	_form_view.add_child(_submit_btn)


func _open_subform(mode: String) -> void:
	_current_mode = mode
	_home_view.visible = false
	_form_view.visible = true
	_error_lbl.text = ""
	_password_edit.text = ""

	match mode:
		"signup":
			_form_title_lbl.text = "Opret bruger"
			_form_subtitle_lbl.text = "Opret din Partners-profil, så du kan spille online med familien og gemme XP & avatar."
			_username_box.visible = true
			_email_box.visible = true
			_email_lbl.text = "E-mail"
			_email_edit.placeholder_text = "din@email.dk"
			_password_box.visible = true
			_terms_text_lbl.visible = false
			_submit_btn.visible = true
			_submit_btn.text = "OPRET BRUGER"
			_style_solid_colored_button(_submit_btn, Color("#F2CE18"))

		"login":
			_form_title_lbl.text = "Log ind"
			_form_subtitle_lbl.text = "Log ind med dit brugernavn eller din e-mailadresse."
			_username_box.visible = false
			_email_box.visible = true
			_email_lbl.text = "E-mail eller brugernavn"
			_email_edit.placeholder_text = "F.eks. sincity eller din@email.dk"
			_password_box.visible = true
			_terms_text_lbl.visible = false
			_submit_btn.visible = true
			_submit_btn.text = "LOG IND"
			_style_solid_colored_button(_submit_btn, Color("#77BF43"))

		"quick":
			_form_title_lbl.text = "Hurtig log ind"
			_form_subtitle_lbl.text = "Log ind (eller opret dig automatisk) kun med din e-mail — helt uden at huske adgangskode!"
			_username_box.visible = true
			_email_box.visible = true
			_email_lbl.text = "E-mail"
			_email_edit.placeholder_text = "din@email.dk"
			_password_box.visible = false
			_terms_text_lbl.visible = false
			_submit_btn.visible = true
			_submit_btn.text = "HURTIG LOG IND"
			_style_solid_colored_button(_submit_btn, Color("#1DA1E2"))

		"terms":
			_form_title_lbl.text = "Brugerbetingelser"
			_form_subtitle_lbl.text = ""
			_username_box.visible = false
			_email_box.visible = false
			_password_box.visible = false
			_terms_text_lbl.visible = true
			_submit_btn.visible = true
			_submit_btn.text = "TILBAGE"
			ThemePalette.style_outline_button(_submit_btn, ThemePalette.CYAN_LINE, Color("#021A3C"))


func _on_submit_pressed() -> void:
	if _busy:
		return
	if _current_mode == "terms":
		_show_home()
		return
	if firebase_ref == null:
		_error_lbl.text = "Firebase-service mangler."
		return

	_busy = true
	_submit_btn.disabled = true
	_error_lbl.add_theme_color_override("font_color", ThemePalette.YELLOW_TEXT)
	_error_lbl.text = "Forbinder til Firebase..."

	var res: Dictionary = {}
	match _current_mode:
		"signup":
			res = await firebase_ref.register_user(_username_edit.text, _email_edit.text, _password_edit.text)
		"login":
			res = await firebase_ref.login_user(_email_edit.text, _password_edit.text)
		"quick":
			res = await firebase_ref.quick_email_login(_email_edit.text, _username_edit.text)

	_busy = false
	_submit_btn.disabled = false

	if bool(res.get("ok", false)):
		visible = false
		auth_succeeded.emit()
	else:
		_error_lbl.add_theme_color_override("font_color", Color("#FF8A75"))
		_error_lbl.text = String(res.get("error", "Kunne ikke logge ind."))


func _on_continue_guest() -> void:
	if firebase_ref != null and firebase_ref.save_mgr != null:
		firebase_ref.save_mgr.profile["guest_acknowledged"] = true
		firebase_ref.save_mgr.save_all()
	visible = false
	continued_without_user.emit()


static func _add_thin_divider(parent: VBoxContainer) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.10, 0.36, 0.65, 0.48)
	parent.add_child(line)


static func _style_solid_colored_button(btn: Button, bg: Color) -> void:
	var normal := ThemePalette.make_panel_style(bg, Color.TRANSPARENT, 5, 0, 4)
	var hover := ThemePalette.make_panel_style(bg.lightened(0.08), Color.TRANSPARENT, 5, 0, 4)
	var pressed := ThemePalette.make_panel_style(bg.darkened(0.10), Color.TRANSPARENT, 5, 0, 2)
	var disabled := ThemePalette.make_panel_style(Color("#39546E"), Color.TRANSPARENT, 5, 0, 0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	btn.add_theme_constant_override("shadow_offset_y", 2)


static func _create_styled_input(placeholder: String) -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.custom_minimum_size = Vector2(0, 46)
	le.add_theme_font_size_override("font_size", 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	le.add_theme_stylebox_override("normal", sb)
	le.add_theme_stylebox_override("focus", sb)
	le.add_theme_color_override("font_color", Color("#142234"))
	le.add_theme_color_override("font_placeholder_color", Color("#748496"))
	le.add_theme_color_override("caret_color", Color("#032148"))
	return le
