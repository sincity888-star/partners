class_name CardData
extends RefCounted
## Repræsenterer et af de 56 originale Partners-kort (14 korttyper × 4 kopier).

var id: int = 0
var kind: GameTypes.CardKind = GameTypes.CardKind.HEART
var copy_index: int = 0 ## 0..3


func _init(
	p_id: int = 0,
	p_kind: GameTypes.CardKind = GameTypes.CardKind.HEART,
	p_copy_index: int = 0
) -> void:
	id = p_id
	kind = p_kind
	copy_index = p_copy_index


func clone() -> CardData:
	return CardData.new(id, kind, copy_index)


func has_heart_start() -> bool:
	return kind in [
		GameTypes.CardKind.HEART,
		GameTypes.CardKind.HEART_OR_EIGHT,
		GameTypes.CardKind.HEART_OR_THIRTEEN,
	]


func get_forward_step_options() -> Array[int]:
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


func is_backward_four() -> bool:
	return kind == GameTypes.CardKind.MINUS_FOUR


func is_seven_split() -> bool:
	return kind == GameTypes.CardKind.SEVEN_SPLIT


func is_swap_card() -> bool:
	return kind == GameTypes.CardKind.SWAP


func get_title() -> String:
	match kind:
		GameTypes.CardKind.HEART:
			return "Hjerte (Start)"
		GameTypes.CardKind.ONE_OR_FOURTEEN:
			return "1 eller 14"
		GameTypes.CardKind.TWO:
			return "2"
		GameTypes.CardKind.THREE:
			return "3"
		GameTypes.CardKind.MINUS_FOUR:
			return "4 baglæns"
		GameTypes.CardKind.FIVE:
			return "5"
		GameTypes.CardKind.SIX:
			return "6"
		GameTypes.CardKind.SEVEN_SPLIT:
			return "7×1"
		GameTypes.CardKind.HEART_OR_EIGHT:
			return "Hjerte / 8"
		GameTypes.CardKind.NINE:
			return "9"
		GameTypes.CardKind.TEN:
			return "10"
		GameTypes.CardKind.SWAP:
			return "Byt plads"
		GameTypes.CardKind.TWELVE:
			return "12"
		GameTypes.CardKind.HEART_OR_THIRTEEN:
			return "Hjerte / 13"
	return "?"


func get_short_label() -> String:
	match kind:
		GameTypes.CardKind.HEART:
			return "♥"
		GameTypes.CardKind.ONE_OR_FOURTEEN:
			return "1/14"
		GameTypes.CardKind.TWO:
			return "2"
		GameTypes.CardKind.THREE:
			return "3"
		GameTypes.CardKind.MINUS_FOUR:
			return "÷4"
		GameTypes.CardKind.FIVE:
			return "5"
		GameTypes.CardKind.SIX:
			return "6"
		GameTypes.CardKind.SEVEN_SPLIT:
			return "7*1"
		GameTypes.CardKind.HEART_OR_EIGHT:
			return "♥/8"
		GameTypes.CardKind.NINE:
			return "9"
		GameTypes.CardKind.TEN:
			return "10"
		GameTypes.CardKind.SWAP:
			return "⇄"
		GameTypes.CardKind.TWELVE:
			return "12"
		GameTypes.CardKind.HEART_OR_THIRTEEN:
			return "♥/13"
	return "?"


func to_dict() -> Dictionary:
	return {
		"id": id,
		"kind": int(kind),
		"copy_index": copy_index,
	}


static func from_dict(data: Dictionary) -> CardData:
	return CardData.new(
		int(data.get("id", 0)),
		int(data.get("kind", GameTypes.CardKind.HEART)) as GameTypes.CardKind,
		int(data.get("copy_index", 0))
	)
