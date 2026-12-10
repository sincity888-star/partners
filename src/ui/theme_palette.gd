class_name ThemePalette
extends RefCounted
## Farvepalet, UI-stilarter og vektor-tegnehjælpere til 1:1-kopien af Partners-appen.

const BG_DARK_NAVY := Color("#012252")
const BG_ROYAL_CENTER := Color("#0269AC")
const TOPBAR_NAVY := Color("#022B60")
const MODAL_NAVY := Color("#042147")
const MODAL_DARK_ROW := Color("#021631")
const CYAN_LINE := Color("#1AA3E8")
const CYAN_GLOW := Color("#29D3FF")
const GREEN_CTA := Color("#74BF44")
const GREEN_CLOSE := Color("#78C143")
const YELLOW_TRAY := Color("#F5C414")
const YELLOW_TEXT := Color("#F7CE26")
const CARD_CHARCOAL := Color("#2D2E30")

## Spillerfarver på UI/avatarer & lakerede 3D-brikker (med uret: 0=Rød SV, 1=Gul NV, 2=Grøn NØ, 3=Blå SØ)
const PLAYER_PRIMARY: Array[Color] = [
	Color("#EE4C2C"), # 0: Klar lakeret Rød (Par 1)
	Color("#EAC812"), # 1: Klar lakeret Gul (Par 2)
	Color("#4CC630"), # 2: Klar lakeret Grøn (Par 1)
	Color("#1E9DF0"), # 3: Klar lakeret Blå (Par 2)
]

## Præcise lyse spilleplade-farver målt direkte fra den originale Partners-app (kiler, målkegler & hjem-kant):
const BOARD_WEDGE_COLORS: Array[Color] = [
	Color("#FF7844"), # 0: Koralrød/orange kile (#FF7844)
	Color("#FEE644"), # 1: Solgul kile (#FEE644)
	Color("#91FF5E"), # 2: Frisk limegrøn kile (#91FF5E)
	Color("#51BEFF"), # 3: Himmelblå kile (#51BEFF)
]

## Forsænket bundfarve i de 4 runde Hjem-reder (målt fra original-appen):
const BOARD_NEST_TRAY: Array[Color] = [
	Color("#CA603E"), # 0: Dæmpet varm rødbrun
	Color("#CAB63C"), # 1: Dæmpet varm okkergul
	Color("#75CA4E"), # 2: Dæmpet varm grøn
	Color("#3F99CE"), # 3: Dæmpet varm blå
]

const PLAYER_LIGHT: Array[Color] = [
	Color("#FFA494"),
	Color("#FFF28C"),
	Color("#A6F78E"),
	Color("#8ED9FF"),
]

const PLAYER_DARK: Array[Color] = [
	Color("#8A1B0A"),
	Color("#8C7400"),
	Color("#1D6E0E"),
	Color("#094F86"),
]

const AVATAR_PRESETS: Array[Dictionary] = [
	{"id": "default", "label": "Standard"},
	{"id": "sheep", "label": "Fåret"},
	{"id": "king", "label": "Konge"},
	{"id": "viking", "label": "Viking"},
	{"id": "cat", "label": "Kat"},
	{"id": "dog", "label": "Hund"},
	{"id": "fox", "label": "Ræv"},
	{"id": "panda", "label": "Panda"},
	{"id": "owl", "label": "Ugle"},
	{"id": "star_pawn", "label": "Guldbrik"},
]

static var _b64_tex_cache: Dictionary = {}


static func primary(player_id: int) -> Color:
	return PLAYER_PRIMARY[posmod(player_id, 4)]


static func board_color(player_id: int) -> Color:
	return BOARD_WEDGE_COLORS[posmod(player_id, 4)]


static func nest_tray_color(player_id: int) -> Color:
	return BOARD_NEST_TRAY[posmod(player_id, 4)]


static func light(player_id: int) -> Color:
	return PLAYER_LIGHT[posmod(player_id, 4)]


static func dark(player_id: int) -> Color:
	return PLAYER_DARK[posmod(player_id, 4)]


static func team_label(team_id: int) -> String:
	return "Par 1 (Rød & Grøn)" if team_id == 0 else "Par 2 (Gul & Blå)"


