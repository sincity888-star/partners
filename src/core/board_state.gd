class_name BoardState
extends RefCounted
## Komplet, deterministisk datastruktur for det 64-felts cirkulære Partners-bræt:
## - 64 hovedsporfelter (0..63) med ♥-startfelter (0, 16, 32, 48) og ↱-målindgange (63, 15, 31, 47)
## - 4 hjem-pladser pr. spiller (0..3)
## - 4 målcirkler pr. spiller (0..3, fyldes indefra: 3 -> 2 -> 1 -> 0, hvor låste brikker fredes)
## - Understøtter startfelt-spærring OG dobbeltblokering (2 brikker af samme farve på samme felt)

var pieces: Array[PieceState] = []


func _init() -> void:
	reset_board()


func reset_board() -> void:
	pieces.clear()
	var next_id: int = 0
	for player_id in range(GameTypes.PLAYER_COUNT):
		for slot in range(GameTypes.PIECES_PER_PLAYER):
			pieces.append(PieceState.new(next_id, player_id, slot))
			next_id += 1


func clone() -> BoardState:
	var copy := BoardState.new()
	copy.pieces.clear()
	for p in pieces:
		copy.pieces.append(p.clone())
	return copy


func get_piece(piece_id: int) -> PieceState:
	if piece_id >= 0 and piece_id < pieces.size():
		return pieces[piece_id]
	for p in pieces:
		if p.id == piece_id:
			return p
	return null


func get_player_pieces(player_id: int) -> Array[PieceState]:
	var result: Array[PieceState] = []
	for p in pieces:
		if p.owner == player_id:
			result.append(p)
	return result


func get_pieces_on_track(track_index: int) -> Array[PieceState]:
	var wrapped: int = posmod(track_index, GameTypes.TRACK_SIZE)
	var list: Array[PieceState] = []
	for p in pieces:
		if p.zone == GameTypes.Zone.TRACK and p.index == wrapped:
			list.append(p)
	return list


func get_piece_on_track(track_index: int) -> PieceState:
	var list: Array[PieceState] = get_pieces_on_track(track_index)
	return null if list.is_empty() else list[0]


func get_piece_in_goal(player_id: int, goal_index: int) -> PieceState:
	for p in pieces:
		if p.owner == player_id and p.zone == GameTypes.Zone.GOAL and p.index == goal_index:
			return p
	return null


func get_piece_in_nest(player_id: int, nest_slot: int) -> PieceState:
	for p in pieces:
		if p.owner == player_id and p.zone == GameTypes.Zone.NEST and p.index == nest_slot:
			return p
	return null


func find_free_nest_slot(player_id: int) -> int:
	for slot in range(GameTypes.PIECES_PER_PLAYER):
		if get_piece_in_nest(player_id, slot) == null:
			return slot
	return 0


## En brik i målcirklerne er låst fast ("fredet i mål"), når den står på den inderste ledige plads
## (dvs. alle pladser dybere inde mod midten 3, 2... allerede er optaget af egne brikker).
func is_piece_locked_in_goal(piece: PieceState) -> bool:
	if piece == null or piece.zone != GameTypes.Zone.GOAL:
		return false
	for deeper_idx in range(piece.index + 1, GameTypes.GOAL_SIZE):
		if get_piece_in_goal(piece.owner, deeper_idx) == null:
			return false
	return true


## En brik på hovedsporet er fredet, hvis:
## 1) Den står på sit EGET ♥-startfelt, ELLER
## 2) Der står 2+ brikker af samme farve på feltet (dobbeltblokering).
func is_piece_protected(piece: PieceState) -> bool:
	if piece == null:
		return false
	if piece.zone == GameTypes.Zone.GOAL:
		return true
	if piece.zone != GameTypes.Zone.TRACK:
		return false
	if piece.index == GameTypes.get_start_index(piece.owner):
		return true
	var occupants: Array[PieceState] = get_pieces_on_track(piece.index)
	return occupants.size() >= 2


## Et felt på hovedsporet spærrer for passage, hvis der står en fredet startfelt-brik
## eller en dobbeltblokering (2+ brikker på samme felt).
func is_track_tile_blocking_passage(track_index: int) -> bool:
	var occupants: Array[PieceState] = get_pieces_on_track(track_index)
	if occupants.is_empty():
		return false
	if occupants.size() >= 2:
		return true
	var single: PieceState = occupants[0]
	return single.index == GameTypes.get_start_index(single.owner)


