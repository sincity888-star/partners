class_name BoardView
extends Control
## 1:1 cirkulært 60-felts Partners-spillehjul (jf. brugerens referencebillede af original-appen):
## - 60 kilefelter (6° pr. felt): 4 hjørnefelter (♥ yderst + buet ↱ målindgangspil inderst) + 4 × 14 talfelter (1..14)
## - Ubrudt sammenhængende farvebånd fra de 4 diagonale Hjem-reder (135°, 225°, 315°, 45°) gennem ♥/↱ og ind i X-målkeglerne
## - Radialt roterede tal (1..14) og hjerter (♥) langs hjulets yderkant
## - Kongeblå inderskive med blød radial glød, 60 radiale sektorlinjer og 4 overlappende målcirkler pr. spiller
## - Midter-afkastbunke samt perspektiv-skyggebelagte 3D-brikker.

signal piece_tapped(piece_id: int)
signal destination_tapped(zone: GameTypes.Zone, owner_id: int, index: int, step_tag: int)

const GOAL_NORM_DIST: Array[float] = [0.867, 0.738, 0.620, 0.520]
const GOAL_NORM_RADIUS: Array[float] = [0.083, 0.073, 0.065, 0.057]
const DIAG_ANGLES_DEG: Array[float] = [135.0, 225.0, 315.0, 45.0]
const BORDER_INK := Color("#091526")

var _tokens: Dictionary = {} ## piece_id -> PieceToken
var _token_layer: Node2D = null

var _displayed_board: BoardState = null
var _center_card: CardData = null
var _center_card_is_preview: bool = false

var _selectable_pieces: Dictionary = {}
var _selected_piece_id: int = -1
var _preview_piece_id: int = -1
var _preview_second_piece_id: int = -1
var _swap_target_pieces: Dictionary = {}

## [{"zone": int, "owner": int, "index": int, "step_tag": int, "badge": String}]
var _highlighted_tiles: Array[Dictionary] = []

## Geometri-cache
var _wheel_center: Vector2 = Vector2.ZERO
var _outer_r: float = 220.0
var _inner_r: float = 159.0
var _token_r: float = 11.0
var _track_positions: Array[Vector2] = []
var _nest_centers: Array[Vector2] = []
var _nest_positions: Array[Array] = [[], [], [], []]
var _goal_positions: Array[Array] = [[], [], [], []]

var _pulse_phase: float = 0.0
var _perspective_seat: int = 0
var _is_animating: bool = false
var _active_tween: Tween = null


func set_perspective_seat(seat_id: int) -> void:
	var clamped: int = posmod(seat_id, GameTypes.PLAYER_COUNT)
	if _perspective_seat == clamped:
		return
	_perspective_seat = clamped
	_recalculate_geometry()
	if _displayed_board != null and not _is_animating:
		_position_all_tokens_from_board(_displayed_board)
	queue_redraw()


func get_perspective_seat() -> int:
	return _perspective_seat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(300, 300)
	_token_layer = Node2D.new()
	add_child(_token_layer)

	for player_id in range(GameTypes.PLAYER_COUNT):
		for slot in range(GameTypes.PIECES_PER_PLAYER):
			var pid: int = player_id * GameTypes.PIECES_PER_PLAYER + slot
			var token := PieceToken.new()
			token.setup(pid, player_id)
			_token_layer.add_child(token)
			_tokens[pid] = token

	resized.connect(_on_resized)
	_recalculate_geometry()


func _process(delta: float) -> void:
	if _is_animating:
		_update_all_token_perspectives()
	if not _highlighted_tiles.is_empty():
		_pulse_phase += delta * 4.5
		queue_redraw()


func _update_process_mode() -> void:
	set_process(_is_animating or not _highlighted_tiles.is_empty())


func _update_all_token_perspectives() -> void:
	for tok_val in _tokens.values():
		(tok_val as PieceToken).set_perspective_from_center(_wheel_center, _outer_r)


func set_center_card(card: CardData, is_preview: bool = false) -> void:
	_center_card = card
	_center_card_is_preview = is_preview
	queue_redraw()


func sync_board_instant(
	board: BoardState,
	preview_moved_piece_id: int = -1,
	preview_second_piece_id: int = -1
) -> void:
	_displayed_board = board.clone()
	_preview_piece_id = preview_moved_piece_id
	_preview_second_piece_id = preview_second_piece_id
	_recalculate_geometry()
	_position_all_tokens_from_board(_displayed_board)
	_refresh_token_flags()
	queue_redraw()


