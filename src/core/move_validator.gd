class_name MoveValidator
extends RefCounted
## Deterministisk træk- og regelvalidator for de originale danske Partners-regler (64 felter, 56 kort):
## - Hjerte-kort (♥, ♥/8, ♥/13) til udrykning på eget ♥-startfelt
## - Dobbeltvalgs-kort (1/14, ♥/8, ♥/13)
## - -4 kort (4 felter baglæns på hovedsporet, aldrig ind i målcirkler)
## - Mål-indgang ved ↱ med automatisk opfyldning indefra (3->2->1->0) OG tilbageslag ("studs") ved overskydende skridt
## - Startfelt-spærring + dobbeltblokering (2 ens brikker på samme felt)
## - Byt plads-kort (mellem to valgfri ufredede brikker på hovedsporet, så mindst én involverer eget hold eller frie brikker)
## - 7×1 kort med mellemliggende hjemslag og makker-overdragelse, når 4. egen brik låses i mål.


static func get_legal_moves_for_card(
	board: BoardState,
	player_id: int,
	card_kind: GameTypes.CardKind
) -> Array[MoveAction]:
	var moves: Array[MoveAction] = []
	var controlled_owner: int = board.get_controlled_owner(player_id)

	# 1. Hjerte-udrykning (♥, ♥/8, ♥/13)
	if card_kind in [
		GameTypes.CardKind.HEART,
		GameTypes.CardKind.HEART_OR_EIGHT,
		GameTypes.CardKind.HEART_OR_THIRTEEN,
	]:
		_collect_spawn_moves(board, controlled_owner, card_kind, moves)

	# 2. Fremadrettede tal-muligheder (inkl. 1 og 14 for 1/14, 8 for ♥/8, 13 for ♥/13)
	var step_choices: Array[int] = _get_forward_steps_for_kind(card_kind)
	for st in step_choices:
		_collect_forward_moves_for_owner(board, controlled_owner, card_kind, st, moves)

	# 3. -4 (Baglæns)
	if card_kind == GameTypes.CardKind.MINUS_FOUR:
		_collect_backward_moves_for_owner(board, controlled_owner, 4, moves)

	# 4. Byt plads
	if card_kind == GameTypes.CardKind.SWAP:
		_collect_swap_moves(board, controlled_owner, moves)

	# 5. 7×1 (Fordel 7 skridt)
	if card_kind == GameTypes.CardKind.SEVEN_SPLIT:
		moves.append_array(enumerate_seven_moves(board, player_id, 48))

	return moves


static func has_legal_move_for_card(
	board: BoardState,
	player_id: int,
	card_kind: GameTypes.CardKind
) -> bool:
	if card_kind == GameTypes.CardKind.SEVEN_SPLIT:
		return can_play_seven(board, player_id)
	return not get_legal_moves_for_card(board, player_id, card_kind).is_empty()


static func has_any_legal_move_in_hand(
	board: BoardState,
	player_id: int,
	hand: Array[CardData]
) -> bool:
	var checked: Dictionary = {}
	for card in hand:
		if checked.has(int(card.kind)):
			continue
		checked[int(card.kind)] = true
		if has_legal_move_for_card(board, player_id, card.kind):
			return true
	return false


static func is_move_legal(
	board: BoardState,
	player_id: int,
	card_kind: GameTypes.CardKind,
	action: MoveAction
) -> bool:
	if action == null or action.card_kind != card_kind:
		return false
	if card_kind == GameTypes.CardKind.SEVEN_SPLIT:
		return _validate_seven_action_exact(board, player_id, action)

	var legal_list: Array[MoveAction] = get_legal_moves_for_card(board, player_id, card_kind)
	for candidate in legal_list:
		if candidate.matches(action):
			return true
	return false


static func can_play_seven(board: BoardState, player_id: int) -> bool:
	var memo: Dictionary = {}
	return _can_complete_seven_recursive(board, player_id, 7, {}, memo)