## Returnerer den dybeste målcirkel (0..3), som en brik udefra kan nå uden at hoppe over egne brikker.
## Returnerer -1 hvis Mål[0] allerede er optaget.
func get_max_reachable_goal_from_outside(player_id: int) -> int:
	var deepest: int = -1
	for g_idx in range(GameTypes.GOAL_SIZE):
		if get_piece_in_goal(player_id, g_idx) != null:
			break
		deepest = g_idx
	return deepest


func count_pieces_in_goal(player_id: int) -> int:
	var count: int = 0
	for p in pieces:
		if p.owner == player_id and p.zone == GameTypes.Zone.GOAL:
			count += 1
	return count


func are_all_player_pieces_locked_in_goal(player_id: int) -> bool:
	return count_pieces_in_goal(player_id) == GameTypes.PIECES_PER_PLAYER


## Makker-hjælp: Når alle 4 egne brikker står i de 4 målcirkler, styrer man makkerens brikker.
func get_controlled_owner(player_id: int) -> int:
	if are_all_player_pieces_locked_in_goal(player_id):
		return GameTypes.get_partner_id(player_id)
	return player_id


func count_team_pieces_in_goal(team_id: int) -> int:
	var total: int = 0
	for p_id in range(GameTypes.PLAYER_COUNT):
		if GameTypes.get_team_id(p_id) == team_id:
			total += count_pieces_in_goal(p_id)
	return total


func is_team_winner(team_id: int) -> bool:
	return count_team_pieces_in_goal(team_id) == GameTypes.PIECES_PER_PLAYER * 2


func get_winning_team() -> int:
	for team_id in range(2):
		if is_team_winner(team_id):
			return team_id
	return -1


func compute_state_key() -> String:
	var parts := PackedStringArray()
	for p in pieces:
		parts.append("%d:%d" % [int(p.zone), p.index])
	return "|".join(parts)


## Afvikler et valideret MoveAction på BoardState og returnerer detaljer til animation og "Vis seneste træk".
func apply_move(action: MoveAction) -> Dictionary:
	var captured_events: Array[Dictionary] = []
	var animated_segments: Array[Dictionary] = []

	match action.move_type:
		GameTypes.MoveType.SPAWN:
			var piece: PieceState = get_piece(action.piece_id)
			var from_zone: GameTypes.Zone = piece.zone
			var from_idx: int = piece.index
			var seg_captures: Array[Dictionary] = _resolve_landing_on_track(piece, action.dest_index, captured_events)
			var self_knocked: bool = (
				not seg_captures.is_empty()
				and int(seg_captures[0].get("victim_piece_id", -1)) == piece.id
			)
			if not self_knocked:
				piece.zone = GameTypes.Zone.TRACK
				piece.index = action.dest_index
			animated_segments.append({
				"piece_id": piece.id,
				"from_zone": int(from_zone),
				"from_index": from_idx,
				"step_path": action.step_path.duplicate(true),
				"captures": seg_captures,
			})

		GameTypes.MoveType.FORWARD, GameTypes.MoveType.BACKWARD:
			var piece: PieceState = get_piece(action.piece_id)
			var from_zone: GameTypes.Zone = piece.zone
			var from_idx: int = piece.index
			var seg_captures: Array[Dictionary] = []
			if action.dest_zone == GameTypes.Zone.TRACK:
				seg_captures = _resolve_landing_on_track(piece, action.dest_index, captured_events)
			if piece.zone != GameTypes.Zone.NEST or seg_captures.is_empty() or int(seg_captures[0].get("victim_piece_id", -1)) != piece.id:
				piece.zone = action.dest_zone
				piece.index = action.dest_index
			animated_segments.append({
				"piece_id": piece.id,
				"from_zone": int(from_zone),
				"from_index": from_idx,
				"step_path": action.step_path.duplicate(true),
				"captures": seg_captures,
			})

		GameTypes.MoveType.SWAP:
			var piece_a: PieceState = get_piece(action.piece_id)
			var piece_b: PieceState = get_piece(action.target_piece_id)
			var idx_a: int = piece_a.index
			var idx_b: int = piece_b.index
			piece_a.index = idx_b
			piece_b.index = idx_a
			animated_segments.append({
				"piece_id": piece_a.id,
				"swap_with_piece_id": piece_b.id,
				"from_zone": int(GameTypes.Zone.TRACK),
				"from_index": idx_a,
				"to_index": idx_b,
				"step_path": [{"zone": int(GameTypes.Zone.TRACK), "index": idx_b}],
				"captures": [],
			})

		GameTypes.MoveType.SEVEN_SPLIT:
			for sub in action.sub_moves:
				var sub_piece: PieceState = get_piece(int(sub.get("piece_id", -1)))
				var from_zone: GameTypes.Zone = sub_piece.zone
				var from_idx: int = sub_piece.index
				var path: Array = sub.get("step_path", [])
				var typed_path: Array[Dictionary] = []
				var seg_captures: Array[Dictionary] = []
				for step_item in path:
					var step_dict: Dictionary = step_item
					typed_path.append(step_dict)
					var s_zone := int(step_dict.get("zone", GameTypes.Zone.TRACK)) as GameTypes.Zone
					var s_idx: int = int(step_dict.get("index", 0))
					if s_zone == GameTypes.Zone.TRACK:
						var occupants: Array[PieceState] = get_pieces_on_track(s_idx)
						for occ in occupants:
							if occ.id != sub_piece.id and occ.owner != sub_piece.owner:
								var cap_info: Dictionary = _knock_piece_home(occ, s_idx)
								captured_events.append(cap_info)
								seg_captures.append(cap_info)
					sub_piece.zone = s_zone
					sub_piece.index = s_idx
				animated_segments.append({
					"piece_id": sub_piece.id,
					"from_zone": int(from_zone),
					"from_index": from_idx,
					"step_path": typed_path,
					"captures": seg_captures,
				})

	return {
		"move_type": int(action.move_type),
		"card_kind": int(action.card_kind),
		"segments": animated_segments,
		"captures": captured_events,
		"winning_team": get_winning_team(),
	}


