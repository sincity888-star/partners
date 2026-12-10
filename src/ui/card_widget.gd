class_name CardWidget
extends Control
## 1:1 visuel kopi af de originale hvide Partners-kort fra skærmbillederne:
## - Hvid kortflade med afrundede hjørner (og lysende cyan ramme ved valgt kort)
## - Hjørnesymboler i alle 4 hjørner (nederste to roteret 180° som rigtige spillekort)
## - Stor mørk koksgrå midtercirkel (#2D2E30) med:
##   * Hvidt hjerte (rent ♥-kort)
##   * To skrå mini-kort ved kombinationskort (♥/8, ♥/13, 1/14)
##   * To hvide brikker + buede byttepile ved Byt plads-kortet
##   * Baglæns-pil/-4 og 7×1 samt klassiske hvide serif-tal for 2,3,5,6,9,10,12.

signal card_pressed(card_id: int)

var card: CardData = null
var face_up: bool = true
var playable: bool = true
var selected: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(96, 140)


func setup_card(
	p_card: CardData,
	p_face_up: bool = true,
	p_playable: bool = true,
	p_selected: bool = false
) -> void:
	card = p_card
	face_up = p_face_up
	playable = p_playable
	selected = p_selected
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and card != null:
			card_pressed.emit(card.id)
			accept_event()


func _draw() -> void:
	var lift_y: float = -8.0 if selected else 0.0
	var rect := Rect2(Vector2(3, 8 + lift_y), Vector2(size.x - 6, size.y - 12))
	draw_card_in_rect(self, rect, card, face_up, playable, selected)