## Returnerer alle gyldige del-træk (1..remaining_steps skridt) for 7-kortet,
## hvorfra resten af de 7 skridt fortsat kan fuldføres.
static func get_valid_seven_submoves(
	board: BoardState,
	player_id: int,
	remaining_steps: int,
	used_piece_ids: Dictionary = {}
) -> Array[Dictionary]:
	var valid_subs: Array[Dictionary] = []
	if remaining_steps <= 0 or remaining_steps > 7:
		return valid_subs

	var memo: Dictionary = {}
	var controlled_owner: int = board.get_controlled_owner(player_id)

	for piece in board.get_player_pieces(controlled_owner):
		if piece.zone == GameTypes.Zone.NEST:
			continue
		if board.is_piece_locked_in_goal(piece):
			continue

		for k in range(1, remaining_steps + 1):
			var sim_res: Dictionary = compute_seven_subpath(board, piece, k)
			if not bool(sim_res.get("valid", false)):
				continue
			var next_board: BoardState = sim_res["resulting_board"] as BoardState
			var next_used: Dictionary = used_piece_ids.duplicate()
			next_used[piece.id] = true
			if _can_complete_seven_recursive(next_board, player_id, remaining_steps - k, {}, memo):
				var path: Array[Dictionary] = sim_res["step_path"] as Array[Dictionary]
				var last_st: Dictionary = path[path.size() - 1]
				valid_subs.append({
					"piece_id": piece.id,
					"steps": k,
					"dest_zone": int(last_st["zone"]),
					"dest_index": int(last_st["index"]),
					"step_path": path,
					"resulting_board": next_board,
				})

	return valid_subs


static func enumerate_seven_moves(
	board: BoardState,
	player_id: int,
	max_results: int = 48
) -> Array[MoveAction]:
	var results: Array[MoveAction] = []
	var memo: Dictionary = {}
	if not _can_complete_seven_recursive(board, player_id, 7, {}, memo):
		return results

	var seen_sigs: Dictionary = {}
	var empty_subs: Array[Dictionary] = []
	_enumerate_seven_dfs(board, player_id, 7, {}, empty_subs, seen_sigs, results, max_results)
	return results


# ---------------------------------------------------------------------------
# Beregning af bevægelsesstier (inkl. Mål-indgang ↱ og "studse tilbage" i mål)
# ---------------------------------------------------------------------------

static func _get_forward_steps_for_kind(kind: GameTypes.CardKind) -> Array[int]:
	match kind:
		GameTypes.CardKind.ONE_OR_FOURTEEN:
			return [1, 14]
		GameTypes.CardKind.TWO:
			return [2]
		GameTypes.CardKind.THREE:
			return [3]
		GameTypes.CardKind.FIVE:
			return [5]
		GameTypes.CardKind.SIX:
			return [6]
		GameTypes.CardKind.HEART_OR_EIGHT:
			return [8]
		GameTypes.CardKind.NINE:
			return [9]
		GameTypes.CardKind.TEN:
			return [10]
		GameTypes.CardKind.TWELVE:
			return [12]
		GameTypes.CardKind.HEART_OR_THIRTEEN:
			return [13]
	return []


static func _collect_spawn_moves(
	board: BoardState,
	owner_id: int,
	card_kind: GameTypes.CardKind,
	out_moves: Array[MoveAction]
) -> void:
	var start_idx: int = GameTypes.get_start_index(owner_id)
	# Hvis eget ♥-startfelt allerede er blokeret af egen brik eller dobbeltblokering, kan man ikke rykke ud.
	var occupants: Array[PieceState] = board.get_pieces_on_track(start_idx)
	if not occupants.is_empty():
		if occupants[0].owner == owner_id or occupants.size() >= 2:
			return

	# For ren UX behøver kun den første ledige brik i Hjem (eller alle i Hjem) at kunne vælges
	for piece in board.get_player_pieces(owner_id):
		if piece.zone == GameTypes.Zone.NEST:
			out_moves.append(MoveAction.create_spawn(card_kind, piece.id, start_idx))


static func _collect_forward_moves_for_owner(
	board: BoardState,
	owner_id: int,
	card_kind: GameTypes.CardKind,
	steps: int,
	out_moves: Array[MoveAction]
) -> void:
	for piece in board.get_player_pieces(owner_id):
		if piece.zone == GameTypes.Zone.NEST:
			continue
		if board.is_piece_locked_in_goal(piece):
			continue
		var path: Array[Dictionary] = compute_forward_path_with_bounce(board, piece, steps)
		if not path.is_empty():
			var last_step: Dictionary = path[path.size() - 1]
			var d_zone := int(last_step["zone"]) as GameTypes.Zone
			var d_idx: int = int(last_step["index"])
			out_moves.append(
				MoveAction.create_step_move(
					GameTypes.MoveType.FORWARD,
					card_kind,
					steps,
					piece.id,
					d_zone,
					d_idx,
					path
				)
			)