static func make_panel_style(
	bg_color: Color,
	border_color: Color = CYAN_LINE,
	corner_radius: int = 12,
	border_width: int = 2,
	shadow_size: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(corner_radius)
	if shadow_size > 0:
		sb.shadow_color = Color(0.0, 0.03, 0.09, 0.42)
		sb.shadow_size = shadow_size
		sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_pill_style(
	bg_color: Color = Color("#031B3B"),
	border_color: Color = Color("#1668A8"),
	radius: int = 18
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


static func style_green_cta(btn: Button) -> void:
	var normal := make_panel_style(GREEN_CTA, GREEN_CTA.lightened(0.15), 6, 0, 4)
	normal.content_margin_top = 12
	normal.content_margin_bottom = 12
	var hover := make_panel_style(GREEN_CTA.lightened(0.08), Color.TRANSPARENT, 6, 0, 4)
	var pressed := make_panel_style(GREEN_CTA.darkened(0.12), Color.TRANSPARENT, 6, 0, 2)
	var disabled := make_panel_style(Color("#39546E"), Color.TRANSPARENT, 6, 0, 0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color("#90A4B8"))


static func style_outline_button(btn: Button, border_col: Color = CYAN_LINE, bg_col: Color = MODAL_DARK_ROW) -> void:
	var normal := make_panel_style(bg_col, border_col, 6, 2, 0)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var hover := make_panel_style(bg_col.lightened(0.08), border_col.lightened(0.15), 6, 2, 0)
	var pressed := make_panel_style(bg_col.darkened(0.1), border_col, 6, 2, 0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", YELLOW_TEXT)


static func style_circle_icon_button(btn: Button, fill_col: Color, border_col: Color = Color.TRANSPARENT, radius: int = 24) -> void:
	var bw: int = 0 if border_col.a == 0.0 else 2
	var normal := make_panel_style(fill_col, border_col, radius, bw, 3)
	var hover := make_panel_style(fill_col.lightened(0.10), border_col, radius, bw, 3)
	var pressed := make_panel_style(fill_col.darkened(0.12), border_col, radius, bw, 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)


## Tegner radial kongeblå baggrund nøjagtig som i Partners-appen (mørkere øverst, klar havblå glød bag og under hjulet).
static func draw_royal_backdrop(canvas: CanvasItem, rect: Rect2) -> void:
	canvas.draw_rect(rect, Color("#001E4C"))
	var glow_center := Vector2(rect.size.x * 0.5, rect.size.y * 0.62)
	var max_r: float = maxf(rect.size.x, rect.size.y) * 0.72
	for i in range(18, 0, -1):
		var t: float = float(i) / 18.0
		var col: Color = Color("#036DB2").lerp(Color("#01275A"), t)
		col.a = 0.22
		canvas.draw_circle(glow_center, max_r * t, col)


## Tegner de 8 mørkeblå blanke cirkler "P A R T N E R S" (samt valgfri 24-bladet solsikke på splash-skærmen).
static func draw_partners_logo(
	canvas: CanvasItem,
	center: Vector2,
	disc_radius: float,
	with_splash_wheel: bool = false
) -> void:
	var font: Font = ThemeDB.fallback_font

	if with_splash_wheel:
		var wheel_r: float = disc_radius * 5.2
		var inner_r: float = disc_radius * 2.1
		var petal_count: int = 24
		var wheel_colors: Array[Color] = [
			Color("#EE5626"),
			Color("#159CE0"),
			Color("#6CC238"),
			Color("#F5D118"),
		]
		for i in range(petal_count):
			var a0: float = (TAU * float(i)) / float(petal_count) - PI * 0.5
			var a1: float = (TAU * float(i + 1)) / float(petal_count) - PI * 0.5
			var a_mid: float = (a0 + a1) * 0.5
			var col: Color = wheel_colors[i % 4]

			var pts := PackedVector2Array()
			pts.append(center + Vector2(cos(a0), sin(a0)) * inner_r)
			var steps: int = 7
			for s in range(steps + 1):
				var st: float = float(s) / float(steps)
				var ang: float = lerpf(a0, a1, st)
				var bulge: float = sin(st * PI) * (disc_radius * 0.34)
				pts.append(center + Vector2(cos(ang), sin(ang)) * (wheel_r + bulge))
			pts.append(center + Vector2(cos(a1), sin(a1)) * inner_r)
			canvas.draw_colored_polygon(pts, col)
			canvas.draw_polyline(pts, BG_DARK_NAVY, 2.0, true)
			var _unused_mid: float = a_mid

		canvas.draw_circle(center, inner_r, Color("#0677BD"))
		canvas.draw_arc(center, inner_r, 0.0, TAU, 48, BG_DARK_NAVY, 2.5, true)

	var letters: String = "PARTNERS"
	var step_x: float = disc_radius * 1.74
	var half_span: float = float(letters.length() - 1) * 0.5
	var start_x: float = center.x - step_x * half_span

	# Sammenhængende mørkeblå kapsel-ramme bag de 8 blanke bogstav-skiver (præcis som på original-appens topbar!)
	var cap_pad: float = disc_radius * 1.18
	var cap_w: float = step_x * float(letters.length() - 1) + cap_pad * 2.0
	var cap_h: float = disc_radius * 2.34
	var cap_rect := Rect2(center.x - cap_w * 0.5, center.y - cap_h * 0.5, cap_w, cap_h)
	var cap_sb := StyleBoxFlat.new()
	cap_sb.bg_color = Color("#011129")
	cap_sb.border_color = Color("#0D4A85")
	cap_sb.set_border_width_all(1)
	cap_sb.set_corner_radius_all(int(cap_h * 0.5))
	cap_sb.shadow_color = Color(0, 0, 0, 0.42)
	cap_sb.shadow_size = 4
	cap_sb.shadow_offset = Vector2(0, 2)
	canvas.draw_style_box(cap_sb, cap_rect)

	for i in range(letters.length()):
		var pos := Vector2(start_x + float(i) * step_x, center.y)
		# Slagskygge
		canvas.draw_circle(pos + Vector2(0, disc_radius * 0.10), disc_radius * 1.02, Color(0, 0, 0, 0.45))
		# Ydre mørkeblå kant
		canvas.draw_circle(pos, disc_radius * 0.98, Color("#021633"))
		# Blå glasagtig 3D-ring
		canvas.draw_arc(pos, disc_radius * 0.86, 0.0, TAU, 28, Color("#1E78C2"), maxf(1.8, disc_radius * 0.13), true)
		canvas.draw_circle(pos, disc_radius * 0.76, Color("#072E63"))
		# Øvre hvid glansbue
		canvas.draw_arc(pos, disc_radius * 0.68, PI * 1.12, PI * 1.88, 16, Color(1, 1, 1, 0.30), maxf(1.5, disc_radius * 0.11), true)

		var fs: int = max(11, int(disc_radius * 1.18))
		var ch: String = letters.substr(i, 1)
		# Diskret mørk tekstskygge + ekstra fyldig hvid bogstavtegning
		canvas.draw_string(
			font,
			pos + Vector2(-disc_radius, float(fs) * 0.36 + 1.2),
			ch,
			HORIZONTAL_ALIGNMENT_CENTER,
			disc_radius * 2.0,
			fs,
			Color(0, 0, 0, 0.55)
		)
		for ox in [-0.35, 0.35]:
			canvas.draw_string(
				font,
				pos + Vector2(-disc_radius + ox, float(fs) * 0.36),
				ch,
				HORIZONTAL_ALIGNMENT_CENTER,
				disc_radius * 2.0,
				fs,
				Color.WHITE
			)


## Tegner opretstående lakeret 3D-spillebrik (præcis som de 4 store brikker i bruger-login-vinduet!).
static func draw_standing_pawn(
	canvas: CanvasItem,
	base_center: Vector2,
	height: float,
	col: Color
) -> void:
	var w_bottom: float = height * 0.34
	var w_neck: float = height * 0.145
	var foot_h: float = height * 0.055
	var body_bottom_y: float = base_center.y - foot_h
	var neck_y: float = base_center.y - height * 0.58
	var head_center := Vector2(base_center.x, base_center.y - height * 0.74)
	var head_r: float = height * 0.235

	# Diskret flad bundskygge under soklen (ingen rund skygge under foden, præcis som Billede 1!)
	canvas.draw_rect(
		Rect2(base_center.x - w_bottom * 1.02, base_center.y, w_bottom * 2.04, 2.0),
		Color(0, 0, 0, 0.25)
	)

	# Keglekrop med blød 3D-skygge fra venstre mod højre
	var dark_c: Color = col.darkened(0.32)
	var mid_c: Color = col
	var light_c: Color = col.lightened(0.28)

	var body_full := PackedVector2Array([
		Vector2(base_center.x - w_bottom, body_bottom_y),
		Vector2(base_center.x + w_bottom, body_bottom_y),
		Vector2(base_center.x + w_neck, neck_y),
		Vector2(base_center.x - w_neck, neck_y),
	])
	canvas.draw_colored_polygon(body_full, dark_c)

	var body_mid := PackedVector2Array([
		Vector2(base_center.x - w_bottom * 0.72, body_bottom_y),
		Vector2(base_center.x + w_bottom * 0.88, body_bottom_y),
		Vector2(base_center.x + w_neck * 0.88, neck_y),
		Vector2(base_center.x - w_neck * 0.72, neck_y),
	])
	canvas.draw_colored_polygon(body_mid, mid_c)

	var body_hi := PackedVector2Array([
		Vector2(base_center.x - w_bottom * 0.12, body_bottom_y),
		Vector2(base_center.x + w_bottom * 0.42, body_bottom_y),
		Vector2(base_center.x + w_neck * 0.42, neck_y),
		Vector2(base_center.x - w_neck * 0.12, neck_y),
	])
	canvas.draw_colored_polygon(body_hi, light_c)

	# Smal bund-sokkel (som på Billede 1!)
	canvas.draw_rect(
		Rect2(base_center.x - w_bottom * 1.02, body_bottom_y, w_bottom * 2.04, foot_h),
		col.darkened(0.14)
	)
	canvas.draw_rect(
		Rect2(base_center.x - w_bottom * 0.45, body_bottom_y, w_bottom * 0.90, foot_h),
		col.lightened(0.16)
	)

	# Kuglehoved med 3D-skygge og skarpt hvidt glanspunkt øverst til højre!
	canvas.draw_circle(head_center, head_r, dark_c)
	canvas.draw_circle(head_center + Vector2(head_r * 0.08, -head_r * 0.05), head_r * 0.90, mid_c)
	canvas.draw_circle(head_center + Vector2(head_r * 0.20, -head_r * 0.16), head_r * 0.56, light_c)
	canvas.draw_circle(head_center + Vector2(head_r * 0.30, -head_r * 0.28), head_r * 0.20, Color(1, 1, 1, 0.95))


static func get_cached_b64_texture(b64_str: String) -> ImageTexture:
	if b64_str.is_empty():
		return null
	var key: int = b64_str.hash()
	if _b64_tex_cache.has(key):
		return _b64_tex_cache[key] as ImageTexture
	var raw: PackedByteArray = Marshalls.base64_to_raw(b64_str)
	if raw.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(raw) != OK:
		if img.load_webp_from_buffer(raw) != OK and img.load_jpg_from_buffer(raw) != OK:
			return null
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_b64_tex_cache[key] = tex
	return tex


## Tegner cirkulær spiller-avatar i farvet ring:
## Understøtter både brugerens eget uploadede foto (`avatar_b64`), de 10 indbyggede avatarer (`avatar_id`, inkl. Fåret!)
## samt de 4 AI-robot-portrætter.
static func draw_avatar(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	ring_col: Color,
	is_human: bool,
	persona: GameTypes.BotPersona = GameTypes.BotPersona.MRS_WISE,
	avatar_id: String = "default",
	avatar_b64: String = ""
) -> void:
	# Ydre skygge + farvet ring
	canvas.draw_circle(center + Vector2(0, 2), radius * 1.04, Color(0, 0, 0, 0.35))
	canvas.draw_circle(center, radius, ring_col)
	var in_r: float = radius * 0.87

	if is_human:
		if not avatar_b64.is_empty():
			var tex: ImageTexture = get_cached_b64_texture(avatar_b64)
			if tex != null:
				canvas.draw_circle(center, in_r, Color("#041E42"))
				var trect := Rect2(center - Vector2(in_r, in_r), Vector2(in_r * 2.0, in_r * 2.0))
				canvas.draw_texture_rect(tex, trect, false)
				canvas.draw_arc(center, radius * 0.93, 0.0, TAU, 40, ring_col, maxf(2.5, radius * 0.13), true)
				return

		if avatar_id != "" and avatar_id != "default" and avatar_id != "custom":
			_draw_preset_human_avatar(canvas, center, in_r, avatar_id)
			canvas.draw_arc(center, radius * 0.93, 0.0, TAU, 40, ring_col, maxf(2.5, radius * 0.13), true)
			return

		# Standard grå profil-silhuet ("Mig" når intet billede er valgt endnu)
		canvas.draw_circle(center, in_r, Color("#C6C8CA"))
		canvas.draw_circle(center + Vector2(0, -in_r * 0.18), in_r * 0.34, Color("#7F8285"))
		var shoulders := PackedVector2Array([
			center + Vector2(-in_r * 0.62, in_r * 0.72),
			center + Vector2(-in_r * 0.44, in_r * 0.26),
			center + Vector2(in_r * 0.44, in_r * 0.26),
			center + Vector2(in_r * 0.62, in_r * 0.72),
		])
		canvas.draw_colored_polygon(shoulders, Color("#7F8285"))
		canvas.draw_arc(center, radius * 0.93, 0.0, TAU, 36, ring_col, maxf(2.5, radius * 0.13), true)
		return

	# Mørk baggrund bag bot-portræt
	canvas.draw_circle(center, in_r, Color("#082246"))
	var skin := Color("#F4CCB0")

	match persona:
		GameTypes.BotPersona.MISS_PEASY:
			# Brunt skulderlangt hår + venligt ansigt
			canvas.draw_circle(center + Vector2(0, -in_r * 0.05), in_r * 0.56, Color("#6E3F24"))
			canvas.draw_rect(Rect2(center.x - in_r * 0.52, center.y - in_r * 0.05, in_r * 1.04, in_r * 0.62), Color("#6E3F24"))
			canvas.draw_circle(center + Vector2(0, in_r * 0.04), in_r * 0.40, skin)
			# Pandehår
			canvas.draw_arc(center + Vector2(0, -in_r * 0.05), in_r * 0.38, PI * 1.1, PI * 1.9, 12, Color("#6E3F24"), in_r * 0.18, true)

		GameTypes.BotPersona.MR_CRAZY:
			# Vilde grå/hvide hårtotter i siderne + runde briller!
			canvas.draw_circle(center + Vector2(-in_r * 0.46, -in_r * 0.10), in_r * 0.24, Color("#D9DFE4"))
			canvas.draw_circle(center + Vector2(in_r * 0.46, -in_r * 0.10), in_r * 0.24, Color("#D9DFE4"))
			canvas.draw_circle(center + Vector2(0, in_r * 0.04), in_r * 0.41, skin)
			# Briller
			canvas.draw_arc(center + Vector2(-in_r * 0.16, in_r * 0.02), in_r * 0.13, 0.0, TAU, 16, Color("#262626"), 1.6, true)
			canvas.draw_arc(center + Vector2(in_r * 0.16, in_r * 0.02), in_r * 0.13, 0.0, TAU, 16, Color("#262626"), 1.6, true)
			canvas.draw_line(center + Vector2(-in_r * 0.03, in_r * 0.02), center + Vector2(in_r * 0.03, in_r * 0.02), Color("#262626"), 1.6)

		GameTypes.BotPersona.MR_AVERAGE:
			# Kort mørkt hår + blå trøje
			canvas.draw_circle(center + Vector2(0, in_r * 0.56), in_r * 0.38, Color("#1A75BB"))
			canvas.draw_circle(center + Vector2(0, in_r * 0.04), in_r * 0.40, skin)
			canvas.draw_arc(center + Vector2(0, -in_r * 0.08), in_r * 0.36, PI * 1.08, PI * 1.92, 14, Color("#2D2520"), in_r * 0.20, true)

		GameTypes.BotPersona.MRS_WISE:
			# Krøllet lysebrunt hår (som figuren på Venner-skærmen!)
			for ang_deg in [-150, -115, -80, -45, -10, 170]:
				var rad_a: float = deg_to_rad(float(ang_deg))
				canvas.draw_circle(center + Vector2(cos(rad_a), sin(rad_a)) * in_r * 0.42, in_r * 0.24, Color("#B68A56"))
			canvas.draw_circle(center + Vector2(0, in_r * 0.08), in_r * 0.39, skin)

	# Øjne og lille smil på alle bot-ansigter
	canvas.draw_circle(center + Vector2(-in_r * 0.15, in_r * 0.02), maxf(1.5, in_r * 0.055), Color("#1E1E1E"))
	canvas.draw_circle(center + Vector2(in_r * 0.15, in_r * 0.02), maxf(1.5, in_r * 0.055), Color("#1E1E1E"))
	canvas.draw_arc(center + Vector2(0, in_r * 0.12), in_r * 0.14, PI * 0.18, PI * 0.82, 10, Color("#8C4A32"), 1.6, true)

	canvas.draw_arc(center, radius * 0.93, 0.0, TAU, 36, ring_col, maxf(2.5, radius * 0.13), true)


static func _draw_preset_human_avatar(canvas: CanvasItem, c: Vector2, r: float, avatar_id: String) -> void:
	var ink := Color("#072140")
	var cream := Color("#EDEFE8")
	match avatar_id:
		"sheep":
			# Det sjove sort/hvide får fra brugerens Billede 2 (Shaun-stil med uldtot, hængeører og frækt grin!)
			canvas.draw_circle(c, r, cream)
			# Uld-krop nederst
			for wx in [-0.46, -0.22, 0.0, 0.22, 0.46]:
				canvas.draw_circle(c + Vector2(wx * r, r * 0.56), r * 0.28, ink)
			for wx2 in [-0.36, -0.14, 0.10, 0.34]:
				canvas.draw_circle(c + Vector2(wx2 * r, r * 0.54), r * 0.23, cream)
			# Sorte skuldre/arme
			canvas.draw_line(c + Vector2(-r * 0.42, r * 0.40), c + Vector2(-r * 0.62, r * 0.78), ink, maxf(3.0, r * 0.16))
			canvas.draw_line(c + Vector2(r * 0.42, r * 0.40), c + Vector2(r * 0.62, r * 0.78), ink, maxf(3.0, r * 0.16))
			# Vandrette hængeører til begge sider
			var ear_l := PackedVector2Array([
				c + Vector2(-r * 0.24, -r * 0.28),
				c + Vector2(-r * 0.86, -r * 0.16),
				c + Vector2(-r * 0.82, -r * 0.02),
				c + Vector2(-r * 0.24, -r * 0.12),
			])
			var ear_r := PackedVector2Array([
				c + Vector2(r * 0.24, -r * 0.28),
				c + Vector2(r * 0.86, -r * 0.16),
				c + Vector2(r * 0.82, -r * 0.02),
				c + Vector2(r * 0.24, -r * 0.12),
			])
			canvas.draw_colored_polygon(ear_l, ink)
			canvas.draw_colored_polygon(ear_r, ink)
			# Mørkt aflangt fåreansigt
			canvas.draw_circle(c + Vector2(0, -r * 0.10), r * 0.34, ink)
			canvas.draw_circle(c + Vector2(0, r * 0.12), r * 0.31, ink)
			# Frække tænder/grin i venstre kind (præcis som på Billede 2!)
			canvas.draw_circle(c + Vector2(-r * 0.34, -r * 0.04), r * 0.15, ink)
			canvas.draw_circle(c + Vector2(-r * 0.33, -r * 0.04), r * 0.10, cream)
			canvas.draw_line(c + Vector2(-r * 0.42, -r * 0.04), c + Vector2(-r * 0.24, -r * 0.04), ink, maxf(1.2, r * 0.03))
			# Store tætsiddende hvide øjne
			canvas.draw_circle(c + Vector2(-r * 0.11, -r * 0.18), r * 0.13, cream)
			canvas.draw_circle(c + Vector2(r * 0.11, -r * 0.18), r * 0.13, cream)
			canvas.draw_circle(c + Vector2(-r * 0.09, -r * 0.18), r * 0.055, ink)
			canvas.draw_circle(c + Vector2(r * 0.09, -r * 0.18), r * 0.055, ink)
			# Luftig uld-sky direkte ovenpå panden (uden mellemrum, præcis som fåret på Billede 2!)
			var wool_pts: Array[Vector2] = [
				Vector2(-0.26, -0.44),
				Vector2(-0.12, -0.52),
				Vector2(0.0, -0.42),
				Vector2(0.12, -0.52),
				Vector2(0.26, -0.44),
				Vector2(-0.16, -0.62),
				Vector2(0.0, -0.66),
				Vector2(0.16, -0.62),
			]
			for wp in wool_pts:
				canvas.draw_circle(c + wp * r, r * 0.19, ink)
			for wp2 in wool_pts:
				canvas.draw_circle(c + wp2 * r, r * 0.15, cream)
			canvas.draw_circle(c + Vector2(0.0, -0.52) * r, r * 0.18, cream)

		"king":
			canvas.draw_circle(c, r, Color("#0A2D5C"))
			var crown := PackedVector2Array([
				c + Vector2(-r * 0.56, r * 0.34),
				c + Vector2(-r * 0.62, -r * 0.26),
				c + Vector2(-r * 0.28, r * 0.02),
				c + Vector2(0, -r * 0.42),
				c + Vector2(r * 0.28, r * 0.02),
				c + Vector2(r * 0.62, -r * 0.26),
				c + Vector2(r * 0.56, r * 0.34),
			])
			canvas.draw_colored_polygon(crown, Color("#F7CE26"))
			canvas.draw_rect(Rect2(c.x - r * 0.56, c.y + r * 0.24, r * 1.12, r * 0.16), Color("#D89B08"))
			canvas.draw_circle(c + Vector2(0, -r * 0.46), r * 0.09, Color("#FF6B4A"))
			canvas.draw_circle(c + Vector2(-r * 0.62, -r * 0.30), r * 0.08, Color("#51BEFF"))
			canvas.draw_circle(c + Vector2(r * 0.62, -r * 0.30), r * 0.08, Color("#91FF5E"))

		"viking":
			canvas.draw_circle(c, r, Color("#173B66"))
			# Horn
			canvas.draw_arc(c + Vector2(-r * 0.44, -r * 0.16), r * 0.34, PI * 0.85, PI * 1.48, 12, cream, maxf(3.0, r * 0.16), true)
			canvas.draw_arc(c + Vector2(r * 0.44, -r * 0.16), r * 0.34, -PI * 0.48, PI * 0.15, 12, cream, maxf(3.0, r * 0.16), true)
			# Fuldskæg + ansigt
			canvas.draw_circle(c + Vector2(0, r * 0.22), r * 0.44, Color("#D2692A"))
			canvas.draw_circle(c + Vector2(0, r * 0.04), r * 0.34, Color("#F4CCB0"))
			# Hjelm
			canvas.draw_arc(c + Vector2(0, -r * 0.04), r * 0.38, PI, TAU, 16, Color("#8E9AA6"), r * 0.36, true)
			canvas.draw_rect(Rect2(c.x - r * 0.44, c.y - r * 0.10, r * 0.88, r * 0.12), Color("#B5C0CC"))
			canvas.draw_rect(Rect2(c.x - r * 0.06, c.y - r * 0.10, r * 0.12, r * 0.22), Color("#B5C0CC"))

		"cat":
			canvas.draw_circle(c, r, Color("#1C355E"))
			var e1 := PackedVector2Array([c + Vector2(-r * 0.48, -r * 0.10), c + Vector2(-r * 0.44, -r * 0.62), c + Vector2(-r * 0.10, -r * 0.32)])
			var e2 := PackedVector2Array([c + Vector2(r * 0.48, -r * 0.10), c + Vector2(r * 0.44, -r * 0.62), c + Vector2(r * 0.10, -r * 0.32)])
			canvas.draw_colored_polygon(e1, Color("#F49334"))
			canvas.draw_colored_polygon(e2, Color("#F49334"))
			canvas.draw_circle(c + Vector2(0, r * 0.08), r * 0.50, Color("#F49334"))
			canvas.draw_circle(c + Vector2(-r * 0.18, r * 0.02), r * 0.08, Color("#142018"))
			canvas.draw_circle(c + Vector2(r * 0.18, r * 0.02), r * 0.08, Color("#142018"))
			canvas.draw_circle(c + Vector2(0, r * 0.16), r * 0.07, Color("#FF7A8A"))

		"dog":
			canvas.draw_circle(c, r, Color("#184E77"))
			canvas.draw_circle(c + Vector2(-r * 0.46, r * 0.06), r * 0.24, Color("#6D4226"))
			canvas.draw_circle(c + Vector2(r * 0.46, r * 0.06), r * 0.24, Color("#6D4226"))
			canvas.draw_circle(c + Vector2(0, r * 0.04), r * 0.48, Color("#C68958"))
			canvas.draw_circle(c + Vector2(0, r * 0.20), r * 0.24, Color("#EAD2BC"))
			canvas.draw_circle(c + Vector2(-r * 0.17, -r * 0.04), r * 0.07, Color("#1B1B1B"))
			canvas.draw_circle(c + Vector2(r * 0.17, -r * 0.04), r * 0.07, Color("#1B1B1B"))
			canvas.draw_circle(c + Vector2(0, r * 0.13), r * 0.10, Color("#2B1D16"))

		"fox":
			canvas.draw_circle(c, r, Color("#0E3158"))
			var f1 := PackedVector2Array([c + Vector2(-r * 0.52, -r * 0.05), c + Vector2(-r * 0.48, -r * 0.66), c + Vector2(-r * 0.08, -r * 0.30)])
			var f2 := PackedVector2Array([c + Vector2(r * 0.52, -r * 0.05), c + Vector2(r * 0.48, -r * 0.66), c + Vector2(r * 0.08, -r * 0.30)])
			canvas.draw_colored_polygon(f1, Color("#EC5D2A"))
			canvas.draw_colored_polygon(f2, Color("#EC5D2A"))
			var face := PackedVector2Array([c + Vector2(-r * 0.54, -r * 0.05), c + Vector2(r * 0.54, -r * 0.05), c + Vector2(0, r * 0.58)])
			canvas.draw_circle(c + Vector2(0, -r * 0.06), r * 0.46, Color("#EC5D2A"))
			canvas.draw_colored_polygon(face, Color("#EC5D2A"))
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.46, r * 0.06), c + Vector2(0, r * 0.56), c + Vector2(0, r * 0.12)]), Color.WHITE)
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.46, r * 0.06), c + Vector2(0, r * 0.56), c + Vector2(0, r * 0.12)]), Color.WHITE)
			canvas.draw_circle(c + Vector2(-r * 0.18, -r * 0.04), r * 0.065, ink)
			canvas.draw_circle(c + Vector2(r * 0.18, -r * 0.04), r * 0.065, ink)
			canvas.draw_circle(c + Vector2(0, r * 0.48), r * 0.08, ink)

		"panda":
			canvas.draw_circle(c, r, Color("#245E4E"))
			canvas.draw_circle(c + Vector2(-r * 0.38, -r * 0.38), r * 0.20, Color("#1A1E24"))
			canvas.draw_circle(c + Vector2(r * 0.38, -r * 0.38), r * 0.20, Color("#1A1E24"))
			canvas.draw_circle(c + Vector2(0, r * 0.06), r * 0.50, Color.WHITE)
			canvas.draw_circle(c + Vector2(-r * 0.19, r * 0.0), r * 0.15, Color("#1A1E24"))
			canvas.draw_circle(c + Vector2(r * 0.19, r * 0.0), r * 0.15, Color("#1A1E24"))
			canvas.draw_circle(c + Vector2(-r * 0.17, -r * 0.02), r * 0.05, Color.WHITE)
			canvas.draw_circle(c + Vector2(r * 0.17, -r * 0.02), r * 0.05, Color.WHITE)
			canvas.draw_circle(c + Vector2(0, r * 0.18), r * 0.08, Color("#1A1E24"))

		"owl":
			canvas.draw_circle(c, r, Color("#15294B"))
			canvas.draw_circle(c + Vector2(0, r * 0.08), r * 0.52, Color("#7A5236"))
			canvas.draw_circle(c + Vector2(-r * 0.19, -r * 0.04), r * 0.20, Color("#F8E5A0"))
			canvas.draw_circle(c + Vector2(r * 0.19, -r * 0.04), r * 0.20, Color("#F8E5A0"))
			canvas.draw_circle(c + Vector2(-r * 0.19, -r * 0.04), r * 0.09, ink)
			canvas.draw_circle(c + Vector2(r * 0.19, -r * 0.04), r * 0.09, ink)
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.10, r * 0.08),
				c + Vector2(r * 0.10, r * 0.08),
				c + Vector2(0, r * 0.26),
			]), Color("#F5A623"))

		_:
			# "star_pawn": Smilende gylden 3D-vinderbrik!
			canvas.draw_circle(c, r, Color("#072A58"))
			draw_standing_pawn(canvas, c + Vector2(0, r * 0.64), r * 1.25, Color("#F5CE18"))


