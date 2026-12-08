class_name MoveAction
extends RefCounted
## Værdiobjekt for et komplet, atomisk træk i Partners (inkl. dobbeltvalgs-kort, 7'er og Byt).

var move_type: GameTypes.MoveType = GameTypes.MoveType.FORWARD
var card_kind: GameTypes.CardKind = GameTypes.CardKind.TWO
var steps_used: int = 0
var piece_id: int = -1
var target_piece_id: int = -1 ## Kun brugt ved SWAP
var dest_zone: GameTypes.Zone = GameTypes.Zone.TRACK
var dest_index: int = 0
## Trin-for-trin sti: [{"zone": int, "index": int}]
var step_path: Array[Dictionary] = []
## Kun brugt ved SEVEN_SPLIT:
## [{"piece_id": int, "steps": int, "dest_zone": int, "dest_index": int, "step_path": Array[Dictionary]}]
var sub_moves: Array[Dictionary] = []


static func create_spawn(p_kind: GameTypes.CardKind, p_piece_id: int, start_idx: int) -> MoveAction:
	var m := MoveAction.new()
	m.move_type = GameTypes.MoveType.SPAWN
	m.card_kind = p_kind
	m.steps_used = 1
	m.piece_id = p_piece_id
	m.dest_zone = GameTypes.Zone.TRACK
	m.dest_index = start_idx
	m.step_path = [{"zone": int(GameTypes.Zone.TRACK), "index": start_idx}]
	return m


static func create_step_move(
	p_type: GameTypes.MoveType,
	p_kind: GameTypes.CardKind,
	p_steps: int,
	p_piece_id: int,
	p_dest_zone: GameTypes.Zone,
	p_dest_index: int,
	p_path: Array[Dictionary]
) -> MoveAction:
	var m := MoveAction.new()
	m.move_type = p_type
	m.card_kind = p_kind
	m.steps_used = p_steps
	m.piece_id = p_piece_id
	m.dest_zone = p_dest_zone
	m.dest_index = p_dest_index
	m.step_path = p_path.duplicate(true)
	return m


static func create_swap(p_piece_a: int, p_piece_b: int, dest_idx_a: int) -> MoveAction:
	var m := MoveAction.new()
	m.move_type = GameTypes.MoveType.SWAP
	m.card_kind = GameTypes.CardKind.SWAP
	m.steps_used = 0
	m.piece_id = p_piece_a
	m.target_piece_id = p_piece_b
	m.dest_zone = GameTypes.Zone.TRACK
	m.dest_index = dest_idx_a
	return m


static func create_seven(p_sub_moves: Array[Dictionary]) -> MoveAction:
	var m := MoveAction.new()
	m.move_type = GameTypes.MoveType.SEVEN_SPLIT
	m.card_kind = GameTypes.CardKind.SEVEN_SPLIT
	m.steps_used = 7
	m.sub_moves = p_sub_moves.duplicate(true)
	if not m.sub_moves.is_empty():
		var first: Dictionary = m.sub_moves[0]
		var last: Dictionary = m.sub_moves[m.sub_moves.size() - 1]
		m.piece_id = int(first.get("piece_id", -1))
		m.dest_zone = int(last.get("dest_zone", GameTypes.Zone.TRACK)) as GameTypes.Zone
		m.dest_index = int(last.get("dest_index", 0))
	return m


func matches(other: MoveAction) -> bool:
	if other == null:
		return false
	if move_type != other.move_type or card_kind != other.card_kind:
		return false
	if move_type == GameTypes.MoveType.SEVEN_SPLIT:
		if sub_moves.size() != other.sub_moves.size():
			return false
		for i in range(sub_moves.size()):
			var a: Dictionary = sub_moves[i]
			var b: Dictionary = other.sub_moves[i]
			if int(a.get("piece_id", -1)) != int(b.get("piece_id", -1)):
				return false
			if int(a.get("steps", 0)) != int(b.get("steps", 0)):
				return false
			if int(a.get("dest_zone", -1)) != int(b.get("dest_zone", -1)):
				return false
			if int(a.get("dest_index", -1)) != int(b.get("dest_index", -1)):
				return false
		return true
	if move_type == GameTypes.MoveType.SWAP:
		return (
			(piece_id == other.piece_id and target_piece_id == other.target_piece_id)
			or (piece_id == other.target_piece_id and target_piece_id == other.piece_id)
		)
	return (
		piece_id == other.piece_id
		and steps_used == other.steps_used
		and dest_zone == other.dest_zone
		and dest_index == other.dest_index
	)


func to_dict() -> Dictionary:
	return {
		"move_type": int(move_type),
		"card_kind": int(card_kind),
		"steps_used": steps_used,
		"piece_id": piece_id,
		"target_piece_id": target_piece_id,
		"dest_zone": int(dest_zone),
		"dest_index": dest_index,
		"step_path": step_path.duplicate(true),
		"sub_moves": sub_moves.duplicate(true),
	}


static func from_dict(data: Dictionary) -> MoveAction:
	var m := MoveAction.new()
	m.move_type = int(data.get("move_type", 0)) as GameTypes.MoveType
	m.card_kind = int(data.get("card_kind", 0)) as GameTypes.CardKind
	m.steps_used = int(data.get("steps_used", 0))
	m.piece_id = int(data.get("piece_id", -1))
	m.target_piece_id = int(data.get("target_piece_id", -1))
	m.dest_zone = int(data.get("dest_zone", 0)) as GameTypes.Zone
	m.dest_index = int(data.get("dest_index", 0))
	for st in data.get("step_path", []):
		m.step_path.append(st as Dictionary)
	for sm in data.get("sub_moves", []):
		m.sub_moves.append(sm as Dictionary)
	return m
