class_name PieceState
extends RefCounted
## Repræsenterer én af de 16 spillebrikker i Partners uden afhængighed af visuelle noder.

var id: int = 0         ## Unikt brik-ID (0..15)
var owner: int = 0      ## Spiller-indeks (0..3)
var piece_slot: int = 0 ## Brikkens faste hjem-plads (0..3)
var zone: GameTypes.Zone = GameTypes.Zone.NEST
var index: int = 0      ## Hjem-slot (0..3), hovedspor (0..63) eller målcirkel (0..3)


func _init(p_id: int = 0, p_owner: int = 0, p_slot: int = 0) -> void:
	id = p_id
	owner = p_owner
	piece_slot = p_slot
	zone = GameTypes.Zone.NEST
	index = p_slot


func clone() -> PieceState:
	var copy := PieceState.new(id, owner, piece_slot)
	copy.zone = zone
	copy.index = index
	return copy


func send_to_nest(nest_slot: int = -1) -> void:
	zone = GameTypes.Zone.NEST
	index = piece_slot if nest_slot < 0 else nest_slot


func to_dict() -> Dictionary:
	return {
		"id": id,
		"owner": owner,
		"piece_slot": piece_slot,
		"zone": int(zone),
		"index": index,
	}


static func from_dict(data: Dictionary) -> PieceState:
	var piece := PieceState.new(
		int(data.get("id", 0)),
		int(data.get("owner", 0)),
		int(data.get("piece_slot", 0))
	)
	piece.zone = int(data.get("zone", GameTypes.Zone.NEST)) as GameTypes.Zone
	piece.index = int(data.get("index", 0))
	return piece