## Beregner den nøjagtige fremadrettede sti på N skridt inkl. indgang ved ↱
## og automatisk tilbageslag ("studs") hvis kortet er højere end afstanden til den inderste ledige målcirkel.
## Returnerer tom Array hvis vejen på hovedsporet er spærret af en fredet brik / dobbeltblokering.
static func compute_forward_path_with_bounce(
	board: BoardState,
	piece: PieceState,
	steps: int,
	allow_goal_bounce: bool = true
) -> Array[Dictionary]:
	var empty: Array[Dictionary] = []
	if steps <= 0 or piece.zone == GameTypes.Zone.NEST or board.is_piece_locked_in_goal(piece):
		return empty

	var owner_id: int = piece.owner
	var goal_entry: int = GameTypes.get_goal_entry_index(owner_id)

	# Find dybeste målcirkel (0..3) før en eksisterende egen brik spærrer inde i mål
	var max_goal: int = -1
	var scan_from: int = 0 if piece.zone == GameTypes.Zone.TRACK else (piece.index + 1)
	if piece.zone == GameTypes.Zone.GOAL:
		max_goal = piece.index
	for g_idx in range(scan_from, GameTypes.GOAL_SIZE):
		var occ_g: PieceState = board.get_piece_in_goal(owner_id, g_idx)
		if occ_g != null and occ_g.id != piece.id:
			break
		max_goal = g_idx

	var cur_zone: GameTypes.Zone = piece.zone
	var cur_index: int = piece.index
	var going_inward: bool = true
	var path: Array[Dictionary] = []

	for step_num in range(1, steps + 1):
		var is_last_step: bool = (step_num == steps)
		if going_inward:
			if cur_zone == GameTypes.Zone.TRACK:
				if cur_index == goal_entry:
					# Brikken står på sin ↱-målindgang og drejer ind i målcirklerne!
					if max_goal >= 0:
						cur_zone = GameTypes.Zone.GOAL
						cur_index = 0
						path.append({"zone": int(cur_zone), "index": cur_index})
					else:
						# Mål[0] er allerede optaget -> studser tilbage mod uret på hovedsporet!
						if not allow_goal_bounce:
							return empty
						going_inward = false
						var back_t: int = posmod(cur_index - 1, GameTypes.TRACK_SIZE)
						if not _can_enter_track_tile(board, piece, back_t, is_last_step):
							return empty
						cur_zone = GameTypes.Zone.TRACK
						cur_index = back_t
						path.append({"zone": int(cur_zone), "index": cur_index})
				else:
					var next_t: int = (cur_index + 1) % GameTypes.TRACK_SIZE
					if not _can_enter_track_tile(board, piece, next_t, is_last_step):
						return empty
					cur_zone = GameTypes.Zone.TRACK
					cur_index = next_t
					path.append({"zone": int(cur_zone), "index": cur_index})
			else:
				# cur_zone == GOAL på vej indad mod midten
				if cur_index < max_goal:
					cur_index += 1
					path.append({"zone": int(cur_zone), "index": cur_index})
				else:
					# Rammer bunden af målområdet (eller låst brik) -> studser udad!
					if not allow_goal_bounce:
						return empty
					going_inward = false
					if cur_index > 0:
						var prev_g: int = cur_index - 1
						var prev_occ: PieceState = board.get_piece_in_goal(owner_id, prev_g)
						if prev_occ != null and prev_occ.id != piece.id:
							return empty
						cur_index = prev_g
						path.append({"zone": int(cur_zone), "index": cur_index})
					else:
						if not _can_enter_track_tile(board, piece, goal_entry, is_last_step):
							return empty
						cur_zone = GameTypes.Zone.TRACK
						cur_index = goal_entry
						path.append({"zone": int(cur_zone), "index": cur_index})
		else:
			# going_inward == false (studser ud af mål / baglæns langs banen)
			if cur_zone == GameTypes.Zone.GOAL:
				if cur_index > 0:
					var prev_g2: int = cur_index - 1
					var prev_occ2: PieceState = board.get_piece_in_goal(owner_id, prev_g2)
					if prev_occ2 != null and prev_occ2.id != piece.id:
						return empty
					cur_index = prev_g2
					path.append({"zone": int(cur_zone), "index": cur_index})
				else:
					if not _can_enter_track_tile(board, piece, goal_entry, is_last_step):
						return empty
					cur_zone = GameTypes.Zone.TRACK
					cur_index = goal_entry
					path.append({"zone": int(cur_zone), "index": cur_index})
			else:
				var prev_t: int = posmod(cur_index - 1, GameTypes.TRACK_SIZE)
				if not _can_enter_track_tile(board, piece, prev_t, is_last_step):
					return empty
				cur_zone = GameTypes.Zone.TRACK
				cur_index = prev_t
				path.append({"zone": int(cur_zone), "index": cur_index})

	# Kontroller at slut-målcirklen ikke allerede er optaget af en anden brik
	if cur_zone == GameTypes.Zone.GOAL:
		var end_occ: PieceState = board.get_piece_in_goal(owner_id, cur_index)
		if end_occ != null and end_occ.id != piece.id:
			return empty

	return path