## Statisk tegnefunktion så både korthånden OG midter-afkastkortet på spillehjulet
## kan tegne nøjagtig samme Partners-kort i enhver størrelse!
static func draw_card_in_rect(
	canvas: CanvasItem,
	rect: Rect2,
	p_card: CardData,
	p_face_up: bool = true,
	p_playable: bool = true,
	p_selected: bool = false,
	border_override: Color = Color(0, 0, 0, 0)
) -> void:
	var font: Font = ThemeDB.fallback_font
	var corner_r: int = max(5, int(rect.size.x * 0.09))

	# Slagskygge
	var sh := StyleBoxFlat.new()
	sh.bg_color = Color(0, 0, 0, 0.32)
	sh.set_corner_radius_all(corner_r)
	canvas.draw_style_box(sh, Rect2(rect.position + Vector2(0, 3), rect.size))

	if not p_face_up or p_card == null:
		var back_sb := StyleBoxFlat.new()
		back_sb.bg_color = Color.WHITE
		back_sb.border_color = Color("#1A2634")
		back_sb.set_border_width_all(2)
		back_sb.set_corner_radius_all(corner_r)
		canvas.draw_style_box(back_sb, rect)
		var c_back: Vector2 = rect.get_center()
		var r_back: float = minf(rect.size.x, rect.size.y) * 0.34
		canvas.draw_circle(c_back, r_back, ThemePalette.CARD_CHARCOAL)
		var back_fs: int = max(9, int(r_back * 0.95))
		canvas.draw_string(font, c_back + Vector2(-r_back, back_fs * 0.35), "P", HORIZONTAL_ALIGNMENT_CENTER, r_back * 2.0, back_fs, Color.WHITE)
		return

	# Lysende cyan valgramme som på billede 9!
	if p_selected:
		var glow_sb := StyleBoxFlat.new()
		glow_sb.bg_color = Color(ThemePalette.CYAN_GLOW, 0.35)
		glow_sb.set_corner_radius_all(corner_r + 3)
		canvas.draw_style_box(glow_sb, rect.grow(3.5))

	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color.WHITE if p_playable else Color("#DCE3EC")
	if border_override.a > 0.0:
		card_sb.border_color = border_override
		card_sb.set_border_width_all(2)
	elif p_selected:
		card_sb.border_color = ThemePalette.CYAN_GLOW
		card_sb.set_border_width_all(3)
	else:
		card_sb.border_color = Color("#5A6572")
		card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(corner_r)
	canvas.draw_style_box(card_sb, rect)

	var alpha: float = 1.0 if p_playable else 0.52
	var charcoal := Color(ThemePalette.CARD_CHARCOAL.r, ThemePalette.CARD_CHARCOAL.g, ThemePalette.CARD_CHARCOAL.b, alpha)
	var white_col := Color(1, 1, 1, alpha)

	var center: Vector2 = rect.get_center()
	var circle_r: float = rect.size.x * 0.375
	canvas.draw_circle(center, circle_r, charcoal)

	# Hjørneindekser (4 hjørner, nederste roteret 180°)
	var pad_x: float = rect.size.x * 0.11
	var pad_y: float = rect.size.y * 0.06
	var idx_fs: int = max(9, int(rect.size.x * 0.165))

	match p_card.kind:
		GameTypes.CardKind.HEART:
			_draw_heart_shape(canvas, center + Vector2(0, -circle_r * 0.06), circle_r * 0.56, white_col)
			var h_sz: float = rect.size.x * 0.075
			_draw_heart_shape(canvas, rect.position + Vector2(pad_x + h_sz * 0.4, pad_y + h_sz * 0.8), h_sz, charcoal)
			_draw_heart_shape(canvas, Vector2(rect.end.x - pad_x - h_sz * 0.4, rect.position.y + pad_y + h_sz * 0.8), h_sz, charcoal)
			_draw_heart_shape(canvas, Vector2(rect.position.x + pad_x + h_sz * 0.4, rect.end.y - pad_y - h_sz * 0.8), h_sz, charcoal, true)
			_draw_heart_shape(canvas, rect.end - Vector2(pad_x + h_sz * 0.4, pad_y + h_sz * 0.8), h_sz, charcoal, true)

		GameTypes.CardKind.HEART_OR_EIGHT, GameTypes.CardKind.HEART_OR_THIRTEEN:
			var num_str: String = "8" if p_card.kind == GameTypes.CardKind.HEART_OR_EIGHT else "13"
			_draw_dual_mini_cards(canvas, font, center, circle_r, "♥", num_str, white_col, charcoal)
			var h_sz2: float = rect.size.x * 0.08
			_draw_heart_shape(canvas, rect.position + Vector2(pad_x + h_sz2 * 0.4, pad_y + h_sz2 * 0.8), h_sz2, charcoal)
			_draw_corner_text(canvas, font, Vector2(rect.end.x - pad_x, rect.position.y + pad_y + idx_fs * 0.88), num_str, idx_fs, charcoal, false, true)
			_draw_corner_text(canvas, font, Vector2(rect.position.x + pad_x, rect.end.y - pad_y - idx_fs * 0.88), num_str, idx_fs, charcoal, true, false)
			_draw_heart_shape(canvas, rect.end - Vector2(pad_x + h_sz2 * 0.4, pad_y + h_sz2 * 0.8), h_sz2, charcoal, true)

		GameTypes.CardKind.ONE_OR_FOURTEEN:
			_draw_dual_mini_cards(canvas, font, center, circle_r, "1", "14", white_col, charcoal)
			_draw_corner_text(canvas, font, rect.position + Vector2(pad_x, pad_y + idx_fs * 0.88), "1", idx_fs, charcoal, false, false)
			_draw_corner_text(canvas, font, Vector2(rect.end.x - pad_x, rect.position.y + pad_y + idx_fs * 0.88), "14", idx_fs, charcoal, false, true)
			_draw_corner_text(canvas, font, Vector2(rect.position.x + pad_x, rect.end.y - pad_y - idx_fs * 0.88), "14", idx_fs, charcoal, true, false)
			_draw_corner_text(canvas, font, rect.end - Vector2(pad_x, pad_y + idx_fs * 0.88), "1", idx_fs, charcoal, true, true)

		GameTypes.CardKind.SWAP:
			_draw_swap_pawns_symbol(canvas, center, circle_r, white_col)
			var sw_r: float = rect.size.x * 0.082
			var c_pad_x: float = pad_x + sw_r * 0.75
			var c_pad_y: float = pad_y + sw_r * 0.82
			ThemePalette.draw_vector_icon(canvas, rect.position + Vector2(c_pad_x, c_pad_y), sw_r, "swap", charcoal)
			ThemePalette.draw_vector_icon(canvas, Vector2(rect.end.x - c_pad_x, rect.position.y + c_pad_y), sw_r, "swap", charcoal)
			ThemePalette.draw_vector_icon(canvas, Vector2(rect.position.x + c_pad_x, rect.end.y - c_pad_y), sw_r, "swap", charcoal)
			ThemePalette.draw_vector_icon(canvas, rect.end - Vector2(c_pad_x, c_pad_y), sw_r, "swap", charcoal)

		GameTypes.CardKind.MINUS_FOUR:
			_draw_div_four_symbol(canvas, font, center, circle_r, white_col)
			_draw_four_corners_same(canvas, font, rect, pad_x, pad_y, "÷4", max(8, int(idx_fs * 0.88)), charcoal)

		GameTypes.CardKind.SEVEN_SPLIT:
			_draw_seven_star_one_symbol(canvas, font, center, circle_r, white_col)
			_draw_four_corners_same(canvas, font, rect, pad_x, pad_y, "7*1", max(8, int(idx_fs * 0.78)), charcoal)

		_:
			var val_txt: String = p_card.get_short_label()
			var big_fs: int = max(14, int(circle_r * (1.35 if val_txt.length() == 1 else 1.08)))
			canvas.draw_string(
				font,
				center + Vector2(-circle_r, big_fs * 0.36),
				val_txt,
				HORIZONTAL_ALIGNMENT_CENTER,
				circle_r * 2.0,
				big_fs,
				white_col
			)
			_draw_four_corners_same(canvas, font, rect, pad_x, pad_y, val_txt, idx_fs, charcoal)