func clear_highlights() -> void:
	_selectable_pieces.clear()
	_swap_target_pieces.clear()
	_selected_piece_id = -1
	_highlighted_tiles.clear()
	_update_process_mode()
	_refresh_token_flags()
	queue_redraw()


func set_highlights(
	selectable_ids: Array[int],
	selected_id: int,
	tiles: Array[Dictionary],
	swap_targets: Array[int] = []
) -> void:
	_selectable_pieces.clear()
	for pid in selectable_ids:
		_selectable_pieces[pid] = true

	_swap_target_pieces.clear()
	for sid in swap_targets:
		_swap_target_pieces[sid] = true

	_selected_piece_id = selected_id
	_highlighted_tiles = tiles.duplicate(true)
	_update_process_mode()
	_refresh_token_flags()
	queue_redraw()


func reset_animation_state() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	_is_animating = false
	_update_process_mode()
	for tok_val in _tokens.values():
		(tok_val as PieceToken).set_spotlight_glow(0.0)


func is_animating() -> bool:
	return _is_animating


func animate_move_resolution(
	board_after: BoardState,
	board_report: Dictionary,
	sfx: SoundFX,
	speed_scale: float = 1.0,
	on_finished: Callable = Callable()
) -> void:
	reset_animation_state()
	_is_animating = true
	clear_highlights()
	_update_process_mode()

	var move_type := int(board_report.get("move_type", GameTypes.MoveType.FORWARD)) as GameTypes.MoveType
	var segments: Array = board_report.get("segments", [])
	var inv_speed: float = 1.0 / maxf(0.25, speed_scale)

	if segments.is_empty():
		sync_board_instant(board_after)
		_is_animating = false
		_update_process_mode()
		if on_finished.is_valid():
			on_finished.call()
		return

	var tween: Tween = create_tween()
	_active_tween = tween

	if move_type == GameTypes.MoveType.SWAP:
		var seg: Dictionary = segments[0]
		var pid_a: int = int(seg["piece_id"])
		var pid_b: int = int(seg["swap_with_piece_id"])
		var tok_a: PieceToken = _tokens[pid_a] as PieceToken
		var tok_b: PieceToken = _tokens[pid_b] as PieceToken
		var pos_a_end: Vector2 = _track_positions[posmod(int(seg["to_index"]), GameTypes.TRACK_SIZE)]
		var pos_b_end: Vector2 = _track_positions[posmod(int(seg["from_index"]), GameTypes.TRACK_SIZE)]
		var mid_a: Vector2 = _wheel_center + Vector2(-_inner_r * 0.28, -_inner_r * 0.14)
		var mid_b: Vector2 = _wheel_center + Vector2(_inner_r * 0.28, _inner_r * 0.14)

		tok_a.z_index = 40
		tok_b.z_index = 40
		var phase_dur: float = 0.30 * inv_speed
		tween.tween_callback(func() -> void:
			tok_a.set_spotlight_glow(1.0)
			tok_b.set_spotlight_glow(1.0)
			if sfx != null:
				sfx.play_card()
		)
		tween.tween_property(tok_a, "position", mid_a, phase_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(tok_b, "position", mid_b, phase_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(tok_a, "scale", Vector2(2.1, 2.1), phase_dur)
		tween.parallel().tween_property(tok_b, "scale", Vector2(2.1, 2.1), phase_dur)
		tween.tween_property(tok_a, "position", mid_b, phase_dur * 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(tok_b, "position", mid_a, phase_dur * 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_callback(func() -> void:
			if sfx != null:
				sfx.play_step()
		)
		tween.tween_property(tok_a, "position", pos_a_end, phase_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(tok_b, "position", pos_b_end, phase_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.parallel().tween_property(tok_a, "scale", Vector2.ONE, phase_dur)
		tween.parallel().tween_property(tok_b, "scale", Vector2.ONE, phase_dur)
		tween.tween_callback(func() -> void:
			tok_a.set_spotlight_glow(0.0)
			tok_b.set_spotlight_glow(0.0)
		)
	else:
		for seg_item in segments:
			var seg_d: Dictionary = seg_item
			var pid: int = int(seg_d["piece_id"])
			var tok: PieceToken = _tokens[pid] as PieceToken
			var piece_owner: int = tok.owner_id
			var step_path: Array = seg_d.get("step_path", [])
			var seg_captures: Array = seg_d.get("captures", [])

			var step_dur: float = (0.082 if step_path.size() <= 8 else 0.055) * inv_speed
			if move_type == GameTypes.MoveType.SPAWN:
				step_dur = 0.22 * inv_speed

			for step_item in step_path:
				var st: Dictionary = step_item
				var s_zone := int(st["zone"]) as GameTypes.Zone
				var s_idx: int = int(st["index"])
				var target_pos: Vector2 = get_zone_world_pos(s_zone, piece_owner, s_idx)

				tween.tween_callback(func() -> void:
					tok.z_index = 30
					if sfx != null:
						if s_zone == GameTypes.Zone.GOAL:
							sfx.play_goal()
						else:
							sfx.play_step()
				)
				tween.tween_property(tok, "position", target_pos, step_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tween.parallel().tween_property(tok, "scale", Vector2(1.18, 1.18), step_dur * 0.5)
				tween.tween_property(tok, "scale", Vector2.ONE, step_dur * 0.45)

				if s_zone == GameTypes.Zone.TRACK:
					for cap_item in seg_captures:
						var cap: Dictionary = cap_item
						if int(cap.get("from_track_index", -1)) == s_idx:
							var victim_id: int = int(cap["victim_piece_id"])
							var victim_owner: int = int(cap["victim_owner"])
							var nest_slot: int = int(cap["to_nest_slot"])
							var victim_tok: PieceToken = _tokens[victim_id] as PieceToken
							var home_pos: Vector2 = get_zone_world_pos(GameTypes.Zone.NEST, victim_owner, nest_slot)
							var home_dur: float = 0.28 * inv_speed
							tween.tween_callback(func() -> void:
								victim_tok.z_index = 35
								if sfx != null:
									sfx.play_capture()
							)
							tween.parallel().tween_property(victim_tok, "position", home_pos, home_dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
							tween.parallel().tween_property(victim_tok, "scale", Vector2(1.28, 1.28), home_dur * 0.4)
							tween.tween_property(victim_tok, "scale", Vector2.ONE, home_dur * 0.4)

	tween.tween_callback(func() -> void:
		sync_board_instant(board_after)
		_is_animating = false
		_update_process_mode()
		if on_finished.is_valid():
			on_finished.call()
	)


func get_zone_world_pos(zone: GameTypes.Zone, owner_id: int, index: int) -> Vector2:
	if _track_positions.is_empty():
		_recalculate_geometry()
	match zone:
		GameTypes.Zone.TRACK:
			return _track_positions[posmod(index, GameTypes.TRACK_SIZE)]
		GameTypes.Zone.NEST:
			var n_arr: Array = _nest_positions[posmod(owner_id, 4)]
			return n_arr[clampi(index, 0, n_arr.size() - 1)] as Vector2
		GameTypes.Zone.GOAL:
			var g_arr: Array = _goal_positions[posmod(owner_id, 4)]
			return g_arr[clampi(index, 0, g_arr.size() - 1)] as Vector2
	return _wheel_center


func _gui_input(event: InputEvent) -> void:
	if _is_animating:
		return

	var tap_pos := Vector2.ZERO
	var is_tap: bool = false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			tap_pos = mb.position
			is_tap = true

	if not is_tap:
		return

	var hit_r: float = maxf(30.0, _token_r * 2.9)

	var best_tile_i: int = -1
	var best_tile_d: float = hit_r
	var radial_vec: Vector2 = tap_pos - _wheel_center
	var radial_dist: float = radial_vec.length()
	var tap_ang: float = atan2(radial_vec.y, radial_vec.x)
	var half_wedge_rad: float = deg_to_rad(360.0 / float(GameTypes.TRACK_SIZE) * 0.65)

	for i in range(_highlighted_tiles.size()):
		var ht: Dictionary = _highlighted_tiles[i]
		var hz := int(ht["zone"]) as GameTypes.Zone
		var ho: int = int(ht.get("owner", 0))
		var hi: int = int(ht["index"])
		var hpos: Vector2 = get_zone_world_pos(hz, ho, hi)
		var d: float = tap_pos.distance_to(hpos)

		# Ekstra præcis kile-detektion: rammer HELE kilefeltet (fra inderkant til yderkant inkl. talcirklen!)
		if hz == GameTypes.Zone.TRACK and radial_dist >= _inner_r * 0.86 and radial_dist <= _outer_r * 1.10:
			var w_ang: float = _get_wedge_center_angle(hi)
			var ang_diff: float = absf(angle_difference(tap_ang, w_ang))
			if ang_diff <= half_wedge_rad:
				d = minf(d, ang_diff * _outer_r * 0.5)

		if d < best_tile_d:
			best_tile_d = d
			best_tile_i = i

	var best_piece_id: int = -1
	var best_piece_d: float = hit_r
	for pid_key in _selectable_pieces.keys():
		var pid: int = int(pid_key)
		var tok: PieceToken = _tokens.get(pid, null) as PieceToken
		if tok != null:
			var d: float = tap_pos.distance_to(tok.position)
			if d < best_piece_d:
				best_piece_d = d
				best_piece_id = pid

	if _selected_piece_id != -1 and best_tile_i != -1:
		if best_piece_id != -1 and best_piece_id != _selected_piece_id and best_piece_d < best_tile_d * 0.65:
			piece_tapped.emit(best_piece_id)
			accept_event()
			return
		var chosen: Dictionary = _highlighted_tiles[best_tile_i]
		destination_tapped.emit(
			int(chosen["zone"]) as GameTypes.Zone,
			int(chosen.get("owner", 0)),
			int(chosen["index"]),
			int(chosen.get("step_tag", 0))
		)
		accept_event()
		return

	if best_piece_id != -1:
		piece_tapped.emit(best_piece_id)
		accept_event()
		return

	if best_tile_i != -1:
		var chosen2: Dictionary = _highlighted_tiles[best_tile_i]
		destination_tapped.emit(
			int(chosen2["zone"]) as GameTypes.Zone,
			int(chosen2.get("owner", 0)),
			int(chosen2["index"]),
			int(chosen2.get("step_tag", 0))
		)
		accept_event()
		return

	for sw_key in _swap_target_pieces.keys():
		var spid: int = int(sw_key)
		var stok: PieceToken = _tokens.get(spid, null) as PieceToken
		if stok != null and tap_pos.distance_to(stok.position) <= hit_r:
			piece_tapped.emit(spid)
			accept_event()
			return


func _on_resized() -> void:
	_recalculate_geometry()
	if _displayed_board != null and not _is_animating:
		_position_all_tokens_from_board(_displayed_board)
	queue_redraw()


func _position_all_tokens_from_board(board: BoardState) -> void:
	# Ved dobbeltblokering (2 ens brikker på samme kile) stables de radialt langs kilen som i original-appen!
	var track_groups: Dictionary = {}
	for p in board.pieces:
		if p.zone == GameTypes.Zone.TRACK:
			if not track_groups.has(p.index):
				track_groups[p.index] = []
			(track_groups[p.index] as Array).append(p)

	for p in board.pieces:
		var tok: PieceToken = _tokens.get(p.id, null) as PieceToken
		if tok == null:
			continue
		var base_pos: Vector2 = get_zone_world_pos(p.zone, p.owner, p.index)
		if p.zone == GameTypes.Zone.TRACK and track_groups.has(p.index):
			var grp: Array = track_groups[p.index] as Array
			if grp.size() >= 2:
				var pos_in_grp: int = grp.find(p)
				var radial_dir: Vector2 = (base_pos - _wheel_center).normalized()
				base_pos += radial_dir * (float(pos_in_grp) - 0.5) * (_token_r * 1.32)
		tok.position = base_pos
		tok.set_perspective_from_center(_wheel_center, _outer_r)
		tok.scale = Vector2.ONE
		tok.z_index = 10 + (p.index if p.zone == GameTypes.Zone.GOAL else 0)


func _refresh_token_flags() -> void:
	if _displayed_board == null:
		return
	for p in _displayed_board.pieces:
		var tok: PieceToken = _tokens.get(p.id, null) as PieceToken
		if tok == null:
			continue
		tok.set_visual_flags(
			_selectable_pieces.has(p.id),
			p.id == _selected_piece_id,
			p.id == _preview_piece_id or p.id == _preview_second_piece_id,
			_swap_target_pieces.has(p.id)
		)


## Vinkel (i grader) for diagonalen (Hjem-rede & Målkegle) for spiller `p`, roteret så `_perspective_seat` altid ligger nederst tv. (135°)!
func _get_player_diag_deg(p: int) -> float:
	return DIAG_ANGLES_DEG[posmod(p, GameTypes.PLAYER_COUNT)] - float(_perspective_seat) * 90.0


## Vinkel (i radianer) for midten af kilefelt `track_idx` (0..59, præcis 6.0° pr. kile), roteret efter `_perspective_seat`!
func _get_wedge_center_angle(track_idx: int) -> float:
	var step_deg: float = 360.0 / float(GameTypes.TRACK_SIZE) # 6.0°
	var wrapped: int = posmod(track_idx, GameTypes.TRACK_SIZE)
	return deg_to_rad(135.0 + float(wrapped) * step_deg - float(_perspective_seat) * 90.0)


func _recalculate_geometry() -> void:
	_wheel_center = size * 0.5
	var side: float = maxf(260.0, minf(size.x, size.y))
	# Fylder bredden ud præcis som på brugerens referencebillede (da cos(45°)=0.707 holder de diagonale reder inden for kanten!)
	_outer_r = side * 0.472
	_inner_r = _outer_r * 0.723
	_token_r = clampf(_outer_r * 0.048, 8.5, 22.0)

	for tok_val in _tokens.values():
		(tok_val as PieceToken).set_token_radius(_token_r)

	_track_positions.clear()
	var regular_pawn_r: float = lerpf(_inner_r, _outer_r, 0.36)
	var corner_pawn_r: float = lerpf(_inner_r, _outer_r, 0.48)
	for idx in range(GameTypes.TRACK_SIZE):
		var ang: float = _get_wedge_center_angle(idx)
		var is_corner_start: bool = (GameTypes.get_start_tile_owner(idx) != -1)
		var r_pos: float = corner_pawn_r if is_corner_start else regular_pawn_r
		_track_positions.append(_wheel_center + Vector2(cos(ang), sin(ang)) * r_pos)

	_nest_centers.clear()
	var nest_outer_r: float = _outer_r * 0.163
	var nest_inner_r: float = nest_outer_r * 0.77

	for p in range(GameTypes.PLAYER_COUNT):
		var diag_rad: float = deg_to_rad(_get_player_diag_deg(p))
		var diag_dir := Vector2(cos(diag_rad), sin(diag_rad))

		# 4 målcirkler (0=yderst, 3=inderst) i de nøjagtige afstande fra original-appen
		var g_list: Array[Vector2] = []
		for g_idx in range(GameTypes.GOAL_SIZE):
			g_list.append(_wheel_center + diag_dir * (_inner_r * GOAL_NORM_DIST[g_idx]))
		_goal_positions[p] = g_list

		# Hjem-rede sidder PRÆCIS på 45°-diagonalen i forlængelse af spillerens ♥/↱-stribe og målkegle!
		var n_center: Vector2 = _wheel_center + diag_dir * (_outer_r * 1.142)
		_nest_centers.append(n_center)

		# De 4 pladser i Hjem sidder i et vandret/lodret 2×2 kvadrat (IKKE roteret 45°!) præcis som på Billede 2
		var slot_off: float = nest_inner_r * 0.39
		_nest_positions[p] = [
			n_center + Vector2(-slot_off, -slot_off),
			n_center + Vector2(slot_off, -slot_off),
			n_center + Vector2(-slot_off, slot_off),
			n_center + Vector2(slot_off, slot_off),
		]


func _draw() -> void:
	if _track_positions.is_empty():
		return

	var font: Font = ThemeDB.fallback_font
	var half_step: float = deg_to_rad(360.0 / float(GameTypes.TRACK_SIZE) * 0.5) # 3.0°
	var nest_outer_r: float = _outer_r * 0.163
	var nest_inner_r: float = nest_outer_r * 0.77

	# 1. Tegn de 4 diagonale Hjem-rede-"ører" (kapsel/stadion-form bag yderringen, nøjagtig som i original-appen!)
	for p in range(GameTypes.PLAYER_COUNT):
		var diag_rad: float = deg_to_rad(_get_player_diag_deg(p))
		var diag_dir := Vector2(cos(diag_rad), sin(diag_rad))
		var diag_perp := diag_dir.orthogonal()
		var nc: Vector2 = _nest_centers[p]
		var b_col: Color = ThemePalette.board_color(p)
		var tray_col: Color = ThemePalette.nest_tray_color(p)

		# Blød slagskygge under Hjem-øret
		draw_circle(nc + Vector2(-2.5, 4.5), nest_outer_r * 1.03, Color(0, 0, 0, 0.36))

		# Sammenhængende stadion-tab fra ind under hjulet og ud rundt om Hjem-cirklen (korrekt konveks rækkefølge!)
		var anchor_in: Vector2 = _wheel_center + diag_dir * (_outer_r * 0.85)
		var ear_pts := PackedVector2Array()
		ear_pts.append(anchor_in + diag_perp * nest_outer_r)
		var arc_steps: int = 24
		for s in range(arc_steps + 1):
			var a: float = (diag_rad - PI * 0.5) + (PI * float(s)) / float(arc_steps)
			ear_pts.append(nc + Vector2(cos(a), sin(a)) * nest_outer_r)
		ear_pts.append(anchor_in - diag_perp * nest_outer_r)
		draw_colored_polygon(ear_pts, b_col)
		var ear_border := ear_pts.duplicate()
		ear_border.append(ear_pts[0])
		draw_polyline(ear_border, BORDER_INK, 1.8, true)

		# Forsænket rund bakke til de 4 hjem-brikker + bløde fordybninger
		draw_circle(nc, nest_inner_r, tray_col)
		draw_arc(nc, nest_inner_r, 0.0, TAU, 36, tray_col.darkened(0.42), 1.5, true)
		for slot_pos_v in _nest_positions[p]:
			var sp: Vector2 = slot_pos_v as Vector2
			draw_circle(sp, _token_r * 0.82, tray_col.darkened(0.09))

	# 2. Tegn den kongeblå inderskive med blød radial gradient (lysere blå i midten, dyb marineblå ved kanten!)
	draw_circle(_wheel_center, _inner_r, Color("#00194C"))
	var grad_steps: int = 22
	for g in range(grad_steps, 0, -1):
		var gt: float = float(g) / float(grad_steps)
		var g_col: Color = Color("#055CA8").lerp(Color("#00194C"), pow(gt, 0.85))
		draw_circle(_wheel_center, _inner_r * gt, g_col)

	# 24 subtile radiale sektorlinjer (15° imellem, præcis som i original-appens inderskive!)
	for s in range(24):
		var sa: float = (TAU * float(s)) / 24.0
		draw_line(
			_wheel_center,
			_wheel_center + Vector2(cos(sa), sin(sa)) * _inner_r,
			Color(0.0, 0.07, 0.22, 0.30),
			1.1
		)

	draw_arc(_wheel_center, _inner_r, 0.0, TAU, 120, BORDER_INK, 1.8, true)

	# 3. Tegn de 4 X-målkegler ind mod midten (med ±6.8° bredde ved inderkanten)
	var cone_half_ang: float = deg_to_rad(6.8)
	for p in range(GameTypes.PLAYER_COUNT):
		var ga: float = deg_to_rad(_get_player_diag_deg(p))
		var b_col: Color = ThemePalette.board_color(p)
		var cone_pts := PackedVector2Array([_wheel_center])
		var rim_steps: int = 8
		for rs in range(rim_steps + 1):
			var ra: float = lerpf(ga - cone_half_ang, ga + cone_half_ang, float(rs) / float(rim_steps))
			cone_pts.append(_wheel_center + Vector2(cos(ra), sin(ra)) * _inner_r)
		draw_colored_polygon(cone_pts, b_col)

		# Kant på keglens 2 skrå sider + de to små skuldre uden for 6°-startkanalen
		var p_left: Vector2 = _wheel_center + Vector2(cos(ga - cone_half_ang), sin(ga - cone_half_ang)) * _inner_r
		var p_right: Vector2 = _wheel_center + Vector2(cos(ga + cone_half_ang), sin(ga + cone_half_ang)) * _inner_r
		draw_line(_wheel_center, p_left, BORDER_INK, 1.5, true)
		draw_line(_wheel_center, p_right, BORDER_INK, 1.5, true)
		draw_arc(_wheel_center, _inner_r, ga - cone_half_ang, ga - half_step, 6, BORDER_INK, 1.6, true)
		draw_arc(_wheel_center, _inner_r, ga + half_step, ga + cone_half_ang, 6, BORDER_INK, 1.6, true)

	# 4. Tegn først de 4 sømløse hjørne-startstriber (så farven løber UDEN tværstreger fra Hjem -> ♥ -> ↱ -> Mål!)
	var r_shoulder: float = _outer_r * 0.960
	for p in range(GameTypes.PLAYER_COUNT):
		var start_idx: int = GameTypes.get_start_index(p)
		var ang_s: float = _get_wedge_center_angle(start_idx)
		var a0_s: float = ang_s - half_step
		var a1_s: float = ang_s + half_step
		var b_col: Color = ThemePalette.board_color(p)
		var bridge_poly := PackedVector2Array([
			_wheel_center + Vector2(cos(a0_s), sin(a0_s)) * (_inner_r * 0.96),
			_wheel_center + Vector2(cos(a0_s), sin(a0_s)) * (_outer_r * 1.03),
			_wheel_center + Vector2(cos(a1_s), sin(a1_s)) * (_outer_r * 1.03),
			_wheel_center + Vector2(cos(a1_s), sin(a1_s)) * (_inner_r * 0.96),
		])
		draw_colored_polygon(bridge_poly, b_col)

	# Tegn nu de 56 afrundede talfelter (1..14 i hver kvadrant) ovenpå med runde "scalloped" yderkanter!
	for idx in range(GameTypes.TRACK_SIZE):
		if GameTypes.get_start_tile_owner(idx) != -1:
			continue
		var ang: float = _get_wedge_center_angle(idx)
		var a0: float = ang - half_step
		var a1: float = ang + half_step
		var w_col: Color = ThemePalette.board_color(GameTypes.get_wedge_color_owner(idx))

		var wedge_poly := PackedVector2Array()
		wedge_poly.append(_wheel_center + Vector2(cos(a0), sin(a0)) * _inner_r)
		var cap_steps: int = 8
		for cs in range(cap_steps + 1):
			var ct: float = float(cs) / float(cap_steps)
			var ca: float = lerpf(a0, a1, ct)
			# Blød afrundet pille/bue-top som på original-appens kiler
			var cap_profile: float = pow(sin(ct * PI), 0.58)
			var cr: float = lerpf(r_shoulder, _outer_r, cap_profile)
			wedge_poly.append(_wheel_center + Vector2(cos(ca), sin(ca)) * cr)
		wedge_poly.append(_wheel_center + Vector2(cos(a1), sin(a1)) * _inner_r)

		draw_colored_polygon(wedge_poly, w_col)
		var wedge_border := wedge_poly.duplicate()
		wedge_border.append(wedge_poly[0])
		draw_polyline(wedge_border, BORDER_INK, 1.45, true)

	# Tegn nu de 4 overlappende målcirkler pr. spiller (yderst 0 -> inderst 3, så inderste cirkel ligger øverst!)
	for p in range(GameTypes.PLAYER_COUNT):
		var b_col: Color = ThemePalette.board_color(p)
		for g_idx in range(GameTypes.GOAL_SIZE):
			var gp: Vector2 = _goal_positions[p][g_idx]
			var gr: float = _inner_r * GOAL_NORM_RADIUS[g_idx]
			draw_circle(gp, gr, b_col)
			draw_arc(gp, gr, 0.0, TAU, 28, BORDER_INK, 1.35, true)

	# 5. Tegn roterede tal-cirkler (1..14), roterede ♥-cirkler og de buede sorte ↱-målindgangspile!
	var num_badge_r: float = clampf(_outer_r * 0.039, 6.8, 12.0)
	var badge_radial_dist: float = lerpf(_inner_r, _outer_r, 0.775)
	var arrow_radial_dist: float = lerpf(_inner_r, _outer_r, 0.19)

	for idx in range(GameTypes.TRACK_SIZE):
		var ang: float = _get_wedge_center_angle(idx)
		var num_val: int = GameTypes.get_wedge_number(idx)

		if num_val > 0:
			var np: Vector2 = _wheel_center + Vector2(cos(ang), sin(ang)) * badge_radial_dist
			draw_circle(np, num_badge_r, Color("#11151B"))
			var nfs: int = max(8, int(num_badge_r * 1.18))
			draw_set_transform(np, ang - PI * 0.5, Vector2.ONE)
			draw_string(
				font,
				Vector2(-num_badge_r * 1.2, float(nfs) * 0.36),
				str(num_val),
				HORIZONTAL_ALIGNMENT_CENTER,
				num_badge_r * 2.4,
				nfs,
				Color.WHITE
			)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			# Spillerens ♥/↱ hjørnefelt:
			# A) Yderst på nøjagtig samme radius som 1..14 sidder den sorte cirkel med roteret hvidt ♥!
			var hp: Vector2 = _wheel_center + Vector2(cos(ang), sin(ang)) * badge_radial_dist
			draw_circle(hp, num_badge_r, Color("#11151B"))
			var hsz: float = num_badge_r * 0.52
			draw_set_transform(hp, ang + PI * 0.5, Vector2.ONE)
			draw_circle(Vector2(-hsz * 0.42, -hsz * 0.18), hsz * 0.46, Color.WHITE)
			draw_circle(Vector2(hsz * 0.42, -hsz * 0.18), hsz * 0.46, Color.WHITE)
			draw_colored_polygon(PackedVector2Array([
				Vector2(-hsz * 0.86, -hsz * 0.02),
				Vector2(hsz * 0.86, -hsz * 0.02),
				Vector2(0.0, hsz * 0.92),
			]), Color.WHITE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			# B) Inderst ved indgangen til målkeglen sidder den tydelige buede sorte pil (↱) fra felt 14 ind mod Mål[0]!
			var ap: Vector2 = _wheel_center + Vector2(cos(ang), sin(ang)) * arrow_radial_dist
			var asz: float = num_badge_r * 1.34
			draw_set_transform(ap, ang + PI * 0.5, Vector2.ONE)
			# I dette lokale koordinatsystem peger +Y ind mod hjulets centrum (Mål[0]) og -X peger mod felt 14!
			var curve_pts := PackedVector2Array([
				Vector2(-asz * 0.68, -asz * 0.36),
				Vector2(-asz * 0.26, -asz * 0.30),
				Vector2(-asz * 0.04, -asz * 0.10),
				Vector2(0.0, asz * 0.18),
			])
			draw_polyline(curve_pts, Color("#0E1218"), maxf(3.6, asz * 0.44), true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.05 * asz, asz * 0.78),
				Vector2(-asz * 0.56, asz * 0.04),
				Vector2(asz * 0.62, asz * 0.04),
			]), Color("#0E1218"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Midter-afkastkort (senest spillede kort ELLER valgt preview-kort med rød/gul kant)
	if _center_card != null:
		var cw: float = _inner_r * 0.41
		var ch: float = cw * 1.40
		var c_rect := Rect2(_wheel_center - Vector2(cw * 0.5, ch * 0.5), Vector2(cw, ch))
		var rim_col: Color = Color("#E53935") if _center_card_is_preview else Color("#D4C23A")
		CardWidget.draw_card_in_rect(self, c_rect, _center_card, true, true, false, rim_col)

	# 7. Tegn oplyste mulige destinationsfelter (og +skridt-mærkater ved 7'eren / 1-14)
	var pulse: float = 1.0 + 0.12 * sin(_pulse_phase)
	for ht in _highlighted_tiles:
		var hz := int(ht["zone"]) as GameTypes.Zone
		var ho: int = int(ht.get("owner", 0))
		var hi: int = int(ht["index"])
		var badge: String = String(ht.get("badge", ""))
		var hpos: Vector2 = get_zone_world_pos(hz, ho, hi)

		draw_circle(hpos, _token_r * 1.45 * pulse, Color(ThemePalette.CYAN_GLOW, 0.34))
		draw_arc(hpos, _token_r * 1.25 * pulse, 0.0, TAU, 28, Color.WHITE, 2.5, true)

		if not badge.is_empty():
			var bpos: Vector2 = hpos + Vector2(0, -_token_r * 1.55)
			var br: float = maxf(10.0, _token_r * 0.85)
			draw_circle(bpos, br, Color("#032248"))
			draw_arc(bpos, br, 0.0, TAU, 20, ThemePalette.CYAN_GLOW, 1.6, true)
			if badge == "♥" or badge == "HEART":
				ThemePalette.draw_vector_icon(self, bpos, br * 0.60, "heart", Color.WHITE)
			elif badge == "⇄" or badge == "SWAP":
				ThemePalette.draw_vector_icon(self, bpos, br * 0.62, "swap", Color.WHITE)
			else:
				var bfs: int = max(9, int(br * 1.05))
				draw_string(font, bpos + Vector2(-br, float(bfs) * 0.36), badge, HORIZONTAL_ALIGNMENT_CENTER, br * 2.0, bfs, Color.WHITE)