# ---------------------------------------------------------------------------
# 100% Skrifttype-uafhængige Vektor-ikoner (virker ens på Web/Vercel, iOS, Android & PC!)
# ---------------------------------------------------------------------------

## Tilknytter et skarpt vektor-ikon til en knap (rydder evt. Unicode-tekst så browser/mobil aldrig viser '□'!).
static func set_button_vector_icon(
	btn: Button,
	icon_kind: String,
	icon_col: Color = Color.WHITE,
	scale_factor: float = 0.34,
	cutout_col: Color = Color("#1A80C8")
) -> void:
	if btn == null:
		return
	btn.text = ""
	btn.set_meta("vec_icon_kind", icon_kind)
	btn.set_meta("vec_icon_col", icon_col)
	btn.set_meta("vec_icon_scale", scale_factor)
	btn.set_meta("vec_icon_cutout", cutout_col)
	if not btn.has_meta("vec_icon_hooked"):
		btn.set_meta("vec_icon_hooked", true)
		btn.draw.connect(func() -> void:
			var k: String = String(btn.get_meta("vec_icon_kind", ""))
			if k.is_empty():
				return
			var c_col: Color = btn.get_meta("vec_icon_col", Color.WHITE) as Color
			var sc: float = float(btn.get_meta("vec_icon_scale", 0.34))
			var cut_c: Color = btn.get_meta("vec_icon_cutout", Color("#1A80C8")) as Color
			if btn.disabled:
				c_col = Color(c_col.r, c_col.g, c_col.b, 0.45)
			var rad: float = minf(btn.size.x, btn.size.y) * sc
			draw_vector_icon(btn, btn.size * 0.5, rad, k, c_col, cut_c)
		)
	btn.queue_redraw()