static func _draw_four_corners_same(
	canvas: CanvasItem,
	font: Font,
	rect: Rect2,
	pad_x: float,
	pad_y: float,
	txt: String,
	fs: int,
	col: Color
) -> void:
	_draw_corner_text(canvas, font, rect.position + Vector2(pad_x, pad_y + fs * 0.88), txt, fs, col, false, false)
	_draw_corner_text(canvas, font, Vector2(rect.end.x - pad_x, rect.position.y + pad_y + fs * 0.88), txt, fs, col, false, true)
	_draw_corner_text(canvas, font, Vector2(rect.position.x + pad_x, rect.end.y - pad_y - fs * 0.88), txt, fs, col, true, false)
	_draw_corner_text(canvas, font, rect.end - Vector2(pad_x, pad_y + fs * 0.88), txt, fs, col, true, true)


static func _draw_corner_text(
	canvas: CanvasItem,
	font: Font,
	anchor_pos: Vector2,
	txt: String,
	fs: int,
	col: Color,
	upside_down: bool,
	align_right: bool
) -> void:
	var box_w: float = float(fs) * 2.0
	if not upside_down:
		var draw_pos: Vector2 = anchor_pos if not align_right else (anchor_pos - Vector2(box_w, 0))
		canvas.draw_string(
			font,
			draw_pos,
			txt,
			HORIZONTAL_ALIGNMENT_RIGHT if align_right else HORIZONTAL_ALIGNMENT_LEFT,
			box_w,
			fs,
			col
		)
	else:
		canvas.draw_set_transform(anchor_pos, PI, Vector2.ONE)
		var draw_pos_inv: Vector2 = Vector2.ZERO if not align_right else Vector2(-box_w, 0)
		canvas.draw_string(
			font,
			draw_pos_inv,
			txt,
			HORIZONTAL_ALIGNMENT_RIGHT if align_right else HORIZONTAL_ALIGNMENT_LEFT,
			box_w,
			fs,
			col
		)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Tegner de 2 skrå mini-kort inde i midtercirklen (som ♥/8 på skærmbillede 8 og 9!).