static func _can_enter_track_tile(
	board: BoardState,
	moving_piece: PieceState,
	track_index: int,
	is_final_landing: bool
) -> bool:
	var occupants: Array[PieceState] = board.get_pieces_on_track(track_index)
	var others: Array[PieceState] = []
	for occ in occupants:
		if occ.id != moving_piece.id:
			others.append(occ)

	if others.is_empty():
		return true

	# En brik på sit EGET ♥-startfelt spærrer altid for både passage og landing af andre brikker
	if others[0].index == GameTypes.get_start_index(others[0].owner):
		return false

	# Dobbeltblokering (2+ brikker på samme felt): ingen kan passere dem!
	if others.size() >= 2:
		# Man kan ikke passere en dobbeltblokering (og man kan højst have 2 egne brikker i en blokering)
		if not is_final_landing:
			return false
		if others[0].owner == moving_piece.owner:
			return false
		# I Partners kan man lande på en modstanders dobbeltblokering (hvorved man selv slås hjem),
		# men normalt spærrer dobbeltblokering også imod gennemløb. Vi blokerer også landing for sikkerhed/spilflow:
		return false

	return true


static func _collect_backward_moves_for_owner(
	board: BoardState,
	owner_id: int,
	steps: int,
	out_moves: Array[MoveAction]
) -> void:
	for piece in board.get_player_pieces(owner_id):
		if piece.zone != GameTypes.Zone.TRACK:
			continue

		var cur_idx: int = piece.index
		var blocked: bool = false
		var path: Array[Dictionary] = []

		for step_num in range(1, steps + 1):
			var is_last: bool = (step_num == steps)
			cur_idx = posmod(cur_idx - 1, GameTypes.TRACK_SIZE)
			if not _can_enter_track_tile(board, piece, cur_idx, is_last):
				blocked = true
				break
			path.append({"zone": int(GameTypes.Zone.TRACK), "index": cur_idx})

		if not blocked:
			out_moves.append(
				MoveAction.create_step_move(
					GameTypes.MoveType.BACKWARD,
					GameTypes.CardKind.MINUS_FOUR,
					steps,
					piece.id,
					GameTypes.Zone.TRACK,
					cur_idx,
					path
				)
			)


static func _collect_swap_moves(
	board: BoardState,
	owner_id: int,
	out_moves: Array[MoveAction]
) -> void:
	# Officiel Partners-regel: Én af dine egne ufredede brikker på banen (eller makkers, når dine 4 er i mål)
	# bytter plads med én anden spillers ufredede brik på banen (modstander eller makker).
	var own_swappable: Array[PieceState] = []
	var other_swappable: Array[PieceState] = []

	for p in board.pieces:
		if p.zone != GameTypes.Zone.TRACK:
			continue
		if board.is_piece_protected(p):
			continue
		if p.owner == owner_id:
			own_swappable.append(p)
		else:
			other_swappable.append(p)

	for pa in own_swappable:
		for pb in other_swappable:
			if pa.index == pb.index:
				continue
			out_moves.append(MoveAction.create_swap(pa.id, pb.id, pb.index))


# ---------------------------------------------------------------------------
# 7×1 simulator og rekursiv lookahead
# ---------------------------------------------------------------------------

static func compute_seven_subpath(
	board: BoardState,
	piece: PieceState,
	steps: int
) -> Dictionary:
	var path: Array[Dictionary] = compute_forward_path_with_bounce(board, piece, steps, false)
	if path.is_empty():
		return {"valid": false}

	var next_board: BoardState = board.clone()
	var sim_piece: PieceState = next_board.get_piece(piece.id)
	for st in path:
		var s_zone := int(st["zone"]) as GameTypes.Zone
		var s_idx: int = int(st["index"])
		if s_zone == GameTypes.Zone.TRACK:
			var occupants: Array[PieceState] = next_board.get_pieces_on_track(s_idx)
			for occ in occupants:
				if occ.id != sim_piece.id and occ.owner != sim_piece.owner:
					var free_slot: int = occ.piece_slot
					var ex: PieceState = next_board.get_piece_in_nest(occ.owner, free_slot)
					if ex != null and ex.id != occ.id:
						free_slot = next_board.find_free_nest_slot(occ.owner)
					occ.send_to_nest(free_slot)
		sim_piece.zone = s_zone
		sim_piece.index = s_idx

	return {
		"valid": true,
		"step_path": path,
		"resulting_board": next_board,
	}