static func _draw_thick_round_seg(canvas: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	canvas.draw_line(a, b, col, w, true)
	canvas.draw_circle(a, w * 0.48, col)
	canvas.draw_circle(b, w * 0.48, col)


## Tegner et skarpt vektor-ikon centreret omkring `c` med karakteristisk radius `r`.
static func draw_vector_icon(
	canvas: CanvasItem,
	c: Vector2,
	r: float,
	kind: String,
	col: Color = Color.WHITE,
	cutout_col: Color = Color("#1A80C8")
) -> void:
	var stroke: float = maxf(2.0, r * 0.28)
	match kind:
		"check":
			var p0: Vector2 = c + Vector2(-r * 0.62, r * 0.04)
			var p1: Vector2 = c + Vector2(-r * 0.16, r * 0.52)
			var p2: Vector2 = c + Vector2(r * 0.68, -r * 0.46)
			var w_chk: float = maxf(2.4, r * 0.32)
			_draw_thick_round_seg(canvas, p0, p1, col, w_chk)
			_draw_thick_round_seg(canvas, p1, p2, col, w_chk)

		"close":
			var d: float = r * 0.50
			var w_x: float = maxf(2.2, r * 0.30)
			_draw_thick_round_seg(canvas, c + Vector2(-d, -d), c + Vector2(d, d), col, w_x)
			_draw_thick_round_seg(canvas, c + Vector2(-d, d), c + Vector2(d, -d), col, w_x)

		"replay":
			# Mod-uret cirkelpil (⟲ Vis seneste træk)
			var ar: float = r * 0.64
			canvas.draw_arc(c, ar, -PI * 0.72, PI * 0.85, 22, col, maxf(2.0, r * 0.25), true)
			var tip_base: Vector2 = c + Vector2(cos(-PI * 0.72), sin(-PI * 0.72)) * ar
			var head := PackedVector2Array([
				tip_base + Vector2(-r * 0.34, r * 0.26),
				tip_base + Vector2(r * 0.28, r * 0.20),
				tip_base + Vector2(-r * 0.04, -r * 0.32),
			])
			canvas.draw_colored_polygon(head, col)

		"refresh":
			# Med-uret cirkelpil (↻ Opdater)
			var ar2: float = r * 0.64
			canvas.draw_arc(c, ar2, -PI * 0.85, PI * 0.72, 22, col, maxf(2.0, r * 0.25), true)
			var tip2: Vector2 = c + Vector2(cos(PI * 0.72), sin(PI * 0.72)) * ar2
			var head2 := PackedVector2Array([
				tip2 + Vector2(-r * 0.34, -r * 0.24),
				tip2 + Vector2(r * 0.24, -r * 0.22),
				tip2 + Vector2(-r * 0.06, r * 0.32),
			])
			canvas.draw_colored_polygon(head2, col)

		"home":
			# 1:1 Partners Hjem-hus (spidst tag + skorsten + husmure + lille dør)
			var roof := PackedVector2Array([
				c + Vector2(0.0, -r * 0.78),
				c + Vector2(-r * 0.84, -r * 0.04),
				c + Vector2(r * 0.84, -r * 0.04),
			])
			canvas.draw_colored_polygon(roof, col)
			canvas.draw_rect(Rect2(c.x + r * 0.30, c.y - r * 0.62, r * 0.22, r * 0.38), col)
			canvas.draw_rect(Rect2(c.x - r * 0.56, c.y - r * 0.08, r * 1.12, r * 0.80), col)
			canvas.draw_rect(Rect2(c.x - r * 0.17, c.y + r * 0.24, r * 0.34, r * 0.50), cutout_col)

		"gear":
			# 1:1 Partners 8-tands tandhjul med hul i midten
			var body_r: float = r * 0.64
			for i in range(8):
				var a: float = (TAU * float(i)) / 8.0
				var dir := Vector2(cos(a), sin(a))
				var perp := dir.orthogonal()
				var tw: float = r * 0.19
				var t_in: float = r * 0.48
				var t_out: float = r * 0.88
				var tooth := PackedVector2Array([
					c + dir * t_in - perp * tw,
					c + dir * t_out - perp * (tw * 0.82),
					c + dir * t_out + perp * (tw * 0.82),
					c + dir * t_in + perp * tw,
				])
				canvas.draw_colored_polygon(tooth, col)
			canvas.draw_circle(c, body_r, col)
			canvas.draw_circle(c, r * 0.29, cutout_col)

		"chat":
			# 1:1 Partners taleboble med 3 prikker indeni (jf. Skærmbillede 2 øverst th.!)
			var bw: float = r * 1.56
			var bh: float = r * 1.16
			var brect := Rect2(c.x - bw * 0.5, c.y - bh * 0.54, bw, bh)
			var bsb := StyleBoxFlat.new()
			bsb.bg_color = col
			bsb.set_corner_radius_all(max(3, int(r * 0.34)))
			canvas.draw_style_box(bsb, brect)
			var tail := PackedVector2Array([
				c + Vector2(-r * 0.42, bh * 0.36),
				c + Vector2(-r * 0.62, r * 0.82),
				c + Vector2(-r * 0.06, bh * 0.38),
			])
			canvas.draw_colored_polygon(tail, col)
			var dot_y: float = brect.get_center().y
			var dot_r: float = maxf(1.5, r * 0.125)
			for dx in [-0.38, 0.0, 0.38]:
				canvas.draw_circle(Vector2(c.x + dx * r, dot_y), dot_r, cutout_col)

		"back":
			var w_b: float = maxf(2.2, r * 0.28)
			_draw_thick_round_seg(canvas, c + Vector2(r * 0.62, 0.0), c + Vector2(-r * 0.52, 0.0), col, w_b)
			_draw_thick_round_seg(canvas, c + Vector2(-r * 0.56, 0.0), c + Vector2(-r * 0.06, -r * 0.48), col, w_b)
			_draw_thick_round_seg(canvas, c + Vector2(-r * 0.56, 0.0), c + Vector2(-r * 0.06, r * 0.48), col, w_b)

		"leave":
			# Dør-ramme venstre + pil ud mod højre
			var lw: float = maxf(1.8, r * 0.22)
			canvas.draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.08, -r * 0.62),
				c + Vector2(-r * 0.64, -r * 0.62),
				c + Vector2(-r * 0.64, r * 0.62),
				c + Vector2(-r * 0.08, r * 0.62),
			]), col, lw, true)
			_draw_thick_round_seg(canvas, c + Vector2(-r * 0.22, 0.0), c + Vector2(r * 0.64, 0.0), col, lw)
			_draw_thick_round_seg(canvas, c + Vector2(r * 0.64, 0.0), c + Vector2(r * 0.26, -r * 0.36), col, lw)
			_draw_thick_round_seg(canvas, c + Vector2(r * 0.64, 0.0), c + Vector2(r * 0.26, r * 0.36), col, lw)

		"heart":
			canvas.draw_circle(c + Vector2(-r * 0.36, -r * 0.18), r * 0.42, col)
			canvas.draw_circle(c + Vector2(r * 0.36, -r * 0.18), r * 0.42, col)
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.76, -r * 0.04),
				c + Vector2(r * 0.76, -r * 0.04),
				c + Vector2(0.0, r * 0.78),
			]), col)

		"swap":
			# Dobbelt modsatrettet bytte-pil (⇄): øverst mod højre, nederst mod venstre
			var sw: float = maxf(1.6, r * 0.22)
			var y_up: float = -r * 0.32
			var y_dn: float = r * 0.32
			canvas.draw_line(c + Vector2(-r * 0.66, y_up), c + Vector2(r * 0.42, y_up), col, sw, true)
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(r * 0.74, y_up),
				c + Vector2(r * 0.24, y_up - r * 0.32),
				c + Vector2(r * 0.24, y_up + r * 0.32),
			]), col)
			canvas.draw_line(c + Vector2(r * 0.66, y_dn), c + Vector2(-r * 0.42, y_dn), col, sw, true)
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.74, y_dn),
				c + Vector2(-r * 0.24, y_dn - r * 0.32),
				c + Vector2(-r * 0.24, y_dn + r * 0.32),
			]), col)

		"clock":
			var cw: float = maxf(1.5, r * 0.18)
			canvas.draw_arc(c + Vector2(0, r * 0.08), r * 0.72, 0.0, TAU, 24, col, cw, true)
			canvas.draw_line(c + Vector2(-r * 0.24, -r * 0.78), c + Vector2(r * 0.24, -r * 0.78), col, cw, true)
			canvas.draw_line(c + Vector2(0, r * 0.08), c + Vector2(0, -r * 0.34), col, cw, true)
			canvas.draw_line(c + Vector2(0, r * 0.08), c + Vector2(r * 0.34, r * 0.24), col, cw, true)

		"globe":
			var gw: float = maxf(1.6, r * 0.16)
			canvas.draw_arc(c, r * 0.78, 0.0, TAU, 28, col, gw, true)
			canvas.draw_line(c + Vector2(-r * 0.76, 0), c + Vector2(r * 0.76, 0), col, gw, true)
			canvas.draw_line(c + Vector2(0, -r * 0.76), c + Vector2(0, r * 0.76), col, gw, true)
			canvas.draw_arc(c + Vector2(-r * 0.44, 0), r * 0.88, -PI * 0.34, PI * 0.34, 16, col, gw * 0.9, true)
			canvas.draw_arc(c + Vector2(r * 0.44, 0), r * 0.88, PI * 0.66, PI * 1.34, 16, col, gw * 0.9, true)

		"camera":
			var cam_rect := Rect2(c.x - r * 0.82, c.y - r * 0.44, r * 1.64, r * 1.08)
			var csb := StyleBoxFlat.new()
			csb.bg_color = col
			csb.set_corner_radius_all(max(2, int(r * 0.20)))
			canvas.draw_style_box(csb, cam_rect)
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.38, -r * 0.44),
				c + Vector2(-r * 0.22, -r * 0.70),
				c + Vector2(r * 0.22, -r * 0.70),
				c + Vector2(r * 0.38, -r * 0.44),
			]), col)
			canvas.draw_circle(c + Vector2(0, r * 0.10), r * 0.36, cutout_col)
			canvas.draw_circle(c + Vector2(0, r * 0.10), r * 0.20, col)

		"emo_smile", "emo_laugh", "emo_wow", "emo_sweat", "emo_wink", "emo_heart":
			draw_reaction_face(canvas, c, r, kind)

		_:
			canvas.draw_circle(c, r * 0.4, col)