func _resolve_landing_on_track(
	moving_piece: PieceState,
	dest_track_index: int,
	out_all_captures: Array[Dictionary]
) -> Array[Dictionary]:
	var local_caps: Array[Dictionary] = []
	var occupants: Array[PieceState] = get_pieces_on_track(dest_track_index)
	var others: Array[PieceState] = []
	for occ in occupants:
		if occ.id != moving_piece.id:
			others.append(occ)

	if others.is_empty():
		return local_caps

	# Hvis der allerede står 2+ brikker af en anden farve (dobbeltblokering), slås den ankommende brik hjem!
	if others.size() >= 2 and others[0].owner != moving_piece.owner:
		var self_cap: Dictionary = _knock_piece_home(moving_piece, dest_track_index)
		out_all_captures.append(self_cap)
		local_caps.append(self_cap)
		return local_caps

	# Hvis der står egen brik af SAMME farve -> danner dobbeltblokering (ingen slås hjem!)
	if others[0].owner == moving_piece.owner:
		return local_caps

	# Ellers (1 brik af anden farve, modstander eller makker) -> den eksisterende brik slås hjem!
	var cap: Dictionary = _knock_piece_home(others[0], dest_track_index)
	out_all_captures.append(cap)
	local_caps.append(cap)
	return local_caps


func _knock_piece_home(victim: PieceState, at_track_index: int) -> Dictionary:
	var target_slot: int = victim.piece_slot
	var existing_in_slot: PieceState = get_piece_in_nest(victim.owner, target_slot)
	if existing_in_slot != null and existing_in_slot.id != victim.id:
		target_slot = find_free_nest_slot(victim.owner)
	victim.send_to_nest(target_slot)
	return {
		"victim_piece_id": victim.id,
		"victim_owner": victim.owner,
		"from_track_index": at_track_index,
		"to_nest_slot": target_slot,
	}


func to_dict() -> Dictionary:
	var arr: Array[Dictionary] = []
	for p in pieces:
		arr.append(p.to_dict())
	return {"pieces": arr}


static func from_dict(data: Dictionary) -> BoardState:
	var b := BoardState.new()
	b.pieces.clear()
	for item in data.get("pieces", []):
		var ps: PieceState = PieceState.from_dict(item)
		if ps.zone == GameTypes.Zone.TRACK:
			ps.index = posmod(ps.index, GameTypes.TRACK_SIZE)
		b.pieces.append(ps)
	return b