static func _can_complete_seven_recursive(
	board: BoardState,
	player_id: int,
	remaining_steps: int,
	used_piece_ids: Dictionary,
	memo: Dictionary
) -> bool:
	if remaining_steps == 0:
		return true

	var team_id: int = GameTypes.get_team_id(player_id)
	# Hvis holdets 8. brik netop låste sig i mål, er spillet vundet!
	if board.is_team_winner(team_id):
		return true

	var state_key: String = "%d#%s" % [remaining_steps, board.compute_state_key()]
	if memo.has(state_key):
		return bool(memo[state_key])

	var controlled_owner: int = board.get_controlled_owner(player_id)
	for piece in board.get_player_pieces(controlled_owner):
		if piece.zone == GameTypes.Zone.NEST or board.is_piece_locked_in_goal(piece):
			continue

		var sim_res: Dictionary = compute_seven_subpath(board, piece, 1)
		if not bool(sim_res.get("valid", false)):
			continue
		var next_board: BoardState = sim_res["resulting_board"] as BoardState
		if _can_complete_seven_recursive(next_board, player_id, remaining_steps - 1, {}, memo):
			memo[state_key] = true
			return true

	memo[state_key] = false
	return false


static func _enumerate_seven_dfs(
	cur_board: BoardState,
	player_id: int,
	remaining_steps: int,
	used_piece_ids: Dictionary,
	subs_so_far: Array[Dictionary],
	seen_sigs: Dictionary,
	out_actions: Array[MoveAction],
	max_results: int
) -> void:
	if out_actions.size() >= max_results:
		return

	var team_id: int = GameTypes.get_team_id(player_id)
	if remaining_steps == 0 or cur_board.is_team_winner(team_id):
		if subs_so_far.is_empty():
			return
		var sig: String = cur_board.compute_state_key()
		if not seen_sigs.has(sig):
			seen_sigs[sig] = true
			out_actions.append(MoveAction.create_seven(subs_so_far))
		return

	var candidates: Array[Dictionary] = get_valid_seven_submoves(cur_board, player_id, remaining_steps, used_piece_ids)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["steps"]) > int(b["steps"])
	)

	for sub in candidates:
		if out_actions.size() >= max_results:
			return
		var pid: int = int(sub["piece_id"])
		var clean_sub: Dictionary = {
			"piece_id": pid,
			"steps": int(sub["steps"]),
			"dest_zone": int(sub["dest_zone"]),
			"dest_index": int(sub["dest_index"]),
			"step_path": (sub["step_path"] as Array[Dictionary]).duplicate(true),
		}
		var next_subs: Array[Dictionary] = subs_so_far.duplicate(true)
		next_subs.append(clean_sub)
		var next_used: Dictionary = used_piece_ids.duplicate()
		next_used[pid] = true
		var next_b: BoardState = sub["resulting_board"] as BoardState
		_enumerate_seven_dfs(
			next_b,
			player_id,
			remaining_steps - int(sub["steps"]),
			next_used,
			next_subs,
			seen_sigs,
			out_actions,
			max_results
		)


static func _validate_seven_action_exact(
	board: BoardState,
	player_id: int,
	action: MoveAction
) -> bool:
	if action.move_type != GameTypes.MoveType.SEVEN_SPLIT or action.sub_moves.is_empty():
		return false

	var sim_board: BoardState = board.clone()
	var total_steps: int = 0
	var used_pieces: Dictionary = {}
	var team_id: int = GameTypes.get_team_id(player_id)

	for sub in action.sub_moves:
		var pid: int = int(sub.get("piece_id", -1))
		var steps: int = int(sub.get("steps", 0))
		if steps <= 0:
			return false
		var piece: PieceState = sim_board.get_piece(pid)
		if piece == null or sim_board.get_controlled_owner(player_id) != piece.owner:
			return false

		var res: Dictionary = compute_seven_subpath(sim_board, piece, steps)
		if not bool(res.get("valid", false)):
			return false
		sim_board = res["resulting_board"] as BoardState
		used_pieces[pid] = true
		total_steps += steps
		if sim_board.is_team_winner(team_id) and total_steps <= 7:
			return true

	return total_steps == 7