static func _draw_dual_mini_cards(
	canvas: CanvasItem,
	font: Font,
	center: Vector2,
	circle_r: float,
	left_symbol: String,
	right_symbol: String,
	white_col: Color,
	charcoal: Color
) -> void:
	var mw: float = circle_r * 0.72
	var mh: float = circle_r * 0.98
	var mini_sb := StyleBoxFlat.new()
	mini_sb.bg_color = white_col
	mini_sb.border_color = charcoal
	mini_sb.set_border_width_all(1)
	mini_sb.set_corner_radius_all(max(2, int(mw * 0.14)))

	# Venstre skrå mini-kort
	var left_c: Vector2 = center + Vector2(-circle_r * 0.30, 0)
	canvas.draw_set_transform(left_c, deg_to_rad(-11.0), Vector2.ONE)
	canvas.draw_style_box(mini_sb, Rect2(Vector2(-mw * 0.5, -mh * 0.5), Vector2(mw, mh)))
	canvas.draw_circle(Vector2.ZERO, mw * 0.36, charcoal)
	if left_symbol == "♥":
		_draw_heart_shape(canvas, Vector2(0, -mw * 0.02), mw * 0.22, white_col)
	else:
		var lfs: int = max(8, int(mw * 0.45))
		canvas.draw_string(font, Vector2(-mw * 0.5, lfs * 0.36), left_symbol, HORIZONTAL_ALIGNMENT_CENTER, mw, lfs, white_col)

	# Højre skrå mini-kort
	var right_c: Vector2 = center + Vector2(circle_r * 0.30, 0)
	canvas.draw_set_transform(right_c, deg_to_rad(11.0), Vector2.ONE)
	canvas.draw_style_box(mini_sb, Rect2(Vector2(-mw * 0.5, -mh * 0.5), Vector2(mw, mh)))
	canvas.draw_circle(Vector2.ZERO, mw * 0.36, charcoal)
	var rfs: int = max(7, int(mw * (0.44 if right_symbol.length() == 1 else 0.34)))
	canvas.draw_string(font, Vector2(-mw * 0.5, rfs * 0.36), right_symbol, HORIZONTAL_ALIGNMENT_CENTER, mw, rfs, white_col)

	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Tegner de to hvide spillebrikker + buede byttepile inde i midtercirklen (som Byt-kortet på billede 8!).
static func _draw_swap_pawns_symbol(
	canvas: CanvasItem,
	center: Vector2,
	circle_r: float,
	white_col: Color
) -> void:
	for side_sign in [-1.0, 1.0]:
		var px: float = center.x + float(side_sign) * circle_r * 0.28
		var base_y: float = center.y + circle_r * 0.34
		var top_y: float = center.y - circle_r * 0.10
		canvas.draw_circle(Vector2(px, top_y - circle_r * 0.14), circle_r * 0.16, white_col)
		var cone := PackedVector2Array([
			Vector2(px - circle_r * 0.20, base_y),
			Vector2(px + circle_r * 0.20, base_y),
			Vector2(px + circle_r * 0.09, top_y),
			Vector2(px - circle_r * 0.09, top_y),
		])
		canvas.draw_colored_polygon(cone, white_col)

	# Øvre og nedre buede bytte-pile
	canvas.draw_arc(center + Vector2(0, -circle_r * 0.16), circle_r * 0.54, PI * 1.24, PI * 1.76, 12, white_col, maxf(1.6, circle_r * 0.08), true)
	canvas.draw_arc(center + Vector2(0, circle_r * 0.16), circle_r * 0.54, PI * 0.24, PI * 0.76, 12, white_col, maxf(1.6, circle_r * 0.08), true)