## Tegner farverige vektor-smileys/hjerter til Hurtig-chat (vises knivskarpt i alle browsere uden emoji-skrifttype!)
static func draw_reaction_face(canvas: CanvasItem, c: Vector2, r: float, kind: String) -> void:
	if kind == "emo_heart":
		draw_vector_icon(canvas, c, r * 0.92, "heart", Color("#EE3E38"))
		canvas.draw_circle(c + Vector2(-r * 0.28, -r * 0.30), r * 0.13, Color(1, 1, 1, 0.55))
		return

	var face_dark := Color("#D99B08")
	var face_mid := Color("#FFD426")
	var ink := Color("#2B1A06")
	canvas.draw_circle(c + Vector2(0, r * 0.06), r * 0.88, face_dark)
	canvas.draw_circle(c, r * 0.85, face_mid)
	canvas.draw_arc(c, r * 0.70, PI * 1.15, PI * 1.75, 12, Color(1, 1, 1, 0.40), maxf(1.4, r * 0.10), true)

	match kind:
		"emo_smile":
			canvas.draw_circle(c + Vector2(-r * 0.28, -r * 0.16), r * 0.11, ink)
			canvas.draw_circle(c + Vector2(r * 0.28, -r * 0.16), r * 0.11, ink)
			canvas.draw_arc(c + Vector2(0, r * 0.04), r * 0.40, PI * 0.16, PI * 0.84, 14, ink, maxf(1.8, r * 0.13), true)
		"emo_laugh":
			# Glad grine-mund + knibende øjne + glædestårer!
			canvas.draw_arc(c + Vector2(-r * 0.28, -r * 0.12), r * 0.16, PI * 1.1, PI * 1.9, 10, ink, maxf(1.6, r * 0.12), true)
			canvas.draw_arc(c + Vector2(r * 0.28, -r * 0.12), r * 0.16, PI * 1.1, PI * 1.9, 10, ink, maxf(1.6, r * 0.12), true)
			canvas.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.44, r * 0.10),
				c + Vector2(r * 0.44, r * 0.10),
				c + Vector2(r * 0.30, r * 0.48),
				c + Vector2(-r * 0.30, r * 0.48),
			]), ink)
			canvas.draw_rect(Rect2(c.x - r * 0.36, c.y + r * 0.10, r * 0.72, r * 0.12), Color.WHITE)
			canvas.draw_circle(c + Vector2(-r * 0.56, r * 0.06), r * 0.13, Color("#35B6FF"))
			canvas.draw_circle(c + Vector2(r * 0.56, r * 0.06), r * 0.13, Color("#35B6FF"))
		"emo_wow":
			canvas.draw_circle(c + Vector2(-r * 0.28, -r * 0.20), r * 0.12, ink)
			canvas.draw_circle(c + Vector2(r * 0.28, -r * 0.20), r * 0.12, ink)
			canvas.draw_circle(c + Vector2(0, r * 0.24), r * 0.23, ink)
		"emo_sweat":
			canvas.draw_circle(c + Vector2(-r * 0.28, -r * 0.14), r * 0.11, ink)
			canvas.draw_circle(c + Vector2(r * 0.28, -r * 0.14), r * 0.11, ink)
			canvas.draw_arc(c + Vector2(0, r * 0.42), r * 0.28, PI * 1.18, PI * 1.82, 12, ink, maxf(1.6, r * 0.12), true)
			canvas.draw_circle(c + Vector2(r * 0.54, -r * 0.24), r * 0.15, Color("#35B6FF"))
		"emo_wink":
			canvas.draw_circle(c + Vector2(-r * 0.28, -r * 0.16), r * 0.11, ink)
			canvas.draw_line(c + Vector2(r * 0.14, -r * 0.16), c + Vector2(r * 0.42, -r * 0.16), ink, maxf(1.8, r * 0.13), true)
			canvas.draw_arc(c + Vector2(0, r * 0.04), r * 0.40, PI * 0.16, PI * 0.84, 14, ink, maxf(1.8, r * 0.13), true)