## Tegner dansk "÷4" (minus 4 med prik over og under stregen + 4-tal, nøjagtig som i videoen 00:15!).
static func _draw_div_four_symbol(
	canvas: CanvasItem,
	font: Font,
	center: Vector2,
	circle_r: float,
	white_col: Color
) -> void:
	var div_cx: float = center.x - circle_r * 0.36
	var bar_w: float = circle_r * 0.44
	var bar_h: float = maxf(2.2, circle_r * 0.11)
	canvas.draw_rect(Rect2(div_cx - bar_w * 0.5, center.y - bar_h * 0.5, bar_w, bar_h), white_col)
	var dot_r: float = maxf(1.8, circle_r * 0.085)
	canvas.draw_circle(Vector2(div_cx, center.y - circle_r * 0.22), dot_r, white_col)
	canvas.draw_circle(Vector2(div_cx, center.y + circle_r * 0.22), dot_r, white_col)

	var fs4: int = max(13, int(circle_r * 1.25))
	canvas.draw_string(
		font,
		Vector2(center.x - circle_r * 0.05, center.y + float(fs4) * 0.36),
		"4",
		HORIZONTAL_ALIGNMENT_CENTER,
		circle_r * 0.85,
		fs4,
		white_col
	)


## Tegner "7★1" (7, 5-takket stjerne og 1 i midtercirklen, nøjagtig som i videoen 00:15 & 00:19!).
static func _draw_seven_star_one_symbol(
	canvas: CanvasItem,
	font: Font,
	center: Vector2,
	circle_r: float,
	white_col: Color
) -> void:
	var fs: int = max(12, int(circle_r * 1.12))
	canvas.draw_string(
		font,
		Vector2(center.x - circle_r * 0.86, center.y + float(fs) * 0.36),
		"7",
		HORIZONTAL_ALIGNMENT_CENTER,
		circle_r * 0.65,
		fs,
		white_col
	)
	_draw_five_star(canvas, center + Vector2(0, -circle_r * 0.02), circle_r * 0.23, white_col)
	canvas.draw_string(
		font,
		Vector2(center.x + circle_r * 0.21, center.y + float(fs) * 0.36),
		"1",
		HORIZONTAL_ALIGNMENT_CENTER,
		circle_r * 0.65,
		fs,
		white_col
	)


static func _draw_five_star(canvas: CanvasItem, center: Vector2, outer_r: float, col: Color) -> void:
	var inner_r: float = outer_r * 0.42
	var pts := PackedVector2Array()
	for i in range(10):
		var ang: float = -PI * 0.5 + float(i) * (PI / 5.0)
		var r: float = outer_r if (i % 2 == 0) else inner_r
		pts.append(center + Vector2(cos(ang), sin(ang)) * r)
	canvas.draw_colored_polygon(pts, col)


static func _draw_heart_shape(
	canvas: CanvasItem,
	pos: Vector2,
	sz: float,
	col: Color,
	upside_down: bool = false
) -> void:
	if upside_down:
		canvas.draw_set_transform(pos, PI, Vector2.ONE)
		_draw_heart_raw(canvas, Vector2.ZERO, sz, col)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		_draw_heart_raw(canvas, pos, sz, col)


static func _draw_heart_raw(canvas: CanvasItem, pos: Vector2, sz: float, col: Color) -> void:
	canvas.draw_circle(pos + Vector2(-sz * 0.42, -sz * 0.18), sz * 0.48, col)
	canvas.draw_circle(pos + Vector2(sz * 0.42, -sz * 0.18), sz * 0.48, col)
	var tri := PackedVector2Array([
		pos + Vector2(-sz * 0.87, -sz * 0.02),
		pos + Vector2(sz * 0.87, -sz * 0.02),
		pos + Vector2(0.0, sz * 0.96),
	])
	canvas.draw_colored_polygon(tri, col)
